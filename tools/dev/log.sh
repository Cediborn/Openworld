#!/bin/bash
# log.sh "<when>" "<text>": a row at the end of the README's update history
cd /home/claude/openworld; ~/bpyenv/bin/python - "$1" "$2" <<'P'
import sys
s=open('README.md').read(); i=s.index("\n## Keeping this README current"); s=s[:i].rstrip("\n")+"\n| %s | %s |\n"%(sys.argv[1],sys.argv[2])+s[i:]; open('README.md','w').write(s)
P
