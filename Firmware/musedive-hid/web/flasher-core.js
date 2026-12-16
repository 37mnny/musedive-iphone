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
// Modified for MuseDive HID: the board's version lines and USB devices; no secrets, so no masking.

// The installer page's pure logic, with no DOM or Web Serial, so Node can test
// it: the USB devices ESP32 boards show up as, reading a board's version out
// of its console, comparing it with the manifest's, what to say when an
// install stops, and the session log. What it says to the user is an i18n.js
// message (English and Japanese), drawn in the page's language.

import { message } from "./i18n.js";

// "vid:pid" -> what it is. The port picker shows only these unless the user
// asks for every port.
export const USB_DEVICES = Object.freeze({
  "303a:1001": "Espressif USB-Serial/JTAG (ESP32-S3, ESP32-C3, ESP32-C6)",
  "10c4:ea60": "Silicon Labs CP210x",
  "1a86:7523": "WCH CH340",
  "1a86:55d4": "WCH CH9102",
  "1a86:55d3": "WCH CH343",
  "0403:6001": "FTDI FT232R",
  "0403:6010": "FTDI FT2232",
  "0403:6015": "FTDI FT231X",
});

// ---- Versions ---------------------------------------------------------------

// eslint-disable-next-line no-control-regex
const ANSI = /\x1b\[[0-9;]*[A-Za-z]/g;

// The version in one console line, or null. The console answers ">version"
// with "@version X" (main/musedive_console.c), and every boot logs
// "I (...) app_init: App version:      X" (ESP-IDF's esp_app_desc.c).
export function parseVersionLine(line) {
  const text = line.replace(ANSI, "");
  let m = text.match(/@version (\S+)/);
  if (m) return { version: m[1], source: "answer" };
  m = text.match(/\bapp_init:\s+App version:\s+(\S+)/);
  if (m) return { version: m[1], source: "boot" };
  return null;
}

// "1.0.0+g75d81c33.dirty" -> { number, commit, dirty }, or null.
const VERSION = /^v?(\d+\.\d+\.\d+)(?:\+g?([0-9a-f]{7,40}))?(\.dirty)?$/;
const parseVersion = (v) => {
  const m = VERSION.exec(v.trim());
  return m ? { number: m[1], commit: m[2] ?? null, dirty: Boolean(m[3]) } : null;
};

// Whether the version the board reports is the manifest's: the same text,
// or the same X.Y.Z whose commits ("+g<hex>") are one a prefix of the other.
export function versionsMatch(expected, reported) {
  if (!expected || !reported) return false;
  if (expected.trim() === reported.trim()) return true;
  const a = parseVersion(expected);
  const b = parseVersion(reported);
  if (!a || !b || a.number !== b.number || a.dirty !== b.dirty) return false;
  if (!a.commit || !b.commit) return a.commit === b.commit;
  return a.commit.startsWith(b.commit) || b.commit.startsWith(a.commit);
}

// ---- What to say when an install stops before the end ----------------------

// progress: { erased, writeStarted } from the install's hooks; cancelled: the
// user closed the installer before installing; oldVersion: what the board
// reported before, or null. Returns a message (i18n.js "stop.*").
export function stopMessage({ erased = false, writeStarted = false, cancelled = false, oldVersion = null }) {
  // The new firmware is only partly written: the board may not start.
  if (writeStarted) return message("stop.partial");
  // Erased, nothing new written: it won't start until installed again.
  if (erased) return message("stop.erased");
  // Nothing was written: it still runs what it had.
  if (cancelled) return oldVersion ? message("stop.cancelled", { version: oldVersion }) : message("stop.cancelledUnknown");
  return oldVersion ? message("stop.failed", { version: oldVersion }) : message("stop.failedUnknown");
}

// The lines (messages) to show during the transfer.
export const transferLines = () => [message("transfer.noTouch")];

// ---- The session log ----------------------------------------------------------

const formatArg = (arg) => {
  if (typeof arg === "string") return arg;
  if (arg instanceof Error) return `${arg.name}: ${arg.message}`;
  if (arg === undefined) return "undefined";
  try {
    return JSON.stringify(arg) ?? String(arg);
  } catch {
    return String(arg);
  }
};

// The page's whole session log: ESP Web Tools' and esptool-js's console
// output, the installer's states and the version reads. `maxLines` keeps the
// oldest and newest lines.
export function createSessionLog({ now = () => new Date(), maxLines = 50000 } = {}) {
  const lines = [];
  let dropped = 0;
  const log = {
    add(source, ...args) {
      const text = args.map(formatArg).join(" ");
      const stamp = now().toISOString();
      for (const part of text.split(/\r?\n/)) {
        if (lines.length >= maxLines) {
          lines.splice(maxLines / 2, 1);
          dropped++;
        }
        lines.push(`${stamp} [${source}] ${part}`);
      }
    },
    text() {
      const note = dropped ? [`(${dropped} lines from the middle of the session dropped)`] : [];
      return [...lines.slice(0, maxLines / 2), ...note, ...lines.slice(maxLines / 2)].join("\n") + "\n";
    },
    get length() {
      return lines.length;
    },
    // Copies console.log and friends into the log (ESP Web Tools and
    // esptool-js write theirs there), still printing them.
    teeConsole(target = console) {
      for (const level of ["log", "info", "warn", "error", "debug"]) {
        const original = target[level];
        target[level] = (...args) => {
          log.add(level, ...args);
          original.apply(target, args);
        };
      }
    },
  };
  return log;
}

// "musedive-installer-20261216-104201.txt"
export function logFileName(date) {
  const p = (n) => String(n).padStart(2, "0");
  const stamp = `${date.getFullYear()}${p(date.getMonth() + 1)}${p(date.getDate())}-${p(date.getHours())}${p(date.getMinutes())}${p(date.getSeconds())}`;
  return `musedive-installer-${stamp}.txt`;
}
