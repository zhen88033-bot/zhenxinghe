"""把 CPTOND-2025 的呼和浩特公交 shapefile 换算成 工具/数据/公交.json。

    python 工具/公交数据.py <放着 hohhot_bus_routes.* 和 hohhot_bus_stops.* 的文件夹>

坐标换成市区坐标（米，新华广场附近为原点），折线简化到 1.5 米以内。学校和地名一律换成虚拟的，真名见 真实地名对照.md。
之后还要跑 工具/公交匹配.py 把线路贴到游戏的路上。数据来源见 说明.md「公交」。
"""
import collections, json, math, pathlib, re, struct, sys

import 地名

sys.stdout.reconfigure(encoding="utf8")
HERE = pathlib.Path(__file__).parent
LAT, LON = 40.8202, 111.661          # 和 工具/数据/市区.json 的 origin 一致
SX = math.cos(math.radians(LAT)) * 111320.0
SZ = 111057.0

# ───────── 虚构校名 ─────────
# 前几行是游戏里早就在用的名字，别改；后面按「真名: 虚构名」补齐。
ROOTS = {
    "内大南校区": "星河大学南校区", "内大新校区": "星河大学新校区", "内蒙古大学创业学院": "星河大学创业学院",
    "内蒙古大学": "星河大学", "创业学院": "星河大学创业学院",
    "呼市三十八中": "晴川中学", "二十六中": "望舒中学", "十四中": "栖月中学", "呼市第三职业中专": "青城星河职业技术学校",
    "敬业学校": "明澜学校", "医科大学": "云岫医科大学", "呼市技工学校": "云帆技工学校", "盛达成驾校": "星途驾校",
    "工业大学": "北辰工大", "爱民街工大南门": "爱民街北辰工大南门",
    "内蒙古艺术学院": "澄光艺术学院", "东棚子校尉美术学院": "东棚子澄光美术学院",
    "师大附属第二中学": "朗月师大附属第二中学", "师范大学附属学校": "朗月师大附属学校", "师范大学盛乐实验学校": "朗月师大盛乐实验学校",
    "师大盛乐校区": "朗月师大盛乐校区", "师大北门": "朗月师大北门", "师范大学": "朗月师范大学",
    "农大附中东方学校": "青禾农大附中东方学校", "农大附小": "青禾农大附小", "农大新区": "青禾农大新区", "农业大学": "青禾农业大学",
    "财经大学": "嘉树财经大学",
    # 高职、专门学校
    "内蒙古丰州职业学院": "丰和职业学院", "内蒙古建筑职业技术学院": "筑远建筑职业学院", "内蒙古机电职业技术学院": "启明机电职业学院",
    "内蒙古科技学院": "远山科技学院", "内蒙古能源职业学院": "长明能源职业学院", "内蒙古警察职业学院": "青盾警察职业学院",
    "内蒙古工程学校": "砺石工程学校", "内蒙古航天学校": "揽星航天学校", "内蒙古税务干部学校": "税务干部学校", "内蒙古党校": "党校",
    "内蒙古自治区团校": "团校", "呼市市委党校": "市委党校", "呼和浩特民族学院": "百川民族学院", "民族学院": "百川民族学院",
    "呼和浩特职业学院": "星河职业学院", "体育职业学院": "疾风体育职业学院", "商贸职业学院": "通衢商贸职业学院",
    "交通职业技术学校": "行知交通职业学校", "呼和浩特市现代交通职业学校": "致远交通职业学校", "工业职业技术学校": "恒力工业职业学校",
    "环成职业技术学校": "环成星光职业学校", "呼市第一职业中专": "青城云帆职业中专", "电子学院新校区": "微澜电子学院新校区",
    "电力学校": "长明电力学校", "经贸学校": "通衢经贸学校", "呼和浩特边防指挥学校": "边防指挥学校", "呼市卫校": "云岫卫校",
    "呼铁局司机学校": "铁路司机学校", "娜荷芽外语学校": "新芽外语学校", "盛乐足球学校": "盛乐绿茵足球学校", "好乐学校": "好乐星光学校",
    # 中学
    "一中高中部": "松涛中学高中部", "和林一中": "和林松涛中学", "二中": "云杉中学", "七中": "鹿鸣中学", "十六中": "听雨中学", "十八中": "含章中学",
    "二十八中": "怀瑾中学", "二十九中": "知秋中学", "三十一中": "临溪中学", "三十六中": "逐光中学", "四十中": "景行中学", "回中": "清和中学",
    "北京四中分校": "博远中学分校", "剑桥中学": "弘文中学", "呼市三十四中": "长风中学", "呼市二十二中": "南枝中学", "呼市五中": "砚池中学",
    "呼市十一中": "云帆中学", "呼市第三十中学": "向晚中学", "呼市第九中学": "九歌中学", "呼市第十中学": "拾光中学", "呼市第四十三中学": "北望中学",
    "呼市蒙校": "敕勒民族学校", "土默特中学": "阴山中学", "土默特学校": "阴山学校", "察哈尔中学": "牧云中学", "曙光中学": "晨曦中学",
    "蓝天中学": "碧空中学", "赛罕区民族中学": "赛罕清河民族中学", "实验中学东河校区": "格物实验中学东河校区", "托克托民族中学": "托克托河口中学",
    "托克托第一中学": "托克托云中中学", "托克托第三中学": "托克托远帆中学", "土左旗第一中学": "土左旗敕川中学", "第一中学": "清水河青岚中学",
    "第二中学": "沐阳中学", "枫叶双语学校": "红枫双语学校", "英华学校": "菁华学校", "锦盛达方圆学校": "方圆星光学校",
    # 小学、幼儿园
    "丁香路小学": "丁香小学", "东风路小学": "东篱小学", "什拉门更小学": "麦田小学", "保合少中心校": "保合少青苗学校", "八拜小学": "八拜青苗小学",
    "北垣街小学": "北垣启明小学", "南门外小学": "南门星火小学", "厂汉板中心校": "厂汉板青苗学校", "双河镇第一小学": "双河晨光小学",
    "双河镇第二小学": "双河春笋小学", "双河镇第三小学": "双河白鹭小学", "和林第二小学": "和林春晓小学", "土左旗回族小学": "土左旗清泉小学",
    "土左旗第四小学": "土左旗新苗小学", "巨华集团第二小学": "巨华春晓小学", "恒昌店巷小学": "恒昌春晓小学", "成吉思汗街小学": "北苑星光小学",
    "敕勒川绿地小学": "敕勒川新绿小学", "新华小学": "新华晨光小学", "新城区第一实验小学": "新城格致小学", "新城区青山小学": "新城望山小学",
    "滨河小学": "滨河白鹭小学", "百什户民族小学": "百什户青苗小学", "石东路小学": "石东向阳小学", "第一小学": "清水河晨光小学", "第二小学": "清水河春笋小学",
    "红旗小学": "红帆小学", "胜利街小学": "胜利星火小学", "西水磨小学": "西水磨青苗小学", "赛罕区民族小学": "赛罕清河小学", "赛罕区民航小学": "赛罕银翼小学",
    "达赖庄中心小学": "达赖庄青苗小学", "金桥小学": "金桥启航小学", "锡林南路小学": "锡林南星小学", "黄河少镇第一中心校": "黄合少青苗学校",
    "八一幼儿园": "小白杨幼儿园", "厚威幼儿园": "小星星幼儿园", "新城区第二幼儿园": "新城萤火幼儿园", "新城区第十四幼儿园": "新城蒲公英幼儿园",
    "玉泉区民族幼儿园": "玉泉小马驹幼儿园", "玉泉区第七幼儿园": "玉泉七色花幼儿园", "第二幼儿园": "清水河小松果幼儿园", "蒙古族幼儿园": "小骏马幼儿园",
    "贾家湾幼儿园": "贾家湾青苗幼儿园", "金桥幼儿园": "金桥小船幼儿园", "土左旗第一幼儿园": "土左旗小麦穗幼儿园",
    # 驾校
    "公交通和驾校": "公交平安驾校", "通和驾校": "平安驾校", "内蒙古圣邦驾校": "圣途驾校", "圆顺达驾校": "顺风驾校", "明辉驾校": "明路驾校",
    "畅骐驾校": "畅行驾校", "运昌驾校": "运通驾校", "金荣驾校": "金途驾校", "青安驾校": "青途驾校", "翔盛驾驶员培训学校": "翔途驾校",
}
_ORDER = sorted(ROOTS, key=len, reverse=True)
_SCHOOL = re.compile(r"小学|中学|幼儿园|学校|学院|大学|驾校|党校|团校|卫校|蒙校|中专|中心校|师大|农大|内大|工大|[一二三四五六七八九十]中$|回中$")
_KEEP = {"丝绸之路大道学苑街交叉口"}

# 同一处在数据里写法不一，或者名字后面带着站位说明
ALIAS = {"慧谷上品": "慧谷·上品", "铁骑新华名都": "铁骑·新华名都", "代洲营": "代州营", "云洲熙府": "云州熙府", "火车东站": "火车东客站",
         "呼市蒙医中医医院": "呼市中医蒙医医院", "临时站": "坝堰临时站"}

def rename(name):
    name = ALIAS.get(name, name)
    for real in _ORDER:
        if real in name:
            return name.replace(real, ROOTS[real])
    if _SCHOOL.search(name) and name not in _KEEP:
        raise SystemExit("还有真实校名没改写：" + name)
    return name

# ───────── 读 shapefile ─────────
def dbf(path):
    b = path.read_bytes()
    n, head, size = struct.unpack("<IHH", b[4:12])
    fields, o = [], 32
    while b[o] != 13:
        fields.append((b[o:o + 11].split(b"\0")[0].decode(), b[o + 16]))
        o += 32
    rows = []
    for i in range(n):
        q, row = head + i * size + 1, {}
        for key, width in fields:
            row[key] = b[q:q + width].decode("utf8", "ignore").strip(" \0")
            q += width
        rows.append(row)
    return rows

def shapes(path):
    b, o, out = path.read_bytes(), 100, []
    while o < len(b):
        words = struct.unpack(">I", b[o + 4:o + 8])[0]
        c = b[o + 8:o + 8 + 2 * words]
        o += 8 + 2 * words
        if struct.unpack("<I", c[:4])[0] % 10 == 1:
            out.append([struct.unpack("<dd", c[4:20])])
        else:
            parts, n = struct.unpack("<II", c[36:44])
            s = 44 + 4 * parts
            out.append([struct.unpack("<dd", c[s + 16 * i:s + 16 * i + 16]) for i in range(n)])
    return out

def flat(p):
    return ((p[0] - LON) * SX, -(p[1] - LAT) * SZ)

def thin(pts, tol=1.5):
    if len(pts) < 3: return pts
    (ax, ay), (bx, by) = pts[0], pts[-1]
    l = math.hypot(bx - ax, by - ay)
    far, at = -1, 0
    for i in range(1, len(pts) - 1):
        px, py = pts[i]
        d = abs((bx - ax) * (py - ay) - (by - ay) * (px - ax)) / l if l > 0.01 else math.hypot(px - ax, py - ay)
        if d > far: far, at = d, i
    if far <= tol: return [pts[0], pts[-1]]
    return thin(pts[:at + 1], tol)[:-1] + thin(pts[at:], tol)

# 航站楼前没有接上公路，游戏里的跑道又横在真实引道上，机场巴士改从跑道西头绕到楼前
AIRPORT_ROAD = [[11987, -4032], [11966, -3985], [11966, -3890], [11990, -3845], [12040, -3826], [12500, -3826], [12880, -3826], [13010, -3826]]
AIRPORT = "呼和浩特白塔国际机场"

def clock(t, other):
    return int(t[:2]) + int(t[2:4]) / 60 if len(t) == 4 else other

def main(folder):
    folder = pathlib.Path(folder)
    lines, tracks = dbf(folder / "hohhot_bus_routes.dbf"), shapes(folder / "hohhot_bus_routes.shp")
    stops = collections.defaultdict(list)
    for row, shape in zip(dbf(folder / "hohhot_bus_stops.dbf"), shapes(folder / "hohhot_bus_stops.shp")):
        stops[row["route_cn"]].append((int(row["sequence"]), rename(row["name_cn"]), flat(shape[0])))
    out = []
    for row, track in zip(lines, tracks):
        title = row["route_cn"]
        number, _, rest = title.partition("(")
        note = re.match(r"([^()]*)\)\(", rest)
        night = "夜间" in number
        price = row["basic_prc"] or "1"
        calls = sorted(stops[title])
        out.append({
            "n": number, "v": note[1] if note else "",
            "from": clock(row["start_time"], 21.5 if night else 6.5), "to": clock(row["end_time"], 23.5 if night else 20.0),
            "fare": max(1, round(float(price))), "ring": calls[0][1] == calls[-1][1],
            "p": [[round(x, 1), round(z, 1)] for x, z in thin([flat(p) for p in track])],
            "s": [[n, round(p[0], 1), round(p[1], 1)] for _, n, p in calls],
        })
        r = out[-1]
        if AIRPORT in (calls[0][1], calls[-1][1]):
            near = min(range(len(r["p"])), key=lambda i: math.dist(r["p"][i], AIRPORT_ROAD[0]))
            gate, metro = [AIRPORT, 12930, -3826], ["白塔西(地铁站)", 12120, -3826]
            if calls[0][1] == AIRPORT:
                r["p"], r["head"], r["s"] = [AIRPORT_ROAD[0]] + r["p"][near + 1:], AIRPORT_ROAD[::-1], [gate, metro] + r["s"][1:]
            else:
                r["p"], r["tail"], r["s"] = r["p"][:near] + [AIRPORT_ROAD[0]], AIRPORT_ROAD, r["s"][:-1] + [metro, gate]
    known = 地名.pairs()          # 学校以外的地名：对照表里有的照旧，新冒出来的按词表换
    swap, table = 地名.stops(known["村镇"]), {**known["公交线路"], **known["公交站"]}
    new = lambda name: table.get(name) or swap(name)
    for r in out:
        r["n"], r["v"] = new(r["n"]), new(r["v"]) if r["v"] else ""
        for s in r["s"]: s[0] = new(s[0])
    out.sort(key=lambda r: (r["n"], r["s"][0][0]))
    path = HERE / "数据" / "公交.json"
    path.write_text("[\n" + ",\n".join(json.dumps(r, ensure_ascii=False, separators=(",", ":")) for r in out) + "\n]\n", "utf8")
    print(len(out), "条单向线", sum(len(r["s"]) for r in out), "站次", path.stat().st_size // 1024, "KB")

if __name__ == "__main__":
    main(sys.argv[1])
