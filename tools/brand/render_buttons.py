"""Renders the rims of the on-screen touch buttons as cut stone, from the same
quarry as the logo (Blender, Cycles).

    python tools/brand/render_buttons.py <out folder>

rim_pale (the main button) and rim_dark (the rest), each also _lit: the light
behind the stone, for pressed and switched-on buttons. make_brand.py turns them
into game/assets/ui/touch/. Needs the bpy and shapely modules.
"""
import math
import os
import sys

import bpy

sys.argv, OUT = [sys.argv[0], sys.argv[1], "none"], os.path.abspath(sys.argv[1])
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_logo as logo  # noqa: E402
from shapely.geometry import Polygon  # noqa: E402

R = 46.0          # outer corner radius; the picture is 100 units across


def eight(r, wob=0.0):
    """Eight straight cuts; a little uneven, as if squared off by hand."""
    off = (0.6, -0.8, 0.3, 0.9, -0.5, 0.7, -0.9, 0.2)
    return [((r + o * wob) * math.cos(math.radians(22.5 + 45 * i)), (r + o * wob) * math.sin(math.radians(22.5 + 45 * i))) for i, o in enumerate(off)]


for name, dark in (("rim_dark", True), ("rim_pale", False)):
    for lit in (False, True):
        sc = logo.reset()
        sc.cycles.samples = 64
        mat = logo.stone_material()
        if dark:     # basalt: the same stone, burnt dark
            nt = mat.node_tree
            b = nt.nodes["Principled BSDF"]
            src = b.inputs["Base Color"].links[0].from_socket
            mul = nt.nodes.new("ShaderNodeMix")
            mul.data_type, mul.blend_type = "RGBA", "MULTIPLY"
            mul.inputs[0].default_value = 1.0
            mul.inputs[7].default_value = (0.17, 0.23, 0.26, 1)
            nt.links.new(src, mul.inputs[6])
            nt.links.new(mul.outputs[2], b.inputs["Base Color"])
            b.inputs["Roughness"].default_value = 0.45
        ring = Polygon(eight(R, 0.9), [eight(R - 9.0, 0.4)])
        logo.weather(logo.solid(ring, "rim", 7.0, 2.6, mat), 0.22)
        for m in bpy.context.scene.objects["rim"].modifiers:
            if m.type == "DISPLACE":
                m.strength *= 0.7
        if lit:
            m = bpy.data.materials.new("light")
            m.use_nodes = True
            nt = m.node_tree
            nt.nodes.clear()
            e = nt.nodes.new("ShaderNodeEmission")
            e.inputs[0].default_value = (1.0, 0.40, 0.055, 1)
            e.inputs[1].default_value = 22.0
            o = nt.nodes.new("ShaderNodeOutputMaterial")
            nt.links.new(e.outputs[0], o.inputs[0])
            logo.solid(Polygon(eight(R - 10.5)), "light", 1.0, 0.1, m, -3.0).visible_camera = False
        logo.lights()
        logo.shoot(sc, 0.0, (100.0, 100.0), (512, 512), os.path.join(OUT, name + ("_lit" if lit else "") + ".png"))
        print("rendered", name, lit, flush=True)
