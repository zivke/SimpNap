# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Garmin Connect IQ watch app **SimpNap**: a power-nap alarm that starts its
countdown only once you've actually fallen asleep, then wakes you gently.

- one setting, the nap length (10–90 min, default 20), set with up/down on
  the main screen — no menu
- START begins a nap: heart rate and wrist movement are watched until sleep
  onset is detected, then the countdown runs from the moment of onset
- a gentle alarm: soft vibration pulses that get stronger, until any button
- BACK cancels a nap; START deliberately does nothing mid-nap
- time of day on the screen; the nap length survives leaving the app

Sibling of [SimpScore](https://github.com/zivke/SimpScore): same toolchain,
devcontainer, conventions, Instinct-first look and device list.

## Build & run

SDK, simulator, and signing key are already installed in the devcontainer.
Never install or regenerate them. Everything goes through the `Makefile`
(`make help` lists targets); `DEVICE` defaults to `instinct2`.

- `make build` — debug `.prg`; `make release` strips debug info.
- `make sim` — start the simulator (no-op if already running); `make run`
  does `sim` + build + `monkeydo`.
- `make test` — compiles `monkey-test.jungle` (`source` + `source-test`, `-t`)
  and runs the unit tests in the simulator. `monkeydo -t` exits non-zero even
  on success, so the target keys pass/fail off the runner's `PASSED` line.
- `make package` — store `.iq`; needs `make all-devices` first.
- Type checking is **Strict** (`-l 3` on every `monkeyc` line): annotate every
  parameter and return. Constructors are the exception — `monkeyc` rejects a
  return annotation on `initialize()`.

The simulator can feed fake heart rate / accelerometer data (Simulation →
Sensor Data / FIT playback) — use it to walk WAITING → ASLEEP → ALARM.

## Architecture

`SimpNapApp` creates one `NapData` (the setting) and one `NapSession` (the
nap), and injects both into the view and the delegate. `onStart` restores the
nap length; `onStop` stops the session (sensors and timer off) and persists —
the **only** Storage write, as in SimpScore.

- **`source/SleepDetector.mc`** — pure sleep-onset logic, no Toybox I/O. Fed
  one sample per second (movement score, heart rate or `null`), grouped into
  30-second epochs. Asleep after 5 min of still epochs whose mean HR sits
  ≥ `hrDrop()` (4%, min 3 bpm) below the minutes-1–3 baseline, or after
  10 min of still epochs regardless of HR. Onset is back-dated to the start
  of the 5-min window (`ONSET_BACKDATE_SECONDS`). Thresholds are file-level
  constants at the top; they are starting points, see `NOTES.md`.
- **`source/NapData.mc`** — the nap-length setting plus pure helpers shared
  by session, view and tests: `napStep` (1-min steps to 30, then 5-min,
  clamped 10–90), `wakeDelaySeconds`, `formatMinSec`, `alarmStrength`,
  `meanOf`, `accelMovement`.
- **`source/NapSession.mc`** — the state machine `STATE_READY → WAITING →
  ASLEEP → ALARM` (module-level `NapState` enum). Owns the single 1-second
  `Timer` and all sensor access: `Sensor.setEnabledSensors` +
  `enableSensorEvents` for HR, `registerSensorDataListener` (10 Hz, 1-s
  batches) for the accelerometer. Sensors run **only** while WAITING; once
  asleep the countdown is a `System.getTimer()` deadline, so drift-free and
  sensor-free. The alarm pulses every 10 s, ramping 10→100%, a tone at full
  strength if the watch has one and tones are on, and stops buzzing after
  5 min (the screen stays on WAKE UP).
- **`source/SimpNapDelegate.mc`** — input. READY: up/down change the nap,
  START starts, BACK leaves. WAITING/ASLEEP: only BACK (cancel) does
  anything — lying on the watch must not cancel an alarm. ALARM: any button
  dismisses. Touch: `onTap` = START; swipes map to up/down/back.
- **`source/SimpNapView.mc`** — one screen drawn in code (no layouts) for
  every shape: black clock band, the sub-screen circle from
  `WatchUi.getSubscreen()` filled black, caption + big number. Sub-screen
  shows a start arrow (READY), live HR (WAITING), `Zz` (ASLEEP). Without a
  sub-screen, HR goes on the bottom line. AMOLED (`requiresBurnInProtection`)
  gets inverted colours. Hybrids (`has :setClockHandPosition`) park their
  hands and drop the big text below the hand hub, as in SimpScore.

## Resources & devices

- `resources/strings/strings.xml` — **all** user-visible text.
- `resources/drawables/` — the launcher icon (62 px, white on transparent,
  `dithering="none"`).
- `manifest.xml` — same ~100 products as SimpScore, plus the `Sensor`
  permission. **Never change its `id`** (`4eb2bf19-…`) once published.
- Primary target is the **instinct2**; check other shapes with
  `make build DEVICE=<id>` and a sim screenshot.

## Conventions

- User-visible text goes in `resources/strings/strings.xml`, never inline.
- Keep parameters and returns annotated (Strict type checking).
- Two-space indent (`.editorconfig`).
- Update `changelog.md` (Keep a Changelog) for any user-visible change;
  update `README.md`'s device list when products change.
- `SleepDetector` and the `NapData.mc` helpers stay free of Sensor / WatchUi
  / Storage so the tests stay isolated. Add a `(:test)` case in
  `source-test/SimpNapTest.mc` when you change detection, stepping, timing or
  alarm rules.
- Don't add per-action Storage writes (see SimpScore's input-lag lesson).
