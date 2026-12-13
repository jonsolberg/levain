#!/usr/bin/env bash
# Levain for Garmin - capture simulator screens on a virtual X display (used by CI).
# Copyright (C) 2026 Jon Solberg - GPL v3 or later, see LICENSE.
set -u
mkdir -p shots
export DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1
Xvfb :99 -screen 0 1600x1000x24 +extension GLX +render -noreset >/dev/null 2>&1 &
sleep 3
SDKBIN="$(connect-iq-sdk-manager sdk current-path --bin)"
"$SDKBIN/simulator" > shots/sim.log 2>&1 &
sleep 30

snap() { import -window root "shots/$1.png"; }
click() { xdotool mousemove "$1" "$2" click 1; sleep "${3:-0.8}"; }

run_app() {  # $1 prg, $2 device, $3 log name
  for try in 1 2 3 4 5 6 7 8; do
    monkeydo "$1" "$2" > "shots/$3.log" 2>&1 &
    sleep 12
    if ! grep -q "Unable to connect" "shots/$3.log"; then echo "connected on try $try" >> shots/sim.log; return 0; fi
    sleep 5
  done
  return 1
}

# fenix 7 buttons in the simulator window
START="388 200"; BACK="378 400"; UP="16 300"; DOWN="40 398"

run_app dist/fenix7.prg fenix7 monkeydo-fenix7
sleep 6
snap f7-01-timers
click $DOWN
snap f7-02-next
click $UP
click $START 1.5
snap f7-03-stop

run_app dist/instinct2.prg instinct2 monkeydo-instinct2
sleep 6
snap i2-01-timers
exit 0
