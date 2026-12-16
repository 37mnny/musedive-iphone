// The installer's pure logic: the board's version lines, the version compare,
// what a stop says, and the session log.

import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

import {
  createSessionLog, logFileName, parseVersionLine, stopMessage, transferLines, versionsMatch,
} from "../flasher-core.js";

const console_c = await readFile(new URL("../../main/musedive_console.c", import.meta.url), "utf8");

test("reads the console's answer and the boot log's version", () => {
  assert.deepEqual(parseVersionLine("@version 0.1.0"), { version: "0.1.0", source: "answer" });
  assert.deepEqual(parseVersionLine("\x1b[0;32mI (312) app_init: App version:      0.1.0\x1b[0m"), { version: "0.1.0", source: "boot" });
  assert.equal(parseVersionLine("I (300) app_init: Project name:     musedive-hid"), null);
  assert.equal(parseVersionLine("@enroll open 60"), null);
});

test("the firmware's console answers in the format the page reads", () => {
  assert.match(console_c, /printf\("@version %s\\n", esp_app_get_description\(\)->version\)/);
  assert.match(console_c, /strcmp\(line, "version"\) == 0/);
});

test("versions match on the same text, or the same number with one commit a prefix of the other", () => {
  assert.ok(versionsMatch("0.1.0", "0.1.0"));
  assert.ok(versionsMatch("0.1.0+g1234567", "0.1.0+g12345678"));
  assert.ok(!versionsMatch("0.1.0", "0.1.1"));
  assert.ok(!versionsMatch("0.1.0+g1234567", "0.1.0+g7654321"));
  assert.ok(!versionsMatch("0.1.0", "0.1.0.dirty"));
  assert.ok(!versionsMatch(null, "0.1.0"));
});

test("a stop says what state the board is in", () => {
  assert.equal(stopMessage({ writeStarted: true }).key, "stop.partial");
  assert.equal(stopMessage({ erased: true }).key, "stop.erased");
  assert.deepEqual(stopMessage({ cancelled: true, oldVersion: "0.1.0" }), { key: "stop.cancelled", params: { version: "0.1.0" } });
  assert.equal(stopMessage({ cancelled: true }).key, "stop.cancelledUnknown");
  assert.equal(stopMessage({}).key, "stop.failedUnknown");
  assert.deepEqual(transferLines().map((m) => m.key), ["transfer.noTouch"]);
});

test("the session log keeps the oldest and newest lines", () => {
  const log = createSessionLog({ now: () => new Date(0), maxLines: 4 });
  for (let i = 0; i < 6; i++) log.add("t", `line ${i}`);
  assert.equal(log.length, 4);
  assert.equal(log.text(), [
    "1970-01-01T00:00:00.000Z [t] line 0",
    "1970-01-01T00:00:00.000Z [t] line 1",
    "(2 lines from the middle of the session dropped)",
    "1970-01-01T00:00:00.000Z [t] line 4",
    "1970-01-01T00:00:00.000Z [t] line 5",
  ].join("\n") + "\n");
  assert.equal(logFileName(new Date(2026, 11, 16, 9, 5, 7)), "musedive-installer-20261216-090507.txt");
});
