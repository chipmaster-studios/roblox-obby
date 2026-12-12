"""Build Steal a Chip art with blender -b --python-exit-code 1 -P make_chips.py."""

from math import radians
from pathlib import Path

import bpy
from mathutils import Vector

ART = Path(__file__).resolve().parents[1] / "art"
MODELS = ART / "models"
RENDERS = ART / "renders"
for directory in (MODELS, RENDERS):
    directory.mkdir(parents=True, exist_ok=True)

TIERS = (
    # Stem, body width/depth, corner cut, pins per side, core size/angle, shell, core
    ("common", 2.12, 1.42, .12, 3, (.9, .44), 0, "334652", "FFAC61"),
    ("rare", 1.92, 1.92, .24, 4, (.72, .72), 45, "234852", "59EBFF"),
    ("epic", 1.66, 2.38, .34, 4, (.74, 1.02), 0, "403352", "C88AFF"),
    ("legendary", 2.30, 2.30, .33, 5, (.98, .98), 45, "4C3926", "FFD364"),
)


def linear(hex_color):
    channels = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in channels)


def material(name, color, metallic=0, emission=0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    rgba = (*linear(color), 1)
    result.diffuse_color = rgba
    shader = result.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = .32 if metallic else .5
    shader.inputs["Emission Color"].default_value = rgba
    shader.inputs["Emission Strength"].default_value = emission
    return result


def finish(obj, mat, edge):
    obj.data.materials.append(mat)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if edge:
        bevel = obj.modifiers.new("Machined edges", "BEVEL")
        bevel.width = edge
        bevel.segments = 1
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    return obj


def box(size, location, mat, edge=0, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location, rotation=(0, 0, radians(angle)))
    obj = bpy.context.object
    obj.scale = size
    return finish(obj, mat, edge)


def shell(w, d, cut, mat):
    x, y = w / 2, d / 2
    outline = [(-x + cut, -y), (x - cut, -y), (x, -y + cut), (x, y - cut),
               (x - cut, y), (-x + cut, y), (-x, y - cut), (-x, -y + cut)]
    vertices = [(a, b, z) for z in (-.22, .22) for a, b in outline]
    faces = [tuple(reversed(range(8))), tuple(range(8, 16))]
    for i in range(8):
        j = (i + 1) % 8
        faces.append((i, j, j + 8, i + 8))
    mesh = bpy.data.meshes.new("Chamfered package")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("Shell", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    finish(obj, mat, .035)


def chip(tier):
    stem, w, d, cut, count, (cw, cd), angle, body_color, core_color = tier
    housing = material("Shell", body_color, .58)
    contacts = material("Contacts", "DFAD70" if stem == "legendary" else "B0A695", .76)
    inlay = material("Inlay", "101A26", .25)
    glow = material("Glow", core_color, emission=.78)
    shell(w, d, cut, housing)
    box((cw + .24, cd + .24, .12), (0, 0, .25), inlay, .025, angle)
    box((cw, cd, .12), (0, 0, .34), glow, .035, angle)
    for side in (-1, 1):
        for pin in range(count):
            y = (pin / (count - 1) - .5) * (d - 2 * cut - .12)
            box((.33, .125, .105), (side * (w / 2 + .095), y, -.075), contacts, .014)
        box((w * .40, .065, .045), (0, side * (d / 2 - .13), .235), glow, .01)
        if stem == "legendary":
            for pin in (-1, 0, 1):
                box((.125, .33, .105), (pin * .45, side * (d / 2 + .095), -.075), contacts, .014)


def pedestal():
    shell_mat = material("Shell", "263443", .6)
    trim = material("Trim", "526677", .62)
    glow = material("Glow", "58DCF1", emission=.65)
    box((5.5, 5.5, .18), (0, 0, .09), shell_mat, .035)
    box((3.65, 3.65, .16), (0, 0, .25), trim, .04)
    for side in (-1, 1):
        box((.11, 4.85, .055), (side * 2.43, 0, .185), glow, .012)
        for index in range(5):
            box((.16, .44, .055), (side * 2.07, (index - 2) * .65, .181), trim, .009)


def foundry():
    shell_mat = material("Shell", "263443", .52)
    trim = material("Trim", "526677", .6)
    glow = material("Glow", "FFB041", emission=.85)
    box((2.2, 8, .7), (0, 0, 6.8), shell_mat, .10)
    for side in (-1, 1):
        y = side * 3.45
        box((1.25, .8, 6.65), (0, y, 3.325), shell_mat, .07)
        box((1.85, 1.2, .28), (0, y, .14), trim, .045)
        box((.72, .16, 4.7), (0, y - side * .43, 3.45), trim, .028)
        box((.20, .12, 4.1), (0, y - side * .53, 3.45), glow, .024)
    box((.14, 5.5, .14), (1.1, 0, 6.8), glow, .022)
    box((.14, 5.5, .14), (-1.1, 0, 6.8), glow, .022)


def consolidate():
    groups = {}
    for obj in list(bpy.context.scene.objects):
        groups.setdefault(obj.data.materials[0].name, []).append(obj)
    result = []
    for name, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(objects) > 1:
            bpy.ops.object.join()
        obj = bpy.context.object
        obj.name = name
        obj.data.name = f"{name} Geometry"
        result.append(obj)
    return result


def aim(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def preview(path, scene, objects):
    points = [obj.matrix_world @ Vector(point) for obj in objects for point in obj.bound_box]
    lower, upper = (Vector([fn(point[i] for point in points) for i in range(3)]) for fn in (min, max))
    target = (lower + upper) / 2
    span = max(upper - lower)
    floor = material("Backdrop", "233040")
    box((span * 200, span * 200, .1), (0, 0, lower.z - .065), floor)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(camera)
    camera.location = target + Vector((1.65, -2.25, 1.65)) * span
    aim(camera, target)
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = span * (1.46 if path.stem == "foundry_frame" else 1.44)
    scene.camera = camera
    for name, position, color, power in (
        ("Warm key", (-1.5, -2, 3), (1, .78, .59), 200),
        ("Cool fill", (2, -1, 1.8), (.5, .76, 1), 100),
        ("Rim", (0, 2, 2.5), (.68, .82, 1), 160),
    ):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        scene.collection.objects.link(light)
        light.location = target + Vector(position) * span
        light.data.energy = power * span ** 2
        light.data.color = color
        light.data.shape = "DISK"
        light.data.size = 2 * span
        aim(light, target)
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.color = (.23, .23, .23)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 720
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def build(stem, builder, budget):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    builder()
    objects = consolidate()
    for obj in objects:
        obj.data.calc_loop_triangles()
    triangles = sum(len(obj.data.loop_triangles) for obj in objects)
    assert triangles < budget, f"{stem}: {triangles} triangles exceed budget {budget}"
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=str(MODELS / f"{stem}.fbx"), use_selection=True, object_types={"MESH"},
        axis_forward="-Z", axis_up="Y", global_scale=1, apply_unit_scale=False,
        apply_scale_options="FBX_SCALE_NONE", bake_space_transform=True,
        use_triangles=True, bake_anim=False,
    )
    preview(RENDERS / f"{stem}.png", scene, objects)
    print(f"{stem}: {triangles} triangles, {len(objects)} material meshes", flush=True)


if __name__ == "__main__":
    for tier in TIERS:
        build(tier[0], lambda: chip(tier), 1300)
    build("server_rack_pedestal", pedestal, 1300)
    build("foundry_frame", foundry, 1300)
