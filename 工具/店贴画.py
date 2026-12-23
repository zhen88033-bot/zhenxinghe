# 画沿街店铺里的包装、菜单、海报、书脊、屏幕：生成 资源/贴图/店贴画.png 和 脚本/店贴画.gd（每幅在图里的位置）。
#   python 工具/店贴画.py        （需要 Pillow，十几秒）
# 牌子和书名都是编的。加一幅：写一个 put("名字", 图)，沿街陈设.gd 里用 label()、sticker()、goods() 按名字贴。
import math, os, random, re
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, PAD, K = 2048, 4096, 4, 2   # 先按两倍大画，再缩小
where = {}
fonts = {}
random.seed(29)
CREAM, INK = "#f1e8d4", "#263139"
F = {"b": "msyhbd.ttc", "k": "simkai.ttf", "x": "STXINGKA.TTF", "w": "STXINWEI.TTF", "h": "simhei.ttf"}


def font(n, f="b"):
    if (n, f) not in fonts:
        fonts[n, f] = ImageFont.truetype("C:/Windows/Fonts/" + F[f], max(4, int(n)))
    return fonts[n, f]


def rgb(c): return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
def mix(a, b, t): return "#%02x%02x%02x" % tuple(round(p + (q - p) * t) for p, q in zip(rgb(a), rgb(b)))
def dark(c, t=.3): return mix(c, "#000000", t)
def pale(c, t=.4): return mix(c, "#ffffff", t)
def lum(c): return sum(p * q for p, q in zip(rgb(c), (.3, .59, .11))) / 255
def on(c): return "#fffaf0" if lum(c) < .62 else INK


class Pic:
    def __init__(self, w, h, c):
        self.w, self.h = w, h
        self.im = Image.new("RGB", (w * K, h * K), c)
        self.d = ImageDraw.Draw(self.im)

    def box(self, x, y, w, h, c, r=0, line=None, lw=1):
        self.d.rounded_rectangle([x * K, y * K, (x + w) * K, (y + h) * K], r * K, fill=c, outline=line, width=int(lw * K))

    def dot(self, x, y, r, c, ry=None, line=None, lw=1):
        ry = r if ry is None else ry
        self.d.ellipse([(x - r) * K, (y - ry) * K, (x + r) * K, (y + ry) * K], fill=c, outline=line, width=int(lw * K))

    def poly(self, pts, c): self.d.polygon([(x * K, y * K) for x, y in pts], fill=c)
    def line(self, pts, c, w=1): self.d.line([(x * K, y * K) for x, y in pts], fill=c, width=max(1, int(w * K)), joint="curve")

    def text(self, x, y, t, n, c, f="b", a="mm", fit=0, edge=None):
        q = font(n * K, f)
        if fit:
            while n > 5 and self.d.textlength(t, font=q) > fit * K:
                n -= 1
                q = font(n * K, f)
        self.d.text((x * K, y * K), t, font=q, fill=c, anchor=a, stroke_width=int(1.6 * K) if edge else 0, stroke_fill=edge)

    def down(self, x, y, t, n, c, f="b", gap=1.1):
        for i, q in enumerate(t): self.text(x, y + i * n * gap, q, n, c, f)

    def fade(self, c0, c1, y0=0, y1=None):
        y1 = self.h if y1 is None else y1
        for y in range(int(y0 * K), int(y1 * K)):
            self.d.line([0, y, self.w * K, y], fill=mix(c0, c1, (y - y0 * K) / ((y1 - y0) * K)))

    def paste(self, im, x, y): self.im.paste(im.resize((im.width * K, im.height * K)), (int(x * K), int(y * K)))
    def done(self, name):
        where[name] = self.im.resize((self.w, self.h), Image.LANCZOS)
        return where[name]


def food(p, kind, x, y, r):
    """包装和海报上的一小幅吃食"""
    d = random.Random(kind + str(r))
    if kind == "碗":
        p.dot(x, y, r, "#f7f1e4", line="#3f6f8f", lw=r * .05); p.dot(x, y, r * .84, "#c9793c"); p.dot(x, y, r * .8, "#d58a48")
        for i in range(17):
            o = (i - 8) * r * .075
            p.line([(x + o + math.sin(i + j * .5) * r * .05, y + (j - 6) * r * .1) for j in range(13) if o * o + ((j - 6) * r * .1) ** 2 < (r * .72) ** 2] or [(x, y), (x, y)], "#f3dda0", r * .05)
        for i in range(6):
            a = i * 2.4; q = r * .4 * math.sqrt(i / 5)
            p.dot(x + math.cos(a) * q, y + math.sin(a) * q, r * .19, "#8a4a30", r * .12); p.dot(x + math.cos(a) * q, y + math.sin(a) * q - r * .02, r * .13, "#a8644a", r * .07)
        for i in range(26): p.dot(x + d.uniform(-.6, .6) * r, y + d.uniform(-.5, .5) * r, r * .04, d.choice(["#5f9a3c", "#7fb54c", "#c8321e"]))
    elif kind == "包子":
        for i in range(5):
            a = i * math.tau / 5
            bx, by = x + math.cos(a) * r * .55, y + math.sin(a) * r * .45
            p.dot(bx, by, r * .42, "#d8ccb0", r * .36); p.dot(bx, by - r * .03, r * .4, "#f7efdc", r * .33)
            for j in range(7): p.line([(bx, by - r * .08), (bx + math.cos(j * .9) * r * .2, by - r * .06 + math.sin(j * .9) * r * .16)], "#dccdaa", r * .03)
    elif kind == "肉":
        p.dot(x, y, r, "#f7f1e4", r * .72, line="#b9b0a0", lw=r * .03)
        for i in range(16):
            a = i * 2.4; q = r * .62 * math.sqrt(i / 16)
            p.dot(x + math.cos(a) * q, y + math.sin(a) * q * .7, r * .2, "#7a3a24", r * .1); p.dot(x + math.cos(a) * q, y + math.sin(a) * q * .7 - r * .02, r * .16, "#a8583a", r * .06)
        for i in range(24): p.dot(x + d.uniform(-.55, .55) * r, y + d.uniform(-.35, .35) * r, r * .035, d.choice(["#6fa044", "#e8c86a", "#c8321e"]))
    elif kind == "锅":
        p.dot(x, y, r, "#6f7b80"); p.dot(x, y, r * .92, "#c02a1a"); p.d.pieslice([(x - r * .92) * K, (y - r * .92) * K, (x + r * .92) * K, (y + r * .92) * K], 90, 270, fill="#efdcb0")
        p.line([(x, y - r * .92), (x + r * .16, y - r * .4), (x - r * .16, y + r * .4), (x, y + r * .92)], "#8a969b", r * .07)
        for i in range(40):
            a, q = d.uniform(0, 6.28), d.uniform(.2, .8) * r
            ex, ey = x + math.cos(a) * q, y + math.sin(a) * q
            p.dot(ex, ey, r * .06, d.choice(["#7a1408", "#e25a2a", "#f0a040"]) if ex > x else d.choice(["#d8402a", "#5f9a3c", "#c8a468"]), r * .04)
    elif kind == "杯":
        p.poly([(x - r * .42, y - r * .6), (x + r * .42, y - r * .6), (x + r * .3, y + r * .8), (x - r * .3, y + r * .8)], "#c89a6a")
        p.poly([(x - r * .42, y - r * .6), (x + r * .42, y - r * .6), (x + r * .39, y - r * .25), (x - r * .39, y - r * .25)], "#f5e8d2")
        for i in range(16): p.dot(x + d.uniform(-.26, .26) * r, y + d.uniform(.42, .72) * r, r * .06, "#33201a")
        p.dot(x, y - r * .6, r * .44, "#fbf6ea", r * .1); p.line([(x + r * .08, y - r * .6), (x + r * .22, y - r)], "#d8405a", r * .08)
    elif kind == "蛋糕":
        p.poly([(x - r * .8, y + r * .5), (x + r * .5, y + r * .7), (x + r * .8, y + r * .1), (x + r * .8, y - r * .4), (x - r * .8, y - r * .1)], "#f0d9b0")
        p.poly([(x - r * .8, y + r * .12), (x + r * .5, y + r * .3), (x + r * .5, y + r * .42), (x - r * .8, y + r * .24)], "#c0485a")
        p.poly([(x - r * .8, y - r * .1), (x + r * .5, y + r * .05), (x + r * .8, y - r * .4), (x - r * .3, y - r * .45)], "#fffaf0"); p.dot(x, y - r * .35, r * .17, "#d0282a")
    elif kind == "果":
        for i, c in enumerate(["#d03a2a", "#f09a2a", "#a8c83c"]):
            q = x + (i - 1) * r * .62
            p.dot(q, y + (i % 2) * r * .18, r * .44, dark(c, .15)); p.dot(q - r * .04, y + (i % 2) * r * .18 - r * .04, r * .38, c); p.dot(q - r * .14, y + (i % 2) * r * .18 - r * .18, r * .09, pale(c, .6))
    elif kind == "片":
        for i in range(9):
            a = i * 2.4; q = r * .6 * math.sqrt(i / 9)
            ex, ey = x + math.cos(a) * q, y + math.sin(a) * q
            p.dot(ex, ey, r * .34, "#c98a2a", r * .27); p.dot(ex, ey - r * .03, r * .31, "#f2c552", r * .23)
    elif kind == "饼":
        for i in range(4):
            ex, ey = x + (i % 2 - .5) * r * .8, y + (i // 2 - .5) * r * .75
            p.dot(ex, ey, r * .43, "#a8682a"); p.dot(ex, ey - r * .03, r * .4, "#dca050")
            for j in range(7): p.dot(ex + math.cos(j * 2.4) * r * .22, ey + math.sin(j * 2.4) * r * .22, r * .045, "#5a3318")
    elif kind == "粒":
        for i in range(30):
            a = i * 2.4; q = r * .8 * math.sqrt(i / 30)
            p.dot(x + math.cos(a) * q, y + math.sin(a) * q * .8, r * .13, d.choice(["#a86a34", "#c98a4a", "#8a5226"]), r * .09)
    elif kind == "叶":
        for i in range(7):
            a = -math.pi / 2 + (i - 3) * .42
            tx, ty = x + math.cos(a) * r, y + r * .5 + math.sin(a) * r * 1.2
            nx, ny = -math.sin(a) * r * .16, math.cos(a) * r * .16
            mx, my = (x + tx) / 2, (y + r * .5 + ty) / 2
            p.poly([(x, y + r * .5), (mx + nx, my + ny), (tx, ty), (mx - nx, my - ny)], ["#5a8a3c", "#7aa84c"][i % 2])
    elif kind == "奶":
        p.dot(x, y + r * .4, r * .9, "#ffffff", r * .3); p.poly([(x - r * .16, y + r * .4), (x + r * .16, y + r * .4), (x + r * .07, y - r * .7), (x - r * .07, y - r * .7)], "#ffffff")
        for i in range(5): p.dot(x + math.cos(i * 1.3 + 3.4) * r * .7, y - r * .1 - abs(math.sin(i * 1.3)) * r * .4, r * .09, "#ffffff")
    elif kind in ("猫", "狗"):
        c = "#d9904a" if kind == "猫" else "#b98a5a"
        if kind == "猫":
            for k in (-1, 1): p.poly([(x + k * r * .7, y - r * .9), (x + k * r * .16, y - r * .5), (x + k * r * .72, y - r * .1)], c)
        else:
            for k in (-1, 1): p.dot(x + k * r * .72, y - r * .05, r * .24, dark(c, .35), r * .5)
        p.dot(x, y, r * .74, c, r * .66); p.dot(x, y + r * .26, r * .36, "#fbf3e2", r * .27)
        for k in (-1, 1): p.dot(x + k * r * .28, y - r * .08, r * .1, INK); p.dot(x + k * r * .25, y - r * .12, r * .03, "#ffffff")
        p.dot(x, y + r * .14, r * .1, "#7a3a34", r * .07)
        p.line([(x - r * .16, y + r * .3), (x, y + r * .22), (x + r * .16, y + r * .3)], INK, r * .04)


def seal(p, x, y, w, c="#ffffff"):
    for i in range(int(w // 3)): p.d.rectangle([(x + i * 3) * K, y * K, (x + i * 3 + 1 + i * 7 % 2 * .6) * K, (y + 9) * K], fill=c)


def front(name, w, h, c, title, sub, art, second=None):
    p = Pic(w, h, c)
    second = second or pale(c, .75)
    p.fade(pale(c, .1), dark(c, .12))
    p.dot(w * .5, h * .78, w * .66, second, h * .31)
    p.box(0, h - 14, w, 14, dark(c, .3))
    food(p, art, w * .5, h * .69, min(w, h) * .27)
    t = on(c)
    p.text(w * .5, h * .11, "枕河食品" if art not in ("猫", "狗") else "毛孩子", h * .055, t)
    p.text(w * .5, h * .27, title, h * .17, t, "b", fit=w * .88, edge=dark(c, .45) if t != INK else None)
    p.text(w * .5, h * .4, sub, h * .062, t, fit=w * .9)
    p.text(w * .5, h - 7, "净含量 %d克" % random.choice([80, 120, 200, 350, 500]), 8, "#ffffff")
    p.done(name)


def band(name, w, h, c, title, sub, art=None, second=None):
    """绕在罐子、瓶子上的一圈：同一幅画两遍，转到哪边都有正面"""
    p = Pic(w, h, c)
    second = second or pale(c, .8)
    for k in range(2):
        o = w / 2 * k
        p.d.pieslice([(o + w * .02) * K, h * .42 * K, (o + w * .48) * K, h * 1.9 * K], 180, 360, fill=second)
        if art: food(p, art, o + w * .25, h * .79, h * .17)
        p.text(o + w * .25, h * .22, title, h * .27, on(c), fit=w * .4)
        p.text(o + w * .25, h * (.54 if art else .72), sub, h * .13, INK, fit=w * .36)
    p.box(0, 0, w, 2, pale(c, .5)); p.box(0, h - 3, w, 3, dark(c, .3))
    p.done(name)


# ── 吃喝 ──
for q in [("盒·麦香酥", "#c98a2c", "麦香酥", "早餐饼干", "饼"), ("盒·威化", "#b83a3a", "奶油威化", "一口酥脆", "蛋糕"), ("盒·燕麦", "#d9c08a", "燕麦片", "即冲即食", "粒"), ("盒·蛋黄派", "#e8b83a", "蛋黄派", "夹心蛋糕", "蛋糕"),
          ("盒·方便面", "#c8321e", "红烧牛肉面", "五连包", "碗"), ("盒·芝麻糊", "#3a3438", "黑芝麻糊", "九蒸九晒", "碗"), ("盒·果冻", "#4a9a5a", "果肉果冻", "什锦口味", "果"), ("盒·奶茶粉", "#8a5a3a", "咸奶茶", "草原风味", "杯")]:
    front(q[0], 124, 164, *q[1:])
for q in [("袋·薯片", "#e8b41e", "云朵薯片", "原味", "片"), ("袋·瓜子", "#9a3a24", "焦糖瓜子", "颗颗饱满", "粒"), ("袋·虾条", "#d8502a", "鲜虾条", "香脆", "片"), ("袋·锅巴", "#d9a441", "小米锅巴", "麻辣味", "片"),
          ("袋·奶糖", "#5a8fc0", "鲜奶糖", "奶香浓", "奶"), ("袋·牛肉干", "#6a2a1e", "风干牛肉", "草原味道", "肉"), ("袋·花生", "#b8402c", "五香花生", "下酒小食", "粒"), ("袋·奶豆腐", "#3f7fa8", "奶豆腐", "手工老味", "奶"),
          ("袋·猫粮", "#d8783a", "全价猫粮", "海鱼味", "猫"), ("袋·狗粮", "#4a7a4a", "成犬粮", "牛肉味", "狗"), ("袋·猫砂", "#7a9ab8", "豆腐猫砂", "少粉尘", "猫"), ("袋·冻干", "#a83a4a", "冻干鸡肉", "磨牙零食", "狗"), ("袋·小鱼干", "#5fa0b0", "小鱼干", "猫咪爱吃", "猫")]:
    front(q[0], 124, 172, *q[1:])
for q in [("罐·八宝粥", "#b8302c", "八宝粥", "桂圆莲子", "粒"), ("罐·黄桃", "#e8a02c", "黄桃罐头", "糖水", "果"), ("罐·啤酒", "#3a7a4a", "素塔啤酒", "清爽", None), ("罐·可乐", "#a82420", "冰河可乐", "碳酸饮料", None), ("罐·凉茶", "#c03020", "百草凉茶", "降火", "叶"),
          ("罐·核桃露", "#4a6ab0", "核桃露", "植物蛋白", "粒"), ("罐·奶粉", "#d8c89a", "全脂奶粉", "高钙", "奶"), ("罐·午餐肉", "#3a5a8a", "午餐肉", "即食", "肉")]:
    band(q[0], 232, 88, *q[1:])
for q in [("瓶·矿泉水", "#2f7fc0", "雪泉", "饮用天然水", None), ("瓶·绿茶", "#5a9a3c", "清晨绿茶", "低糖", "叶"), ("瓶·红茶", "#b85a1e", "冰红茶", "柠檬味", "叶"), ("瓶·橙汁", "#f0941e", "鲜橙多多", "果汁饮料", "果"), ("瓶·苏打", "#d8e4ea", "苏打水", "无糖", None),
          ("瓶·酱油", "#5a2a1a", "黄豆酱油", "酿造", None), ("瓶·陈醋", "#7a2420", "老陈醋", "三年", None), ("瓶·胡麻油", "#c8961e", "胡麻油", "压榨", "叶"),
          ("瓶·洗发", "#6a4a8a", "柔顺洗发露", "滋养", None), ("瓶·护发", "#c07a8a", "护发素", "修护", None), ("瓶·沐浴", "#4a9a9a", "沐浴露", "海盐", None), ("瓶·精油", "#c8a04a", "护发精油", "免洗", None)]:
    band(q[0], 232, 72, *q[1:])
for name, c, t in [("酒·枕河春", "#a8241c", "枕河春"), ("酒·云上", "#1f3f7a", "云上老酒"), ("酒·雪原", "#e6e2d6", "雪原特曲"), ("酒·北疆", "#c8a040", "北疆陈酿")]:
    p = Pic(84, 190, c)
    p.fade(pale(c, .12), dark(c, .2)); p.box(6, 6, 72, 178, None, 2, "#d9b86a", 1.4); p.box(24, 28, 36, 118, "#f4ead0" if lum(c) < .7 else "#a8241c", 2)
    p.down(42, 46, t, 25, "#5a1a10" if lum(c) < .7 else "#f4e0a0", "w"); p.text(42, 164, "42%vol 500ml", 8, on(c)); p.done(name)
for i, (c, t) in enumerate([("#b8241c", "红塔楼"), ("#e8dcc0", "月城"), ("#2f4f8a", "云杉"), ("#c8a24a", "金穗"), ("#f4f4f0", "白桦"), ("#3a6a4a", "草原")]):
    p = Pic(56, 90, c)
    p.box(0, 0, 56, 26, dark(c, .25) if lum(c) < .8 else "#b8241c"); p.text(28, 44, t, 16, on(c), "w", fit=50); p.box(0, 64, 56, 26, "#1e1e1e"); p.text(28, 77, "吸烟有害健康", 8, "#ffffff"); p.done("烟%d" % i)
# ── 药、文具、日用 ──
for name, c, t, s in [("药·感冒灵", "#2f8f5a", "感冒灵颗粒", "10克×9袋"), ("药·板蓝根", "#3a7ab0", "板蓝根颗粒", "清热"), ("药·布洛芬", "#c8402c", "布洛芬胶囊", "0.3克×20粒"), ("药·维C", "#f0a02c", "维生素C片", "100片"),
                      ("药·消食片", "#b8702a", "健胃消食片", "0.8克×32片"), ("药·创可贴", "#c0909a", "创可贴", "透气 100片"), ("药·润喉", "#4a9a8a", "润喉片", "薄荷味"), ("药·钙片", "#5a5aa0", "碳酸钙D3", "60片")]:
    p = Pic(140, 84, "#fbfaf6")
    p.box(0, 0, 140, 24, c); p.poly([(88, 84), (140, 34), (140, 84)], c); p.poly([(80, 84), (140, 24), (140, 32), (88, 84)], pale(c, .5))
    p.text(7, 12, "OTC", 10, "#ffffff", a="lm"); p.text(8, 43, t, 19, dark(c, .35), a="lm", fit=116); p.text(8, 64, s, 10, INK, a="lm"); p.done(name)
for i, (c, t) in enumerate([("#d8402c", "中性笔"), ("#2f6fa8", "自动铅笔"), ("#e8a02c", "橡皮"), ("#4a9a5a", "直尺套装"), ("#8a5aa0", "修正带"), ("#c8506a", "剪刀"), ("#3a8a8a", "胶带"), ("#5a5f66", "圆规")]):
    p = Pic(110, 176, c)
    p.dot(55, 11, 6, "#20262a"); p.text(55, 33, t, 19, "#ffffff", fit=98); p.box(9, 50, 92, 104, "#f4f6f6", 7, "#c4ccce", 1.5)
    cy = 102
    if i in (0, 1):
        for j, q in enumerate(["#263139", "#2f5fb0", "#c02a2a", "#3a8a4a"]): p.box(20 + j * 19, 62, 11, 66, q, 4); p.poly([(20 + j * 19, 126), (31 + j * 19, 126), (25.5 + j * 19, 144)], "#c8ccd0"); p.box(21.5 + j * 19, 70, 2, 40, pale(q, .5))
    elif i == 2:
        for j in range(4): p.box(20 + j % 2 * 38, 64 + j // 2 * 40, 32, 28, ["#f4b8c4", "#a8d8e0", "#f4e0a0", "#c4e0b0"][j], 5); p.box(20 + j % 2 * 38, 76 + j // 2 * 40, 32, 16, "#ffffff", 3)
    elif i == 3:
        p.box(18, 66, 74, 18, "#a8d8e8"); p.poly([(20, 146), (90, 146), (20, 92)], "#a8d8e8"); p.poly([(32, 138), (64, 138), (32, 112)], "#f4f6f6")
        for j in range(17): p.line([(20 + j * 4.4, 66), (20 + j * 4.4, 72 + (j % 5 == 0) * 4)], INK, .8)
    elif i == 5:
        for k in (-1, 1): p.dot(55 + k * 15, 134, 11, None, line="#c8506a", lw=5); p.line([(55 + k * 9, 124), (55 - k * 13, 62)], "#9aa4a8", 6)
        p.dot(55, 98, 3, "#ffffff")
    elif i == 7: p.line([(55, 62), (34, 142)], "#8a969b", 6); p.line([(55, 62), (76, 142)], "#8a969b", 6); p.dot(55, 64, 8, "#5a666b")
    else:
        for k in range(2): p.dot(55, cy - 23 + k * 46, 20, [c, "#d8b05a"][k]); p.dot(55, cy - 23 + k * 46, 9, "#f4f6f6")
    p.text(55, 166, "枕河文具", 9, "#ffffff"); p.done("卡%d" % i)
for i, (c, t) in enumerate([("#2f5f8a", "笔记本"), ("#e8d8b8", "日记"), ("#b84a3a", "错题本"), ("#4a8a6a", "草稿本"), ("#e8b0b8", "手账"), ("#3a3f46", "速写")]):
    p = Pic(110, 150, c)
    r = random.Random(i)
    for j in range(16): p.dot(r.uniform(0, 110), r.uniform(0, 150), r.uniform(4, 20), mix(c, r.choice(["#ffffff", "#000000", "#f0c060"]), .13))
    p.box(0, 0, 11, 150, dark(c, .25)); p.box(26, 38, 70, 40, "#fbf7ea", 3); p.text(61, 58, t, 19, INK, "k"); p.line([(30, 118), (92, 118)], on(c), 1); p.line([(30, 130), (92, 130)], on(c), 1); p.done("本%d" % i)
# ── 书 ──
TITLES = ["草原来信", "敕勒歌", "云上纪事", "长夜枕星", "北归", "一碗热汤", "雪落玄山", "小城旧事", "风从北来", "火车慢行", "月亮邮局", "青砖巷", "百草集", "群星目录", "少年与马", "老照片", "地图册", "四季食单", "长河大弯", "木匠笔记", "数学之趣", "鸟类图鉴", "夜航", "童谣三百"]
TONE = ["#8a2f28", "#e8dcc0", "#2f4f6a", "#c8963a", "#4a6a4a", "#efe9dc", "#5a3a4a", "#7f9ea8", "#b86a3a", "#30383f", "#d8c8a8", "#3f6f6a"]
for i in range(24):
    c = TONE[i * 5 % 12]
    p = Pic(28, 168, c)
    p.fade(pale(c, .06), dark(c, .06)); p.box(0, 10, 28, 2, on(c)); p.box(0, 148, 28, 2, on(c)); p.down(14, 32, TITLES[i], 19, on(c), "bkwh"[i % 4], 1.08); p.text(14, 158, "枕河", 9, on(c)); p.done("脊%d" % i)
for i in range(12):
    c = TONE[i * 7 % 12]
    p = Pic(112, 160, c)
    k = i % 4
    if k == 0:
        p.fade(pale(c, .35), c); p.dot(80, 46, 15, "#f6e6b0")
        for j in range(3): p.poly([(0, 160), (0, 112 + j * 14)] + [(x, 106 + j * 15 + math.sin(x * .06 + j * 2) * 9) for x in range(0, 113, 7)] + [(112, 160)], dark(c, .15 + j * .15))
    elif k == 1:
        for j in range(5): p.dot(56, 112, 46 - j * 9, mix(c, on(c), .15 + j * .15))
    elif k == 2: p.box(12, 12, 88, 136, None, 0, on(c), 1.5); food(p, "叶", 56, 118, 27)
    else:
        for j in range(8): p.poly([(j * 16 - 20, 160), (j * 16, 160), (j * 16 + 54, 76), (j * 16 + 34, 76)], mix(c, on(c), .25 if j % 2 else .1))
    if k == 2: p.text(56, 40, TITLES[i * 2 % 24], 24, on(c), "w", fit=84)
    else: p.text(56, 36, TITLES[i * 2 % 24], 25, on(c), "bk"[i % 2], fit=100)
    p.text(56, 62, "文 · " + ["陆一舟", "素塔", "云上客", "沈青"][k], 10, on(c)); p.done("封%d" % i)
# ── 手机、屏幕 ──
for i in range(8):
    c = ["#e8b0b8", "#2f3f5a", "#8ab0a0", "#e8dcc0", "#b84a3a", "#d8e4ec", "#5a4a7a", "#e8b84a"][i]
    p = Pic(84, 160, c)
    r = random.Random(i + 9)
    for j in range(15):
        x, y, q = r.uniform(4, 80), r.uniform(40, 156), r.uniform(4, 11)
        if i % 3 == 0: p.dot(x, y, q, pale(c, .5)); p.dot(x, y, q * .4, dark(c, .2))
        elif i % 3 == 1: p.line([(x - 14, y + 14), (x + 14, y - 14)], pale(c, .35), 3)
        else: p.poly([(x, y - q), (x + q, y), (x, y + q), (x - q, y)], mix(c, "#ffffff", .4))
    p.box(8, 8, 32, 34, "#20262a", 8)
    for j in range(3): p.dot(17 + j % 2 * 14, 17 + j // 2 * 15, 5.5, "#4a565e"); p.dot(16 + j % 2 * 14, 16 + j // 2 * 15, 1.8, "#a8c0d0")
    p.done("壳%d" % i)
for i, (a, b) in enumerate([("#2f5fa8", "#8ac0e0"), ("#c8603a", "#f4d08a"), ("#2f7a6a", "#c0e0a0")]):
    p = Pic(96, 188, a)
    p.fade(a, b); p.text(48, 40, ["10:28", "12:06", "9:41"][i], 27, "#ffffff"); p.text(48, 60, "十月 星期三", 9, "#ffffff")
    for j in range(12): p.box(10 + j % 4 * 20.5, 100 + j // 4 * 22, 15, 15, ["#f4f4f0", "#e85a4a", "#4aa86a", "#f0b83a", "#5a8fe0"][(j * 3 + i) % 5], 4)
    p.done("屏%d" % i)
for i, (a, b, t, s) in enumerate([("#16365f", "#4a90c8", "星河 X3", "夜景更清楚"), ("#7a2a1e", "#e8a05a", "旧机换新", "最高抵八百"), ("#123f3a", "#5ab09a", "快充 30 分", "充满大半天")]):
    p = Pic(420, 236, a)
    p.fade(a, b)
    for j in range(60): p.dot(random.uniform(0, 420), random.uniform(0, 150), random.uniform(.5, 1.6), pale(b, .6))
    p.box(46, 32, 92, 178, "#101418", 13); p.paste(where["屏%d" % i].resize((82, 166)), 51, 38); p.text(268, 78, t, 42, "#ffffff", fit=240); p.text(268, 124, s, 21, "#ffffff"); p.box(206, 160, 124, 36, "#ffffff", 18); p.text(268, 178, "到店体验", 17, a); p.done("广告%d" % i)
p = Pic(200, 120, "#eef2f4")
p.box(0, 0, 200, 17, "#2f5f8a"); p.text(7, 9, "收银台 03", 10, "#ffffff", a="lm")
for j in range(5): p.text(9, 29 + j * 13, ["矿泉水 ×2", "小米锅巴", "鲜奶糖", "酸奶 ×4", "面巾纸"][j], 9, INK, "h", "lm"); p.text(116, 29 + j * 13, ["4.0", "6.0", "8.5", "12.0", "5.0"][j], 9, INK, "h", "rm")
p.box(124, 22, 70, 42, "#ffffff"); p.text(159, 33, "合计", 9, "#7a8488"); p.text(159, 50, "35.50", 19, "#c8321e")
for j in range(6): p.box(124 + j % 3 * 24, 70 + j // 3 * 15, 22, 13, ["#d8dee2", "#f0b83a"][j == 5], 2)
p.box(6, 101, 188, 14, "#3a9a5a", 2); p.text(100, 108, "扫码收款", 9, "#ffffff"); p.done("收银")
# ── 牌子 ──
for i, v in enumerate(["3.5", "6.0", "8.8", "12.9", "19.9", "25.0"]):
    hot = i % 3 == 2
    p = Pic(80, 34, "#f8d23a" if hot else "#fbfaf4")
    p.box(0, 0, 80, 9, "#c8321e" if hot else "#2f7a5a"); p.text(40, 5, "特 价" if hot else "售 价", 7, "#ffffff"); p.text(5, 23, "¥", 10, "#c8321e", a="lm"); p.text(15, 21, v, 21, "#c8321e" if hot else INK, a="lm"); p.box(60, 14, 15, 15, "#ffffff"); seal(p, 60, 17, 15, INK); p.done("价%d" % i)
for t, v in [("苹果", "4.9"), ("甜橙", "5.8"), ("青提", "9.9"), ("火龙果", "7.5"), ("小米", "6.0"), ("大米", "3.2"), ("莜面", "4.5"), ("绿豆", "5.5")]:
    p = Pic(104, 68, "#25332c")
    p.box(2, 2, 100, 64, None, 3, "#c8a468", 2); p.text(52, 20, t, 23, "#fff4d8", "k"); p.text(48, 48, v, 27, "#ffd23a"); p.text(82, 53, "元/斤", 9, "#fff4d8"); p.done("牌·" + t)
p = Pic(96, 130, "#2f9a5a")
p.text(48, 14, "扫一扫 付款", 13, "#ffffff"); p.box(10, 26, 76, 76, "#ffffff", 3)
r = random.Random(4)
for y in range(21):   # 只是像，扫不出东西
    for x in range(21):
        if r.random() < .48: p.d.rectangle([(14 + x * 3.24) * K, (30 + y * 3.24) * K, (17.2 + x * 3.24) * K, (33.2 + y * 3.24) * K], fill="#1c2226")
for x, y in ((14, 30), (65, 30), (14, 81)): p.box(x, y, 18, 18, "#ffffff"); p.box(x, y, 17, 17, "#1c2226"); p.box(x + 2.5, y + 2.5, 12, 12, "#ffffff"); p.box(x + 5, y + 5, 7, 7, "#1c2226")
p.text(48, 116, "谢谢惠顾", 13, "#ffffff"); p.done("收款码")
p = Pic(150, 150, "#fbf8ee")
for i in range(60):
    a = i * math.tau / 60
    q = .8 if i % 5 else .74
    p.line([(75 + math.cos(a) * 70 * q, 75 + math.sin(a) * 70 * q), (75 + math.cos(a) * 60, 75 + math.sin(a) * 60)], INK, 1 if i % 5 else 2.4)
for i in range(1, 13): p.text(75 + math.sin(i * math.tau / 12) * 44, 75 - math.cos(i * math.tau / 12) * 44, str(i), 14, INK)
p.done("钟面")
p = Pic(330, 150, "#5a2f28")
p.box(7, 7, 316, 136, None, 4, "#c8a468", 3); p.text(165, 66, "欢迎光临", 58, "#e8cf9a", "w"); p.text(165, 118, "出 入 平 安", 19, "#e8cf9a", "k"); p.done("地垫")
p = Pic(300, 44, "#2a3238")
p.box(8, 8, 92, 28, "#0e2a24", 3); p.text(54, 22, "0:45", 21, "#7fe0b8"); p.box(216, 6, 76, 32, "#3a444a", 4); p.text(254, 22, "洗涤剂", 13, "#d8e0e4")
for i in range(5): p.dot(122 + i * 20, 17, 6, "#e0e6ea" if i else "#4ab87a"); p.text(122 + i * 20, 34, ["启动", "快洗", "标准", "棉麻", "脱水"][i], 8, "#d8e0e4")
p.done("洗衣面板")
p = Pic(120, 60, "#dfe5e8")
p.box(4, 4, 62, 52, "#2f6f98", 2); p.text(35, 20, "复印", 14, "#ffffff"); p.text(35, 40, "A4  1 份", 10, "#d8ecf4")
for i in range(12): p.box(71 + i % 3 * 15, 6 + i // 3 * 12, 12, 9, "#ffffff" if i < 11 else "#3a9a5a", 2)
p.done("复印面板")
for i, (c, t) in enumerate([("#c8402c", "防水乳胶漆"), ("#2f6fa8", "外墙涂料"), ("#e8a82c", "木器清漆"), ("#4a8a5a", "地坪漆")]): band("桶%d" % i, 256, 92, c, t, "18 升装", None, "#fbf8ee")
for i, (c, t) in enumerate([("#7a2f22", "普洱"), ("#3f6a4a", "龙井"), ("#c8a040", "茉莉"), ("#34506a", "白茶")]):
    p = Pic(150, 60, c)
    for k in range(2): p.box(20 + k * 75, 7, 35, 46, "#f4ead0", 2, "#c8a468", 1); p.down(37.5 + k * 75, 19, t, 20, INK, "k")
    p.done("茶%d" % i)
p = Pic(128, 128, "#efe6cc")
p.dot(64, 64, 60, "#e4d8b8"); p.dot(64, 64, 42, None, line="#8a2f22", lw=2.5); food(p, "叶", 64, 68, 25); p.text(64, 106, "云上茶饼", 12, "#8a2f22", "k"); p.done("茶饼")
for i, (c, t, s) in enumerate([("#b83a2c", "雪花粉", "25公斤"), ("#3a7a4a", "长粒香米", "10公斤"), ("#c8902c", "岚川莜面", "5公斤")]):
    p = Pic(170, 110, "#efe8d6")
    p.box(8, 8, 154, 94, None, 5, c, 3); p.text(85, 46, t, 35, c, "b", fit=140); p.text(85, 80, s, 17, c); p.done("粮%d" % i)
# ── 墙上的画 ──
for i, (k, t) in enumerate([("碗", "招牌牛肉面"), ("包子", "羊肉包子"), ("肉", "干煸羊肉"), ("锅", "鸳鸯锅"), ("杯", "珍珠奶茶"), ("蛋糕", "草莓蛋糕")]):
    c = ["#7a2a1e", "#c8963a", "#3a2a24", "#8a1f18", "#d8a8a0", "#e8d0b0"][i]
    p = Pic(290, 200, c)
    p.fade(pale(c, .15), dark(c, .25)); p.dot(145, 100, 96, mix(c, "#ffffff", .14), 80); food(p, k, 145, 90, 70); p.box(0, 164, 290, 36, dark(c, .5)); p.text(14, 182, t, 22, "#fff2d8", "w", "lm"); p.text(276, 182, "¥%d" % [12, 8, 36, 38, 10, 18][i], 23, "#ffd23a", a="rm"); p.done("菜%d" % i)
for i in range(3):   # 三幅立轴：竹、字、山水
    p = Pic(128, 296, "#f0e6cc")
    if i == 0:
        for j in range(3):
            x = 38 + j * 23
            for y in range(6): p.line([(x + y * 1.5, 280 - y * 44), (x + 2 + y * 1.5, 242 - y * 44)], "#3a4a40", 5 - j)
            for y in range(9):
                bx, by = x + 5, 238 - y * 24
                k = -1 if (y + j) % 2 else 1
                p.poly([(bx, by), (bx + k * 14, by + 4), (bx + k * 31, by + 15), (bx + k * 11, by + 10)], "#4a5a4e")
    elif i == 1: p.down(64, 62, "和敬清寂", 50, "#25221e", "x", 1.12)
    else:
        for j in range(4): p.poly([(0, 150 + j * 32)] + [(x, 112 + j * 34 - 46 * math.exp(-((x - 30 - j * 24) / (22 + j * 5)) ** 2) + math.sin(x * .2) * 2) for x in range(0, 129, 4)] + [(128, 180 + j * 34), (0, 180 + j * 34)], mix("#f0e6cc", "#3a4a4a", .16 + j * .17))
        p.poly([(0, 266), (128, 252), (128, 296), (0, 296)], "#dcd2b8"); p.poly([(68, 266), (100, 266), (94, 273), (76, 273)], "#3a4038"); p.dot(94, 44, 11, "#c8503a")
    p.box(12, 270, 14, 14, "#b8321e"); p.done("轴%d" % i)
for i in range(3):
    p = Pic(280, 176, "#a8c8d8")
    if i == 0:
        p.fade("#7fb0d0", "#e8e8d0", 0, 100)
        for j in range(3): p.poly([(0, 176), (0, 104 + j * 20)] + [(x, 96 + j * 21 + math.sin(x * .022 + j * 1.8) * 11) for x in range(0, 281, 7)] + [(280, 176)], ["#8aa86a", "#6f9650", "#567c40"][j])
        for q in ((190, 122, 1.0), (222, 130, 1.3)): p.d.pieslice([(q[0] - 14 * q[2]) * K, (q[1] - 14 * q[2]) * K, (q[0] + 14 * q[2]) * K, (q[1] + 14 * q[2]) * K], 180, 360, fill="#f4efe2"); p.box(q[0] - 13 * q[2], q[1], 26 * q[2], 8 * q[2], "#f4efe2"); p.box(q[0] - 3, q[1] - 1, 6, 9 * q[2], "#b84a3a")
        for j in range(12): p.dot(46 + j % 6 * 16 + j * 3, 140 + j // 6 * 13, 3.6, "#fbf6ea", 2.6)
    elif i == 1:
        p.fade("#2a3a5f", "#d88a5a", 0, 124); p.dot(196, 100, 15, "#f8d890"); p.box(0, 124, 280, 52, "#2f4a5f")
        for j in range(24): p.box(196 - 5 - j * 1.2 + random.uniform(-9, 9), 128 + j * 2, 12 + j * 1.5, 1.2, "#e8a870")
        p.poly([(0, 126)] + [(x, 114 - abs(math.sin(x * .035)) * 24) for x in range(0, 150, 5)] + [(150, 126)], "#1c2a3c")
    else:
        p.im.paste("#efe2cc", [0, 0, 560, 352]); p.box(110, 104, 60, 58, "#5a7f8a", 13)
        for j in range(9):
            a = -math.pi / 2 + (j - 4) * .3
            x, y = 140 + math.cos(a) * 66, 106 + math.sin(a) * (54 + j % 3 * 10)
            p.line([(140, 108), (x, y)], "#4f7a48", 2.4); p.dot(x, y, 14, ["#d0485a", "#f0c04a", "#e8e0f0"][j % 3]); p.dot(x, y, 5, "#8a3a2a")
    p.done("画%d" % i)
for i in range(6):   # 孩子们的蜡笔画
    r = random.Random(i + 40)
    p = Pic(150, 116, "#fdfbf2")
    p.box(0, 88, 150, 28, r.choice(["#8ac05a", "#a8d070", "#e8c878"])); p.dot(124, 22, 13, "#f8b83a")
    for a in range(8): p.line([(124 + math.cos(a * .785) * 17, 22 + math.sin(a * .785) * 17), (124 + math.cos(a * .785) * 24, 22 + math.sin(a * .785) * 24)], "#f8b83a", 2.4)
    if i % 3 == 0: p.box(28, 52, 44, 42, "#e8705a"); p.poly([(20, 54), (50, 26), (80, 54)], "#5a7fc0"); p.box(44, 70, 12, 24, "#7a4a2a"); p.box(32, 60, 10, 10, "#c0e0f0")
    elif i % 3 == 1: p.box(42, 56, 9, 38, "#8a5a34"); p.dot(46, 44, 23, "#5aa84a"); [p.dot(46 + math.cos(j * 2) * 13, 44 + math.sin(j * 2) * 13, 3.6, "#d8322a") for j in range(5)]
    else: food(p, ["猫", "狗"][i // 3], 54, 62, 31)
    for j in range(5): p.line([(86 + j * 11, 92), (86 + j * 11, 80)], "#4a9a4a", 2); p.dot(86 + j * 11, 78, 4, r.choice(["#e85a7a", "#f0a030", "#8a5ac0"]))
    p.done("童画%d" % i)
p = Pic(700, 206, "#2d5344")
r = random.Random(3)
for j in range(30): x, y = r.uniform(0, 700), r.uniform(0, 206); p.line([(x, y), (x + r.uniform(20, 90), y + r.uniform(-8, 8))], "#335b4b", r.uniform(4, 12))
p.text(24, 34, "今日作业", 27, "#f8f4e4", "k", "lm"); p.text(24, 78, "语文：背《敕勒歌》", 22, "#f8f4e4", "k", "lm"); p.text(24, 112, "数学：口算两页", 22, "#f8e8a0", "k", "lm"); p.text(24, 146, "英语：抄单词 5 遍", 22, "#f8f4e4", "k", "lm"); p.text(24, 180, "写完可以画画！", 20, "#f4b8b0", "k", "lm")
for j, t in enumerate(["天苍苍，野茫茫，", "风吹草低见牛羊。"]): p.text(460, 60 + j * 40, t, 29, "#f8f4e4", "k")
p.text(434, 148, "3 × 8 = 24", 25, "#a8d8e8", "k"); p.dot(610, 146, 25, None, line="#f8e8a0", lw=3); p.line([(598, 150), (610, 159), (622, 150)], "#f8e8a0", 3); p.dot(602, 140, 2.5, "#f8e8a0"); p.dot(618, 140, 2.5, "#f8e8a0"); p.done("黑板")
p = Pic(150, 150, "#f4f2ea"); p.dot(75, 75, 70, "#f8f6ee", line="#c8c4b4", lw=3); p.text(75, 73, "奠", 82, "#25262a", "w"); p.done("奠")
for i, t in enumerate(["音容宛在", "永远怀念"]): p = Pic(46, 260, "#f4f2ea"); p.box(0, 0, 46, 260, None, 0, "#c8c4b4", 1.5); p.down(23, 40, t, 32, "#25262a", "k", 1.75); p.done("挽联%d" % i)
p = Pic(200, 120, "#fbf8ee")
for k in range(2):
    for s in range(4):
        for j in range(5): p.line([(8 + k * 98, 13 + s * 27 + j * 4), (94 + k * 98, 13 + s * 27 + j * 4)], "#7a7468", .6)
        for j in range(7): y = 13 + s * 27 + (j * 5 + s * 3 + k) % 5 * 4; p.dot(18 + k * 98 + j * 11, y, 2.4, INK, 1.8); p.line([(20 + k * 98 + j * 11, y), (20 + k * 98 + j * 11, y - 11)], INK, .8)
p.line([(100, 0), (100, 120)], "#c8c0a8", 2); p.done("乐谱")
CLOTH = [("#a9606a", "#e8c8b8"), ("#cdbf9c", "#8a7a54"), ("#5a7f8a", "#d8e4e0"), ("#8a9a6a", "#f0ecd0"), ("#c98f5a", "#fbeed8"), ("#6a5a7a", "#c8b8d8")]
for i, (c, q) in enumerate(CLOTH):   # 窗帘花色
    p = Pic(170, 340, c)
    for y in range(-1, 9):
        for x in range(-1, 5):
            ox, oy = x * 43 + (y % 2) * 21, y * 43
            if i == 0: [p.dot(ox + math.cos(a * 1.257) * 7, oy + math.sin(a * 1.257) * 7, 5, q) for a in range(5)]; p.dot(ox, oy, 4, dark(c, .2))
            elif i == 1: p.poly([(ox, oy - 21), (ox + 21, oy), (ox, oy + 21), (ox - 21, oy)], mix(c, q, .28)); p.poly([(ox, oy - 9), (ox + 9, oy), (ox, oy + 9), (ox - 9, oy)], q)
            elif i == 2: food(p, "叶", ox, oy, 11); p.dot(ox + 14, oy + 13, 3, q)
            elif i == 3: p.dot(ox, oy, 13, None, line=q, lw=2.4); p.dot(ox, oy, 4, q)
            elif i == 4: p.line([(ox - 21, oy), (ox, oy + 11), (ox + 22, oy)], q, 4)
            else: p.line([(ox, oy - 9), (ox, oy + 9)], q, 2); p.line([(ox - 9, oy), (ox + 9, oy)], q, 2); p.dot(ox + 21, oy + 5, 2, q)
    p.done("布%d" % i)
# ── 柜台后面那块大牌子：二十五种行当各一块 ──
BOARD = [("今日特惠", "#1f5c50", ["烟酒茶糖", "冷饮热饮", "日用百货", "代收快递"], ["矿泉水 2 元", "锅巴 6 元", "鲜奶糖 8.5 元", "啤酒 5 元"], "果"),
         ("鲜果每日到", "#3a6a2c", ["苹果 4.9", "甜橙 5.8", "青提 9.9", "火龙果 7.5"], ["小米 6.0", "大米 3.2", "莜面 4.5", "绿豆 5.5"], "果"),
         ("用药请咨询药师", "#1a6a54", ["感冒清热", "肠胃用药", "维生素钙", "外用创伤"], ["会员日 每月八号", "免费量血压", "处方药凭方", "代煎中药"], "叶"),
         ("开学季", "#2a567a", ["作业本 2 元", "中性笔 3 元", "书包 48 元", "水彩 16 元"], ["包书皮", "刻印章", "送货到校", "满三十减五"], None),
         ("花语", "#4a6a40", ["玫瑰 9.9/枝", "百合 12/枝", "向日葵 8/枝", "满天星 15/把"], ["生日花束", "婚车装饰", "开业花篮", "盆栽养护"], "叶"),
         ("菜 单", "#33261f", ["牛肉面 12", "羊杂碎 15", "莜面窝窝 14", "过油肉土豆片 18"], ["羊肉包子 8", "小米粥 5", "凉拌黄瓜 8", "老酸奶 6"], "碗"),
         ("咖啡 · 奶茶 · 甜点", "#33261f", ["拿铁 16", "美式 12", "珍珠奶茶 10", "咸奶茶 9"], ["草莓蛋糕 18", "可颂 9", "巴斯克 20", "曲奇 6"], "杯"),
         ("涮 与 烤", "#2a1c1a", ["鸳鸯锅底 38", "鲜切羊肉 38", "手切牛肉 42", "羊肉串 5"], ["冻豆腐 10", "宽粉 9", "青菜拼盘 16", "酸梅汤 8"], "锅"),
         ("尺码对照", "#333c46", ["女 35—40", "男 39—45", "童 26—34", "可调换七天"], ["跑鞋 45 起", "帆布鞋 39", "皮鞋 88", "棉鞋 65"], None),
         ("价 目 表", "#4a3440", ["洗剪吹 20", "染发 98 起", "烫发 128 起", "护理 58"], ["美甲 48 起", "修眉 10", "儿童剪发 15", "老人半价"], None),
         ("当季新款", "#54443a", ["外套 48 起", "毛衣 39 起", "牛仔裤 45", "围巾 15"], ["改裤脚 5 元", "免费熨烫", "七天可退", "会员九折"], None),
         ("维修 · 回收", "#22466e", ["换屏 88 起", "换电池 58", "清灰 20", "数据导出 30"], ["贴膜 10 元", "以旧换新", "手机卡办理", "一年质保"], None),
         ("清洗 · 验光", "#2a3f4c", ["免费清洗", "电脑验光", "戒指改圈", "以旧换新"], ["足金按克", "银饰 46 起", "镜片 80 起", "墨镜 25 起"], None),
         ("洗 衣 价 目", "#27617c", ["外套 15", "羽绒服 28", "西装 25", "被子 30"], ["自助洗 6 元", "烘干 4 元", "熨烫 5 元", "次日可取"], None),
         ("住 宿 须 知", "#4a3324", ["标准间 118", "大床房 128", "钟点房 50", "退房 12 点"], ["凭证件入住", "热水 24 小时", "早餐 7—9 点", "行李寄存"], None),
         ("宠物服务", "#8a5c22", ["洗澡 35 起", "美容 68 起", "寄养 30/天", "驱虫 25"], ["猫粮 狗粮", "猫砂 牵引绳", "疫苗预约", "领养登记"], "猫"),
         ("新书 · 好书", "#364638", ["文学", "历史", "少儿", "生活"], ["长夜枕星 16", "草原来信 22", "四季食单 28", "旧书回收"], "叶"),
         ("招生中", "#382c40", ["钢琴 一对一", "吉他 小班", "少儿舞蹈", "声乐 考级"], ["免费试课", "琴房出租", "乐器维修", "周末汇演"], None),
         ("一日安排", "#2f6458", ["12:00 午饭", "12:40 午休", "16:30 写作业", "18:00 加餐"], ["今日 西红柿炒蛋", "米饭 小米粥", "苹果 一个", "酸奶 一杯"], "奶"),
         ("办 事 须 知", "#2c3236", ["花圈", "挽联代写", "寿衣", "香烛"], ["全天有人", "上门服务", "明码标价", "不收押金"], None),
         ("今 日 鲜 肉", "#7a221c", ["羊腿 38/斤", "牛腩 42/斤", "五花 16/斤", "排骨 26/斤"], ["酱牛肉 58/斤", "带鱼 16/斤", "豆腐 3/块", "免费切片"], "肉"),
         ("茶 单", "#33241a", ["茉莉花茶", "明前龙井", "陈年普洱", "白牡丹"], ["砖茶 煮奶茶", "散茶 论两", "免费试饮", "礼盒定制"], "叶"),
         ("修 配", "#6a4c16", ["配钥匙 5", "换锁芯 60", "磨剪子 8", "水管接头 3"], ["灯具安装", "电钻出租", "玻璃裁切", "送货上楼"], None),
         ("量 尺 定 做", "#54404a", ["窗帘 28/米", "纱帘 16/米", "布艺沙发套", "抱枕 20"], ["免费上门量", "包安装", "旧帘改短", "七天做好"], None),
         ("打 印 复 印", "#2a4a62", ["黑白 A4 0.3", "彩色 A4 1.5", "复印 一张 1", "扫描 1 元"], ["证件照 15", "装订 5 起", "名片 30/盒", "相册定制"], None)]
for i, (t, c, a, b, art) in enumerate(BOARD):
    p = Pic(676, 162, c)
    for j in range(3): p.box(j * 226 + 3, 3, 218, 156, mix(c, "#000000", .12), 3, pale(c, .3), 1.4)
    p.text(112, 34, t, 29, "#ffe6a8", "w", fit=200); p.line([(34, 58), (190, 58)], "#c8a468", 1.4)
    if art: food(p, art, 112, 108, 41)
    else:
        for j in range(3): p.text(112, 80 + j * 25, ["诚信经营", "童叟无欺", "欢迎光临"][j], 18, "#e8dcc0", "k")
    for k, rows in enumerate((a, b)):
        for j, q in enumerate(rows):
            x = 242 + k * 226
            m = re.match(r"(.+?) (\d.*)", q)
            y = 27 + j * 36
            if m: p.text(x, y, m[1], 20, "#f8f0dc", a="lm", fit=130); p.text(x + 194, y, m[2], 20, "#ffd27a", a="rm")
            else: p.text(x, y, q, 20, "#f8f0dc", a="lm", fit=194)
            p.line([(x, y + 17), (x + 194, y + 17)], pale(c, .15), .8)
    p.done("牌%d" % i)
# ── 远处看的一排货：把上面的正面拼成一条，远近切换时颜色对得上 ──
RUNS = {"零食": ["盒·", "袋·薯", "袋·瓜", "罐·"], "饮料": ["瓶·矿", "瓶·绿", "瓶·红", "瓶·橙", "罐·可", "罐·啤"], "药品": ["药·"], "文具": ["本", "卡"], "书": ["脊", "封"], "宠物": ["袋·猫", "袋·狗", "袋·冻", "罐·午"], "洗护": ["瓶·洗", "瓶·护", "瓶·沐", "瓶·精"]}
for name, keys in RUNS.items():
    pool = [n for n in where if any(n.startswith(k) for k in keys)]
    p = Pic(512, 60, "#39332e")
    x, j = 2, 0
    while x < 508:
        n = pool[(j * 5 // (1 if name == "书" else 3)) % len(pool)]
        im = where[n]
        if n[0] in "罐瓶" or n.startswith("桶"): im = im.crop((0, 0, im.width // 2, im.height))
        h = 46 + (j * 7) % 9
        w = max(5, round(h * im.width / im.height)) if n[0] not in "罐瓶" else 22
        if n[0] == "药": w = 40; h = 26 + j % 2 * 18
        p.paste(im.resize((w, h), Image.LANCZOS), x, 60 - h)
        x += w + 1; j += 1
    p.done("远·" + name)

# 从高到矮一排排往下放；边上多描几像素，缩小时不串色
sheet = Image.new("RGB", (W, H), (150, 146, 138))
at = {}
rows, y = [], 0   # 每排 [从哪高开始, 多高, 用到哪]；先找前面哪排还塞得下
for name in sorted(where, key=lambda n: (-where[n].height, n)):
    im = where[name]
    w, h = im.size
    row = next((q for q in rows if q[2] + w + PAD * 2 <= W), None)
    if row is None:
        row = [y, h + PAD * 2, 0]
        rows.append(row)
        y += row[1]
        assert y <= H, name
    x = row[2]
    sheet.paste(im.resize((w + PAD * 2, h + PAD * 2)), (x, row[0])); sheet.paste(im, (x + PAD, row[0] + PAD))
    at[name] = [x + PAD, row[0] + PAD, w, h]
    row[2] += w + PAD * 2
tall = 1 << math.ceil(math.log2(y))
sheet = sheet.crop((0, 0, W, tall))
sheet.save(ROOT + "/资源/贴图/店贴画.png", optimize=True)
with open(ROOT + "/脚本/店贴画.gd", "w", encoding="utf-8", newline="\n") as f:
    f.write("extends RefCounted\n## 工具/店贴画.py 生成的，别手改。每幅画在 资源/贴图/店贴画.png 里的位置，占整张图的几成\nconst AT := {\n")
    for n in sorted(at): f.write('\t"%s": Rect2(%.6f, %.6f, %.6f, %.6f),\n' % (n, at[n][0] / W, at[n][1] / tall, at[n][2] / W, at[n][3] / tall))
    f.write("}\n## 每幅左边沿中间的颜色，盒子、袋子的侧面用\nconst TONE := {\n")
    for n in sorted(at): f.write('\t"%s": Color("%02x%02x%02x"),\n' % ((n,) + where[n].getpixel((3, where[n].height // 3))))
    f.write("}\n")
print(len(at), "幅，用到", y, "行，图高", tall)
