#!/bin/bash
# v0.9.0 U4 FINAL E2E — PART 2 (detached).
# Part 1 (tests/e2e_v090_final.log) completed missions+night and was
# killed by a VM restart mid-Roma. Part 2 re-probes the three part-1
# FAILs with corrected checks, finishes cars (roma/porsche/jeep),
# bridge, and all final screenshots. Log: tests/e2e_v090_final_part2.log
cd ~/workspace/aaa-open-world || exit 1
if [ -d .godot_run_lock ]; then
  echo "RUNNER: lock present, aborting (another Godot run is active)"
  exit 2
fi
GODOT_BIN="/home/hatch/workspace/go-dot-game/tools/Godot_v4.7.2-stable_linux.x86_64"
mkdir .godot_run_lock && echo "RUNNER: lock acquired (godot=$GODOT_BIN)"
F090_PART2=1 timeout 5400 xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT_BIN" \
  --path . --resolution 1920x1080 --rendering-driver opengl3 \
  res://tests/e2e_v090_final.tscn > tests/e2e_v090_final_part2_stdout.log 2>&1
CODE=$?
echo "RUNNER: godot exit=$CODE"
rmdir .godot_run_lock && echo "RUNNER: lock released"
grep -E "F090: (SUMMARY|DONE)" tests/e2e_v090_final_part2.log 2>/dev/null
exit $CODE
