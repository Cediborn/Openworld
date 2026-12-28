# Tools for working on the game from a bare Linux workspace

`setup.sh` makes a fresh one ready (Godot 4.5.1, Blender as a Python module, software Vulkan, the downloaded materials) and
links this folder as `~/tools`. The scripts expect the repo at `/home/claude/openworld`.

| | |
|---|---|
| `reimport.sh 14` | after new scripts, models or pictures: imports them and reads every script once ("parsed N scripts" and no error) |
| `run_one.sh "integration/x_test.gd [-- args]" <label>` | one test, from `game/`; first `mkdir -p /tmp/log_<label>`; result in `/tmp/log_<label>/RESULTS` (`TMO=900` seconds) |
| `snap_test.sh <label> 2 < list` | many tests on a copy of the tree, so that you can go on working; ends with DONE. `all_tests.txt` is the whole list |
| `snap_ref.sh <label> <commit> 2 < list` | the same for what is committed (a new test must be seen failing on the old code) |
| `folk.sh <who> <shots> <label>` | people in the studio with the phone's renderer, a sheet in `/tmp/a.jpg`. who: `who:kaizen,elara`, `npc:tovin`, `town:kwaeso:0-5`, `hero:eastern_isles/duelist/female/white_coat`, `head:rook`; shots: `row,talk,face,eyes,back,side,full,far` |
| `shot.sh <tool.gd> <log> args` | any of `game/tools/*.gd` with the phone's renderer (Vulkan mobile, in software) |
| `hk.py shot|stand ...`, `loc.py ...` | places in Hanakawa / in Tsukimi's valley as `place_shot.gd` wants them; `shoot.sh` for the valley |
| `heads_job.sh <log> <id>...` | makes heads again, two at a time (then `export.py index`, then `reimport.sh`) |
| `eye_sheet.py`, `eye_opening.py <heads/*.glb>` | how the iris lies on each eyeball; where the lids open in front of it |
| `imp.py <asset> <new asset> [key=value]` | the same import settings for a new file |
| `kw.sh <label> <columns> <width> "name:x;h;z;look x;h;z;hour,..."` | pictures of any place in the world (`FLAGS=--sharp` for showing, `FLAGS=--mobile` as phones draw it), a sheet in `/tmp/<label>.jpg` |
| `ot.py shot|stand ...` | places in the old town of Kwaeso as `kw.sh` and `place_shot.gd` want them |
| `south.sh [leaves] b k u` | the baobabs, silk-cotton trees and undergrowth of Kwaeso in Blender's sun |
| `sheet.py out.jpg columns width file...` | pictures side by side |

Commands that take longer than ten minutes: `setsid nohup ... &`. Don't edit scripts while tests run from the working tree.
