"""Where everything is: this folder, its neighbours and the game's own Blender tools."""
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[3]
SHEETS = str(REPO / "production/qa/reference/characters") + "/"
GAME = str(REPO / "game") + "/"
for p in (HERE.parent, HERE.parent / "heads", HERE.parent / "costumes", REPO / "game/tools/blender"):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))
