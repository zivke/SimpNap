import Toybox.Lang;
import Toybox.System;

// Tuning log, debug builds only (`make build`; `make release` / `make
// package` compile the empty (:release) variant instead). One CSV line per
// event, prefixed with the time of day:
//
//   hh:mm:ss,start,<nap minutes>
//   hh:mm:ss,epoch,<n>,<moving seconds>,<max movement mg>,<mean hr>,<still run>,<baseline hr>
//   hh:mm:ss,asleep,<detector|timeout>
//   hh:mm:ss,alarm
//   hh:mm:ss,stop
//   hh:mm:ss,accel-failed
//
// In the simulator it goes to the console. On the watch, System.println
// writes to GARMIN/APPS/LOGS/<app>.TXT, but only if that file already
// exists — see NOTES.md for how to collect a log from a real nap.
(:debug)
function napLog(line as String) as Void {
  var t = System.getClockTime();
  System.println(Lang.format("$1$:$2$:$3$,$4$", [
    t.hour.format("%02d"),
    t.min.format("%02d"),
    t.sec.format("%02d"),
    line,
  ]));
}

(:release)
function napLog(line as String) as Void {
}
