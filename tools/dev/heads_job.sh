#!/bin/bash
# heads_job.sh <log> <id>...: builds heads two at a time in the background; the log ends with DONE
L=$1; shift; rm -f $L
cd /home/claude/openworld/tools/creatures/refmodel/heads
printf "%s\n" "$@" | xargs -P2 -I{} sh -c '~/bpyenv/bin/python export.py {} 2>&1 | grep -v "INFO:\|^$\|WARNING\|^I0\|^W0"' >> $L 2>&1
echo DONE >> $L
