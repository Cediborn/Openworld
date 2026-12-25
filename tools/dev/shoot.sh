#!/bin/bash
# shoot.sh <label> <cols> <width> <valley-frame views...>  [EXTRA="name,name:world view"]: pictures of the valley on a phone's settings
L=$1; C=$2; W=$3; shift 3
S=$(python3 ~/tools/loc.py "$@"); [ -n "$EXTRA" ] && S="$S,$EXTRA"; S=${S#,}
rm -rf /tmp/$L
R=${R:-gl} TMO=${TMO:-560} UD=/tmp/ud_$L ~/tools/shot.sh place_shot.gd /tmp/$L.log /tmp/$L ${FLAGS:---mobile} --wait=${WAIT:-5} "$S"
grep -c "SCRIPT ERROR" /tmp/$L.log
python3 ~/tools/sheet.py /tmp/$L.jpg $C $W $(ls -tr /tmp/$L/*.png)
