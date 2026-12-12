"""Galloping (Tacoma-style) suspension bridge for Roblox obby.
Run: blender -b -P galloping_bridge.py
1 BU = 1 stud. Bridge spans X (40 studs), deck width along Y (6), Z up in Blender.
"""
import bpy, bmesh, math, os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art", "models")
os.makedirs(OUT, exist_ok=True)
FBX = os.path.join(OUT, "galloping_bridge.fbx")
PNG = os.path.join(OUT, "galloping_bridge_preview.png")

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

def mat(name, col, metal=0.0, rough=0.5, emit=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 4.0
    m.diffuse_color = (*col, 1)
    return m

M = {
    "Steel": mat("Steel", (0.35, 0.38, 0.42), 0.9, 0.35),
    "Cable": mat("Cable", (0.08, 0.08, 0.09), 0.6, 0.4),
    "DeckWood": mat("DeckWood", (0.45, 0.28, 0.14), 0.0, 0.8),
    "TowerConcrete": mat("TowerConcrete", (0.62, 0.6, 0.56), 0.0, 0.9),
    "WarningNeon": mat("WarningNeon", (1.0, 0.55, 0.0), 0.0, 0.3, emit=(1.0, 0.5, 0.0)),
}

def new_obj(name, bm, mats):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(M[m])
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o)
    return o

def box(bm, c, s, mi=0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]:
        v.co = Vector((v.co.x * s[0] + c[0], v.co.y * s[1] + c[1], v.co.z * s[2] + c[2]))
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mi

def tube(bm, a, b, rad, seg=6, mi=0):
    a, b = Vector(a), Vector(b); d = b - a
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=d.length)
    rot = d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=rot, verts=r["verts"])
    bmesh.ops.translate(bm, vec=(a + b) / 2, verts=r["verts"])
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mi

L, W, N = 40.0, 6.0, 8
DECK_Z = 10.0
TX = 20.0            # tower x positions +-TX (deck ends)
TOWER_H = 22.0
SAG_LOW = DECK_Z + 1.5
CY = W / 2 + 0.4     # cable plane y

# ---- Deck segments (origin at own center) ----
seg_len = L / N
for i in range(N):
    bm = bmesh.new()
    sl = seg_len - 0.15  # small gap so segments read separately
    box(bm, (0, 0, 0), (sl, W, 0.6), 0)               # wood planks
    for sy in (-1, 1):
        box(bm, (0, sy * (W / 2 - 0.15), -0.55), (sl, 0.3, 0.6), 1)  # steel stringers
        box(bm, (0, sy * (W / 2 - 0.1), 0.45), (sl, 0.2, 0.3), 2)   # neon edge strip
    for k in range(3):
        box(bm, (-sl / 2 + 0.5 + k * (sl - 1) / 2, 0, -0.45), (0.3, W - 0.4, 0.3), 1)  # cross beams
    o = new_obj(f"Deck_{i+1}", bm, ["DeckWood", "Steel", "WarningNeon"])
    o.location = (-L / 2 + seg_len * (i + 0.5), 0, DECK_Z)

# ---- Static structure: towers + cables + hangers ----
def cable_z(x):
    # parabola from tower top (x=+-TX) down to SAG_LOW at center, plus backstays
    t = x / TX
    return SAG_LOW + (TOWER_H - 1 - SAG_LOW) * t * t

bm = bmesh.new()
for tx in (-TX, TX):
    for sy in (-1, 1):
        box(bm, (tx, sy * CY, TOWER_H / 2), (1.4, 1.4, TOWER_H), 0)  # legs
    for z in (DECK_Z - 1.2, TOWER_H - 3, TOWER_H - 0.5):
        box(bm, (tx, 0, z), (1.2, 2 * CY, 1.0), 0)                  # portal beams
    box(bm, (tx, 0, TOWER_H + 0.3), (1.8, 2 * CY + 1.6, 0.4), 2)     # neon cap
    for sy in (-1, 1):
        box(bm, (tx, sy * CY, 0.75), (2.2, 2.2, 1.5), 0)            # footings
towers = new_obj("Bridge_Towers", bm, ["TowerConcrete", "Steel", "WarningNeon"])

bm = bmesh.new()
steps = 20
for sy in (-1, 1):
    y = sy * CY
    pts = [(-TX + 2 * TX * k / steps) for k in range(steps + 1)]
    for a, b in zip(pts, pts[1:]):
        tube(bm, (a, y, cable_z(a)), (b, y, cable_z(b)), 0.28, 8, 0)
    for tx, ex in ((-TX, -TX - 8), (TX, TX + 8)):  # backstays to anchors
        tube(bm, (tx, y, TOWER_H - 1), (ex, y, 1.0), 0.28, 8, 0)
        box(bm, (ex, y, 0.75), (2.0, 2.0, 1.5), 1)
    for k in range(1, 16):   # hangers
        x = -TX + 2 * TX * k / 16
        tube(bm, (x, y, cable_z(x)), (x, y, DECK_Z + 0.3), 0.08, 4, 0)
cables = new_obj("Bridge_Cables", bm, ["Cable", "TowerConcrete"])

# ---- tri counts / apply transforms ----
bpy.ops.object.select_all(action='DESELECT')
for o in scn.objects:
    if o.name.startswith("Bridge_"):
        o.select_set(True)
bpy.context.view_layer.objects.active = towers
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.select_all(action='DESELECT')
# Deck: apply rot/scale only, keep origin at own center
for o in scn.objects:
    if o.name.startswith("Deck_"):
        o.select_set(True)
bpy.context.view_layer.objects.active = scn.objects["Deck_1"]
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)


# ---- split neon faces into their own objects so Roblox can make them Neon ----
import bmesh as _bm
def split_material(objs, mat_name, suffix="_Neon"):
    made = []
    for ob in list(objs):
        names = [m.name if m else "" for m in ob.data.materials]
        if mat_name not in names:
            continue
        idx = names.index(mat_name)
        cp = ob.copy(); cp.data = ob.data.copy(); cp.name = ob.name + suffix
        for c in ob.users_collection:
            c.objects.link(cp)
        for target, keep_neon in ((ob, False), (cp, True)):
            b = _bm.new(); b.from_mesh(target.data)
            kill = [f for f in b.faces if (f.material_index == idx) != keep_neon]
            _bm.ops.delete(b, geom=kill, context='FACES')
            b.to_mesh(target.data); b.free(); target.data.update()
        made.append(cp)
    return made

split_material([o for o in scn.objects if o.type == 'MESH'], 'WarningNeon')

total = 0
for o in sorted(scn.objects, key=lambda o: o.name):
    o.data.calc_loop_triangles()
    t = len(o.data.loop_triangles); total += t
    print(f"TRIS {o.name}: {t}")
    assert t < 10000
print("TRIS TOTAL:", total)

# ---- FBX export (Roblox: -Z forward, Y up, stud scale) ----
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.fbx(filepath=FBX, use_selection=True, object_types={'MESH'},
    axis_forward='-Z', axis_up='Y', global_scale=1.0, apply_unit_scale=True,
    apply_scale_options='FBX_SCALE_UNITS', bake_space_transform=True,
    mesh_smooth_type='FACE', add_leaf_bones=False, bake_anim=False)
print("FBX:", FBX)

# ---- Preview render ----
cam_d = bpy.data.cameras.new("Cam"); cam_d.lens = 35
cam = bpy.data.objects.new("PreviewCam", cam_d); scn.collection.objects.link(cam)
cam.location = (34, -40, 30)
target = Vector((0, 0, 9))
cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
scn.camera = cam
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), 0, math.radians(30))
scn.collection.objects.link(sun)
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.6, 0.8, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=60)
g = new_obj("PreviewGround", bm, ["TowerConcrete"])
try:
    scn.render.engine = 'BLENDER_EEVEE_NEXT'
except TypeError:
    scn.render.engine = 'BLENDER_EEVEE'
scn.render.resolution_x = scn.render.resolution_y = 1024
scn.render.filepath = PNG
bpy.ops.render.render(write_still=True)
print("PNG:", PNG)
