# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Garmin Connect IQ watch app **SimpNap**: a power-nap alarm that starts its
countdown only once you've actually fallen asleep, then wakes you gently.

- one setting, the nap length (10–90 min, default 20), set with up/down on
  the main screen — no menu
- START begins a nap (one short confirming buzz; nothing buzzes on sleep
  detection): heart rate and wrist movement are watched until sleep
  onset is detected, then the countdown runs from the moment of onset
- a gentle alarm: soft vibration pulses that get stronger, until any button
- BACK twice (within 3 s) cancels a nap; START deliberately does nothing
  mid-nap
- time of day on the screen; the nap length survives leaving the app

Sibling of [SimpScore](https://github.com/zivke/SimpScore): same toolchain,
devcontainer, conventions and Instinct-first look; a narrower device list
(see below).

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
  ≥ `hrDrop()` (4%, min 3 bpm) below the baseline (mean of the first 4 still
  minutes after minute 1 — still only, so fidgeting can't inflate it), or after
  10 min of still epochs regardless of HR. Onset is back-dated to the start
  of the 5-min window (`ONSET_BACKDATE_SECONDS`). Thresholds are file-level
  constants at the top; they are starting points, see `NOTES.md`.
- **`source/NapData.mc`** — the nap-length setting plus pure helpers shared
  by session, view and tests: `napStep` (1-min steps to 30, then 5-min,
  clamped 10–90), `wakeDelaySeconds`, `formatMinSec`, `alarmStrength`,
  `meanOf`, `accelMovement`.
- **`source/NapLogic.mc`** — the pure state machine `STATE_READY → WAITING
  → ASLEEP → ALARM` (module-level `NapState` enum). Time arrives as a
  millisecond-counter argument and sensor readings as plain numbers, so
  `source-test` drives whole naps without a timer or sensors. If sleep isn't
  detected within `MAX_WAIT_SECONDS` (30 min) of START, the countdown starts
  anyway, so a restless sleeper can't oversleep for hours. `tick()`
  returns the vibration strength to fire (0 = none). The alarm pulses every
  10 s, ramping up, and gives up after 5 min (`alarmFinished()`; the screen
  stays on WAKE UP).
- **`source/NapSession.mc`** — thin hardware wrapper around `NapLogic`. Owns
  the single 1-second `Timer` and all sensor access: `Sensor.setEnabledSensors`
  (`SENSOR_ONBOARD_HEARTRATE` = wrist, plus `SENSOR_HEARTRATE` = external
  strap) + `enableSensorEvents` for HR, `registerSensorDataListener` (10 Hz, 1-s
  batches) for the accelerometer. Sensors run **only** while WAITING; once
  asleep the countdown is a `System.getTimer()` deadline. Fires the pulses
  `tick()` asks for (a tone at full strength if the watch has one and tones
  are on).
- **`source/NapLog.mc`** — `napLog()`, a CSV tuning log (epoch stats, state
  changes) via `System.println`, in `(:debug)` builds only; the `(:release)`
  variant is empty. `NOTES.md` explains collecting it from a real watch.
- **`source/SimpNapDelegate.mc`** — input. READY: up/down change the nap,
  START starts, BACK leaves. WAITING/ASLEEP: only BACK does anything — the
  first press arms (`CANCEL?` on screen), a second within 3 s cancels — lying on the watch must not cancel an alarm. ALARM: any button
  dismisses. Touch: `onTap` = START; swipes map to up/down/back.
- **`source/SimpNapView.mc`** — one screen drawn in code (no layouts) for
  every shape: black clock band, the sub-screen circle from
  `WatchUi.getSubscreen()` filled black, caption + big number. Sub-screen
  shows a start arrow (READY), live HR (WAITING), `Zz` (ASLEEP). The big
  number is always whole minutes (`minutesLeft()` rounds up while asleep).
  Redraws are rationed for battery: the clock band once a minute
  (`scheduleClockTick`, aligned to the minute change), the rest only when
  `NapSession.screenKey()` changes. Without a
  sub-screen, HR goes on the bottom line. AMOLED (`requiresBurnInProtection`)
  gets inverted colours. Hybrids (`has :setClockHandPosition`) park their
  hands and drop the big text below the hand hub, as in SimpScore.

## Resources & devices

- `resources/strings/strings.xml` — **all** user-visible text.
- `resources/drawables/` — the launcher icon (62 px, white on transparent,
  `dithering="none"`).
- `manifest.xml` — the **Instinct family only** (10 products), plus the
  `Sensor` permission. Deliberately narrower than SimpScore's ~100: sensor
  behaviour (HR lock, accelerometer rates, staying in the foreground) varies
  per device, so widen only after the detector is tuned on hardware. The
  touch, rectangle and round-screen code paths stay in for that day. **Never change its `id`** (`4eb2bf19-…`) once published.
- Primary target is the **instinct2**; check the others with
  `make build DEVICE=<id>` and a sim screenshot (sub-screen position,
  AMOLED inversion on instinct3amoled*, parked hands on instinctcrossover*).

## Conventions

- User-visible text goes in `resources/strings/strings.xml`, never inline.
- Keep parameters and returns annotated (Strict type checking).
- Two-space indent (`.editorconfig`).
- Update `changelog.md` (Keep a Changelog) for any user-visible change;
  update `README.md`'s device list when products change.
- `SleepDetector`, `NapLogic` and the `NapData.mc` helpers stay free of
  Sensor / WatchUi / Timer / Storage so the tests stay isolated; hardware
  belongs in `NapSession`. Add a `(:test)` case in `source-test/` when you
  change detection, stepping, timing or alarm rules.
- Don't add per-action Storage writes (see SimpScore's input-lag lesson).
