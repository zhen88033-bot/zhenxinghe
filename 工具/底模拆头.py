# 把 VRoid 导出的 VRM 拆成游戏用的头：只留脸、脖子、头发，头发减面，表情只留用得上的几个。
# 用法：blender --background --factory-startup --python 工具/底模拆头.py -- 底模.vrm 输出.glb [头发留几成面]
import bpy, sys, os, shutil, tempfile
src, out, *rest = sys.argv[sys.argv.index('--') + 1:]
ratio = float(rest[0]) if rest else .3
KEEP = ['Fcl_EYE_Close', 'Fcl_EYE_Joy', 'Fcl_MTH_Fun', 'Fcl_MTH_Joy', 'Fcl_MTH_A', 'Fcl_BRW_Fun', 'Fcl_BRW_Sorrow']
bpy.ops.wm.read_factory_settings(use_empty=True)
tmp = os.path.join(tempfile.mkdtemp(), 'a.glb')
shutil.copy(src, tmp)
bpy.ops.import_scene.gltf(filepath=tmp)
rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
neck = (rig.matrix_world @ rig.data.bones['J_Bip_C_Neck'].head_local).z
top = (rig.matrix_world @ rig.data.bones['J_Bip_C_Head'].head_local).z
print('脖子', neck, '头', top)

def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
made = []
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name.split('.')[0] in ('Face', 'Body', 'Hair')]:
    kind = o.name.split('.')[0]
    world = o.matrix_world.copy()
    for m in list(o.modifiers): o.modifiers.remove(m)
    o.parent = None
    o.matrix_world = world
    o.vertex_groups.clear()
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    if o.data.shape_keys:
        for k in list(o.data.shape_keys.key_blocks)[1:]:
            if k.name not in KEEP: o.shape_key_remove(k)
    if kind == 'Body':
        import bmesh
        b = bmesh.new()
        b.from_mesh(o.data)
        def stay(f):
            name = o.data.materials[f.material_index].name
            return 'HairBack' in name or 'Body_00_SKIN' in name and (world @ f.calc_center_median()).z > neck - .035 and abs(f.calc_center_median().x) < .09
        bmesh.ops.delete(b, geom=[f for f in b.faces if not stay(f)], context='FACES')
        b.to_mesh(o.data)
        b.free()
    before = tris(o)
    if kind == 'Hair':
        d = o.modifiers.new('减面', 'DECIMATE')
        d.ratio = ratio
        bpy.ops.object.modifier_apply(modifier=d.name)
    bpy.ops.object.material_slot_remove_unused()
    zs = [world @ v.co for v in o.data.vertices]
    print(kind, '面', before, '→', tris(o), '范围', [tuple(round(f(v[i] for v in zs), 3) for f in (min, max)) for i in range(3)], [m.name for m in o.data.materials])
    made.append(o)
for im in bpy.data.images:
    if im.size[0] > 1024: im.scale(1024, 1024 * im.size[1] // im.size[0])
bpy.ops.object.select_all(action='DESELECT')
for o in made: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_morph=True, export_morph_normal=False, export_skins=False, export_animations=False)
print('写好', out, os.path.getsize(out))
