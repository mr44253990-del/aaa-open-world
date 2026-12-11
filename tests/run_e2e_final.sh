#!/bin/bash
# v0.9.0 U4 FINAL E2E runner (detached, long run ~30 min on this VM).
# Acquires the Godot run lock, runs tests/e2e_v090_final.tscn at
# 1920x1080 Medium, releases the lock. Log: tests/e2e_v090_final.log
# (written by the Godot script itself) + tests/e2e_v090_final_stdout.log.
cd ~/workspace/aaa-open-world || exit 1
if [ -d .godot_run_lock ]; then
  echo "RUNNER: lock present, aborting (another Godot run is active)"
  exit 2
fi
GODOT_BIN="/home/hatch/workspace/go-dot-game/tools/Godot_v4.7.2-stable_linux.x86_64"
mkdir .godot_run_lock && echo "RUNNER: lock acquired (godot=$GODOT_BIN)"
timeout 5400 xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT_BIN" \
  --path . --resolution 1920x1080 --rendering-driver opengl3 \
  res://tests/e2e_v090_final.tscn > tests/e2e_v090_final_stdout.log 2>&1
CODE=$?
echo "RUNNER: godot exit=$CODE"
rmdir .godot_run_lock && echo "RUNNER: lock released"
grep -E "F090: (SUMMARY|DONE)" tests/e2e_v090_final.log 2>/dev/null
exit $CODE
