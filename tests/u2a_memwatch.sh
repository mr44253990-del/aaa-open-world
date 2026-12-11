#!/bin/bash
# Sample Godot RSS + system memory every 15 s until no godot471/godot binary runs.
LOG="$HOME/workspace/aaa-open-world/tests/u2a_e2e_mem.log"
echo "t godot_pids rss_MB free_MB avail_MB other_godot" > "$LOG"
while pgrep -f "godot.*--path \." >/dev/null; do
  T=$(date +%H:%M:%S)
  RSS=$(ps -o rss= -C godot471 2>/dev/null | awk '{s+=$1} END {print int(s/1024)}')
  RSS2=$(ps -o rss= -C Godot_v4.7.2-stable_linux.x86_64 2>/dev/null | awk '{s+=$1} END {print int(s/1024)}')
  MEM=$(free -m | sed -n 2p | awk '{print $4" "$7}')
  PIDS=$(pgrep -f "godot.*--path \." | tr '\n' ',')
  echo "$T rss471=${RSS:-0} rss_gdg=${RSS2:-0} free/avail=$MEM pids=$PIDS" >> "$LOG"
  sleep 15
done
echo "memwatch: no godot left, exiting" >> "$LOG"
