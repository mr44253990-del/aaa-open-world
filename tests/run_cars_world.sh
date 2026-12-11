#!/bin/bash
# v0.9.0 U4 car world test runner: waits for the Godot run lock,
# acquires it, runs the world car probe, releases the lock.
# Log: tests/car_test_world_run.log (stdout mirror).
cd ~/workspace/aaa-open-world || exit 1
WAITED=0
while [ -d .godot_run_lock ]; do
  sleep 30
  WAITED=$((WAITED + 30))
  echo "RUNNER: waiting for lock (${WAITED}s)..."
  if [ "$WAITED" -ge 7200 ]; then
    echo "RUNNER: lock wait timed out after 7200s, giving up"
    exit 2
  fi
done
# Godot binary: /tmp/godot_bin vanished mid-round (15:14 UTC, /tmp
# cleared + all Godot processes gone with it). Fall back to the
# identical binary in go-dot-game/tools (same 146,414,384 bytes;
# executed read-only, the go-dot-game project itself is untouched).
GODOT_BIN="/tmp/godot_bin"
if [ ! -x "$GODOT_BIN" ]; then
  GODOT_BIN="/home/hatch/workspace/go-dot-game/tools/Godot_v4.7.2-stable_linux.x86_64"
fi
mkdir .godot_run_lock && echo "RUNNER: lock acquired after ${WAITED}s wait (godot=$GODOT_BIN)"
# timeout guard: a broken probe must die instead of spinning Godot
# forever at ~137% CPU (seen once already in this round).
timeout 3000 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT_BIN" \
  --path . --resolution 1280x720 --rendering-driver opengl3 \
  res://tests/test_cars_world.tscn > tests/car_test_world_run.log 2>&1
CODE=$?
echo "RUNNER: godot exit=$CODE"
rmdir .godot_run_lock && echo "RUNNER: lock released"
grep -E "WORLDTEST: (SUMMARY|DONE)" tests/car_test_world_log.txt 2>/dev/null
tail -5 tests/car_test_world_run.log
exit $CODE
