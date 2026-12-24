"""Run with Blender in background mode. Arguments after -- are samples and library IDs."""

import json
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Vector

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
sys.dont_write_bytecode = True
import studio

root = here.parents[1]
library = root / "FilmKit/Sources/FilmKit/Library"
assets = root / "App/Assets.xcassets"
samples, *requested = sys.argv[sys.argv.index("--") + 1 :]


def light(center, offset, power, width, height, color):
    bpy.ops.object.light_add(type="AREA", location=center + Vector(offset))
    o = bpy.context.object
    o.rotation_euler = Vector(offset).to_track_quat("Z", "Y").to_euler()
    o.data.shape = "RECTANGLE"
    o.data.size, o.data.size_y = width, height
    o.data.color = color
    o.data.energy = power


def render(name, group, build, *args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    studio.mat.cache_clear()
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.color = (0.31, 0.32, 0.36)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = int(samples)
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_percentage = 100
    icon = group == "AppIcon"
    w, h = {"Camera": (672, 504), "Film": (300, 400), "AppIcon": (1024, 1024)}[group]
    scene.render.resolution_x, scene.render.resolution_y = w, h
    build(*args)
    bpy.context.view_layer.update()
    q = Euler((-0.23, 0.31, 0) if not icon else (-0.12, 0.14, 0)).to_quaternion()
    direction = q @ Vector((0, 0, 1))
    points = [q.inverted() @ (o.matrix_world @ Vector(p)) for o in scene.objects for p in o.bound_box]
    lo, hi = (Vector([fn(v) for v in zip(*points)]) for fn in (min, max))
    center = q @ ((lo + hi) / 2)
    bpy.ops.object.camera_add(location=center + direction * 900)
    cam = scene.camera = bpy.context.object
    cam.rotation_euler = q.to_euler()
    cam.data.type = "ORTHO"
    cam.data.clip_end = 2000
    cam.data.ortho_scale = max((hi.x - lo.x) / w, (hi.y - lo.y) / h) * max(w, h) * (1.19 if icon else 1.035)
    light(center, (-340, 450, 420), 5100000, 420, 300, (1, 0.91, 0.8))
    light(center, (490, 75, 270), 1900000, 125, 470, (0.79, 0.89, 1))
    light(center, (40, 380, -320), 4600000, 470, 145, (1, 0.92, 0.81))
    if icon:
        studio.box(center.x, -center.y, center.z - 215, 900, 900, 20, "EF4A21")
        scene.render.image_settings.color_mode = "RGB"
        dest = assets / "AppIcon.appiconset/icon.png"
    else:
        dest = assets / f"{group}-{name}.imageset" / f"{name}.png"
        dest.parent.mkdir(exist_ok=True)
        info = {
            "images": [{"idiom": "universal", "filename": dest.name, "scale": "1x"}],
            "info": {"author": "xcode", "version": 1},
        }
        (dest.parent / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    scene.render.filepath = str(dest)
    bpy.ops.render.render(write_still=True)


for path in sorted((library / "Cameras").glob("*.json")):
    name = path.stem.split("-", 1)[1]
    if not requested or name in requested:
        group = json.loads(path.read_text()).get("group")
        if group in ("instant", "digital"):
            import special as model
        elif group == "video":
            import movies as model
        else:
            import cameras as model
        render(name, "Camera", model.build, name)
for path in sorted((library / "Films").glob("*.json")):
    name = path.stem.split("-", 1)[1]
    if not requested or name in requested:
        import packs

        render(name, "Film", packs.build, name, json.loads(path.read_text()))
if not requested or "icon" in requested:
    import cameras

    render("icon", "AppIcon", cameras.icon)
