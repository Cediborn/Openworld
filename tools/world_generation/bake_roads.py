"""Bakes the island's road network (data/roads.json) from the road mask (data/mask.bin).

A node sits in every 6 m cell that holds road, linked to its road neighbours;
Economy/Travellers route merchants, pilgrims and patrols along it (AStar2D).
Run from the repo root: python3 tools/world_generation/bake_roads.py
"""
import json
import numpy as np

RES, SIZE, CELL = 1025, 2048.0, 6.0
m = np.fromfile("game/data/mask.bin", dtype=np.uint8).reshape(RES, RES, 2)
road = m.max(axis=2) > 120
step = SIZE / (RES - 1)
n = int(SIZE / CELL)
cells = {}
js, iz = np.nonzero(road)
for j, i in zip(js, iz):
    x, z = -SIZE / 2 + i * step, -SIZE / 2 + j * step
    cells.setdefault((int((x + SIZE / 2) // CELL), int((z + SIZE / 2) // CELL)), []).append((x, z))
ids = {}
nodes = []
for k, pts in cells.items():
    ids[k] = len(nodes)
    a = np.array(pts)
    c = a.mean(axis=0)
    p = a[np.argmin(((a - c) ** 2).sum(axis=1))]  # a real road pixel near the cell's middle
    nodes.append([round(float(p[0]), 1), round(float(p[1]), 1)])
edges = []
for (ci, cj), a in ids.items():
    for di, dj in ((1, 0), (0, 1), (1, 1), (1, -1)):
        b = ids.get((ci + di, cj + dj))
        if b is not None:
            edges.append([a, b])
json.dump({"_comment": "Baked by tools/world_generation/bake_roads.py from data/mask.bin: road nodes [x, z] about 6 m apart and the links between them.", "nodes": nodes, "edges": edges}, open("game/data/roads.json", "w"), separators=(",", ":"))
print(len(nodes), "nodes", len(edges), "edges")
