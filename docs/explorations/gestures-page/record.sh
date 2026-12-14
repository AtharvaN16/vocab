#!/bin/sh
# Records the six gesture clips in a booted simulator (Debug build launched with -seedDemo -showTouches -lessonsSeen YES). Usage: ./record.sh next ask collect hold pinch count
SIM=0BA2DAE0-0AF0-4937-AAE4-25560D7E7882
OUT="$(cd "$(dirname "$0")" && pwd)/raw"
mkdir -p $OUT
A() { axe "$@" --udid $SIM >/dev/null; }
rec() {
  name=$1; shift
  xcrun simctl io $SIM recordVideo --codec=h264 --force "$OUT/$name.mp4" 2>/dev/null &
  pid=$!
  sleep 1.5
  "$@"
  sleep 1.2
  kill -INT $pid; wait $pid 2>/dev/null
  echo "$name done"
}
next() { A swipe --start-x 300 --start-y 440 --end-x 80 --end-y 440 --duration 0.3 --delta 20; sleep 1.4; A swipe --start-x 100 --start-y 440 --end-x 320 --end-y 440 --duration 0.3 --delta 20; }
ask() { A swipe --start-x 201 --start-y 640 --end-x 201 --end-y 260 --duration 0.6 --delta 15; sleep 2.2; A swipe --start-x 201 --start-y 180 --end-x 201 --end-y 560 --duration 0.6 --delta 15; }
collect() { A swipe --start-x 201 --start-y 300 --end-x 201 --end-y 490 --duration 0.5 --delta 12; sleep 1.4; A tap -x 350 -y 395; sleep 0.9; A tap -x 201 -y 812; }
hold() { A touch -x 201 -y 470 --down --up --delay 0.9; sleep 1.8; A tap -x 201 -y 330; }
pinch() { A gesture pinch --scale 0.4 -x 201 -y 440; sleep 1.8; A tap -x 201 -y 182; }
count() { A touch -x 45 -y 800 --down --up --delay 1.0; sleep 1.2; A tap -x 230 -y 800; sleep 0.9; A tap -x 241 -y 675; sleep 0.35; A tap -x 45 -y 675; sleep 0.35; A tap -x 360 -y 675; sleep 1.1; A tap -x 55 -y 415; }
for g in "$@"; do rec $g $g; sleep 1; done
