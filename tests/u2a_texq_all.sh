#!/bin/bash
# v1.0.0 Update 2 Part A — texture-quality swap: High(0)/Med(1)/Low(2), sequential.
cd /home/hatch/workspace/aaa-open-world
for L in 0 1 2; do
  echo "=== TEXQ level $L start $(date +%H:%M:%S) ==="
  xvfb-run -a -s "-screen 0 1920x1080x24" /home/hatch/.local/bin/godot471 --path /home/hatch/workspace/aaa-open-world --resolution 1920x1080 --rendering-driver opengl3 res://tests/verify_u2a_texq.tscn -- --level=$L > tests/verify_u2a_texq_run_$L.stdout.log 2>&1
  echo "=== TEXQ level $L exit=$? end $(date +%H:%M:%S) ==="
done
echo "ALL TEXQ DONE"
