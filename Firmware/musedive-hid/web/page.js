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
// Modified for MuseDive HID: one manifest for every chip, no token step, no device settings.

// The installer page's own script (index.html), kept in a file of its own:
// the page's Content-Security-Policy runs only scripts from this site.

import { USB_DEVICES, createSessionLog, logFileName, stopMessage, transferLines, versionsMatch } from "./flasher-core.js";
import { flashMinimum, installFlasherHooks } from "./flasher-hooks.js";
import { initLanguage, language, message, render, setLanguage, translatePage } from "./i18n.js";
import { readBoardVersion } from "./version-read.js";

const MANIFEST = "firmware/manifest.json";
// A manifest that hasn't come in by then fails like a missing one.
const MANIFEST_WAIT_MS = 20000;

const log = createSessionLog();
log.teeConsole();
log.add("page", `MuseDive installer, ${navigator.userAgent}`);

const $ = (id) => document.getElementById(id);
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// This browser's local storage, or null where it's blocked: then the
// language choice isn't kept.
let storage = null;
try {
  storage = window.localStorage;
} catch {
  // Storage blocked.
}

// Switching the language redraws every text, the status lines included,
// so they keep what they show as messages.
const statuses = new Map();   // status element -> [message, kind]
const redraws = [];
initLanguage({ storage, languages: navigator.languages ?? [navigator.language] });
const film = document.querySelector("video");
const play = document.querySelector(".play");
function showPoster() {
  film.controls = false;
  play.hidden = false;
}
function playFilm() {
  play.hidden = true;
  film.controls = true;
  film.play().catch(() => { film.controls = true; });
}
play.addEventListener("click", playFilm);
for (const button of document.querySelectorAll("[data-scene]")) {
  button.addEventListener("click", () => {
    film.currentTime = Number(button.dataset.scene);
    film.scrollIntoView({block: "center"});
    playFilm();
    film.focus({preventScroll: true});
  });
}
film.addEventListener("ended", showPoster);
showPoster();
const redraw = () => {
  translatePage(document);
  const lang = language();
  for (const image of document.querySelectorAll("[data-phone]")) {
    image.src = `${image.dataset.phone}-${lang}.webp`;
  }
  if (film.getAttribute("src") !== `demo-${lang}.mp4`) {
    showPoster();
    film.poster = `poster-${lang}.jpg`;
    film.src = `demo-${lang}.mp4`;
  }
  document.querySelector(".start").href = "https://github.com/notef-neighbor/musedive-iphone" +
    (lang === "ja" ? "/blob/main/README.ja.md" : "#get-started");
  for (const [el, [text]] of statuses) el.textContent = render(text);
  for (const fn of redraws) fn();
};
for (const button of document.querySelectorAll("[data-lang]")) {
  button.addEventListener("click", () => {
    setLanguage(button.dataset.lang, { storage });
    log.add("page", `language ${language()}`);
    redraw();
  });
}
redraw();
log.add("page", `language ${language()}`);

// text: a message(), an Error, text from elsewhere (shown as it is), or a
// list of them. A new status also goes to the session log.
const showStatus = (el, text, kind = "") => {
  const before = el.textContent;
  statuses.set(el, [text, kind]);
  el.textContent = render(text);
  el.className = `status ${kind}`;
  if (el.textContent && el.textContent !== before) log.add("status", el.textContent);
};

const button = $("install");
const allPorts = $("all-ports");
const webSerial = "serial" in navigator;
const json = (url, options) => fetch(url, options).then((r) => (r.ok ? r.json() : null)).catch(() => null);

// The firmware this page installs: until its manifest is in with a minimum
// flash size, the installer stays off, so the flash check never runs without it.
const [manifest, build] = await Promise.all([
  json(MANIFEST, { signal: AbortSignal.timeout(MANIFEST_WAIT_MS) }),
  json("build.json"),
]);
const minFlashBytes = flashMinimum(manifest?.min_flash_bytes);
if (minFlashBytes) {
  button.setAttribute("manifest", MANIFEST);
  showStatus($("install-version"), message("install.version", { version: manifest.version }));
  log.add("page", `this page installs ${manifest.version}; built from ${build?.commit ?? "an unknown commit"}`);
} else {
  showStatus($("install-status"), message("install.noManifest"), "error");
}

// Reads the board's version; resolves to { version, source } or null. A read
// that opens the port holds it: the installer and Check version wait for it.
let versionReading = false;
let renderControls = () => {};
const readVersion = async (port, what, options = {}) => {
  const holds = options.open !== false;
  if (holds) {
    versionReading = true;
    renderControls();
  }
  try {
    const found = await readBoardVersion(port, { ...options, onLine: (line) => log.add("board", line) });
    log.add("version", found ? `${what}: ${found.version} (${found.source === "answer" ? "asked" : "boot log"})` : `${what}: the board didn't say`);
    return found;
  } catch (e) {
    log.add("version", `${what}: ${e.message}`);
    return null;
  } finally {
    if (holds) {
      versionReading = false;
      renderControls();
    }
  }
};
const portName = (port) => {
  const { usbVendorId: v, usbProductId: p } = port?.getInfo?.() ?? {};
  return v === undefined ? "a serial port" : `USB ${v.toString(16).padStart(4, "0")}:${p.toString(16).padStart(4, "0")}`;
};

// One run of the installer, from the dialog opening its port to it closing.
let installRun = null;
// While the board mustn't be touched, leaving the page asks first.
let busy = false;
window.addEventListener("beforeunload", (e) => {
  if (busy) e.preventDefault();
});

if (webSerial) {
  let lastLogged = "";
  // The install dialog's module, loaded with the page: an open page never needs it from
  // the site again (a later deploy may have removed it), and the button opens
  // the port before it loads the dialog, which is what closes the port.
  import("./vendor/esp-web-tools/install-dialog-im156JnI.js").catch(() => {});
  customElements.whenDefined("ewt-install-dialog").then(() => renderControls());
  installFlasherHooks({
    getSelection: () => ({ usb: allPorts.checked ? null : Object.keys(USB_DEVICES), minFlashBytes }),
    onErase: () => {
      if (installRun) installRun.erased = true;
      log.add("install", "erasing the flash");
    },
    onWrite: () => {
      if (installRun) installRun.writeStarted = true;
      log.add("install", "writing the firmware");
    },
    onInstalled: (port) => {
      if (installRun) installRun.installed = true;
      log.add("install", `written over ${portName(port)}`);
    },
    log: (text) => log.add("page", text),
    dialog: {
      // The dialog has the port open: read the version the board runs now,
      // so a stop can say what it still runs. The dialog also starts over
      // after a failed install (its Back): the same run.
      onConnected: (dialog) => {
        if (installRun?.dialog === dialog) {
          if (installRun.erased || installRun.writeStarted) return;
        } else {
          installRun = {
            dialog, manifest, port: dialog.port, started: false, erased: false, writeStarted: false,
            installed: false, oldVersion: null,
          };
          log.add("install", `connected to ${portName(dialog.port)}; this page installs ${manifest?.version ?? "?"}`);
          showStatus($("install-status"), "");
        }
        const s = installRun;
        if (s.oldRead) return;
        const abort = new AbortController();
        s.oldRead = {
          abort,
          done: readVersion(s.port, "before", { open: false, timeoutMs: 4500, askEveryMs: 1500, signal: abort.signal })
            .then((found) => (s.oldVersion = found?.version ?? null)),
        };
      },
      // The install takes the port: stop the read first.
      beforeInstall: async () => {
        const s = installRun;
        if (!s) return;
        s.started = true;
        busy = true;
        s.oldRead?.abort.abort();
        await s.oldRead?.done;
        log.add("install", "install confirmed");
      },
      onState: (state) => {
        // The version read back afterwards must be the one the dialog installs,
        // even if a newer build was published after the page loaded.
        if (installRun && state.manifest) installRun.manifest = state.manifest;
        const pct = state.state === "writing" ? Math.floor((state.details?.percentage ?? 0) / 10) * 10 : null;
        const line = pct === null ? `${state.state}: ${state.message}` : `writing: ${pct}%`;
        if (line !== lastLogged) {
          lastLogged = line;
          log.add("install", line);
          if (state.state === "error") log.add("install", `error ${state.details?.error ?? ""}`, state.details?.details ?? "");
        }
        if (state.state === "erasing" || state.state === "writing") showStatus($("install-status"), transferLines());
      },
      // Drawn into the dialog, in the page's language.
      transferLines,
      onFinished: () => log.add("install", "written; closing the installer to check the version"),
    },
  });
}

// Waits for ESP Web Tools to close the port; closes it if it couldn't.
const portClosed = async (port) => {
  for (let i = 0; i < 20 && (port.readable || port.writable); i++) await sleep(100);
  if (port.readable || port.writable) await port.close().catch(() => {});
};

// After an install the installer closes, and the page reads the version back
// before it says Done. A stop before the end says what state the board is in.
document.addEventListener("closed", async (e) => {
  if (e.target.localName !== "ewt-install-dialog" || !installRun) return;
  const s = installRun;
  installRun = null;
  const status = $("install-status");
  s.oldRead?.abort.abort();
  await s.oldRead?.done;
  await portClosed(s.port);

  if (!s.installed) {
    busy = false;
    const stopped = stopMessage({
      erased: s.erased, writeStarted: s.writeStarted, cancelled: !s.started, oldVersion: s.oldVersion,
    });
    showStatus(status, stopped, s.started || s.erased ? "error" : "");
    return;
  }

  showStatus(status, [message("install.checking"), ...transferLines()]);
  const expected = s.manifest?.version ?? null;
  let stalled = false;
  const found = await readVersion(s.port, "after", {
    onWriteTimeout: (error) => { stalled = true; showStatus(status, error, "error"); },
  });
  busy = false;
  if (!found) {
    if (!stalled) showStatus(status, message("install.noVersion"), "error");
    return;
  }
  const { version } = found;
  if (!versionsMatch(expected, version)) {
    showStatus(
      status,
      expected ? message("install.wrongVersion", { version, expected }) : message("install.wrongVersionUnknown", { version }),
      "error",
    );
    return;
  }
  log.add("version", `matches the manifest's ${expected}`);
  showStatus(status, message("install.done", { version }), "ok");
});

$("check-version").addEventListener("click", async () => {
  let port;
  try {
    port = await navigator.serial.requestPort();
  } catch {
    return;   // no port picked
  }
  const status = $("check-status");
  showStatus(status, message("version.asking"));
  let stalled = false;
  const found = await readVersion(port, "check", {
    onWriteTimeout: (error) => { stalled = true; showStatus(status, error, "error"); },
  });
  if (!found) {
    if (!stalled) showStatus(status, message("version.none"), "error");
    return;
  }
  const expected = manifest?.version;
  const params = { version: found.version, expected };
  showStatus(status, message(versionsMatch(expected, found.version) ? "version.current" : "version.other", params),
    versionsMatch(expected, found.version) ? "ok" : "");
});

$("save-log").addEventListener("click", () => {
  log.add("page", "log saved");
  const link = document.createElement("a");
  link.href = URL.createObjectURL(new Blob([log.text()], { type: "text/plain" }));
  link.download = logFileName(new Date());
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
});

// The button opens the port before the dialog that closes it: on only once
// the dialog is defined, and never while a version read holds a port.
renderControls = () => {
  $("install-activate").disabled = versionReading || !minFlashBytes || !customElements.get("ewt-install-dialog");
  $("check-version").disabled = !webSerial || versionReading;
};
redraws.push(renderControls);
renderControls();

// Where this build's source is, when the site was assembled with it (CI).
const source = /^https:\/\/[^\s"<>]+$/.test(build?.source ?? "") && /^[0-9a-f]{7,40}$/.test(build?.commit ?? "");
$("source-row").hidden = !source;
if (source) {
  const link = $("source");
  link.href = `${build.source}/tree/${build.commit}/Firmware/musedive-hid`;
  link.textContent = build.commit.slice(0, 7);
}
