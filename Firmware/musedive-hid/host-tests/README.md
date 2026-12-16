# host-tests

Created 2026-12-16.

**Purpose:** tests of the pure parts of `../components/advp_core`, built with the computer's own C compiler (with
AddressSanitizer and UndefinedBehaviorSanitizer). Run `./run.sh`; it exits non-zero on any failure.

| File | Checks |
|---|---|
| `run.sh` | Builds and runs every test below |
| `test_enroll.c` | Enrolment: the first phone, the window open and closed, refusing a central that can't enrol, one phone per opening, the 4-phone roll-over and the phone it drops, the 120 s limit, the `[SECONDS]` argument of `enroll.open` and `>enroll`; which bond goes when the bond store is full |
| `test_status.c` | The status JSON: the exact line, and that the longest possible line stays under 180 bytes |
