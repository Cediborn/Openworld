#!/usr/bin/env python3
"""imp.py <asset with a good .import> <new asset> [key=value ...]   (paths inside game/): the same import settings"""
import re,sys,os
os.chdir('/home/claude/openworld/game')
src,dst=sys.argv[1:3]; ch=dict(a.split('=',1) for a in sys.argv[3:])
s=open(src+'.import',encoding='utf-8').read(); i=s.index('[params]'); head,params=s[:i],s[i:]
kind=re.search(r'importer="([\w.]+)"',head).group(1); typ=re.search(r'type="(\w+)"',head).group(1)
for k,v in ch.items():
    params,n=re.subn(r'(?m)^%s=.*$'%re.escape(k),lambda m:'%s=%s'%(k,v),params); assert n==1,k
ver='importer_version=1\n' if 'importer_version' in head else ''
open(dst+'.import','w',encoding='utf-8').write('[remap]\n\nimporter="%s"\n%stype="%s"\n\n[deps]\n\nsource_file="res://%s"\n\n%s'%(kind,ver,typ,dst,params))
