# 画城市的家里的布料、书脊、钟面这些花样：生成 资源/贴图/家贴画.png 和 工具/数据/家贴画.json（每幅在图里的位置）。
#   python 工具/家贴画.py        （需要 Pillow）
# 图是照 参考图片/城市的家 里的照片重新画的，没有用照片本身。改完要重跑 工具/城市的家.gd。
import json, math, os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE, PAD = 2048, 6
sheet = Image.new("RGBA", (SIZE, SIZE), (200, 200, 200, 255))
where = {}
random.seed(13)


def font(n):
    return ImageFont.truetype("C:/Windows/Fonts/msyhbd.ttc", n)


def put(name, im):
    where[name] = im.convert("RGBA")


def pack():
    """从高到矮一排排往下放；边上多描几像素，缩小时不串色"""
    x = y = row = 0
    for name in sorted(where, key=lambda n: -where[n].size[1]):
        im = where[name]
        w, h = im.size
        if x + w + PAD * 2 > SIZE:
            x, y, row = 0, y + row, 0
        assert y + h + PAD * 2 <= SIZE, name
        sheet.paste(im.resize((w + PAD * 2, h + PAD * 2)), (x, y))
        sheet.paste(im, (x + PAD, y + PAD))
        where[name] = [x + PAD, y + PAD, w, h]
        x += w + PAD * 2
        row = max(row, h + PAD * 2)
    return y + row


def new(w, h, c):
    im = Image.new("RGBA", (w, h), c)
    return im, ImageDraw.Draw(im)


def weave(im, k=6):
    """布纹：细小的明暗"""
    n = Image.effect_noise(im.size, k * 4).convert("L")
    px = Image.merge("RGB", (n, n, n))
    base = im.convert("RGB")
    out = Image.blend(base, px, 0.05)
    out = out.convert("RGBA")
    out.putalpha(im.getchannel("A"))
    return out


def tree(d, x, y, h, c, w=2, depth=5, a=-math.pi / 2):
    if depth == 0:
        d.ellipse([x - 2.4, y - 2.4, x + 2.4, y + 2.4], fill=c)
        return
    x2, y2 = x + math.cos(a) * h, y + math.sin(a) * h
    d.line([x, y, x2, y2], fill=c, width=max(1, int(w)))
    for da in (-0.5, 0.06, 0.52):
        tree(d, x2, y2, h * 0.66, c, w * 0.7, depth - 1, a + da + random.uniform(-.1, .1))


def flower(d, x, y, r, petals, c, core):
    for i in range(petals):
        a = i / petals * math.tau
        px, py = x + math.cos(a) * r * .55, y + math.sin(a) * r * .55
        d.ellipse([px - r * .42, py - r * .42, px + r * .42, py + r * .42], fill=c)
    d.ellipse([x - r * .28, y - r * .28, x + r * .28, y + r * .28], fill=core)


# 客厅窗帘：上面一道灰，下面灰、橙、白，白条上画着树
im, d = new(640, 620, "#85888f")
x = 0
for w, c in [(62, "t"), (58, "#83868e"), (62, "#d4672a"), (92, "t"), (70, "#83868e"), (64, "#d4672a"), (98, "t"), (86, "#83868e"), (48, "#d4672a")]:
    if c == "t":
        d.rectangle([x, 178, x + w, 620], fill="#e9e8e4")
        for ty in (330, 600):
            tree(d, x + w * .5, ty, 34, "#5f554b", 3.4, 4)
            tree(d, x + w * .26, ty + 4, 17, "#8a7c6c", 2, 4)
            tree(d, x + w * .78, ty + 6, 19, "#8a7c6c", 2, 4)
            d.line([x + 6, ty + 6, x + w - 6, ty + 6], fill="#8a7c6c")
    else:
        d.rectangle([x, 178, x + w, 620], fill=c)
    x += w
d.line([0, 178, 640, 178], fill="#5d6068", width=3)
put("living_curtain", weave(im))

# 卧室窗帘：灰紫底，银色的蒲公英和圆树
im, d = new(640, 620, "#686a80")
for row in (250, 560):
    for i in range(17):
        x = i * 40 + random.randint(-9, 9)
        if i % 3 == 0:
            y = row - random.randint(20, 60)
            d.line([x, y, x, row + 46], fill="#b9bbc8", width=2)
            for k in range(19):
                a = math.pi + k / 18 * math.pi
                r = random.randint(20, 32)
                d.line([x, y, x + math.cos(a) * r, y + math.sin(a) * r], fill="#c9cbd6", width=2)
                d.ellipse([x + math.cos(a) * r - 3, y + math.sin(a) * r - 3, x + math.cos(a) * r + 3, y + math.sin(a) * r + 3], fill="#d5d7e0")
        else:
            r = random.randint(9, 20)
            y = row + random.randint(0, 34)
            d.ellipse([x - r, y - r * 1.15, x + r, y + r * 1.15], fill=random.choice(["#a9abba", "#9496a8", "#b9bbc8"]))
            d.line([x, y, x, y + r + 16], fill="#a9abba", width=2)
put("bed_curtain", weave(im))

# 桌布：奶油底，橙子、猕猴桃、青柠、团花
im, d = new(512, 512, "#ece6d6")
for i in range(9):
    for j in range(9):
        d.text((i * 58 + (j % 2) * 28, j * 58), "+", fill="#d9cdb2", font=font(20))
for i in range(26):
    x, y = random.randint(20, 490), random.randint(20, 490)
    k = i % 4
    if k == 0:
        for q in ((0, 0), (24, 6)):
            d.ellipse([x + q[0] - 17, y + q[1] - 17, x + q[0] + 17, y + q[1] + 17], fill="#df7a2b")
        d.ellipse([x + 12, y - 6, x + 36, y + 18], fill="#f0a862")
    elif k == 1:
        d.ellipse([x - 20, y - 15, x + 20, y + 15], fill="#8a7a35")
        d.ellipse([x - 16, y - 11, x + 16, y + 11], fill="#a3b848")
        d.ellipse([x - 5, y - 4, x + 5, y + 4], fill="#eef0cf")
    elif k == 2:
        d.ellipse([x - 16, y - 13, x + 16, y + 13], fill="#d8c53f")
        d.ellipse([x - 7, y - 6, x + 7, y + 6], fill="#f3eab0")
    else:
        for r in range(26, 4, -5):
            d.ellipse([x - r, y - r, x + r, y + r], outline="#b9b5a8", width=2)
put("tablecloth", weave(im))

# 椅垫：灰底上一朵大花
im, d = new(360, 360, "#6c6d80")
for a0, r, c, w in ((0, 150, "#7b3f94", 34), (.39, 128, "#efd9a0", 26), (0, 108, "#4b59a8", 26), (.39, 92, "#8fc6dd", 22), (0, 66, "#a2527f", 18), (.39, 50, "#e8c98a", 14)):
    for i in range(8):
        a = a0 + i / 8 * math.tau
        tip = (180 + math.cos(a) * r, 180 + math.sin(a) * r)
        n = (-math.sin(a) * w, math.cos(a) * w)
        mid = (180 + math.cos(a) * r * .55, 180 + math.sin(a) * r * .55)
        d.polygon([(180, 180), (mid[0] + n[0], mid[1] + n[1]), tip, (mid[0] - n[0], mid[1] - n[1])], fill=c, outline="#3b3350")
d.ellipse([146, 146, 214, 214], fill="#a56a22")
d.ellipse([160, 160, 200, 200], fill="#5d2f1a")
d.rectangle([5, 5, 354, 354], outline="#c2a14a", width=8)
put("cushion", weave(im))

# 椅套：米色菱格，藕荷色的缠枝花
im, d = new(300, 300, "#cfbda6")
for i in range(-300, 600, 18):
    d.line([i, 0, i + 300, 300], fill="#b9a58c", width=2)
    d.line([i + 300, 0, i, 300], fill="#b9a58c", width=2)
for i in range(70):
    a, r = random.uniform(0, math.tau), random.uniform(0, 1) ** .7 * 92
    x, y = 150 + math.cos(a) * r, 150 + math.sin(a) * r * .9
    flower(d, x, y, random.randint(7, 14), 5, random.choice(["#95707c", "#a88490", "#83616f"]), "#cdb5ab")
put("chair", weave(im))

# 床头的墙围：白底撒着星星
im, d = new(512, 300, "#e9e8e2")
for i in range(60):
    x, y, r = random.randint(10, 500), random.randint(10, 290), random.choice([5, 6, 11])
    pts = [(x + math.cos(-math.pi / 2 + k * math.pi / 5) * (r if k % 2 == 0 else r * .42), y + math.sin(-math.pi / 2 + k * math.pi / 5) * (r if k % 2 == 0 else r * .42)) for k in range(10)]
    if r == 11:
        d.line(pts + [pts[0]], fill="#4c4a48", width=2)
    else:
        d.polygon(pts, fill=random.choice(["#b98d2e", "#6d6a66", "#c79f45"]))
d.line([0, 150, 512, 150], fill="#dad9d3", width=2)
put("stars", im)

# 格子床单
im, d = new(256, 256, "#55504f")
for i in range(0, 256, 32):
    d.line([i, 0, i, 256], fill="#8e8987" if i % 64 else "#cfcac6", width=3)
    d.line([0, i, 256, i], fill="#8e8987" if i % 64 else "#cfcac6", width=3)
put("plaid", weave(im))

# 小被子：白底彩色小帽子
im, d = new(256, 256, "#ebe5d8")
for j in range(7):
    for i in range(7):
        x, y = i * 38 + (j % 2) * 19, j * 38 + 8
        c = random.choice(["#c8452f", "#e0a52c", "#3a6aa8", "#7b4a8e", "#4d9a8a"])
        d.pieslice([x, y, x + 25, y + 27], 180, 360, fill=c)
        d.rectangle([x, y + 13, x + 25, y + 18], fill=random.choice(["#e0a52c", "#33519a", "#b8402c"]))
put("hats", weave(im))


def leaves(w, h, bg, stripes, cs):
    im, d = new(w, h, bg)
    for i, c in enumerate(stripes):
        d.rectangle([i * w / len(stripes), 0, (i + 1) * w / len(stripes), h], fill=c)
    n = max(4, w // 44)
    for j in range(h // 38 + 1):
        for i in range(n):
            x, y = (i + .5) * w / n, j * 38 + (i % 2) * 12 + 10
            c = cs[(i + j) % len(cs)]
            d.polygon([(x, y - 13), (x + 13, y), (x + 8, y + 12), (x, y + 16), (x - 8, y + 12), (x - 13, y)], fill=c)
            d.line([x, y - 10, x, y + 20], fill="#f1eef4", width=2)
            for q in (-4, 3):
                d.line([x, y + q + 5, x + 7, y + q - 2], fill="#f1eef4")
                d.line([x, y + q + 5, x - 7, y + q - 2], fill="#f1eef4")
    d.rectangle([4, 4, w - 5, h - 5], outline="#7f79ab", width=6)
    return weave(im)


put("pillow_pink", leaves(256, 256, "#ebe7ee", ["#ebe7ee", "#e4a6c4", "#ebe7ee", "#e4a6c4", "#ebe7ee"], ["#43478f", "#8b86bb"]))
put("pillow_blue", leaves(256, 160, "#4d4f9b", ["#4d4f9b"], ["#d5b3d2", "#e8e2f0", "#a69fd0"]))
im, d = new(256, 200, "#e7e4ec")
for i, c in enumerate(["#e77fa5", "#f0b45c", "#ece075", "#8ccf9d", "#7aa8dd", "#a98ad0"]):
    d.arc([20 + i * 9, 60 + i * 9, 236 - i * 9, 260 - i * 9], 180, 360, fill=c, width=9)
d.ellipse([100, 120, 156, 160], fill="#6f6fc0")
for x in (40, 214):
    flower(d, x, 34, 17, 6, "#5d62b6", "#f0d070")
put("pillow_rainbow", weave(im))
im, d = new(200, 200, "#ebe6d4")
for p in ((60, 60), (150, 70), (90, 150), (170, 165), (20, 140)):
    flower(d, p[0], p[1], 44, 4, "#6d8f35", "#ebe6d4")
    flower(d, p[0], p[1], 28, 4, "#3c5a24", "#e8d28a")
put("pillow_green", weave(im))

# 电视上搭的蕾丝帘头，和下面的纱
im, d = new(512, 110, "#4c4a4e")
for i in range(8):
    x = 32 + i * 64
    d.polygon([(x - 34, 108), (x, 30), (x + 34, 108)], fill="#b5a68a")
    d.polygon([(x - 20, 108), (x, 56), (x + 20, 108)], fill="#7d705c")
    flower(d, x + 32, 56, 15, 6, "#cf6f9c", "#f2d6a0")
    d.ellipse([x + 16, 70, x + 30, 80], fill="#5f7a46")
d.rectangle([0, 0, 512, 14], fill="#c6b999")
for i in range(0, 512, 16):
    d.ellipse([i, 4, i + 15, 22], fill="#d4c8aa")
put("lace", weave(im))
im, d = new(512, 160, "#a89c86")
for i in range(0, 512, 7):
    c = random.randint(-16, 16)
    d.rectangle([i, 0, i + 6, 160], fill=(168 + c, 156 + c, 134 + c, 255))
put("gauze", weave(im))

# 花边
im, d = new(256, 64, (0, 0, 0, 0))
d.rectangle([0, 0, 256, 34], fill="#b79cc0")
for i in range(0, 256, 32):
    d.ellipse([i, 18, i + 31, 62], fill="#b79cc0")
    d.ellipse([i + 9, 32, i + 22, 48], fill="#ded0e0")
put("frill", im)
im, d = new(256, 64, (0, 0, 0, 0))
d.rectangle([0, 0, 256, 34], fill="#c3bcae")
for i in range(0, 256, 32):
    d.ellipse([i, 18, i + 31, 62], fill="#c3bcae")
    d.ellipse([i + 9, 30, i + 22, 46], fill="#8f897d")
put("frill_grey", im)
im, d = new(512, 64, "#4f9c8e")
for i in range(9):
    d.pieslice([i * 58, 6, i * 58 + 70, 110], 180, 360, fill=["#d2582f", "#7d4d8f", "#d8c24c", "#24365e", "#e07b3c"][i % 5])
put("sheet_edge", weave(im))

# 钟面：指针是模型，会跟着时辰走
im, d = new(256, 256, "#e9ebe4")
for i in range(60):
    a = i / 60 * math.tau
    r = 104 if i % 5 else 98
    d.line([128 + math.cos(a) * r, 128 + math.sin(a) * r, 128 + math.cos(a) * 112, 128 + math.sin(a) * 112], fill="#33322f", width=2 if i % 5 else 5)
for i in range(1, 13):
    a = i / 12 * math.tau - math.pi / 2
    d.text((128 + math.cos(a) * 80, 128 + math.sin(a) * 80), str(i), fill="#1f1e1c", font=font(30), anchor="mm")
d.rectangle([100, 164, 156, 186], fill="#93a08a", outline="#4b4b48")
put("clock", im)

# 冰箱门上的粉花，冷柜上的橙色图案
im, d = new(256, 512, "#b9bbbf")
for x, y, r, n in ((150, 190, 92, 6), (60, 350, 52, 5), (40, 470, 60, 6)):
    for i in range(n):
        a = i / n * math.tau + .4
        px, py = x + math.cos(a) * r * .5, y + math.sin(a) * r * .5
        pet = Image.new("RGBA", im.size, (0, 0, 0, 0))
        pd = ImageDraw.Draw(pet)
        pd.ellipse([px - r * .55, py - r * .27, px + r * .55, py + r * .27], fill=(208, 120, 160, 130))
        im = Image.alpha_composite(im, pet.rotate(-math.degrees(a), center=(px, py)))
put("fridge", im.filter(ImageFilter.GaussianBlur(1.2)))
im, d = new(256, 256, "#d9dbde")
d.ellipse([22, 14, 232, 244], fill="#d3cdc8")
for j in range(6):
    y = 44 + j * 34
    d.line([52, y, 204, y], fill="#b4703c", width=3)
    d.arc([190 if j % 2 == 0 else 36, y, 222 if j % 2 == 0 else 68, y + 34], 270 if j % 2 == 0 else 90, 90 if j % 2 == 0 else 270, fill="#b4703c", width=3)
    for i in range(4):
        x = 64 + i * 36 + random.randint(-5, 5)
        d.rounded_rectangle([x, y - 16, x + 18, y - 3], 4, outline="#b4703c", width=3)
put("freezer", im)

# 能效标
im, d = new(72, 108, "#e8eef2")
d.rectangle([0, 0, 72, 26], fill="#2f7db8")
for i, c in enumerate(["#3a9c48", "#8cc04a", "#e8d23c", "#e8973a", "#d4452f"]):
    d.rectangle([8, 34 + i * 10, 24 + i * 7, 41 + i * 10], fill=c)
d.rectangle([0, 92, 72, 108], fill="#2f7db8")
put("energy", im)

# 热水器
im, d = new(384, 200, "#dcd3dd")
for x, y, r in ((62, 72, 30), (200, 100, 14)):
    for i in range(28):
        a = i / 28 * math.tau
        d.line([x, y, x + math.cos(a) * r, y + math.sin(a) * r], fill="#77727c", width=2)
        d.ellipse([x + math.cos(a) * r - 3, y + math.sin(a) * r - 3, x + math.cos(a) * r + 3, y + math.sin(a) * r + 3], fill="#77727c")
d.text((104, 62), "安全·节能", fill="#6c6772", font=font(24))
d.text((70, 148), "40L", fill="#b04c9a", font=font(24))
d.rounded_rectangle([236, 24, 372, 92], 10, fill="#14161a")
d.text((282, 58), "55", fill="#f1f6ff", font=font(40), anchor="mm")
d.ellipse([326, 36, 364, 74], fill="#2c2f35", outline="#8a8f96", width=3)
put("heater", im)

# 书脊三排、杂志、笔记本屏幕、报纸
for name, seed, cols in (("books_a", 1, ["#b8352c", "#1e6a5c", "#e8e2d6", "#2c5fa0", "#1f2a44", "#d9a03a", "#e6e1da", "#3f8a68"]),
                         ("books_b", 2, ["#d98aa8", "#ece8e0", "#e2c548", "#7a5fa5", "#cf4d5e", "#f0ece4", "#86b8d8", "#e59bb5"]),
                         ("books_c", 3, ["#dfe3e2", "#cfd8d6", "#e9e6df", "#d8dfe8", "#bfcac9", "#efece6"])):
    random.seed(seed)
    im, d = new(400, 200, "#3b362f")
    x = 0
    while x < 400:
        w = random.randint(14, 30)
        top = random.randint(0, 46)
        c = random.choice(cols)
        d.rectangle([x, top, x + w - 2, 200], fill=c)
        dark = "#f4f0e6" if sum(int(c[i:i + 2], 16) for i in (1, 3, 5)) < 380 else "#4a4640"
        for k in range(random.randint(3, 6)):
            y = top + 22 + k * 17
            d.rectangle([x + w * .32, y, x + w * .62, y + 11], fill=dark)
        d.rectangle([x, 186, x + w - 2, 190], fill=dark)
        x += w
    put(name, im)
random.seed(5)
im, d = new(320, 200, "#f0f1f2")
d.rectangle([0, 0, 320, 12], fill="#dfe3e8")
d.rectangle([0, 12, 64, 190], fill="#e4e7ea")
d.rectangle([0, 190, 320, 200], fill="#c9d4e2")
for j in range(9):
    d.rectangle([8, 22 + j * 16, 8 + random.randint(24, 48), 26 + j * 16], fill="#8d949c")
    d.rectangle([84, 26 + j * 17, 84 + random.randint(80, 210), 30 + j * 17], fill="#5c636b")
put("screen", im)
im, d = new(256, 180, "#d9d4c6")
for j in range(14):
    for i in range(3):
        d.rectangle([10 + i * 82, 34 + j * 10, 10 + i * 82 + random.randint(50, 74), 38 + j * 10], fill="#8a867c")
d.rectangle([10, 8, 180, 24], fill="#54504a")
put("paper", im)

# 花玻璃、相框里的风景、开关旁的贴花
im, d = new(128, 128, "#3b4a4a")
for i in range(0, 160, 32):
    for j in range(0, 160, 32):
        for q in ((-9, 0), (9, 0), (0, -9), (0, 9)):
            d.ellipse([i + q[0] - 8, j + q[1] - 8, i + q[0] + 8, j + q[1] + 8], fill="#526363")
put("frosted", im)
im, d = new(160, 120, "#9cc4dc")
d.polygon([(0, 80), (50, 34), (92, 74), (126, 46), (160, 78), (160, 120), (0, 120)], fill="#6f97a0")
d.rectangle([0, 84, 160, 120], fill="#5f9a4c")
for x in (26, 120, 140):
    d.ellipse([x - 11, 62, x + 11, 90], fill="#356b34")
put("photo", im)
im, d = new(128, 128, "#c6d6cd")
for p in ((22, 100, "#6d9f5a"), (100, 102, "#d38aa6"), (106, 24, "#e6c5cf"), (40, 112, "#8ab87a")):
    flower(d, p[0], p[1], 15, 5, p[2], "#e8e0b8")
d.rectangle([32, 32, 96, 96], fill="#f1f1ee", outline="#b9bcb9", width=2)
d.line([64, 34, 64, 94], fill="#b9bcb9", width=2)
put("switch", im)

# 楼里的字
def sign(name, w, h, bg, fg, text, n):
    im, d = new(w, h, bg)
    d.text((w / 2, h / 2), text, fill=fg, font=font(n), anchor="mm")
    put(name, im)


sign("exit", 256, 96, "#0d7a3c", "#f0fff4", "安全出口", 46)
sign("f13", 200, 200, "#8a6b48", "#f3ead8", "13", 120)
sign("f1", 200, 200, "#8a6b48", "#f3ead8", "1", 130)
sign("b13", 72, 72, "#c8ccd0", "#22262b", "13", 40)
sign("b1", 72, 72, "#c8ccd0", "#22262b", "1", 44)
sign("up", 72, 72, "#c8ccd0", "#22262b", "▲", 40)
sign("down", 72, 72, "#c8ccd0", "#22262b", "▼", 40)
im, d = new(320, 220, "#e8e6df")
d.rectangle([0, 0, 320, 40], fill="#9c2a22")
d.text((160, 20), "温馨提示", fill="#fbeedb", font=font(24), anchor="mm")
for i, s in enumerate(("乘坐电梯请勿倚靠轿门", "上下楼请照看好老人孩子", "楼道内请勿堆放杂物")):
    d.text((22, 62 + i * 46), s, fill="#3b3834", font=font(24))
put("notice", im)

used = pack()
sheet.save(os.path.join(ROOT, "资源", "贴图", "家贴画.png"), optimize=True)
with open(os.path.join(ROOT, "工具", "数据", "家贴画.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(where, f, ensure_ascii=False, indent="\t")
print(len(where), "幅，用到高度", used)
