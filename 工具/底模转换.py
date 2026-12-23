# 把 VRoid 导出的 VRM 转成游戏用的人：头发减面，骨骼只留身体主干，手指弯成放松的样子，瞳孔改圆，表情只留用得上的几个。
# 用法：blender --background --factory-startup --python 工具/底模转换.py -- 底模.vrm 输出.glb [头发留几成面]
import bpy, sys, os, shutil, tempfile, math
import numpy as np
from mathutils import Matrix
src, out, *rest = sys.argv[sys.argv.index('--') + 1:]
ratio = float(rest[0]) if rest else .3
KEEP = ['Fcl_EYE_Close', 'Fcl_EYE_Joy', 'Fcl_MTH_Fun', 'Fcl_MTH_Joy', 'Fcl_MTH_A', 'Fcl_BRW_Fun', 'Fcl_BRW_Sorrow']
FINGERS = ('Index', 'Little', 'Middle', 'Ring', 'Thumb')
bpy.ops.wm.read_factory_settings(use_empty=True)
tmp = os.path.join(tempfile.mkdtemp(), 'a.glb')
shutil.copy(src, tmp)
bpy.ops.import_scene.gltf(filepath=tmp)
rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
parts = {o.name.split('.')[0]: o for o in bpy.data.objects if o.type == 'MESH' and o.name.split('.')[0] in ('Face', 'Body', 'Hair')}
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
def focus(o):
    bpy.ops.object.mode_set(mode='OBJECT') if bpy.context.object and bpy.context.object.mode != 'OBJECT' else None
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o

# 手指弯一点
for b in rig.pose.bones:
    b.rotation_mode = 'QUATERNION'
    k = next((k for k in FINGERS if k in b.name), None)
    if not k or b.name.endswith('_end'): continue
    side = 1 if '_L_' in b.name else -1
    turn = Matrix.Rotation(math.radians(8 if k == 'Thumb' else {'1': 16, '2': 26, '3': 18}[b.name[-1]]) * side, 3, 'Y')
    rest_b = b.bone.matrix_local.to_3x3()
    b.rotation_quaternion = (rest_b.inverted() @ turn @ rest_b).to_quaternion()
bpy.context.view_layer.update()
body = parts['Body']
focus(body)
for m in [m for m in body.modifiers if m.type == 'ARMATURE']: bpy.ops.object.modifier_apply(modifier=m.name)
body.modifiers.new('骨架', 'ARMATURE').object = rig  # 烘掉手指的弯曲后重新绑上
for b in rig.pose.bones: b.rotation_quaternion = (1, 0, 0, 0)

# 次要骨骼（手指、头发、衣摆）的权重并给最近的主干骨骼
def main(b):
    while b and (not b.name.startswith('J_Bip') or any(k in b.name for k in FINGERS)): b = b.parent
    return b.name if b else 'J_Bip_C_Hips'
home = {b.name: main(b) for b in rig.data.bones}
for o in parts.values():
    names = {g.index: home.get(g.name, 'J_Bip_C_Head') for g in o.vertex_groups}
    sums = []
    for v in o.data.vertices:
        w = {}
        for g in v.groups: w[names[g.group]] = w.get(names[g.group], 0) + g.weight
        sums.append(w or {'J_Bip_C_Head': 1})
    o.vertex_groups.clear()
    groups = {}
    for i, w in enumerate(sums):
        for n, x in w.items():
            if x > .004: (groups.get(n) or groups.setdefault(n, o.vertex_groups.new(name=n))).add([i], x, 'REPLACE')
focus(rig)
bpy.ops.object.mode_set(mode='EDIT')
for b in list(rig.data.edit_bones):
    if home.get(b.name) != b.name: rig.data.edit_bones.remove(b)
bpy.ops.object.mode_set(mode='OBJECT')

# 表情
for k in list(parts['Face'].data.shape_keys.key_blocks)[1:]:
    if k.name not in KEEP: parts['Face'].shape_key_remove(k)

# 刘海正中那绺收短，别压到两眼中间
hair = parts['Hair']
w = np.empty(len(hair.data.vertices) * 3)
hair.data.vertices.foreach_get('co', w)
w = w.reshape(-1, 3)
world = np.array(hair.matrix_world)
p = w @ world[:3, :3].T + world[:3, 3]
short = (1 - step(.030, .062, np.abs(p[:, 0]))) * step(-.035, -.06, p[:, 1])
low = np.maximum(0, 1.505 - p[:, 2])
p[:, 2] += low * .36 * short
w = (p - world[:3, 3]) @ np.linalg.inv(world[:3, :3]).T
hair.data.vertices.foreach_set('co', w.ravel())
before = tris(hair)
focus(hair)
d = hair.modifiers.new('减面', 'DECIMATE')
d.ratio = ratio
bpy.ops.object.modifier_move_to_index(modifier=d.name, index=0)
bpy.ops.object.modifier_apply(modifier=d.name)
print('头发', before, '→', tris(hair), {k: tris(o) for k, o in parts.items()}, '骨骼', len(rig.data.bones))

# 「短发」变形：肩膀以下的头发往上收，剪成齐肩
def shorten(o):
    mine = {v for f in o.data.polygons if 'HAIR' in o.data.materials[f.material_index].name for v in f.vertices}
    n = len(o.data.vertices)
    c = np.empty(n * 3)
    o.data.vertices.foreach_get('co', c)
    M = np.array(o.matrix_world)
    q = c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    pick = np.isin(np.arange(n), list(mine))
    deep = np.maximum(0, 1.35 - q[:, 2]) * pick
    q[:, 2] += deep * .72
    q[:, 1] -= np.maximum(0, q[:, 1] - .095) * .6 * step(0, .12, deep)
    q[:, 0] *= 1 - .16 * step(0, .15, deep)
    if not o.data.shape_keys: o.shape_key_add(name='Basis', from_mix=False)
    k = o.shape_key_add(name='短发', from_mix=False)
    k.data.foreach_set('co', ((q - M[:3, 3]) @ np.linalg.inv(M[:3, :3]).T).ravel())
shorten(hair)
shorten(body)

# 眼睛：在原来的位置画一只圆瞳，上面深、下面亮；高光一大一小
def picture(key):
    m = next(m for m in bpy.data.materials if key in m.name)
    return next(n.image for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image.size[0] > 8)
iris, shine = picture('EyeIris'), picture('EyeHighlight')
W, H = iris.size
a = np.empty(W * H * 4, np.float32)
iris.pixels.foreach_get(a)
a = a.reshape(H, W, 4)
new = np.zeros_like(a)
glow = np.zeros((shine.size[1], shine.size[0], 4), np.float32)
Y, X = np.mgrid[0:H, 0:W]
for half in (0, 1):
    mask = (a[..., 3] > .5) & (X // (W // 2) == half)
    ys, xs = np.nonzero(mask)
    cx, cy, rx, ry = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2, np.ptp(xs) / 2 * 1.14, np.ptp(ys) / 2 * 1.10
    print('瞳孔', half, cx, cy, rx, ry)
    x, y = (X - cx) / rx, (Y - cy) / ry   # y 朝上
    r = np.hypot(x, y)
    top, mid, low_c = np.array([.17, .085, .06]), np.array([.42, .24, .16]), np.array([.78, .52, .38])
    t = step(-.75, .55, y)[..., None]
    c = np.where(t < .5, low_c + (mid - low_c) * t * 2, mid + (top - mid) * (t * 2 - 1))
    c = c * (1 + .10 * np.sin(np.arctan2(x, y) * 46) * step(.40, .6, r) * step(.95, .75, r))[..., None]
    pupil = step(.47, .36, np.hypot(x * 1.05, (y - .05) * .92))[..., None]
    c = c * (1 - pupil) + np.array([.085, .04, .035]) * pupil
    edge = step(.82, .97, r)[..., None]
    c = c * (1 - edge) + np.array([.15, .07, .055]) * edge
    c = c + np.array([.10, .12, .20]) * (1 - step(0, .55, np.hypot(x / 1.1, (y - .60) / .5)))[..., None]
    al = step(1.0, .96, r)
    new[..., :3] = np.where(al[..., None] > 0, c, new[..., :3])
    new[..., 3] = np.maximum(new[..., 3], al)
    spots = [(-.30, .34, .27, .24), (.30, -.42, .13, .12), (.10, -.62, .06, .05)]
    for sx, sy, w1, h1 in spots:
        k = step(1.1, .9, np.hypot((x - sx) / w1, (y - sy) / h1))
        glow[..., 3] = np.maximum(glow[..., 3], k)
glow[..., :3] = 1
iris.pixels.foreach_set(np.clip(new, 0, 1).ravel())
shine.pixels.foreach_set(glow.ravel())
for im in (iris, shine):
    im.update()
    im.pack()
for im in bpy.data.images:
    if im.size[0] > 1024: im.scale(1024, 1024 * im.size[1] // im.size[0])
bpy.ops.object.select_all(action='DESELECT')
for o in [rig, *parts.values()]: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_morph=True, export_morph_normal=False, export_skins=True, export_animations=False)
print('写好', out, os.path.getsize(out))
