#!/bin/bash
# v0.9.0 U4 bridge-only probe runner: waits for the Godot run lock,
# acquires it, runs probe_bridge_drive, releases the lock.
# Log: tests/probe_bridge_drive_run.log (stdout mirror).
cd ~/workspace/aaa-open-world || exit 1
GODOT_BIN="/tmp/godot_bin"
if [ ! -x "$GODOT_BIN" ]; then
  GODOT_BIN="/home/hatch/workspace/go-dot-game/tools/Godot_v4.7.2-stable_linux.x86_64"
fi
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
mkdir .godot_run_lock && echo "RUNNER: lock acquired after ${WAITED}s wait (godot=$GODOT_BIN)"
timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT_BIN" \
  --path . --resolution 1280x720 --rendering-driver opengl3 \
  res://tests/probe_bridge_drive.tscn > tests/probe_bridge_drive_run.log 2>&1
CODE=$?
echo "RUNNER: godot exit=$CODE"
rmdir .godot_run_lock && echo "RUNNER: lock released"
grep -E "BRIDGEPROBE: (DONE|BUILD TIMEOUT)" tests/probe_bridge_drive.log 2>/dev/null
exit $CODE
