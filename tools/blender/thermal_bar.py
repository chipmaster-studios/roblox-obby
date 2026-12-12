# Thermal expansion bar rig for Roblox obby. Run: blender -b -P thermal_bar.py
# 1 BU = 1 stud. Bar spans +X from origin (anchored end). Z up in Blender; FBX exported Y up, -Z forward.
import bpy, bmesh, math, os
from mathutils import Vector

ROOT = r"C:\Users\james\OneDrive\claude\roblox-obby\art\models"
FBX = os.path.join(ROOT, "thermal_bar.fbx")
PNG = os.path.join(ROOT, "thermal_bar_preview.png")

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

def mat(name, color, metal=0.0, rough=0.5, emit=None, strength=0.0, alpha=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        b.inputs["Transmission Weight"].default_value = 0.8
    return m

M = {
 "Metal": mat("Metal", (0.55, 0.57, 0.6), 1.0, 0.3),
 "HotCoil": mat("HotCoil", (1.0, 0.35, 0.05), 0, 0.4, (1.0, 0.25, 0.0), 3),
 "Housing": mat("Housing", (0.18, 0.2, 0.24), 0.6, 0.5),
 "DialFace": mat("DialFace", (0.95, 0.93, 0.85), 0, 0.6),
 "Glass": mat("Glass", (0.8, 0.9, 1.0), 0, 0.05, alpha=0.3),
}
DialRed = mat("DialNeedle", (0.8, 0.05, 0.05), 0, 0.5)

parts = {}  # object name -> list of temp objects

def add(group, obj, material):
    obj.data.materials.append(material)
    parts.setdefault(group, []).append(obj)
    return obj

def box(group, size, loc, material, bevel=0.0, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        mod = o.modifiers.new("b", "BEVEL"); mod.width = bevel; mod.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    return add(group, o, material)

def cyl(group, r, d, loc, material, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, location=loc, rotation=rot, vertices=verts)
    return add(group, bpy.context.object, material)

def torus(group, R, r, loc, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot,
                                     major_segments=24, minor_segments=8)
    return add(group, bpy.context.object, material)

L, W, H = 20.0, 4.0, 1.5
# ---- Bar (separate, origin at anchored end center (0,0,0)) ----
box("ThermalBar", (L, W, H), (L/2, 0, 0), M["Metal"], bevel=0.08)
for i in range(1, 10):  # grip ridges on top
    box("ThermalBar", (0.15, W*0.9, 0.08), (i*2.0, 0, H/2 + 0.04), M["Metal"])

# ---- Supports ----
for x in (4.0, 15.0):
    box("Supports", (2.4, 5.0, 0.6), (x, 0, -6.7), M["Housing"], 0.05)
    box("Supports", (1.4, 3.6, 5.0), (x, 0, -3.95), M["Housing"], 0.05)
    box("Supports", (2.0, 4.4, 0.35), (x, 0, -0.925), M["Metal"], 0.03)
    for y in (-1.6, 1.6):  # rollers hint
        cyl("Supports", 0.12, 1.8, (x, y, -0.75 + 0.0), M["Metal"], rot=(0, math.pi/2, 0), verts=12)

# ---- Anchor clamp (x<0) ----
box("AnchorClamp", (2.0, 6.0, 7.0), (-1.4, 0, -3.5), M["Housing"], 0.08)
box("AnchorClamp", (2.6, 5.4, 0.6), (0.6, 0, 1.05), M["Metal"], 0.05)   # top jaw
box("AnchorClamp", (2.6, 5.4, 0.6), (0.6, 0, -1.05), M["Metal"], 0.05)  # bottom jaw
for y in (-2.3, 2.3):
    cyl("AnchorClamp", 0.25, 3.4, (0.6, y, 0), M["Metal"], verts=12)        # bolts
    cyl("AnchorClamp", 0.42, 0.3, (0.6, y, 1.5), M["Metal"], verts=6)       # nuts
box("AnchorClamp", (3.4, 7.0, 0.5), (-1.0, 0, -7.25), M["Metal"], 0.05)

# ---- Heater housing (around bar's far end) ----
hx = L + 0.5
box("Heater", (5.0, 6.0, 0.6), (hx, 0, -7.25), M["Metal"], 0.05)
box("Heater", (4.0, 5.2, 4.5), (hx, 0, -4.7), M["Housing"], 0.08)       # lower body
box("Heater", (4.0, 0.5, 4.0), (hx, -2.6, 0.5), M["Housing"], 0.05)     # side walls
box("Heater", (4.0, 0.5, 4.0), (hx, 2.6, 0.5), M["Housing"], 0.05)
box("Heater", (4.2, 5.9, 0.5), (hx, 0, 2.6), M["Housing"], 0.05)        # roof
box("Heater", (0.5, 5.7, 5.0), (hx + 2.2, 0, 0.0), M["Housing"], 0.05)  # back wall
for i in range(5):  # vents on side walls
    for y in (-2.88, 2.88):
        box("Heater", (2.6, 0.08, 0.14), (hx, y, -0.6 + i*0.5), M["Metal"])
# Heater coils around bar end
for i in range(5):
    torus("HeaterCoils", 1.0, 0.13, (L - 1.6 + i*0.7, 0, 0), M["HotCoil"], rot=(0, math.pi/2, 0))
    # stretch to wrap rectangular bar
    o = parts["HeaterCoils"][-1]; o.scale = (1, 2.4, 1.0); bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(scale=True)
# Thermometer dial on top of heater
dz = 4.6
box("Heater", (0.6, 0.6, 1.6), (hx, 0, 3.4), M["Metal"])
cyl("Heater", 1.6, 0.4, (hx, 0, dz), M["Metal"], rot=(math.pi/2, 0, 0), verts=32)  # bezel
cyl("Dial", 1.45, 0.05, (hx, -0.22, dz), M["DialFace"], rot=(math.pi/2, 0, 0), verts=32)
for k in range(9):  # tick marks
    a = math.radians(-135 + k*270/8)
    p = Vector((math.sin(a)*1.2, -0.26, math.cos(a)*1.2))
    box("Dial", (0.06, 0.03, 0.25), (hx + p.x, p.y, dz + p.z), DialRed if k >= 6 else M["Housing"], rot=(0, a, 0))
box("Dial", (0.08, 0.04, 1.1), (hx + 0.35, -0.29, dz + 0.35), DialRed, rot=(0, math.radians(45), 0))
cyl("Dial", 0.12, 0.1, (hx, -0.3, dz), M["Housing"], rot=(math.pi/2, 0, 0), verts=12)
cyl("DialGlass", 1.5, 0.08, (hx, -0.4, dz), M["Glass"], rot=(math.pi/2, 0, 0), verts=32)

# ---- Join groups, apply transforms, origins ----
bpy.context.view_layer.update()
final = {}
for name, objs in parts.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name + "_Mesh"
    final[name] = o
# Bar origin at anchored end (world origin) -- already since location applied. Others: origin to geometry bounds.
for n, o in final.items():
    if n != "ThermalBar":
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.origin_set(type='ORIGIN_GEOMETRY', center='BOUNDS')

print("=== TRI COUNTS ===")
for n, o in final.items():
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print(f"{n}: {tris} tris, origin={tuple(round(v,3) for v in o.location)}, mats={[m.name for m in o.data.materials]}")
    assert tris < 10000, n

# ---- Export ----
bpy.ops.object.select_all(action='DESELECT')
for o in final.values(): o.select_set(True)
bpy.ops.export_scene.fbx(filepath=FBX, use_selection=True, axis_forward='-Z', axis_up='Y',
                         apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS',
                         global_scale=1.0, object_types={'MESH'}, mesh_smooth_type='FACE')
print("FBX:", FBX)

# ---- Preview render ----
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam)
cam.location = (-12, -26, 14)
tgt = Vector((10, 0, -2.5))
cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
cam.data.lens = 35
scn.camera = cam
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN')); scn.collection.objects.link(sun)
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-30))
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.28, 0.33, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
scn.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
scn.render.resolution_x = scn.render.resolution_y = 1024
scn.render.filepath = PNG
scn.view_settings.view_transform = "Standard"
bpy.ops.render.render(write_still=True)
print("PNG:", PNG)
