"""Cantilever Resonator - procedural Roblox obby prop.
Run: blender -b -P cantilever_resonator.py
1 Blender unit = 1 stud. Beam extends along +X from the wall face (x=0).
Objects:
  CR_WallMount  - concrete block + base plate + motor + bolts (static), origin at world 0,0,0 (floor, wall face)
  CR_Beam       - I-beam cantilever + truss + stiffeners + tip pad, origin at hinge (0,0,HINGE_Z)
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = r"C:\Users\james\OneDrive\claude\roblox-obby"
FBX = os.path.join(ROOT, "art", "models", "cantilever_resonator.fbx")
PNG = os.path.join(ROOT, "art", "models", "cantilever_resonator_preview.png")

HINGE_Z = 8.0
BEAM_LEN = 30.0

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0

# ---------------- materials ----------------
def mat(name, rgb, metal=0.0, rough=0.6, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 3.0
    m.diffuse_color = (*rgb, 1)
    return m

M = {
    "Steel": mat("Steel", (0.35, 0.40, 0.46), 0.8, 0.35),
    "Concrete": mat("Concrete", (0.55, 0.54, 0.50), 0.0, 0.9),
    "Bolt": mat("Bolt", (0.85, 0.65, 0.15), 0.9, 0.3),
    "WarningNeon": mat("WarningNeon", (1.0, 0.45, 0.0), 0.0, 0.4, emit=(1.0, 0.45, 0.0)),
}
MAT_ORDER = list(M.keys())

# ---------------- bmesh helpers ----------------
class Builder:
    def __init__(self):
        self.bm = bmesh.new()
    def _tag(self, geom, mname):
        idx = MAT_ORDER.index(mname)
        for f in geom:
            if isinstance(f, bmesh.types.BMFace):
                f.material_index = idx
    def box(self, center, size, mname, rot=None):
        before = set(self.bm.faces)
        mtx = Matrix.Translation(Vector(center))
        if rot: mtx = mtx @ rot
        mtx = mtx @ Matrix.Diagonal((*size, 1.0))
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=mtx)
        self._tag(set(self.bm.faces) - before, mname)
    def cyl(self, center, radius, depth, mname, axis='Z', segs=8):
        before = set(self.bm.faces)
        rot = Matrix.Identity(4)
        if axis == 'X': rot = Matrix.Rotation(math.pi/2, 4, 'Y')
        if axis == 'Y': rot = Matrix.Rotation(math.pi/2, 4, 'X')
        mtx = Matrix.Translation(Vector(center)) @ rot
        bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs,
                              radius1=radius, radius2=radius, depth=depth, matrix=mtx)
        self._tag(set(self.bm.faces) - before, mname)
    def bolt(self, center, axis, mname="Bolt"):
        # hex head + washer
        off = {'X': Vector((1,0,0)), 'Y': Vector((0,1,0)), 'Z': Vector((0,0,1))}[axis]
        c = Vector(center)
        self.cyl(c, 0.32, 0.12, mname, axis, 10)
        self.cyl(c + off*0.15, 0.22, 0.25, mname, axis, 6)
    def strut(self, a, b, thick, mname):
        a, b = Vector(a), Vector(b)
        d = b - a
        L = d.length
        q = Vector((1,0,0)).rotation_difference(d.normalized())
        self.box((a+b)/2, (L, thick, thick), mname, q.to_matrix().to_4x4())
    def to_object(self, name, origin):
        me = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me); self.bm.free()
        for m in MAT_ORDER: me.materials.append(M[m])
        # drop unused material slots later is fine; keep consistent
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        # move origin: mesh built in world coords, shift so origin = given point
        o = Vector(origin)
        me.transform(Matrix.Translation(-o))
        ob.location = o
        for p in me.polygons: p.use_smooth = False
        return ob

# ---------------- wall mount ----------------
w = Builder()
# concrete block: behind wall face x in [-6,0]
w.box((-3, 0, 6), (6, 10, 12), "Concrete")
w.box((-3.3, 0, 0.5), (7.2, 11.2, 1.0), "Concrete")       # footing
w.box((-3, 0, 12.25), (6.4, 10.4, 0.5), "Concrete")        # cap
# warning stripes on wall face (thin)
for z in (2.0, 11.0):
    w.box((0.03, 0, z), (0.1, 10.0, 0.5), "WarningNeon")
# steel base plate on wall face
w.box((0.2, 0, HINGE_Z), (0.4, 5.0, 6.0), "Steel")
# hinge clevis lugs (static half of the hinge)
for y in (-1.6, 1.6):
    w.box((0.9, y, HINGE_Z), (1.2, 0.4, 2.2), "Steel")
w.cyl((1.1, 0, HINGE_Z), 0.35, 3.8, "Bolt", 'Y', 10)        # hinge pin
# base plate bolts
for y in (-2.0, 2.0):
    for z in (HINGE_Z-2.4, HINGE_Z-0.8, HINGE_Z+0.8, HINGE_Z+2.4):
        w.bolt((0.4, y, z), 'X')
# tuning-fork vibration motor under the root
mz = HINGE_Z - 4.2
w.box((0.6, 0, mz), (1.2, 3.0, 2.4), "Steel")                # bracket
w.cyl((2.0, 0, mz), 1.0, 2.6, "Steel", 'X', 12)              # motor can
w.cyl((3.4, 0, mz), 0.6, 0.3, "WarningNeon", 'X', 12)        # neon end ring
w.cyl((3.6, 0, mz), 0.35, 0.4, "Bolt", 'X', 8)               # shaft cap
# fork: stem + two tines rising toward beam underside
w.box((2.0, 0, mz+1.3), (0.5, 0.5, 0.8), "Steel")
w.box((2.0, 0, mz+1.8), (0.5, 2.2, 0.4), "Steel")
for y in (-0.9, 0.9):
    w.box((2.0, y, mz+2.7), (0.4, 0.4, 1.8), "Steel")
    w.box((2.0, y, mz+3.65), (0.42, 0.42, 0.12), "WarningNeon")
# motor feet bolts
for y in (-1.0, 1.0):
    w.bolt((1.2, y, mz-1.2), 'X')
# corner bolts on concrete
for y in (-4.4, 4.4):
    for z in (1.6, 11.4):
        w.bolt((0.0, y, z), 'X')
wall = w.to_object("CR_WallMount", (0, 0, 0))

# ---------------- beam ----------------
b = Builder()
L = BEAM_LEN
x0 = 0.5
H = 2.4      # I-beam depth
FW = 2.6     # flange width
FT = 0.3     # flange thickness
WT = 0.25    # web thickness
cz = HINGE_Z
# root block/hinge knuckle (between clevis lugs)
b.box((1.1, 0, cz), (1.4, 2.6, 2.0), "Steel")
b.cyl((1.1, 0, cz), 0.7, 2.7, "Steel", 'Y', 10)
# flanges + web
b.box((x0 + 1.2 + (L-1.2)/2, 0, cz + H/2 - FT/2), (L-1.2, FW, FT), "Steel")
b.box((x0 + 1.2 + (L-1.2)/2, 0, cz - H/2 + FT/2), (L-1.2, FW, FT), "Steel")
b.box((x0 + 1.2 + (L-1.2)/2, 0, cz), (L-1.2, WT, H - 2*FT), "Steel")
# top walkway: neon centre stripe
b.box((x0 + 1.2 + (L-1.2)/2, 0, cz + H/2 + 0.02), (L-3.0, 0.3, 0.05), "WarningNeon")
# stiffener plates every 3 studs, both sides of web
xs = [x0 + 2.5 + i*3.0 for i in range(9)]
for x in xs:
    for s in (-1, 1):
        b.box((x, s*(WT/2 + 0.55), cz), (0.2, 1.1, H - 2*FT), "Steel")
    # bolt pair through the top flange
    for s in (-1, 1):
        b.bolt((x, s*0.9, cz + H/2), 'Z')
# underslung truss (Warren) for the first 2/3 of the span
bot_z = cz - H/2 - 2.2
tx = [x0 + 1.5 + i*2.5 for i in range(8)]
for s in (-1, 1):
    y = s*0.9
    b.strut((tx[0], y, bot_z), (tx[-1], y, bot_z), 0.3, "Steel")      # bottom chord
    for i in range(len(tx)-1):
        za = cz - H/2 if i % 2 == 0 else bot_z
        zb = bot_z if i % 2 == 0 else cz - H/2
        b.strut((tx[i], y, za), (tx[i+1], y, zb), 0.25, "Steel")
    b.strut((tx[0], y, cz - H/2), (tx[0], y, bot_z), 0.3, "Steel")
    b.strut((tx[-1], y, cz - H/2), (tx[-1], y, bot_z), 0.25, "Steel")
for x in tx[::2]:
    b.box((x, 0, bot_z), (0.25, 1.8, 0.25), "Steel")                    # cross ties
# fork contact plate under root (where tines hit)
b.box((2.0, 0, cz - H/2 - 0.1), (1.0, 2.4, 0.2), "Steel")
# tip landing pad
tipx = x0 + L
b.box((tipx - 2.0, 0, cz + H/2 + 0.25), (5.0, 5.0, 0.5), "Steel")
b.box((tipx - 2.0, 0, cz + H/2 + 0.52), (4.4, 4.4, 0.06), "WarningNeon")
b.box((tipx - 2.0, 0, cz + H/2 + 0.56), (3.6, 3.6, 0.06), "Steel")
for sx in (-1, 1):
    for sy in (-1, 1):
        b.bolt((tipx - 2.0 + sx*2.1, sy*2.1, cz + H/2 + 0.5), 'Z')
# end cap plate
b.box((tipx + 0.55, 0, cz + 0.2), (0.2, FW + 0.4, H + 0.6), "Steel")
beam = b.to_object("CR_Beam", (0, 0, HINGE_Z))   # origin on hinge axis at wall face plane

# apply transforms (rotation/scale are identity; location is the pivot by design,
# so we apply rot/scale and keep location == pivot)
for ob in (wall, beam):
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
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

neon = split_material([wall, beam], 'WarningNeon')

# tri counts
for ob in [wall, beam] + neon:
    me = ob.data
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print(f"TRIS {ob.name}: {tris}  pivot={tuple(round(v,3) for v in ob.location)}")
    assert tris < 10000

# ---------------- export ----------------
bpy.ops.object.select_all(action='DESELECT')
wall.select_set(True); beam.select_set(True)
for ob in neon: ob.select_set(True)
bpy.ops.export_scene.fbx(filepath=FBX, use_selection=True, object_types={'MESH'},
                         axis_forward='-Z', axis_up='Y', global_scale=1.0,
                         apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS',
                         bake_space_transform=True, mesh_smooth_type='FACE',
                         add_leaf_bones=False, bake_anim=False)
print("FBX", FBX)

# ---------------- preview render ----------------
world = bpy.data.worlds.new("W"); scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.65, 0.8, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
bpy.ops.mesh.primitive_plane_add(size=200, location=(10, 0, 0))
ground = bpy.context.active_object; ground.name = "PreviewGround"
gm = mat("PreviewGroundMat", (0.25, 0.3, 0.25)); ground.data.materials.append(gm)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
sun.data.energy = 4.0; sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam); scene.camera = cam
target = Vector((13, 0, 6))
cam.location = (36, -30, 22)
cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
cam.data.lens = 35
scene.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
scene.render.resolution_x = scene.render.resolution_y = 1024
scene.render.filepath = PNG
scene.render.image_settings.file_format = 'PNG'
bpy.ops.render.render(write_still=True)
print("PNG", PNG)
