#!/usr/bin/env python3
"""Draws the picture of every one-time card: a flask on a table. A flask is a shape, a color, and with or without bubbles.

  pip install bpy pillow        (Blender as a Python module; it asks for the Python version it was built for)
  tools/flasks.py [card file name ...]

Writes game/art/realm1/cards/<card>.webp. A new one-time card needs one line in FLASKS.
"""
import math, pathlib, random, sys, tempfile, warnings
import bpy
from PIL import Image

warnings.simplefilter("ignore")
OUT = pathlib.Path(__file__).resolve().parent.parent / "game/art/realm1/cards"
SIZE = (600, 540)

# Each shape is an outline from the bottom up, as (radius, height), and how high the liquid stands. "sides" 0 is round.
SHAPES = {
    "round": {"line": [(.45, 0), (.74, .14), (.92, .45), (.92, .75), (.74, 1.06), (.42, 1.28), (.25, 1.42), (.24, 1.85)], "fill": .95, "sides": 0},
    "cone": {"line": [(.86, 0), (.95, .05), (.95, .14), (.80, .45), (.56, .92), (.33, 1.36), (.25, 1.50), (.24, 1.85)], "fill": .82, "sides": 0},
    "tall": {"line": [(.46, 0), (.54, .05), (.55, .15), (.55, 1.20), (.50, 1.35), (.32, 1.48), (.25, 1.56), (.24, 1.85)], "fill": 1.08, "sides": 0},
    "square": {"line": [(.84, 0), (.92, .06), (.92, .16), (.92, .88), (.80, 1.06), (.42, 1.22), (.28, 1.32), (.27, 1.70)], "fill": .80, "sides": 6},
}
FLASKS = {
    "hold-the-line": ("square", "#d4e4f4", False),
    "dead-stop": ("cone", "#8a4fe0", False),
    "turn-the-tide": ("round", "#14b8a0", True),
    "the-deep-spring": ("tall", "#1f78f0", True),
    "finest-hour": ("cone", "#e0281c", True),
    "master-s-touch": ("tall", "#f0a818", False),
    "new-dawn": ("round", "#f4689c", False),
    "day-of-reckoning": ("square", "#5fc81e", True),
}


def color(code, k=1.0):
    """A color as Blender wants it, `k` times as bright."""
    parts = [int(code[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(k * (c / 12.92 if c < .04 else ((c + .055) / 1.055) ** 2.4) for c in parts) + (1.0,)


def material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links


def solid(name, code, rough=.5, metal=0.0, glow=0.0):
    m, nodes, _ = material(name)
    b = nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color(code)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Emission Color"].default_value = color(code)
    b.inputs["Emission Strength"].default_value = glow
    return m


def clear(name, code, middle, rim, glow, rough=.06):
    """See-through in the middle and brighter at the rim: glass, a liquid, a bubble."""
    m, nodes, links = material(name)
    b = nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color(code)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Emission Color"].default_value = color(code)
    b.inputs["Emission Strength"].default_value = glow
    facing = nodes.new("ShaderNodeLayerWeight")
    facing.inputs["Blend"].default_value = .35
    amount = nodes.new("ShaderNodeMapRange")
    amount.inputs["To Min"].default_value = middle
    amount.inputs["To Max"].default_value = rim
    links.new(facing.outputs["Facing"], amount.inputs["Value"])
    through, mix = nodes.new("ShaderNodeBsdfTransparent"), nodes.new("ShaderNodeMixShader")
    links.new(amount.outputs[0], mix.inputs[0])
    links.new(through.outputs[0], mix.inputs[1])
    links.new(b.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes["Material Output"].inputs["Surface"])
    return m


def planks():
    m, nodes, links = material("planks")
    place, grain, ramp = nodes.new("ShaderNodeTexCoord"), nodes.new("ShaderNodeTexNoise"), nodes.new("ShaderNodeValToRGB")
    stretch = nodes.new("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (.5, 7, 1)
    grain.inputs["Detail"].default_value = 6
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = color("#22120a"), color("#8a5230")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = .3, .75
    links.new(place.outputs["Object"], stretch.inputs[0])
    links.new(stretch.outputs[0], grain.inputs["Vector"])
    links.new(grain.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])
    nodes["Principled BSDF"].inputs["Roughness"].default_value = .55
    return m


def turned(name, line, mat, sides=0, rounded=True):
    """An outline turned round the middle, like on a lathe."""
    n = sides or 64
    at = [(r * math.cos(math.tau * (i + .5) / n), r * math.sin(math.tau * (i + .5) / n), z) for r, z in line for i in range(n)]
    faces = [(k * n + i, k * n + (i + 1) % n, k * n + n + (i + 1) % n, k * n + n + i) for k in range(len(line) - 1) for i in range(n)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(at, [], faces + [tuple(range(n))[::-1], tuple(range(len(at) - n, len(at)))])
    mesh.materials.append(mat)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    if rounded and not sides: mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    return o


def smooth(line, k=6):
    """The same outline with soft corners."""
    out = []
    p = [line[0]] + line + [line[-1]]
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(k):
            t = i / k
            out.append(tuple(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return out + [line[-1]]


def ball(at, r, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=at, segments=24, ring_count=14)
    bpy.ops.object.shade_smooth()
    bpy.context.object.data.materials.append(mat)


def lamp(at, size, power, code, to=(0, 0, .8)):
    light = bpy.data.lights.new("lamp", "AREA")
    light.size, light.energy, light.color = size, power, color(code)[:3]
    o = bpy.data.objects.new("lamp", light)
    o.location = at
    aim(o, to)
    bpy.context.collection.objects.link(o)


def aim(o, to):
    from mathutils import Vector
    o.rotation_euler = (Vector(to) - Vector(o.location)).to_track_quat("-Z", "Y").to_euler()


def draw(card, shape, code, bubbles):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    form = SHAPES[shape]
    line = form["line"] if form["sides"] else smooth(form["line"])
    fill, neck, top = form["fill"], form["line"][-1][0], form["line"][-1][1]
    reach = lambda z: next(a[0] + (b[0] - a[0]) * (z - a[1]) / max(1e-6, b[1] - a[1]) for a, b in zip(line, line[1:]) if a[1] <= z <= b[1])

    gold = solid("gold", "#c8923a", .3, 1.0)
    turned("glass", line + [(neck + .06, top + .02), (neck + .06, top + .08)], clear("glass", "#a8d4e0", .03, .6, .03), form["sides"])
    inside = [(r - .06, max(z, .06)) for r, z in line if z < fill] + [(reach(fill) - .06, fill)]
    turned("liquid", inside, clear("liquid", code, .72, 1.0, .22), form["sides"])
    turned("band", [(neck + .01, top - .36), (neck + .07, top - .34), (neck + .07, top - .24), (neck + .01, top - .22)], gold)
    turned("cork", [(neck - .03, top - .12), (neck - .02, top + .08), (neck + .03, top + .28), (neck, top + .31)], solid("cork", "#b98a5a", .9))
    if bubbles:
        r = random.Random(card)
        foam = clear("bubble", "#f4ffff", .18, 1.0, .25)
        for _ in range(26):
            z, turn = r.uniform(.16, fill - .06), r.uniform(math.pi * 1.08, math.pi * 1.92)
            size = r.uniform(.025, .075)
            far = (reach(z) - .05) * (.86 if form["sides"] else .98)
            ball((far * math.cos(turn), far * math.sin(turn), z), size, foam)
        for i in range(30):
            far = (reach(fill) - .12) * math.sqrt(r.random()) * (.85 if form["sides"] else 1)
            turn = r.uniform(0, math.tau)
            ball((far * math.cos(turn), far * math.sin(turn), fill + .02), r.uniform(.04, .10), foam)

    wood = planks()
    for i in range(9):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -2.2 + i * .78, -.11))
        o = bpy.context.object
        o.scale = (12, .75, .2)
        bpy.ops.object.transform_apply(location=False, rotation=False)
        o.modifiers.new("edge", "BEVEL").width = .03
        o.data.materials.append(wood)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 7, 0), rotation=(math.pi / 2, 0, 0))
    bpy.context.object.data.materials.append(solid("wall", "#39424e", .95))

    lamp((-3.2, -3.2, 4.2), 1.6, 190, "#ffe6c4")
    lamp((3.4, 1.6, 2.6), 1.2, 150, "#bcd8ff")
    lamp((0, 4.2, 1.2), 2.5, 130, code, (0, 7, 1.6))  # the wall behind glows in the color of the flask
    glow = bpy.data.lights.new("glow", "POINT")  # and so does the table
    glow.energy, glow.color, glow.shadow_soft_size = 12, color(code)[:3], .3
    o = bpy.data.objects.new("glow", glow)
    o.location = (0, -1.25, .35)
    bpy.context.collection.objects.link(o)
    scene.world = bpy.data.worlds.new("world")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = color("#34404c")
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = .5

    eye = bpy.data.cameras.new("eye")
    eye.lens = 62
    scene.camera = bpy.data.objects.new("eye", eye)
    bpy.context.collection.objects.link(scene.camera)
    scene.camera.location = (.5, -5.6, 2.1)
    aim(scene.camera, (0, 0, .98))
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.cycles.transparent_max_bounces = 32
    scene.view_settings.view_transform = "Standard"  # the others wash the colors out
    scene.view_settings.look = "None"
    scene.render.resolution_x, scene.render.resolution_y = SIZE
    with tempfile.TemporaryDirectory() as d:
        scene.render.filepath = d + "/flask.png"
        bpy.ops.render.render(write_still=True)
        Image.open(d + "/flask.png").convert("RGB").save(OUT / f"{card}.webp", quality=88, method=6)


for name in sys.argv[1:] or FLASKS: draw(name, *FLASKS[name])
