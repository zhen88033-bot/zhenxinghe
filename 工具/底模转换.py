# 把 VRoid 导出的 VRM 转成游戏用的人：头发减面，骨骼只留身体主干，手指弯成放松的样子，瞳孔改圆，表情只留用得上的几个。
# 用法：blender --background --factory-startup --python 工具/底模转换.py -- 底模.vrm 输出.glb [头发留几成面] [脸型参照.glb]
# 男生：底模没配头发，这里现做一头短碎发；脸型太成年，给了「脸型参照」（女生.glb，两张脸网格一样）就往那张年轻的脸上靠。
#   … -- 男生底模.vrm 资源/底模/男生.glb 1 资源/底模/女生.glb
import bpy, sys, os, shutil, tempfile, math
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
src, out, *rest = sys.argv[sys.argv.index('--') + 1:]
ratio = float(rest[0]) if rest else .3
young = os.path.abspath(rest[1]) if len(rest) > 1 else ''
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

def points(o, data=None):
    c = np.empty(len(o.data.vertices) * 3)
    (data or o.data.vertices).foreach_get('co', c)
    M = np.array(o.matrix_world)
    return c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
def write(o, q, data=None):
    M = np.array(o.matrix_world)
    (data or o.data.vertices).foreach_set('co', ((q - M[:3, 3]) @ np.linalg.inv(M[:3, :3]).T).ravel())
def layer(o, key):
    # 某种材质用到的顶点，和它们的贴图坐标
    uv = {}
    for f in o.data.polygons:
        if key in o.data.materials[f.material_index].name:
            for l in f.loop_indices: uv.setdefault(o.data.loops[l].vertex_index, tuple(o.data.uv_layers[0].data[l].uv))
    return np.array(list(uv)), np.array(list(uv.values()))

# 脸型往参照的那张脸上靠：皮肤、眼白、嘴两边顶点一一对应，直接揉；瞳孔、眉毛、眼线跟着旁边的皮肤走
def rejuvenate(path, amount=.96):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    fresh = [o for o in bpy.data.objects if o not in old]
    ref = {o.name.split('.')[0]: o for o in fresh if o.type == 'MESH'}
    head = lambda r: np.array(r.matrix_world @ r.data.bones['J_Bip_C_Head'].head_local)
    here, there = head(rig), head(next(o for o in fresh if o.type == 'ARMATURE'))
    fade = lambda z: (amount * step(-.075, -.03, z - here[2]))[:, None]
    face, girl = parts['Face'], ref['Face']
    keys = [k.name for k in face.data.shape_keys.key_blocks]
    mine = {k: points(face, face.data.shape_keys.key_blocks[k].data) - here for k in keys}
    hers = {k: points(girl, girl.data.shape_keys.key_blocks[k].data) - there for k in keys}
    def pair(a, b, key, p, q):
        i, u = layer(a, key)
        j, v = layer(b, key)
        t = KDTree(len(j))
        for n in range(len(j)): t.insert((v[n][0] + q[j[n]][0] * .2, v[n][1], q[j[n]][1] * .2), n)
        t.balance()
        return i, j[[t.find((u[n][0] + p[i[n]][0] * .2, u[n][1], p[i[n]][1] * .2))[1] for n in range(len(i))]]
    base = mine['Basis'].copy()
    move = {k: np.zeros_like(base) for k in keys}
    done = np.zeros(len(base), bool)
    for key in ('Face_00_SKIN', 'EyeWhite', 'FaceMouth'):
        i, j = pair(face, girl, key, base, hers['Basis'])
        for k in keys: move[k][i] = hers[k][j] - mine[k][i]
        done[i] = True
    near = KDTree(int(done.sum()))
    mouth = set(layer(face, 'FaceMouth')[0].tolist())
    for n in np.nonzero(done)[0]:
        if n not in mouth: near.insert(base[n], int(n))
    near.balance()
    def drag(p):
        got = near.find_n(p, 8)
        w = np.array([1 / (d + .002) ** 2 for _, _, d in got])
        return [n for _, n, _ in got], w / w.sum()
    for n in np.nonzero(~done)[0]:
        i, w = drag(base[n])
        for k in keys: move[k][n] = w @ move[k][i]
    f = fade(base[:, 2] + here[2])
    for k in keys: write(face, mine[k] + move[k] * f + here, face.data.shape_keys.key_blocks[k].data)
    write(face, mine['Basis'] + move['Basis'] * f + here)
    # 后脑、耳后和脖子是身体那块网格的，用同样的办法接上
    p = points(body) - here
    q = points(ref['Body']) - there
    d = np.zeros_like(p)
    i, j = pair(body, ref['Body'], 'Body_00_SKIN', p, q)
    d[i] = q[j] - p[i]
    for n in layer(body, 'HairBack')[0]:
        i, w = drag(p[n])
        d[n] = w @ move['Basis'][i]
    write(body, p + d * fade(p[:, 2] + here[2]) + here)
    for o in fresh: bpy.data.objects.remove(o)
    print('脸型调整，最多挪了', round(float(np.abs(move['Basis'] * f).max()), 4))
if young: rejuvenate(young)

# 短碎发：从后脑的发旋往四面长，一绺一绺扁扁的、收尖，前面垂成刘海，发梢往外翘一点
def crop():
    rng = np.random.default_rng(11)
    solid = []
    for o in (body, parts['Face']):
        q = points(o)
        for f in o.data.polygons:
            name = o.data.materials[f.material_index].name
            if 'HairBack' in name or 'Face_00_SKIN' in name and np.abs(q[list(f.vertices), 0]).max() < .088: solid.append([Vector(q[v]) for v in f.vertices])
    tree = BVHTree.FromPolygons([v for f in solid for v in f], [tuple(range(3 * i, 3 * i + 3)) for i in range(len(solid))])
    top = max(v.z for f in solid for v in f)
    C = Vector((0, .032, top - .108))
    pole = Vector((.10, .62, 1)).normalized()
    fore = (Vector((0, -1, 0)) - pole * pole.dot(Vector((0, -1, 0)))).normalized()
    side = pole.cross(fore)
    def skin(theta, phi):
        d = pole * math.cos(theta) + (fore * math.cos(phi) + side * math.sin(phi)) * math.sin(theta)
        e = 1 / math.sqrt((d.x / .097) ** 2 + (d.y / .112) ** 2 + (d.z / .108) ** 2)
        hit = tree.ray_cast(C + d * .4, -d)[0]
        return C + d * (max(e, (hit - C).length) if hit else e), d
    verts, faces, uvs = [], [], []
    def lock(phi, start, tip, wide, lift, flick, sway):
        # 从 start 顺着头皮往下，直到高度落到 tip
        end = start + .15
        while end < 2.9 and skin(end, phi + sway)[0].z > tip: end += .02
        n = 8
        line = []
        for k in range(n + 1):
            t = k / n
            p, d = skin(start + (end - start) * t, phi + sway * t * t)
            line.append((p + d * (.004 + lift * math.sin(math.pi * min(1, .18 + t * .82)) ** .8 + flick * t ** 3), d))
        first = len(verts)
        for k, (p, d) in enumerate(line):
            t = k / n
            along = (line[min(n, k + 1)][0] - line[max(0, k - 1)][0]).normalized()
            across = along.cross(d).normalized()
            out = across.cross(along).normalized()
            w = wide * (.55 + .45 * math.sin(math.pi * min(1, t * 1.25 + .12) * .5)) * (1 - max(0, (t - .45) / .55) ** 1.7)
            for x, h, u in ((-1, -.10, 0), (0, .42, .5), (1, -.10, 1), (0, -.30, .5)):
                verts.append(p + across * w * x + out * w * h)
                uvs.append((u, 1 - t))
        for k in range(n):
            for m in range(4):
                a, b = first + k * 4 + m, first + k * 4 + (m + 1) % 4
                faces.append((a, b, b + 4, a + 4))
    def low(phi):
        # 剪到哪儿：额头到眉毛上面，鬓角短，后面到发际
        x = abs((phi + math.pi) % (2 * math.pi) - math.pi)
        return top - float(np.interp(x, [0, .5, .95, 1.35, 1.8, 2.4, 3.15], [.121, .124, .142, .158, .152, .198, .208]))
    for ring, (count, start, short, wide, lift, flick) in enumerate([
            (23, .75, 0, .0225, .008, .006), (20, .42, .012, .0240, .015, .012),
            (16, .16, .040, .0245, .021, .016), (10, .03, .075, .0220, .025, .020)]):
        for i in range(count):
            phi = (i + .5 * (ring % 2) + rng.uniform(-.22, .22)) * 2 * math.pi / count
            front = max(0, math.cos(phi)) ** 2
            lock(phi, start * rng.uniform(.8, 1.2), low(phi) + short + rng.uniform(-.008, .018), wide * rng.uniform(.82, 1.18),
                 lift * rng.uniform(.8, 1.2), flick * rng.uniform(.3, 1.5) * (1 - .55 * front), rng.uniform(-.12, .12) + .20 * front)
    mesh = bpy.data.meshes.new('Hair')
    mesh.from_pydata(verts, [], faces)
    layer_uv = mesh.uv_layers.new(name='UVMap')
    for l in mesh.loops: layer_uv.data[l.index].uv = uvs[l.vertex_index]
    for f in mesh.polygons: f.use_smooth = True
    o = bpy.data.objects.new('Hair', mesh)
    bpy.context.scene.collection.objects.link(o)
    o.parent = rig
    o.vertex_groups.new(name='J_Bip_C_Head').add(range(len(verts)), 1, 'REPLACE')
    o.modifiers.new('骨架', 'ARMATURE').object = rig
    # 贴图：几道深浅发丝，发根暗、发梢亮一点
    S = 256
    y, x = np.mgrid[0:S, 0:S] / (S - 1)
    g = .36 + .05 * (1 - y) - .06 * step(.86, 1, y)
    g = g + .018 * np.sin(x * 37 + np.sin(y * 5) * .8) + .012 * np.sin(x * 83 + 1) - .05 * step(.34, .5, np.abs(x - .5))
    a = np.ones((S, S, 4), np.float32)
    a[..., :3] = g[..., None] * np.array([1.24, .92, .80])
    im = bpy.data.images.new('发丝', S, S)
    im.pixels.foreach_set(np.clip(a, 0, 1).ravel())
    im.update()
    im.pack()
    m = bpy.data.materials.new('N00_000_Hair_00_HAIR')
    m.use_nodes = True
    t = m.node_tree.nodes.new('ShaderNodeTexImage')
    t.image = im
    m.node_tree.links.new(t.outputs[0], next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'])
    mesh.materials.append(m)
    print('短碎发', len(verts), '点', tris(o), '面')
    # 高光：头顶一圈，边缘参差
    band = .30 + .05 * np.sin(x * 9 + 1) + .03 * np.sin(x * 23)
    glow = step(.075, .035, np.abs((1 - y) - band)) * step(.5, .3, np.abs(x - .5))
    a[..., :3] = glow[..., None] * .8
    s = bpy.data.images.new('高光', S, S)
    s.pixels.foreach_set(a.ravel())
    s.filepath_raw = os.path.splitext(os.path.abspath(out))[0] + '_高光.png'
    s.file_format = 'PNG'
    s.save()
    bpy.data.images.remove(s)
    return o
own = 'Hair' in parts  # 底模自己带头发
if not own: parts['Hair'] = crop()

# 刘海正中那绺收短，别压到两眼中间
hair = parts['Hair']
if own:
    p = points(hair)
    short = (1 - step(.030, .062, np.abs(p[:, 0]))) * step(-.035, -.06, p[:, 1])
    p[:, 2] += np.maximum(0, 1.505 - p[:, 2]) * .36 * short
    write(hair, p)
before = tris(hair)
if ratio < 1:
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
if own:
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
if not own:
    # 男生底模的高光片只有几个小点大，画不下，直接画进瞳孔里
    k = np.asarray(glow[..., 3:4])
    new[..., :3] = new[..., :3] * (1 - k) + k
    glow[..., 3] = 0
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
