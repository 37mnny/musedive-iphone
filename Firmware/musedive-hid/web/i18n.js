// Copyright (c) Meta Platforms, Inc. and affiliates.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//
// Modified for MuseDive HID: the text is in strings.js, and data-i18n-rich marks text with **bold** and `code`.

// The page's languages: English (the default) and Japanese, from strings.js.

import { STRINGS } from "./strings.js";

export { STRINGS };

export const LANGUAGES = Object.freeze(Object.keys(STRINGS));
export const STORAGE_KEY = "musedive-installer-language";

let current = "en";
export const language = () => current;
export const hasString = (key) => Object.hasOwn(STRINGS.en, key);

// Something to show now and draw again in another language later.
// Parameters can be messages too; anything else shows as it is.
export const message = (key, params = {}) => ({ key, params });

const isMessage = (value) => value !== null && typeof value === "object" && typeof value.key === "string";

// A message, an Error or a plain string, as text in the current language;
// a list of them as sentences in a row.
export function render(value) {
  if (Array.isArray(value)) return value.map(render).filter(Boolean).join(current === "ja" ? "" : " ");
  if (isMessage(value)) return t(value.key, value.params);
  if (value instanceof Error) return value.message;
  return value == null ? "" : String(value);
}

export function t(key, params = {}) {
  const table = STRINGS[current];
  const text = Object.hasOwn(table, key) ? table[key] : hasString(key) ? STRINGS.en[key] : key;
  return text.replace(/\{(\w+)\}/g, (all, name) => (Object.hasOwn(params, name) ? render(params[name]) : all));
}

// An Error whose message follows the page's language.
export class LocalizedError extends Error {
  constructor(key, params = {}) {
    super();
    this.i18n = message(key, params);
  }

  get message() {
    return t(this.i18n.key, this.i18n.params);
  }
}

// The saved choice, else the browser's first language until one is made.
export function initLanguage({ storage, languages = [] } = {}) {
  let saved = null;
  try {
    saved = storage?.getItem(STORAGE_KEY) ?? null;
  } catch {}
  current = LANGUAGES.includes(saved) ? saved : /^ja\b/i.test(languages[0] ?? "") ? "ja" : "en";
  return current;
}

export function setLanguage(lang, { storage } = {}) {
  if (!LANGUAGES.includes(lang)) return current;
  current = lang;
  try {
    storage?.setItem(STORAGE_KEY, lang);
  } catch {}
  return current;
}

// Sets the page's language and every marked element's text.
export function translatePage(doc) {
  doc.documentElement.lang = current;
  doc.title = t("page.title");
  for (const el of doc.querySelectorAll("[data-i18n]")) el.textContent = t(el.dataset.i18n);
  for (const el of doc.querySelectorAll("[data-i18n-rich]")) renderRich(el, t(el.dataset.i18nRich));
  for (const el of doc.querySelectorAll("[data-i18n-label]")) el.setAttribute("aria-label", t(el.dataset.i18nLabel));
  for (const el of doc.querySelectorAll("[data-lang]")) el.setAttribute("aria-pressed", String(el.dataset.lang === current));
}

// Text with **bold** and `code`, built as elements.
export function renderRich(el, text) {
  const doc = el.ownerDocument;
  el.replaceChildren(
    ...text.split(/(\*\*[^*]+\*\*|`[^`]+`)/).filter(Boolean).map((part) => {
      const tag = /^\*\*[^*]+\*\*$/.test(part) ? "strong" : /^`[^`]+`$/.test(part) ? "code" : null;
      if (!tag) return doc.createTextNode(part);
      const node = doc.createElement(tag);
      node.textContent = tag === "strong" ? part.slice(2, -2) : part.slice(1, -1);
      return node;
    }),
  );
}
