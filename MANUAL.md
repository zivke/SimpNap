# SimpNap — User Manual

SimpNap is a power-nap alarm. You set how long to sleep; it waits until you've
actually fallen asleep, counts down from that moment, and wakes you gently.

## How to nap

1. Open SimpNap. The screen shows the nap length (default **20** min).
2. **UP / DOWN** to change it.
3. Press **START** (one short buzz confirms it), keep the watch snug on
   your wrist like for sleep tracking, lie down, close your eyes.
4. The watch buzzes softly when it's time. Press any button.

That's all.

## The screens

```
   12:34  ( > )      12:34  (62)      12:34  (Zz)      12:34
     NAP              WAITING           ASLEEP
     20                 20                15            WAKE UP
     min                min               min           any button
```

- **NAP** — ready. The number is the nap length in minutes.
- **WAITING** — the nap is on, but you're not asleep yet. The countdown
  hasn't started; the number is still your nap length. The small circle
  shows your heart rate.
- **ASLEEP** — sleep detected. The number counts down the minutes left to
  the alarm.
- **WAKE UP** — time's up.

On watches without the Instinct's small round sub-screen, the heart rate is
shown on the bottom line instead.

## Buttons

| Button        | Ready           | Waiting / Asleep | Wake up |
|---------------|-----------------|------------------|---------|
| **UP**        | +1 min (+5 above 30) | nothing     | stop    |
| **DOWN**      | −1 min (−5 above 30) | nothing     | stop    |
| **START**     | start the nap   | nothing          | stop    |
| **BACK**      | leave the app   | cancel the nap (press twice) | stop |

START and UP/DOWN do nothing during a nap on purpose: if you lie on the watch
and press one by accident, your alarm stays on. To cancel, press BACK twice:
the first press shows **CANCEL?**, the second (within 3 seconds) cancels.

On touchscreen watches, tap to start or stop, swipe up/down to change the
length, swipe right to go back.

## How it knows you're asleep

It watches two things:

- **Movement** — awake people fidget; falling asleep, you go still.
- **Heart rate** — it settles a little lower as you drift off. Your first
  few minutes of lying still (after the first one) set your "lying down,
  still awake" baseline.

You're counted as asleep after **5 minutes of stillness with your heart rate
a few beats below that baseline**, or after **10 minutes of stillness** no
matter what your heart rate does. A twitch or a jerk as you drop off is fine;
rolling over or reaching for your phone starts the wait over.

The nap is counted from the **start** of that 5 minutes — the moment you most
likely fell asleep — so a 20-minute nap means about 20 minutes of sleep, not
20 minutes plus however long the watch took to be sure.

Once you're asleep the sensors are switched off to save battery; only the
countdown runs.

## The alarm

A soft double buzz every 10 seconds, a little stronger each time, until full
strength. Watches with a speaker also beep at full strength (if tones are on
in the watch settings). Any button stops it. If nobody stops it, it gives up
buzzing after 5 minutes and stays on the WAKE UP screen.

## Nap length

10 to 90 minutes. 1-minute steps up to 30, then 5-minute steps. 10–30 minutes
is the classic power nap; 90 is roughly one full sleep cycle. Your last
setting is remembered.

## Good to know

- Keep SimpNap open during the nap. Leaving the app ends the nap.
- Wear the watch snugly; a loose watch reads heart rate badly (it then falls
  back on the 10-minute stillness rule).
- If no sleep is detected within **30 minutes** of pressing START, the
  countdown starts anyway — so a restless sleeper the watch misses still
  gets woken up. If you can't fall asleep at all, press BACK to give up.
- It's an estimate from a wrist sensor, made for napping, not a medical
  device.

## Supported watches

Built for the Instinct 2; also most current Garmin watches — the fēnix,
Forerunner, Instinct, Venu, epix, MARQ, D2, Descent, vívoactive and Approach
families. See `manifest.xml` for the exact list.
