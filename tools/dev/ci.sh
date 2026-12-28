#!/bin/bash
# ci.sh "<title>" "<body>": commits everything
cd /home/claude/openworld; printf '%s\n\n%s\n\nStory: claude/namaroth-master-roadmap.md, Phase 5\n\nCo-Authored-By: Claude <noreply@anthropic.com>\n' "$1" "$2" > /tmp/m.txt; git add -A; git -c user.name=Cediborn -c user.email=290836962+Cediborn@users.noreply.github.com commit -qF /tmp/m.txt; git log --oneline -1
