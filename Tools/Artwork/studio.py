"""Shared parts for the Fogbox miniatures. X goes right, Y down and Z towards the viewer."""

import math
from functools import lru_cache
from pathlib import Path

import bpy

BLACK = "202127"
SILVER = "C6C5C0"
GOLD = "E0A655"
IVORY = "FFF0CF"
RED = "F3411D"
TEAL = "148A96"


@lru_cache(None)
def mat(c, metal=0, rough=0.32):
    m = bpy.data.materials.new(c)
    m.use_nodes = True
    shader = m.node_tree.nodes["Principled BSDF"].inputs
    rgb = bytes.fromhex(c.strip("#"))
    shader["Base Color"].default_value = [pow(v / 255, 2.2) for v in rgb] + [1]
    shader["Metallic"].default_value = metal
    shader["Roughness"].default_value = rough
    return m


def finish(c, bevel=0, smooth=False):
    o = bpy.context.object
    if isinstance(c, str):
        c = mat(c, 0.75 if c in (SILVER, GOLD) else 0)
    o.data.materials.append(c)
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = len(p.vertices) <= 4
    if bevel:
        mod = o.modifiers.new("Rolled edge", "BEVEL")
        mod.width = bevel
        mod.segments = 6
        mod.harden_normals = True
    return o


def box(x, y, z, w, h, d, c, r=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -y, z))
    bpy.context.object.scale = w, h, d
    bpy.ops.object.transform_apply(location=False, rotation=False)
    return finish(c, min(r, 0.49 * min(w, h, d)))


def cyl(x, y, z, r, d, c, axis="z", bevel=1):
    rot = {"x": (0, math.pi / 2, 0), "y": (math.pi / 2, 0, 0), "z": (0, 0, 0)}
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=80, radius=r, depth=d, location=(x, -y, z), rotation=rot[axis]
    )
    return finish(c, min(bevel, d * 0.48, r * 0.48), True)


def ball(x, y, z, w, h, d, c):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=56, ring_count=28, location=(x, -y, z))
    bpy.context.object.scale = w, h, d
    return finish(c, smooth=True)


def ring(x, y, z, r, t, c):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=t, major_segments=88, location=(x, -y, z))
    return finish(c, smooth=True)


def label(text, x, y, z, size, c):
    bpy.ops.object.text_add(location=(x, -y, z))
    data = bpy.context.object.data
    font = Path("/System/Library/Fonts/Supplemental/Arial Bold.ttf")
    if font.exists():
        data.font = bpy.data.fonts.load(str(font), check_existing=True)
    data.body = text
    data.size = size
    data.align_x = data.align_y = "CENTER"
    data.extrude = 0.18
    return finish(c)


def ribs(x, y, z, r, h, c, count, vertical):
    # A single fluted sleeve keeps dense grip patterns inexpensive.
    verts, faces = [], []
    for i in range(count * 2):
        a = i * math.pi / count
        radius = r * (1.02 if i % 2 else 0.993)
        u, v = radius * math.cos(a), radius * math.sin(a)
        for t in (-h / 2, h / 2):
            verts.append((u, t, -v) if vertical else (u, v, t))
        j, k = 2 * i, (2 * i + 2) % (count * 4)
        faces.append((j, k, k + 1, j + 1))
    mesh = bpy.data.meshes.new("Knurl")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("Knurl", mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = x, -y, z
    mesh.materials.append(mat(c, 0.55) if isinstance(c, str) else c)


def dial(x, y, z, r, h, c=SILVER):
    cyl(x, y, z, r, h, c, "y", 2)
    ribs(x, y, z, r, h * 0.72, c, 52, True)
    cyl(x, y - h / 2, z, r * 0.76, 1.5, c, "y")
    box(x, y - h / 2 - 1, z + r * 0.5, 2, 0.6, r * 0.36, BLACK)


def lens(x, y, z, r, rim=SILVER, glass=TEAL, depth=None):
    d = depth or 0.57 * r
    steel = mat("35373C", 0.68, 0.25)
    cyl(x, y, z + d * 0.16, r, d * 0.34, rim, bevel=r * 0.045)
    cyl(x, y, z + d * 0.56, r * 0.92, d * 0.58, BLACK, bevel=r * 0.035)
    ribs(x, y, z + d * 0.56, r * 0.92, d * 0.38, BLACK, 104, False)
    cyl(x, y, z + d * 0.85, r * 0.88, d * 0.26, steel, bevel=r * 0.04)
    front = z + d
    ring(x, y, front - 0.02 * r, r * 0.82, r * 0.028, rim)
    cyl(x, y, front, r * 0.76, r * 0.04, "101118")
    for radius in (0.70, 0.64, 0.58):
        ring(x, y, front + 0.02 * r, r * radius, r * 0.014, steel)
    ball(x, y, front, r * 1.1, r * 1.1, r * 0.22, mat(glass, 0.45, 0.18))
    ball(x, y, front + 0.067 * r, r * 0.93, r * 0.93, r * 0.19, mat("102032", 0.52, 0.16))
    ball(x, y, front + 0.124 * r, r * 0.65, r * 0.65, r * 0.13, mat("050815", 0.32, 0.12))
    ball(
        x - 0.19 * r, y - 0.23 * r, front + 0.18 * r, r * 0.18, r * 0.10, r * 0.028, "C4E9FC"
    ).rotation_euler.z = 0.45
    ball(x + 0.15 * r, y + 0.18 * r, front + 0.19 * r, r * 0.09, r * 0.09, 0.5, glass)
    cyl(x, y - r * 0.91, z + d * 0.33, 0.037 * r, 2, RED)


def flash(x, y, z, w, h):
    box(x, y, z + 1, w, h, 6, SILVER, 3)
    box(x, y, z + 4, w * 0.92, h * 0.81, 3, "FFF6DD")
    for i in range(1, 13):
        box(x + w * 0.90 * (i / 13 - 0.5), y, z + 5.6, w * 0.022, h * 0.74, 0.8, "CCBEA5", 0.3)


def window(x, y, z, w, h):
    box(x, y, z + 1, w, h, 7, BLACK, 3)
    box(x, y, z + 4, w * 0.79, h * 0.76, 4, mat("17364A", 0.4, 0.14))
    box(x - w * 0.2, y - h * 0.17, z + 6, w * 0.23, h * 0.09, 0.7, "B7E1E5")
