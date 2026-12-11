#!/bin/bash
# one (code, section) job with a watcher: a job whose output hasn't changed for STALL
# seconds is killed, its current problem recorded as "hang", and the job restarted
code=$1; sec=$2; SP=/private/tmp/claude-504/-Users-jverzani-julia-SymJOSR-jl/48647600-a2e4-4637-8613-502ad19e1c5a/scratchpad
STALL=300
case $code in main) dir=$SP/wm;; mh) dir=$SP/wmh;; esac
out=$SP/w37/${code}_$sec.tsv; picks=$SP/w37/picks_$sec.tsv
ndone() { grep -v '^#' "$out" 2>/dev/null | wc -l | tr -d ' '; }
cd $dir; export LIMIT=5
fails=0
while [ "$(ndone)" -lt "$(wc -l < $picks | tr -d ' ')" ]; do
  before=$(ndone)
  julia +1.13.4 --heap-size-hint=4G --project $SP/eg/timing2.jl $picks $out >> $SP/w37/${code}_$sec.log 2>&1 &
  pid=$!
  start=$(date +%s)
  while kill -0 $pid 2>/dev/null; do
    sleep 20
    # the last change: the output's, or the launch (loading takes a while; no output yet)
    mt=$(stat -f %m "$out" 2>/dev/null || echo 0)
    [ "$mt" -lt "$start" ] && mt=$start
    age=$(( $(date +%s) - mt ))
    if [ $age -gt $STALL ]; then
      nxt=$(grep '^#next' "$out" | tail -1 | cut -f2,3)
      kill -9 $pid; wait $pid 2>/dev/null
      printf '%s\thang\t%s\t\n' "$nxt" "$STALL" >> "$out"
      echo "$(date '+%F %T') $code $sec hang: $nxt" >> $SP/w37/hangs.log
      break
    fi
  done
  wait $pid 2>/dev/null
  # no progress and no hang recorded: julia failed; give up after 3 tries
  if [ "$(ndone)" -eq "$before" ]; then
    fails=$((fails + 1))
    [ $fails -ge 3 ] && { echo "$(date '+%F %T') $code $sec FAILED (see log)" >> $SP/w37/hangs.log; exit 1; }
  else fails=0; fi
done
echo "$(date '+%F %T') $code $sec done: $(ndone) of $(wc -l < $picks | tr -d ' ')" >> $SP/w37/hangs.log
