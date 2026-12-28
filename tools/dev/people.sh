#!/bin/bash
# people.sh npc:kwaeso|who:.. <shots> <label>: folk.sh, always inside the time a foreground command has
timeout 580 ~/tools/folk.sh "$@" hour=11 2>&1 | tail -1
