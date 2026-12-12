"""Build Steal a Chip art with blender -b --python-exit-code 1 -P make_chips.py."""

from math import cos, radians, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector

ART = Path(__file__).resolve().parents[1] / "art"
MODELS = ART / "models"
RENDERS = ART / "renders"
for directory in (MODELS, RENDERS):
    directory.mkdir(parents=True, exist_ok=True)

TIERS = (
    # Stem, width, depth, corner cut, side pins, end pins, shell, glow
    ("common", 1.70, 1.16, .10, 2, 0, "566574", "A9C8DA"),
    ("rare", 1.98, 1.64, .16, 4, 0, "15858D", "41E5F4"),
    ("epic", 2.26, 2.12, .27, 5, 5, "7942C1", "C55DFF"),
    ("legendary", 2.68, 2.52, .32, 7, 7, "F7BD49", "FFE2A0"),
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
    shader.inputs["Roughness"].default_value = .24 if metallic else .38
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


def shell(w, d, cut, mat, height=.44, center=0):
    x, y = w / 2, d / 2
    outline = [(-x + cut, -y), (x - cut, -y), (x, -y + cut), (x, y - cut),
               (x - cut, y), (-x + cut, y), (-x, y - cut), (-x, -y + cut)]
    vertices = [(a, b, z) for z in (center - height / 2, center + height / 2) for a, b in outline]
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


def ring(radius, width, z, mat):
    count = 16
    vertices = [
        (r * cos(tau * i / count), r * sin(tau * i / count), level)
        for level in (z - .035, z + .035)
        for r in (radius, radius - width)
        for i in range(count)
    ]
    faces = []
    for i in range(count):
        j = (i + 1) % count
        a, b, c, d = i, i + count, i + 2 * count, i + 3 * count
        faces.extend((
            (a, c, j + 2 * count, j)[::-1],
            (b, d, j + 3 * count, j + count),
            (c, j + 2 * count, j + 3 * count, d),
            (a, b, j + count, j),
        ))
    mesh = bpy.data.meshes.new("Core ring")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("Core ring", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    finish(obj, mat, .012)


def chip(tier):
    stem, w, d, cut, side_pins, end_pins, body_color, core_color = tier
    housing = material("Shell", body_color, .72)
    contacts = material("Contacts", "D3E2EB", .9)
    inlay = material("Inlay", "172134", .38)
    strength = {"common": .18, "rare": 1.3, "epic": 3.7, "legendary": 6.0}[stem]
    glow = material("Glow", core_color, emission=strength)
    shell(w, d, cut, housing)
    for side in (-1, 1):
        for pin in range(side_pins):
            y = (pin / (side_pins - 1) - .5) * (d - 2 * cut - .12)
            box((.33, .125, .105), (side * (w / 2 + .095), y, -.075), contacts, .014)
        for pin in range(end_pins):
            x = (pin / (end_pins - 1) - .5) * (w - 2 * cut - .12)
            box((.125, .33, .105), (x, side * (d / 2 + .095), -.075), contacts, .014)

    if stem == "common":
        box((1.10, .67, .07), (0, 0, .245), inlay, .023)
        box((.64, .32, .035), (0, 0, .29), glow, .012)
    elif stem == "rare":
        box((1.48, 1.16, .15), (0, 0, .285), inlay, .045)
        box((1.36, .96, .06), (0, 0, .375), glow, .02)
        for i in range(-2, 3):
            height = .32 - abs(i) * .045
            box((.14, 1.05, height), (i * .27, 0, .395 + height / 2), housing, .033)
    elif stem == "epic":
        shell(1.65, 1.65, .38, inlay, .19, .30)
        ring(.76, .14, .43, glow)
        shell(.99, .99, .26, housing, .16, .48)
        box((.36, .36, .04), (0, 0, .575), glow, .014, 45)
        for side in (-1, 1):
            box((.72, .07, .06), (0, side * .91, .245), glow, .012)
    else:
        shell(2.28, 2.12, .32, contacts, .09, .255)
        shell(1.92, 1.76, .36, housing, .21, .385)
        shell(1.50, 1.44, .33, contacts, .17, .55)
        shell(1.16, 1.16, .26, inlay, .18, .65)
        shell(.91, .91, .22, glow, .09, .75)
        for x in (-1, 1):
            for y in (-1, 1):
                box((.31, .39, .48), (x * .78, y * .72, .60), housing, .062, 45)
                box((.20, .27, .14), (x * .78, y * .72, .87), contacts, .033, 45)
            box((.065, 1.30, .055), (x * 1.06, 0, .312), glow, .014)


def pedestal():
    shell_mat = material("Shell", "263443", .62)
    trim = material("Trim", "687F92", .78)
    recess = material("Inlay", "101921", .3)
    leds = [material(name, color, emission=4) for name, color in (
        ("Glow", "58DCF1"), ("AmberLED", "FFCA61"), ("GreenLED", "73FFA1"),
    )]
    box((4.65, 4.65, .18), (0, 0, .09), shell_mat, .075)
    box((3.75, 3.45, 2.34), (0, 0, 1.28), shell_mat, .10)
    box((4.04, 3.84, .18), (0, 0, 2.47), trim, .07)
    box((3.59, 3.41, .14), (0, 0, 2.63), recess, .055)
    box((3.48, .13, 1.96), (0, 1.732, 1.28), recess, .028)
    for side in (-1, 1):
        box((.16, 3.16, .10), (side * 1.72, 0, 2.69), leds[0], .024)
        box((.18, .18, 2.0), (side * 1.64, 1.83, 1.28), trim, .028)
        for slot in range(5):
            box((.065, 1.65, .095), (side * 1.88, -.25, .64 + slot * .26), recess, .014)
    for bay in range(4):
        z = .60 + bay * .45
        box((2.88, .20, .34), (0, 1.84, z), trim, .032)
        box((1.72, .055, .12), (.22, 1.95, z), recess, .018)
        for i, led in enumerate(leds):
            box((.105, .065, .075), (-.79 - i * .20, 1.95, z), led, .015)


def foundry():
    shell_mat = material("Shell", "263443", .62)
    trim = material("Trim", "78909F", .83)
    cable = material("Inlay", "17202B", .28)
    stripes = material("Marking", "F8BE41", .15)
    glow = material("Glow", "FFC35A", emission=3.2)
    box((2.40, 8, .78), (0, 0, 6.76), shell_mat, .10)
    box((1.64, 2.25, .60), (0, 0, 6.16), shell_mat, .08)
    box((.90, 1.10, .51), (0, 0, 5.66), trim, .06)
    box((1.68, 2.03, .34), (0, 0, 5.30), trim, .055)
    for side in (-1, 1):
        y = side * 3.45
        box((1.40, .82, 6.65), (0, y, 3.325), shell_mat, .085)
        box((2.05, 1.12, .32), (0, y, .16), shell_mat, .06)
        box((.92, .15, 4.8), (0, y - side * .44, 3.47), trim, .032)
        box((.16, .08, 3.90), (0, y - side * .54, 3.60), glow, .02)
        box((.12, 5.85, .12), (side * 1.20, 0, 6.88), glow, .025)
        box((.065, 1.42, .09), (side * .85, 0, 5.31), glow, .018)
        for i in range(3):
            z = 6.54 + i * .12
            box((.11, 7.34, .072), (side * 1.24, 0, z), cable, .023)
            box((.12, .072, z - 1.35), (side * .76, y + side * (.03 + i * .09), (z + 1.35) / 2), cable, .022)
            box((.64, .072, .072), (side * .99, y + side * (.03 + i * .09), z), cable, .022)
        box((.19, .72, .57), (side * 1.22, y, 6.62), trim, .045)
        box((.08, .76, .60), (side * .72, y, 1.02), cable, .023)
        for i in range(-1, 2):
            stripe = box((.018, .112, .49), (side * .766, y + i * .21, 1.02), stripes, .005)
            stripe.rotation_euler.x = radians(30)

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


def preview(path, scene, objects, lineup=False):
    points = [obj.matrix_world @ Vector(point) for obj in objects for point in obj.bound_box]
    lower, upper = (Vector([fn(point[i] for point in points) for i in range(3)]) for fn in (min, max))
    target = (lower + upper) / 2
    span = max(upper - lower)
    floor = material("Backdrop", "233040")
    box((span * 200, span * 200, .1), (0, 0, lower.z - .065), floor)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(camera)
    direction = (1.5, -2.35, 1.95)
    if path.stem == "foundry_frame":
        direction = (3.2, -1.4, .94)
    elif path.stem == "server_rack_pedestal":
        direction = (-1.5, 2.35, 1.95)
    elif lineup:
        direction = (0, -2.25, 1.9)
    camera.location = target + Vector(direction) * span
    aim(camera, target)
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = span * (1.13 if lineup else 1.45)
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
    scene.cycles.samples = 128
    scene.cycles.adaptive_threshold = .025
    cycles = bpy.context.preferences.addons["cycles"].preferences
    try:
        cycles.compute_device_type = "OPTIX"
        cycles.refresh_devices()
        for device in cycles.devices:
            device.use = device.type == "OPTIX"
        if any(device.use for device in cycles.devices):
            scene.cycles.device = "GPU"
    except (RuntimeError, TypeError):
        pass

    compositor = bpy.data.node_groups.new("Preview glow", "CompositorNodeTree")
    compositor.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    scene.compositing_node_group = compositor
    source = compositor.nodes.new("CompositorNodeRLayers")
    glare = compositor.nodes.new("CompositorNodeGlare")
    glare.inputs["Type"].default_value = "Fog Glow"
    glare.inputs["Threshold"].default_value = 1.6
    glare.inputs["Strength"].default_value = .38
    output = compositor.nodes.new("NodeGroupOutput")
    compositor.links.new(source.outputs["Image"], glare.inputs["Image"])
    compositor.links.new(glare.outputs["Image"], output.inputs["Image"])
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 1024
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
        # With FBX_SCALE_NONE, Blender bakes a factor of 100 even with units disabled.
        axis_forward="-Z", axis_up="Y", global_scale=.01, apply_unit_scale=False,
        apply_scale_options="FBX_SCALE_NONE", bake_space_transform=True,
        use_triangles=True, bake_anim=False,
    )
    preview(RENDERS / f"{stem}.png", scene, objects)
    print(f"{stem}: {triangles} triangles, {len(objects)} material meshes", flush=True)


if __name__ == "__main__":
    for tier in TIERS:
        build(tier[0], lambda: chip(tier), 3000)
    build("server_rack_pedestal", pedestal, 3000)
    build("foundry_frame", foundry, 3000)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    for index, tier in enumerate(TIERS):
        before = set(scene.objects)
        chip(tier)
        for obj in set(scene.objects) - before:
            obj.location.x += (index - 1.5) * 3.55
    bpy.context.view_layer.update()
    preview(RENDERS / "lineup.png", scene, list(scene.objects), lineup=True)
