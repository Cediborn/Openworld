# People from character sheets

The main cast are made from the owner's own sheets in `production/qa/reference/characters/`: `<id>_head.jpg` (face from
the front and the side) and `<id>.jpg` (the whole person from the front, the back and both sides).

Run with a Python that has `bpy`, `numpy`, `scipy`, `opencv-python-headless`, `Pillow` and `ai-edge-litert`.

## Heads: `heads/export.py [id ...]`

Writes `game/assets/character/heads/<id>.glb`, `.jpg`, `_normal.png`, `_eye.png`. Afterwards `heads/export.py index` brings
`heads.json` up to date (whose body a head goes on, the colours of its skin and hair).

1. `lm.py` finds 468 points of the face (MediaPipe's face mesh model, Apache 2.0, `face_mesh.tflite`).
2. `fithead.py` moves the game's own head on to those points and on to the outline of the side photograph.
3. `hairshell.py` and `dress.py` find the hair in both photographs and raise it to its outline.
4. `bake2.py` paints the head from the photographs, with combed strands where neither shows any. Skin that shows between the
   hairs of a fringe is painted as hair where the hair is raised.
5. `life.py` splits the skin in four and gives it seven shapes (blink, open, wide, round, smile, brow, frown), lashes and teeth.
   `scripts/face_life.gd` in the game moves them.
6. `strands.py` lays some hundreds of see-through strips along the way the hair is combed, all from one sheet
   (`python strands.py sheet` draws it).
7. `tied.py` makes what is tied up: a tail, a knot, a plait, the ends of a headscarf.

For a new person add to `fithead.py` (MODEL and the SIDE marks: ear top, ear bottom, ear rear, tragus, eye corner, mouth
corner, hairline row), `prof.py` (EYES), `hairshell.py` (NAPE, POLE) and `export.py` (IRIS). Sheets of three panels (front, half
way, side) go into `prof.FOLK`.

`mix.py` makes more people out of these: one person's photographs on a face that leans towards somebody else's, with
another skin or another hair. That is where the faces of Kwaeso, Kesargarh, old people and children come from until they have
sheets of their own.

## Clothes: `costumes/<person>.py [quick]`

Writes `game/assets/character/costumes/<id>.glb`, `.jpg`, `_normal.png`, `_mask.png` (red shine, green metal, blue weave).
Without `quick` it also draws the result beside the photographs (`/tmp/a.jpg`, `/tmp/b.jpg`, `/tmp/d.jpg`).

The game's body, stood the way the person on the sheet stands, lies over the photographs almost exactly. So clothes are
cut in that pose (`tailor.py`): `shell` and `jacket` let the body's own skin out to the outline in the photographs, `ring`
makes skirts, belts and cuffs, `band` straps, `box`, `rod`, `ball`, `lathe`, `braid` the rest. `paint.py` paints every piece from
the photographs that see it and stands it back up on the game's bones.

A person's `MARKS` say where things are on the sheet, in its pixels: the middle column of each figure, the row of the
soles and of the eyes, and for each part rows with its left and right edge. They can be a few pixels out: `_snap` moves them to
the edge that is really there. `clone` paints over what hangs in front of something else.

`folk.py` cuts what plain people wear (`folk_m`, `folk_w`, `folk_f`, `folk_coat`, `folk_guard`, `folk_guard_w`) from the cast's
costumes: straps, plaits, chains and crowns are taken out of the photographs and the cloth is left grey, with a mark in the mask's
blue of which dye it takes (1.0 the first, 0.75 the second, 0.5 the third; 0.125 is skin and takes the wearer's). `_parts` are the same in
pieces, for the hero, who puts armour on over them.

Three people have only a picture of their head, or none. `kimono.py` dresses them (`python kimono.py [hisato kimono_m
kimono_f isolde] [quick]`): kimonos cut to shapes of their own and painted with the cloth of Kage's photographs, his dirt left
out. `kimono_m` and `kimono_f` are plain grey, for townsfolk: the game dyes them (`outfit.costume`, then `jacket`, `pants`,
`sash` and `apron_color`; `apron` and `kasa` among the accessories put those on). `eri()` in `tailor.py` sews a kimono's collar.

`crow.py` makes the crow-man of Tsukimi's valley the same way, on the same bones: skin and legs from the sheet, a head built in
rings, a beak, talons, and some 230 loose feathers. `outfit.headless` leaves the person's own head off.

What makes a sheet work: front, back and both sides, arms a little out, plain grey behind, the same height in every view.
