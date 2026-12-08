# Changelog

All notable user-visible changes to SimpNap. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- Ready screen: nap length (10–90 min, default 20) set with Up/Down —
  1-minute steps to 30, 5-minute steps above — and the time of day.
- Start begins a nap, confirmed by one short buzz. Heart rate and wrist movement are watched until sleep
  onset: 5 minutes still with heart rate dipped below the lying-awake
  baseline (taken from the first still minutes only, so fidgeting while
  settling in can't inflate it), or 10 minutes still regardless of heart rate. The countdown
  runs from the start of that window, i.e. from when you most likely fell
  asleep.
- Safety net: if no sleep is detected within 30 minutes of Start, the
  countdown starts anyway, so a restless sleeper the watch misses still gets
  an alarm instead of sleeping on for hours.
- While waiting for sleep the screen shows the nap length ("20 min"), not a
  frozen countdown.
- Live heart rate while waiting (in the Instinct sub-screen, on the bottom
  line elsewhere); once asleep, a countdown of whole minutes left, redrawn
  once a minute to save battery.
- Gentle alarm: a soft double vibration every 10 s, ramping from 30% to full
  strength, plus a tone at full strength where available. Any button stops
  it; it stops by itself after 5 minutes.
- Back twice (within 3 s) cancels a nap in progress; the first press shows
  "CANCEL?". Start, Up and Down do nothing during a nap, so an accidental
  press can't cancel the alarm.
- Sensors switch off once asleep, to save battery.
- Nap length is remembered between uses.
- Instinct look (clock band, sub-screen circle) on every shape; inverted
  colours on AMOLED watches; hands parked on hybrid watches.
- "Zzz" launcher icon.
- Supports the Instinct family (Instinct 2 / 2S / 2X, Instinct 3 AMOLED and
  Solar, Instinct E, Instinct Crossover and Crossover AMOLED).

### Fixed
- The alarm could go off the moment sleep was detected if the watch had been
  running for about 25 days (its millisecond timer wraps around then); wake
  times are now compared in a wrap-safe way.
