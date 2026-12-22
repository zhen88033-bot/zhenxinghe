"""把 工具/数据/公交.json 的真实走向贴到游戏路网上，每条线变成一串首尾相接的有向边。

    Godot --headless --path . --script res://工具/公交线网.gd -- 导出
    python 工具/公交匹配.py
    Godot --headless --path . --script res://工具/公交线网.gd -- 打包

改了道路（工具/生成地图.gd）以后要整套重跑。结果写在 .godot/公交/匹配.json，由打包那一步收进 资源/公交线网.res。
"""
import array, collections, heapq, json, math, multiprocessing, os, pathlib, sys

sys.stdout.reconfigure(encoding="utf8")
ROOT = pathlib.Path(__file__).parent.parent
WORK = ROOT / ".godot" / "公交"
NARROW = 4.0      # 公交最窄能走多宽的路
REACH = 45.0      # 路离真实走向多远以内算贴着
STRAY = 1600.0    # 路网缺一段时，最多绕多远
HOP = 48.0        # 双幅路的路口在路网里常常少一小截连接，隔这么近就当能直接开过去
PATCH = 1800.0    # 缺口比这短、又没有像样的绕法，就照真实走向补一段路

def load(name, kind):
    a = array.array(kind)
    a.frombytes((WORK / (name + ".bin")).read_bytes())
    return a

def prepare():
    """读一遍路网，返回处理单条线的函数和有向边的端点"""
    base = json.loads((ROOT / "工具/数据/市区.json").read_text("utf8"))["village"]
    raw = load("points", "f")
    pts = [(raw[i] + base[0], raw[i + 1] + base[1]) for i in range(0, len(raw), 2)]
    ends, widths, kinds, lv = load("edges", "i"), load("widths", "f"), load("kinds", "B"), load("levels", "f")
    n = len(ends)
    out = collections.defaultdict(list)
    length, mid, heading = [0.0] * n, [None] * n, [None] * n
    grid = collections.defaultdict(list)
    for e in range(n):
        a, b = pts[ends[e]], pts[ends[e ^ 1]]
        length[e] = max(0.05, math.dist(a, b))
        heading[e] = ((b[0] - a[0]) / length[e], (b[1] - a[1]) / length[e])
        mid[e] = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if widths[e >> 1] < NARROW or (e & 1 and kinds[e >> 1] & 8) or (kinds[e >> 1] & 7) == 6: continue
        out[ends[e]].append(e)
        grid[int(mid[e][0] // 100), int(mid[e][1] // 100)].append(e)
    hubs = collections.defaultdict(list)
    for v in list(out): hubs[int(pts[v][0] // 50), int(pts[v][1] // 50)].append(v)
    hops = {}
    def jumps(e):
        """从边 e 的头能跳接到哪些边：[(边, 隔多远)]"""
        u = ends[e ^ 1]
        if e in hops: return hops[e]
        p, y, r = pts[u], level(e, 1), []
        for x in (-1, 0, 1):
            for z in (-1, 0, 1):
                for v in hubs.get((int(p[0] // 50) + x, int(p[1] // 50) + z), ()):
                    far = math.dist(p, pts[v])
                    if v == u or far > HOP: continue
                    ahead = (pts[v][0] - p[0]) * heading[e][0] + (pts[v][1] - p[1]) * heading[e][1]
                    if ahead < -0.6 * far: continue
                    r += [(f, far) for f in out[v] if f != e ^ 1 and f != e and abs(level(f, 0) - y) < 0.9]
        hops[e] = r
        return r
    level = lambda e, k: lv[(e >> 1) * 2 + ((e & 1) ^ k)]

    def foot(a, b, x, z):
        l = max(0.05, math.dist(a, b))
        h = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
        t = min(l, max(0.0, (x - a[0]) * h[0] + (z - a[1]) * h[1]))
        return math.hypot(a[0] + h[0] * t - x, a[1] + h[1] * t - z), t

    def lifted(e, k):
        """在桥上、高架上。市区地面是平的，按高度认；郊外的高度里含着地形，只认快速路"""
        x, z = mid[e]
        if abs(x) < 12500 and -10000 < z < 13500: return level(e, k) > 0.6
        return (kinds[e >> 1] & 7) == 0

    # 沿途要停站，桥上停不了，能走地面就走地面
    toll = [0.0] * n
    for e in range(n): toll[e] = 1.8 if lifted(e, 0) and lifted(e, 1) else 1.0

    def match(track):
        # 每 10 米取一点，记下走了多远和朝哪边
        samples, s = [], 0.0
        for a, b in zip(track, track[1:]):
            l = math.dist(a, b)
            if l < 0.01: continue
            d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
            k = 0.0
            while k < l:
                samples.append((a[0] + d[0] * k, a[1] + d[1] * k, s + k, d))
                k += 10
            s += l
        total = s
        cells = collections.defaultdict(list)
        for q in samples: cells[int(q[0] // 50), int(q[1] // 50)].append(q)
        memo = {}
        def spots(e):
            """这条边贴着走向的哪几处：[(离多远, 走到哪)]，来回经过两次就有两处"""
            if e in memo: return memo[e]
            m, d, best = mid[e], heading[e], {}
            cx, cz = int(m[0] // 50), int(m[1] // 50)
            for x in range(cx - 1, cx + 2):
                for z in range(cz - 1, cz + 2):
                    for q in cells.get((x, z), ()):
                        far = math.hypot(q[0] - m[0], q[1] - m[1])
                        if far > REACH or q[3][0] * d[0] + q[3][1] * d[1] < 0.35: continue
                        k = int(q[2] // 150)
                        if k not in best or far < best[k][0]: best[k] = (far, q[2])
            memo[e] = list(best.values())
            return memo[e]
        heap, seen, came, tie = [], {}, {}, 0
        near = set()
        for q in samples[:12]:
            for x in (-1, 0, 1):
                for z in (-1, 0, 1): near.update(grid.get((int(q[0] // 100) + x, int(q[1] // 100) + z), ()))
        for e in near:
            for far, at in spots(e):
                if at < 260: heapq.heappush(heap, (at * 2 + length[e] * (1 + (far / 14) ** 2), tie := tie + 1, e, at, 0.0, None))
        best_key, best_at, count = None, -1, 0
        while heap:
            cost, _, e, at, lost, prev = heapq.heappop(heap)
            key = (e, int(at // 60), lost > 0)
            if key in seen: continue
            seen[key], came[key] = cost, (prev, at)
            count += 1
            if lost == 0 and at > best_at: best_key, best_at = key, at
            if at > total - 45 or count > 120000: break
            for f, far in jumps(e):
                step = (length[e] + length[f]) / 2 + far
                for off, to in spots(f):
                    if to < at - 40 or to > at + step * 1.6 + 130 + lost * 1.7: continue
                    c = length[f] * toll[f] * (1 + (off / 14) ** 2) + abs(to - at - step) * 0.8 + 90 + far * 4
                    heapq.heappush(heap, (cost + c, tie := tie + 1, f, max(at, to), 0.0, key))
            for f in out[ends[e ^ 1]]:
                if f == e ^ 1 or abs(level(f, 0) - level(e, 1)) > 0.9: continue
                turn = heading[e][0] * heading[f][0] + heading[e][1] * heading[f][1]
                extra = 0 if turn > 0.5 else (15 if turn > -0.6 else 160)
                step = (length[e] + length[f]) / 2
                narrow = toll[f] * (1.5 if widths[f >> 1] < 5.5 else 1.0)
                hit = False
                for far, to in spots(f):
                    if to < at - 40 or to > at + step * 1.6 + 130 + lost * 1.7: continue
                    hit = True
                    c = length[f] * narrow * (1 + (far / 14) ** 2) + abs(to - at - step) * (0.35 if lost else 0.8) + extra
                    heapq.heappush(heap, (cost + c, tie := tie + 1, f, max(at, to), 0.0, key))
                if not hit and lost + length[f] < STRAY:
                    heapq.heappush(heap, (cost + length[f] * 7 + extra, tie := tie + 1, f, at, lost + length[f], key))
        if best_key is None: return [], [], 0, total
        chain, ats, key = [], [], best_key
        while key:
            chain.append(key[0])
            ats.append(came[key][1])
            key = came[key][0]
        return chain[::-1], ats[::-1], best_at, total

    def bridge(a, b, limit):
        """从边 a 的头开到边 b，不掉头。返回中间那几条边，走不通是 None"""
        goal = mid[b]
        heap, seen, back = [(math.dist(mid[a], goal), 0.0, a, None)], set(), {}
        while heap:
            _, cost, e, prev = heapq.heappop(heap)
            if e in seen: continue
            seen.add(e)
            back[e] = prev
            if e == b:
                chain, e = [], back[b]
                while e is not None and e != a:
                    chain.append(e)
                    e = back[e]
                return chain[::-1]
            if cost > limit: return None
            for f in out[ends[e ^ 1]]:
                if f == e ^ 1 or f in seen or abs(level(f, 0) - level(e, 1)) > 0.9: continue
                c = cost + length[f]
                heapq.heappush(heap, (c + math.dist(mid[f], goal), c, f, e))
            for f, far in jumps(e):
                if f in seen: continue
                c = cost + length[f] + 200 + far * 4
                heapq.heappush(heap, (c + math.dist(mid[f], goal), c, f, e))
        return None

    def cut_out(track, a, b):
        """真实走向上从 a 米到 b 米的那一段，每 12 米一点"""
        found, s = [], 0.0
        for p, q in zip(track, track[1:]):
            l = math.dist(p, q)
            if l > 0.01:
                for k in range(int(l // 12) + 1):
                    t = k * 12 / l
                    if a <= s + k * 12 <= b: found.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
            s += l
        return found

    def rest_of(track, cut):
        s, rest = 0.0, []
        for a, b in zip(track, track[1:]):
            l = math.dist(a, b)
            if s + l > cut:
                if not rest: rest.append((a[0] + (b[0] - a[0]) * max(0, cut - s) / l, a[1] + (b[1] - a[1]) * max(0, cut - s) / l))
                rest.append(b)
            s += l
        return rest

    span = lambda chain: sum(length[e] for e in chain)
    along = lambda line: sum(math.dist(a, b) for a, b in zip(line, line[1:]))

    def solve(r):
        track, pieces, base = [tuple(p) for p in r["p"]], [], 0.0
        full = along(r["p"])
        # 路网断开的地方分段贴，再沿游戏里有的路接起来；接不上的留最长的一段
        for guard in range(150):
            if len(track) < 2: break
            chain, ats, got, total = match(track)
            good = chain and got - ats[0] > 250
            if good: pieces.append((chain, base + ats[0], base + ats[-1]))
            if got > total - 60: break
            cut = got + 60 if good else 150
            track = rest_of(track, cut)
            base += cut
        if not pieces: return None, (0, r["n"], r["s"][0][0], r["s"][-1][0])
        joined, upto = [[pieces[0][0], {}]], pieces[0][2]    # [边, {第几条边之后: 补的路}]
        for piece, begin, finish in pieces[1:]:
            last, fills = joined[-1]
            link = None
            gap = math.dist(pts[ends[last[-1] ^ 1]], pts[ends[piece[0]]])
            # 断头处可能多贴了一小截、拐错了匝道，退几条边再接
            for drop, skip in ((0, 0), (3, 0), (0, 3), (6, 2), (2, 6), (12, 0), (0, 12), (12, 8), (24, 4)):
                if len(last) <= drop + 3 or len(piece) <= skip + 3: continue
                if any(k >= len(last) - 1 - drop for k in fills): continue
                way = bridge(last[len(last) - 1 - drop], piece[skip], gap * 2 + 3000)
                if way is None: continue
                cost = span(way) + span(last[len(last) - drop:]) + span(piece[:skip])
                if link is None or cost < link[0] - 60: link = (cost, last[:len(last) - drop] + way + piece[skip:])
                if link[0] < gap * 1.6 + 500: break
            # 缺口一头落在匝道上时，先退到地面再补
            low = [piece, last]
            while link is None and lifted(low[0][0], 0) and len(low[0]) > 6: low[0] = low[0][1:]
            while link is None and lifted(low[1][-1], 1) and len(low[1]) > 6 and not any(k >= len(low[1]) - 2 for k in fills): low[1] = low[1][:-1]
            if low[0] is not piece or low[1] is not last:
                ends_ = pts[ends[low[1][-1] ^ 1]], pts[ends[low[0][0]]]
                if math.dist(*ends_) < 500:
                    begin += span(piece) - span(low[0])
                    upto -= span(last) - span(low[1])
                    piece, last, gap = low[0], low[1], math.dist(*ends_)
            flat = abs(level(last[-1], 1) - level(piece[0], 0)) < 0.9 and not lifted(piece[0], 0)
            if gap <= PATCH and flat and begin - upto < PATCH * 1.4 and (link is None or link[0] > gap * 1.6 + 500):
                fills[len(last) - 1] = [pts[ends[last[-1] ^ 1]]] + cut_out(r["p"], upto + 25, begin - 25) + [pts[ends[piece[0]]]]
                joined[-1][0] = last + piece
            elif link: joined[-1][0] = link[1]
            else:
                if os.environ.get("BREAKS"): print("断", r["n"], round(gap), [round(v) for v in pts[ends[last[-1] ^ 1]] + pts[ends[piece[0]]]], round(level(last[-1], 1), 1), round(level(piece[0], 0), 1), flush=True)
                joined.append([piece, {}])
            upto = finish
        chain, fills = max(joined, key=lambda q: span(q[0]))
        # 补的路夹在边中间，站点可以落在边上，也可以落在补的路上
        road = []
        if r.get("head"): road.append(r["head"])
        for i, e in enumerate(chain):
            road.append(e)
            if i in fills: road.append(fills[i])
        if r.get("tail"): road.append(r["tail"])
        size = sum(length[e] if isinstance(e, int) else along(e) for e in road)
        calls = seat(road, r["s"])
        lack = None
        if size < full * 0.93 or len(calls) < len(r["s"]) * 0.93:
            lack = (round(size / full, 2), r["n"], r["s"][0][0], r["s"][-1][0], len(calls), len(r["s"]))
        if len(calls) < 2: return None, lack
        return pack(r, road, calls), lack

    def spot(e, x, z):
        """站点投到一段路上：(离多远, 沿路多少米)"""
        if isinstance(e, int): return foot(pts[ends[e]], pts[ends[e ^ 1]], x, z)
        best, s = (1e9, 0.0), 0.0
        for a, b in zip(e, e[1:]):
            far, t = foot(a, b, x, z)
            if far < best[0]: best = (far, s + t)
            s += math.dist(a, b)
        return best

    def seat(road, stops):
        """站点按顺序落到路上：站序不能倒，离真实位置越近越好。返回 [(第几站, 第几段, 沿路多少米)]"""
        run, d = [], 0.0
        for e in road:
            run.append(d)
            d += length[e] if isinstance(e, int) else along(e)
        table = [(0.0, 0.0, None)]                          # (代价, 走到哪, 回指)
        for k, (name, x, z) in enumerate(stops):
            fresh = [(cost + 200, at, back) for cost, at, back in table]   # 这一站贴不上，跳过
            for i, e in enumerate(road):
                if isinstance(e, int):
                    m = mid[e]
                    if abs(m[0] - x) > 250 or abs(m[1] - z) > 250 or lifted(e, 0) or lifted(e, 1): continue    # 不在桥上停
                far, t = spot(e, x, z)
                if far > (220 if isinstance(e, int) else 40): continue
                prev = min((q for q in table if q[1] + 40 < run[i] + t or q[2] is None), key=lambda q: q[0], default=None)
                if prev: fresh.append((prev[0] + far, run[i] + t, (k, i, t, prev[2])))
            fresh.sort(key=lambda q: q[0])
            table = fresh[:60]
        calls, node = [], min(table, key=lambda q: q[0])[2]
        while node:
            calls.append(node[:3])
            node = node[3]
        return calls[::-1]

    into = collections.defaultdict(list)
    for v in list(out):
        for e in out[v]: into[ends[e ^ 1]].append(e)

    def spare(e, back):
        """头站前、末站后再多走三四百米：车从远处开来，收车后开远了才不见"""
        found, d = [], 0.0
        while d < 380:
            ways = into[ends[e]] if back else out[ends[e ^ 1]]
            best, score = None, 0.2
            for f in ways:
                if f >> 1 == e >> 1 or f in found: continue
                a, b = (f, e) if back else (e, f)
                turn = heading[a][0] * heading[b][0] + heading[a][1] * heading[b][1]
                if turn > score and abs(level(b, 0) - level(a, 1)) < 0.9 and widths[f >> 1] >= 5: best, score = f, turn
            if best is None: break
            found.append(best)
            d += length[best]
            e = best
        return found[::-1] if back else found

    def pack(r, road, calls):
        # 头站前、末站后的路不跑
        first, final = calls[0][1], calls[-1][1]
        road = road[first:final + 1]
        before = spare(road[0], True) if isinstance(road[0], int) else []
        after = spare(road[-1], False) if isinstance(road[-1], int) else []
        q = {k: r[k] for k in ("n", "v", "from", "to", "fare")}
        q["ring"] = r["ring"] and calls[0][0] == 0 and calls[-1][0] == len(r["s"]) - 1
        q["e"] = before + [e if isinstance(e, int) else [[round(x, 1), round(z, 1)] for x, z in e] for e in road] + after
        q["s"] = [[r["s"][k][0], i - first + len(before), round(t, 1)] for k, i, t in calls]
        if "own" in r: q["own"] = 1
        return q

    def settle(result):
        """真实线路盖不到的地方：几条社区线、布袋沟的客运线，再给每个没站的村子接一条村村通。标 own，不冒充真实线路"""
        def where(call, road):
            e, t = road[call[1]], call[2]
            a, b = (pts[ends[e]], pts[ends[e ^ 1]]) if isinstance(e, int) else (e[0], e[1])
            l = max(0.05, math.dist(a, b))
            return a[0] + (b[0] - a[0]) * t / l, a[1] + (b[1] - a[1]) * t / l
        known, anchors = {}, []
        for r in result:
            for c in r["s"]:
                known.setdefault(c[0], where(c, r["e"]))
                if isinstance(r["e"][c[1]], int): anchors.append((c[0], r["e"][c[1]]))
        towns = json.loads((ROOT / "工具/数据/市区.json").read_text("utf8"))["villages"]
        towns = [v for v in towns if v[0]]
        def doors(x, z, reach, count=6):
            """站点附近能停车的有向边，近的在前"""
            r, k = [], int(reach // 100) + 1
            for cx in range(int(x // 100) - k, int(x // 100) + k + 1):
                for cz in range(int(z // 100) - k, int(z // 100) + k + 1):
                    for e in grid.get((cx, cz), ()):
                        far = foot(pts[ends[e]], pts[ends[e ^ 1]], x, z)[0]
                        if far <= reach and not lifted(e, 0) and not lifted(e, 1): r.append((far, e))
            return [(d, e) for d, e in sorted(r)[:count]]
        def trip(stops, reach=450):
            """依次经过这些站的路，走不通是 None"""
            table = [(d, [e]) for d, e in doors(*stops[0][1:], reach)]
            for a, b in zip(stops, stops[1:]):
                fresh, crow = [], math.dist(a[1:], b[1:])
                for d, e in doors(*b[1:], reach, 4):
                    best = None
                    for cost, chain in table[:4]:
                        way = [] if chain[-1] == e else bridge(chain[-1], e, crow * 2.2 + 2500)
                        if way is None: continue
                        c = cost + span(way) + d * 3
                        if best is None or c < best[0]: best = (c, chain + way + ([e] if chain[-1] != e else []))
                    if best: fresh.append(best)
                if not fresh: return None
                table = sorted(fresh, key=lambda q: q[0])
            return table[0][1]
        def passing(chain, gap, reach, taken):
            """沿路经过的村子"""
            found, s, last = [], 0.0, -gap
            for e in chain:
                m = mid[e]
                for v in towns:
                    if v[0] not in taken and s - last >= gap and math.dist(m, v[1:]) < reach and not lifted(e, 0):
                        taken.add(v[0])
                        found.append((v[0], m[0], m[1]))
                        last = s
                s += length[e]
            return found
        made = []
        def open_line(number, stops, first=6.5, final=19.0, fare=1, fill=0):
            chain = trip(stops)
            if chain is None:
                print("补线走不通", number, [q[0] for q in stops])
                return
            if fill:
                extra = passing(chain[8:-8], fill, 420, {q[0] for q in stops})
                run, d = {}, 0.0
                for e in chain:
                    run.setdefault(e, d)
                    d += length[e]
                line = [pts[ends[e]] for e in chain]
                order = lambda q: min(range(len(line)), key=lambda i: math.dist(line[i], q[1:]))
                stops = [stops[0]] + sorted(stops[1:-1] + extra, key=order) + [stops[-1]]
            for way in (stops, stops[::-1]):
                road = chain if way is stops else trip(way)
                if road is None: continue
                r = {"n": number, "v": "", "from": first, "to": final, "fare": fare, "ring": False, "s": way, "own": 1}
                calls = seat(road, way)
                if len(calls) > 1: made.append(pack(r, road, calls))
        at = lambda name: (name, *known[name])
        home = ("布袋沟", -7501, 53830)
        open_line("布和客运", [home, at("西营子"), at("和林汽车站")], 6.0, 19.5, 5, 2200)
        open_line("呼布客运", [home, at("旧城北门"), at("呼和浩特站")], 6.0, 19.0, 12, 5000)
        open_line("社区26路", [at("桃李文苑"), ("星河大学南校区东门", 2060, 6925), ("大黑河骑行道", 187, 9505), at("内蒙古黄河工程局")])
        open_line("社区27路", [at("呼市城管执法局"), ("阿尔山路(地铁站)", 6914, 7573), at("星河大学南校区北门")])
        open_line("社区28路", [at("机场家属区"), ("白塔(地铁站)", 13082, -4379), ("白塔西(地铁站)", 12044, -4050), at("黑土凹村")])
        open_line("观景台专线", [at("坝口子村"), ("大青山观景台(山脚)", -1628, -7289)], 7.0, 18.0, 2)
        # 从已有车站往外长出一棵最短路的树，挑最远的没站的村子当终点，沿路的村子顺带都有站
        def covered(v):
            for r in result + made:
                for c in r["s"]:
                    if math.dist(where(c, r["e"]), v[1:]) < 900: return True
            return False
        left = {v[0]: v for v in towns if not covered(v)}
        for r in made: anchors += [(c[0], r["e"][c[1]]) for c in r["s"] if isinstance(r["e"][c[1]], int)]
        gates = {}
        for name, v in list(left.items()):
            near_ = doors(v[1], v[2], 1300, 1)
            if near_: gates[name] = near_[0][1]
            else: del left[name]
        print("待接的村子", len(left), "附近没路的", len([v for v in towns if not covered(v)]) - len(left))
        serial, tries = 0, 0
        while left and tries < 40:
            tries += 1
            heap, cost, back = [], {}, {}
            for name, e in anchors: heapq.heappush(heap, (0.0, e, None, name))
            root = {}
            while heap:
                c, e, prev, name = heapq.heappop(heap)
                if e in cost: continue
                cost[e], back[e], root[e] = c, prev, name
                if c > 42000: continue
                for f in out[ends[e ^ 1]]:
                    if f != e ^ 1 and f not in cost and abs(level(f, 0) - level(e, 1)) < 0.9: heapq.heappush(heap, (c + length[f], f, e, name))
                for f, far in jumps(e):
                    if f not in cost: heapq.heappush(heap, (c + length[f] + 200 + far * 4, f, e, name))
            reach = {n: min(cost.get(g, 1e9), cost.get(g ^ 1, 1e9)) for n, g in gates.items() if n in left}
            reach = {n: c for n, c in reach.items() if c < 1e9}
            if not reach:
                print("路网到不了", len(left), [(n, [round(q) for q in left[n][1:]]) for n in list(left)[:12]])
                break
            # 一轮多开几条互不相干的线，省得每条都重算一棵树
            opened, used = 0, set()
            for name in sorted(reach, key=lambda n: -reach[n]):
                if name not in left: continue
                e = min((gates[name], gates[name] ^ 1), key=lambda q: cost.get(q, 1e9))
                chain = []
                while e is not None:
                    chain.append(e)
                    e = back[e]
                chain.reverse()
                if any(q in used or q ^ 1 in used for q in chain[4:]): continue
                hub = (root[chain[0]], *mid[chain[0]])
                stops = [hub] + [q for q in passing(chain[3:], 500, 700, {hub[0]} | {v[0] for v in towns if v[0] not in left}) if q[0] != name] + [(name, *mid[chain[-1]])]
                before = len(made)
                open_line("村村通%d路" % (serial + 1), stops, 6.5, 18.5, 2)
                for q in stops: left.pop(q[0], None)
                if len(made) > before:
                    serial += 1
                    opened += 1
                    used.update(chain)
                    for r in made[before:]: anchors += [(c[0], r["e"][c[1]]) for c in r["s"] if isinstance(r["e"][c[1]], int)]
            if not opened: break
        print("补线", len(made), "条单向，其中村村通", serial, "条；还没站的村子", len([v for v in towns if not covered(v)]))
        return made

    return solve, ends, settle

def around_walls(result):
    """补的路是照真实走向画的，游戏里那儿可能盖着楼。压到楼的重新找一条绕得开的"""
    raw, walls = load("boxes", "f"), collections.defaultdict(list)
    for i in range(0, len(raw), 7):
        x, z, hx, hz, yaw, y0 = raw[i:i + 6]
        if hx <= 0 or y0 > 3: continue
        r = math.hypot(hx, hz) + 8
        for cx in range(int((x - r) // 50), int((x + r) // 50) + 1):
            for cz in range(int((z - r) // 50), int((z + r) // 50) + 1): walls[cx, cz].append((x, z, hx, hz, math.cos(yaw), math.sin(yaw)))
    def blocked(x, z, room=5.0):
        for bx, bz, hx, hz, c, s in walls.get((int(x // 50), int(z // 50)), ()):
            dx, dz = x - bx, z - bz
            if abs(dx * c - dz * s) < hx + room and abs(dx * s + dz * c) < hz + room: return True
        return False
    def clear(a, b, room=5.0):
        n = max(1, int(math.dist(a, b) // 2))
        return not any(blocked(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, room) for i in range(n + 1))
    done = {}
    def redo(line):
        for room, slack in ((5.0, 14), (3.0, 14), (3.0, 45), (2.2, 60)):
            found = search(line, room, slack)
            if found: return found
        return None
    def search(line, room, slack):
        if all(clear(a, b, 1.5) for a, b in zip(line, line[1:])): return line
        G, start, goal = 5.0, line[0], line[-1]
        node = lambda p: (round(p[0] / G), round(p[1] / G))
        at = lambda n: (n[0] * G, n[1] * G)
        loose = lambda p: math.dist(p, start) < slack or math.dist(p, goal) < slack    # 两头接路的地方本来就挨着楼
        heap, seen, back = [(0.0, 0.0, node(start), None)], set(), {}
        while heap:
            _, cost, n, prev = heapq.heappop(heap)
            if n in seen: continue
            seen.add(n)
            back[n] = prev
            if n == node(goal): break
            if len(seen) > 60000: return None
            for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                m = (n[0] + dx, n[1] + dz)
                if m in seen or (blocked(*at(m), room) and not loose(at(m))): continue
                c = cost + G * math.hypot(dx, dz)
                heapq.heappush(heap, (c + math.dist(at(m), goal), c, m, n))
        else: return None
        path, n = [], node(goal)
        while n:
            path.append(at(n))
            n = back[n]
        path = [start] + path[::-1][1:-1] + [goal]
        # 拉直
        out, i = [start], 0
        while i < len(path) - 1:
            j = len(path) - 1
            while j > i + 1 and not clear(path[i], path[j], room): j -= 1
            out.append(path[j])
            i = j
        return out
    size = lambda line: sum(math.dist(a, b) for a, b in zip(line, line[1:]))
    for r in result:
        for i, e in enumerate(r["e"]):
            if not isinstance(e, list): continue
            key = json.dumps(e)
            if key not in done:
                done[key] = redo([tuple(p) for p in e])
                if done[key] is None: print("补路绕不开楼", r["n"], e[0], e[-1])
            if done[key] is None: continue
            fresh = [[round(x, 1), round(z, 1)] for x, z in done[key]]
            for c in r["s"]:
                if c[1] == i: c[2] = round(c[2] * size(fresh) / max(0.1, size(e)), 1)
            r["e"][i] = fresh
    print("补路改道", sum(1 for k, v in done.items() if v and len(v) != len(json.loads(k))), "段")

_solve = None
def work(r):
    global _solve
    if _solve is None: _solve = prepare()[0]
    return _solve(r)

def main():
    routes = json.loads((ROOT / "工具/数据/公交.json").read_text("utf8"))
    _, ends, settle = prepare()
    keep = WORK / "真实线.json"
    if "补线" in sys.argv and keep.exists(): done = json.loads(keep.read_text("utf8"))    # 只重做补线
    else:
        with multiprocessing.Pool(min(6, max(1, (os.cpu_count() or 4) // 2))) as pool: done = pool.map(work, routes, chunksize=6)
        keep.write_text(json.dumps(done), "utf8")
    result, short = [q for q, _ in done if q], [q for _, q in done if q]
    result += settle(result)
    around_walls(result)
    (WORK / "匹配.json").write_text(json.dumps(result, ensure_ascii=False, separators=(",", ":")), "utf8")
    print(len(result), "条贴好", sum(len(r["s"]) for r in result), "站次；没贴全的", len(short))
    holes = {json.dumps(v) for r in result for v in r["e"] if isinstance(v, list)}
    print("补路", len(holes), "段；跳接", len({(a, b) for r in result for a, b in zip(r["e"], r["e"][1:]) if isinstance(a, int) and isinstance(b, int) and ends[a ^ 1] != ends[b]}), "处")
    for q in sorted(short, key=lambda q: q[0]): print(*q)

if __name__ == "__main__": main()
