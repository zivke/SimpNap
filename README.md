# SimpNap

A Garmin Connect IQ power-nap app. Set how long you want to nap, press START,
lie down. The countdown only starts once the watch sees you've **actually
fallen asleep**, then it wakes you gently.

- one setting: nap length, 10–90 min (up/down on the main screen)
- made for the Instinct family
- sleep onset from heart rate + wrist movement, counted from when you dozed
  off — not from when you pressed START
- gentle wake-up: soft vibration pulses that slowly get stronger
- time of day on the screen
- one screen, no menu

See **[MANUAL.md](MANUAL.md)** for the full user guide.

## Controls

| Button        | Ready screen    | During a nap | Alarm   |
|---------------|-----------------|--------------|---------|
| Up            | longer nap      | –            | stop    |
| Down          | shorter nap     | –            | stop    |
| Start / Enter | start nap       | –            | stop    |
| Back          | leave the app   | cancel nap (press twice) | stop |

## Build & run

The [devcontainer](.devcontainer/README.md) has the SDK, simulator and signing
key set up already — don't install them. All commands go through the `Makefile`:

```sh
make build        # compile a debug .prg for $(DEVICE) (default: instinct2)
make sim          # start the simulator (no-op if already running)
make run          # build, then push and run on the simulator
make test         # build and run the unit tests in the simulator
make release      # debug info stripped
make clean        # remove build output
make help         # list every target
```

Target another device with `make run DEVICE=fenix7` (download it first with
`make dev-device DEVICE=fenix7`).

## Tests

`source-test/` holds unit tests for the sleep detector, the nap state machine
(whole naps on a simulated clock) and the pure helpers (nap-length steps,
wake delay, alarm ramp, movement score). They compile via
`monkey-test.jungle` and run in the simulator: `make test`.

## Layout

| Path                     | What                                                  |
|--------------------------|-------------------------------------------------------|
| `source/`                | app code                                              |
| `source-test/`           | unit tests (test build only)                          |
| `resources/`             | strings and the launcher icon (the screen is drawn in code) |
| `manifest.xml`           | product list (Instinct family), `Sensor` permission   |
| `monkey.jungle` / `monkey-test.jungle` | app build / test build                  |

All user-visible text lives in `resources/strings/strings.xml`.

## Supported devices

The **Instinct** family only, for now: Instinct 2 / 2S / 2X, Instinct 3
(AMOLED and Solar), Instinct E and Instinct Crossover (incl. AMOLED). Sleep
detection depends on each watch's sensors far more than a scoreboard's layout
does, so other watches get added once it's proven on these. The full list is
`manifest.xml`'s `iq:products`.

## Not a medical device

Sleep detection is an estimate from wrist sensors, made for napping. Don't
rely on it for anything that matters if it's wrong.

## License

[0BSD](LICENSE) — do anything, no attribution required, no warranty.

## Donations

[DONATE NOW!](https://github.com/zivke/.github/blob/main/DONATE.md)
