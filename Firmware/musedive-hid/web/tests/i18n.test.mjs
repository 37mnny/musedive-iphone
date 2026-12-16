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
// Modified for MuseDive HID: this page's text and its rich-text elements.

import assert from "node:assert/strict";
import { readFile, readdir } from "node:fs/promises";
import test from "node:test";

const dir = new URL("../", import.meta.url);
const { STRINGS, LANGUAGES, STORAGE_KEY, initLanguage, setLanguage, t, message, render, LocalizedError } =
  await import(new URL("i18n.js", dir));
const html = await readFile(new URL("index.html", dir), "utf8");
const scripts = Object.fromEntries(
  await Promise.all(
    (await readdir(dir)).filter((f) => f.endsWith(".js")).map(async (f) => [f, await readFile(new URL(f, dir), "utf8")]),
  ),
);

const placeholders = (text) => [...text.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort();
const codeSpans = (text) => [...text.matchAll(/`[^`]+`/g)].map((m) => m[0]);
const JAPANESE = /[぀-ヿ一-鿿]/;
// Never translated: names, the installer's own button, console commands.
const KEEP = [
  "MuseDive", "ESP32", "Chrome", "Edge", "Web Serial", "USB", "BOOT", "AssistiveTouch", "Erase device", "Bluetooth",
  "Arduino IDE", "CP210x", "CH340", "CH9102", "XIAO", "ESP Web Tools", "esptool", "GPL-2.0-or-later", "Apache",
  "MIT", "BSD", "MB", "https", "iPhone",
];
const decode = (text) =>
  text.replace(/&gt;/g, ">").replace(/&lt;/g, "<").replace(/&quot;/g, '"').replace(/&amp;/g, "&");
const squash = (text) => text.replace(/\s+/g, " ").trim();
// **bold** and `code` as the page shows them without markup.
const plain = (text) => text.replace(/\*\*([^*]+)\*\*/g, "$1").replace(/`([^`]+)`/g, "$1");

test("every key is in both languages, and nothing else is", () => {
  assert.deepEqual(Object.keys(STRINGS.ja), Object.keys(STRINGS.en));
  for (const lang of LANGUAGES) {
    for (const [key, value] of Object.entries(STRINGS[lang])) assert.equal(typeof value, "string", `${lang} ${key}`);
  }
});

test("placeholders, code, bold and untranslatable words match in Japanese", () => {
  for (const [key, en] of Object.entries(STRINGS.en)) {
    const jaText = STRINGS.ja[key];
    assert.deepEqual(placeholders(jaText), placeholders(en), key);
    assert.deepEqual(codeSpans(jaText), codeSpans(en), key);
    assert.equal(jaText.split("**").length, en.split("**").length, key);
    for (const word of KEEP) if (en.includes(word)) assert.ok(jaText.includes(word), `${key}: ${word}`);
  }
});

test("every Japanese string is translated", () => {
  for (const [key, en] of Object.entries(STRINGS.en)) {
    const jaText = STRINGS.ja[key];
    if (key === "install.dialogLanguage") {
      // Japanese only: ESP Web Tools' dialog has no language setting.
      assert.equal(en, "", key);
      assert.match(jaText, JAPANESE, key);
      continue;
    }
    assert.ok(en.trim(), key);
    assert.match(jaText, JAPANESE, key);
  }
});

test("every key the page and scripts use exists", () => {
  const used = new Set();
  for (const [, key] of html.matchAll(/data-i18n(?:-rich|-label)?="([^"]+)"/g)) used.add(key);
  for (const source of Object.values(scripts)) {
    for (const [, key] of source.matchAll(/\b(?:t|message|LocalizedError)\(\s*"([^"]+)"/g)) used.add(key);
  }
  assert.ok(used.size > 50, String(used.size));
  for (const key of used) assert.ok(Object.hasOwn(STRINGS.en, key), key);
});

test("the page's English is the table's, and no visible text bypasses it", () => {
  const body = html.slice(html.indexOf("<body>"), html.indexOf("</body>"));
  const leaf = /<(\w+)([^>]*?)\sdata-i18n(-rich)?="([^"]+)"([^>]*)>([\s\S]*?)<\/\1>/g;
  let count = 0;
  for (const [, , , rich, key, , inner] of body.matchAll(leaf)) {
    if (!rich) assert.doesNotMatch(inner, /</, `${key} has markup: mark it data-i18n-rich`);
    assert.equal(squash(decode(inner.replace(/<[^>]+>/g, ""))), squash(plain(STRINGS.en[key])), key);
    count++;
  }
  assert.ok(count > 25, String(count));
  for (const [, label, key] of body.matchAll(/aria-label="([^"]+)" data-i18n-label="([^"]+)"/g)) {
    assert.equal(label, STRINGS.en[key], key);
  }
  // What is left is untranslatable: the language names, the step numbers,
  // the licence files' names and the source link.
  const rest = body
    .replace(/<noscript>[\s\S]*?<\/noscript>/, "")
    .replace(leaf, "")
    .replace(/<[^>]+>/g, " ")
    .split(/\s+/)
    .filter(Boolean)
    .join(" ");
  assert.match(rest, /^EN 日本語 1 2 3 Apache-2.0 NOTICE NimBLE NOTICE NimBLE LICENSE .* GPL-2.0 ESP Web Tools ESP Web Tools third-party main$/, rest);
});

test("rich text is only bold and code, set as elements", async () => {
  const { renderRich } = await import(new URL("i18n.js", dir));
  const made = [];
  const doc = {
    createTextNode: (text) => ({ text }),
    createElement: (tag) => {
      const node = { tag, textContent: "" };
      made.push(node);
      return node;
    },
  };
  const el = { ownerDocument: doc, replaceChildren: (...children) => (el.children = children) };
  renderRich(el, "Hold **BOOT**, then `>enroll` <b>not html</b>");
  assert.deepEqual(el.children.map((c) => c.tag ?? "text"), ["text", "strong", "text", "code", "text"]);
  assert.equal(el.children[4].text, " <b>not html</b>");
});

test("the language is the saved one, else the browser's first", () => {
  const storage = new Map();
  const store = { getItem: (k) => storage.get(k) ?? null, setItem: (k, v) => storage.set(k, v) };
  assert.equal(initLanguage({ storage: store, languages: ["ja-JP", "en"] }), "ja");
  assert.equal(initLanguage({ storage: store, languages: ["en-US", "ja"] }), "en");
  setLanguage("ja", { storage: store });
  assert.equal(storage.get(STORAGE_KEY), "ja");
  assert.equal(initLanguage({ storage: store, languages: ["en-US"] }), "ja");
  assert.equal(t("install.version", { version: "0.1.0" }), "このページは MuseDive HID 0.1.0 をインストールします。");
  assert.equal(new LocalizedError("flash.tooSmall", { needed: 4, size: 2 }).message.includes("4 MB"), true);
  setLanguage("en", { storage: store });
  assert.equal(render([message("install.checking"), message("transfer.noTouch")]),
    "Checking the version on the board… Don't unplug or touch the board until this says Done.");
});
