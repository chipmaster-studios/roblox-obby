"""Beacon Engine tower (Floor 2 - Storm Harbor). Procedural, pure bpy.
Run: blender -b -P beacon_tower.py
1 Blender unit = 1 Roblox stud. Origin at base center. ~60 studs tall.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "art", "models")
FBX = os.path.join(OUT_DIR, "beacon_tower.fbx")
PNG = os.path.join(OUT_DIR, "beacon_tower_preview.png")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0

# ---------- materials ----------
def mat(name, rgb, metal=0.0, rough=0.6, emit=None, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 4.0
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = 'BLENDED'
        except Exception:
            pass
    m.diffuse_color = (*rgb, alpha)
    return m

M = {
    "Stone": mat("Stone", (0.42, 0.44, 0.47), rough=0.9),
    "Steel": mat("Steel", (0.20, 0.27, 0.33), metal=0.8, rough=0.4),
    "SteelRed": mat("SteelRed", (0.62, 0.10, 0.08), metal=0.5, rough=0.5),
    "Glass": mat("Glass", (0.55, 0.80, 0.95), rough=0.05, alpha=0.35),
    "LampNeon": mat("LampNeon", (1.0, 0.85, 0.35), emit=(1.0, 0.8, 0.3)),
    "Brass": mat("Brass", (0.75, 0.55, 0.2), metal=1.0, rough=0.35),
}

# ---------- helpers ----------
def new_bm():
    return bmesh.new()

def add_cyl(bm, r1, r2, z0, z1, seg=8, rot=math.pi / 8, cap=True):
    m = Matrix.Translation((0, 0, (z0 + z1) / 2)) @ Matrix.Rotation(rot, 4, 'Z')
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=seg,
                          radius1=r1, radius2=r2, depth=z1 - z0, matrix=m)

def add_box(bm, c, s, rotz=0.0):
    m = Matrix.Translation(c) @ Matrix.Rotation(rotz, 4, 'Z') @ Matrix.Diagonal((*s, 1))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)

def add_beam(bm, a, b, t):
    """Square beam from point a to b, thickness t."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    q = d.to_track_quat('Z', 'Y')
    m = Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((t, t, L, 1))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)

def add_sphere(bm, c, r, seg=6, rings=4):
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r,
                              matrix=Matrix.Translation(c))

def finish(bm, name, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    me.materials.append(material)
    return ob

def oct_pts(r, z, rot=math.pi / 8):
    return [Vector((r * math.cos(rot + i * math.pi / 4), r * math.sin(rot + i * math.pi / 4), z)) for i in range(8)]

# ---------- Base (stone) ----------
bm = new_bm()
add_cyl(bm, 11, 11, 0, 1.5)          # plinth
add_cyl(bm, 9.5, 8.0, 1.5, 14)       # tapered stone body
add_cyl(bm, 9.0, 9.0, 14, 15.5)      # cornice
# stone buttress blocks at corners
for p in oct_pts(9.3, 0):
    ang = math.atan2(p.y, p.x)
    add_box(bm, (p.x, p.y, 5), (2.2, 2.2, 8), ang)
finish(bm, "Beacon_StoneBase", M["Stone"])

# ---------- Door + windows (steel trim) ----------
bm = new_bm()
add_box(bm, (9.1, 0, 4.0), (1.4, 4.0, 6.5))    # door slab, faces +X
for z in (9.5,):
    for i in range(8):
        if i == 0:
            continue
        a = math.pi / 8 + i * math.pi / 4 - math.pi / 8
        a = i * math.pi / 4
        r = 8.55
        add_box(bm, (r * math.cos(a), r * math.sin(a), z), (0.8, 1.8, 3.0), a)
# steel band plates on stone
add_cyl(bm, 9.6, 9.6, 15.5, 16.3)
finish(bm, "Beacon_SteelTrim", M["Steel"])

# ---------- Lattice midsection (red riveted steel) ----------
bm = new_bm()
z0, z1 = 16.3, 42.0
rb, rt = 7.5, 5.0
levels = 4
legs_b = oct_pts(rb, z0)
legs_t = oct_pts(rt, z1)
for a, b in zip(legs_b, legs_t):
    add_beam(bm, a, b, 0.9)
for l in range(levels + 1):
    t = l / levels
    z = z0 + (z1 - z0) * t
    r = rb + (rt - rb) * t
    ring = oct_pts(r, z)
    for i in range(8):
        add_beam(bm, ring[i], ring[(i + 1) % 8], 0.6)
    if l < levels:
        t2 = (l + 1) / levels
        ring2 = oct_pts(rb + (rt - rb) * t2, z0 + (z1 - z0) * t2)
        for i in range(8):
            # X bracing
            add_beam(bm, ring[i], ring2[(i + 1) % 8], 0.4)
            add_beam(bm, ring[(i + 1) % 8], ring2[i], 0.4)
finish(bm, "Beacon_Lattice", M["SteelRed"])

# rivets (brass) on leg joints
bm = new_bm()
for l in range(levels + 1):
    t = l / levels
    for p in oct_pts(rb + (rt - rb) * t + 0.5, z0 + (z1 - z0) * t):
        add_sphere(bm, p, 0.35)
finish(bm, "Beacon_Rivets", M["Brass"])

# ---------- Central core shaft (steel) + gallery deck ----------
bm = new_bm()
add_cyl(bm, 3.0, 2.5, z0, z1)               # inner shaft
add_cyl(bm, 8.0, 8.0, 42.0, 43.0)           # gallery deck
add_cyl(bm, 5.5, 8.0, 40.0, 42.0)           # deck corbel
add_cyl(bm, 4.6, 4.6, 43.0, 44.0)           # lantern sill
add_cyl(bm, 4.8, 4.8, 51.0, 51.8)           # lantern top ring
add_cyl(bm, 5.2, 0.8, 51.8, 56.0)           # roof cone
add_cyl(bm, 0.25, 0.25, 56.0, 60.0, seg=6)  # lightning rod
add_sphere(bm, (0, 0, 56.6), 0.8)
# mullions
for p in oct_pts(4.4, 0):
    add_beam(bm, (p.x, p.y, 44.0), (p.x, p.y, 51.0), 0.35)
finish(bm, "Beacon_SteelFrame", M["Steel"])

# ---------- Railing ----------
bm = new_bm()
rr = 7.6
posts = 24
for i in range(posts):
    a = i * 2 * math.pi / posts
    add_beam(bm, (rr * math.cos(a), rr * math.sin(a), 43.0), (rr * math.cos(a), rr * math.sin(a), 45.5), 0.25)
for h in (44.3, 45.5):
    for i in range(posts):
        a, b = i * 2 * math.pi / posts, (i + 1) * 2 * math.pi / posts
        add_beam(bm, (rr * math.cos(a), rr * math.sin(a), h), (rr * math.cos(b), rr * math.sin(b), h), 0.22)
finish(bm, "Beacon_Railing", M["Steel"])

# ---------- Glass ----------
bm = new_bm()
add_cyl(bm, 4.4, 4.4, 44.0, 51.0, cap=False)
finish(bm, "Beacon_Glass", M["Glass"])

# ---------- Lens + lamp ----------
bm = new_bm()
add_cyl(bm, 1.8, 2.4, 45.0, 47.5, seg=12)
add_cyl(bm, 2.4, 1.8, 47.5, 50.0, seg=12)
finish(bm, "Beacon_Lens", M["LampNeon"])

bm = new_bm()
add_cyl(bm, 1.0, 1.4, 44.0, 45.0, seg=8)    # lens pedestal
finish(bm, "Beacon_LensBase", M["Brass"])

# ---------- Neon accent ring at top of stone ----------
bm = new_bm()
add_cyl(bm, 9.25, 9.25, 13.2, 13.7, seg=16)
finish(bm, "Beacon_NeonBand", M["LampNeon"])

# ---------- apply transforms, origin at base ----------
objs = [o for o in scene.objects if o.type == 'MESH']
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
scene.cursor.location = (0, 0, 0)
bpy.ops.object.origin_set(type='ORIGIN_CURSOR')

print("=== Triangle counts ===")
total = 0
for o in objs:
    me = o.data
    me.calc_loop_triangles()
    n = len(me.loop_triangles)
    total += n
    print(f"{o.name:22s} mat={o.material_slots[0].material.name:9s} tris={n}")
    assert n < 10000, o.name
zmax = max((o.matrix_world @ Vector(c)).z for o in objs for c in o.bound_box)
print(f"TOTAL tris={total}  height={zmax:.2f} studs")

# ---------- export FBX ----------
bpy.ops.export_scene.fbx(filepath=FBX, use_selection=True, object_types={'MESH'},
                         apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y',
                         apply_unit_scale=True, bake_space_transform=True,
                         mesh_smooth_type='FACE', add_leaf_bones=False)
print("FBX:", FBX)

# ---------- preview render ----------
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.45, 0.55, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
scene.world = world
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.location = (72, -72, 52)
d = Vector((0, 0, 29)) - cam.location
cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
cam.data.lens = 50
scene.camera = cam
try:
    scene.render.engine = 'BLENDER_EEVEE_NEXT'
except TypeError:
    scene.render.engine = 'BLENDER_EEVEE'
scene.render.resolution_x = scene.render.resolution_y = 1024
scene.render.filepath = PNG
scene.render.image_settings.file_format = 'PNG'
bpy.ops.render.render(write_still=True)
print("PNG:", PNG)
