"""축으로 바로 읽을 수 없는 차트의 검사 - verify_charts.py 가 쓴다.

그림에서 되읽는 방법은 차트의 종류마다 다르다: 색띠의 색, 각도와 반지름, 길이의 비, 이어진 자리,
3차원은 그려진 상자와 눈금으로 투영을 풀어 자료를 그 자리에 놓아 본다.
검사는 (그림, 자료, 기록) 을 받아 기록에 어긋난 것을 적는다.
"""
import copy, datetime, math, re
import numpy as np

# 색띠의 정의(0..1 의 자리와 색) - Charting.Color 가 정한 것. Jet 과 Hot 은 흔히 쓰는 것과 자리가 조금 다르다.
SCALES = {
    'Viridis': [(0, (68, 1, 84)), (.25, (59, 82, 139)), (.5, (33, 145, 140)), (.75, (94, 201, 98)), (1, (253, 231, 37))],
    'Jet': [(0, (0, 0, 131)), (.25, (0, 153, 255)), (.5, (60, 255, 60)), (.75, (255, 195, 0)), (1, (130, 0, 0))],
    'Hot': [(0, (0, 0, 0)), (.4, (230, 0, 0)), (.75, (255, 210, 0)), (1, (255, 255, 255))],
}
BACKGROUND = ('rgb(243,243,243)', 'rgb(229,229,229)', 'rgb(136,136,136)')


class Record:
    def __init__(self):
        self.problems, self.count, self.error = [], 0, 0.0

    def near(self, got, want, what, limit=1.5):
        """좌표들이 limit 픽셀 안에서 같은가"""
        got, want = np.asarray(got, float), np.asarray(want, float)
        if got.shape != want.shape:
            return self.fail(f'{what}: {len(got)}개, 자료는 {len(want)}개')
        if got.size == 0:
            return self.fail(f'{what}: 없음')
        off = np.abs(got - want)
        self.count += len(want) if want.ndim else 1
        self.error = max(self.error, float(off.max()) / limit * 1.5)
        if not off.max() <= limit:
            self.fail(f'{what}: {int((off > limit).sum())}개가 어긋남, 가장 큰 것 {off.max():.2f}(허용 {limit})')

    def same(self, got, want, what):
        self.count += len(want) if isinstance(want, (list, dict, set)) else 1
        if got != want:
            if isinstance(want, list) and len(got) == len(want):
                got, want = next((g, w) for g, w in zip(got, want) if g != w)
            self.fail(f'{what}: 그림 {str(got)[:60]}, 자료 {str(want)[:60]}')

    def linear(self, got, values, what, limit=1.5):
        """자리가 값의 일차식인가. 기울기와 절편을 돌려준다."""
        got, values = np.asarray(got, float), np.asarray(values, float)
        if len(got) != len(values):
            self.fail(f'{what}: {len(got)}개, 자료는 {len(values)}개')
            return 0, 0
        k, b = np.polyfit(values, got, 1)
        self.near(got, k * values + b, what, limit)
        return k, b

    def ratio(self, got, values, what, limit=0.01):
        """크기가 값에 비례하는가(가장 큰 것에 견준 어긋남)"""
        got, values = np.asarray(got, float), np.asarray(values, float)
        if len(got) != len(values):
            return self.fail(f'{what}: {len(got)}개, 자료는 {len(values)}개')
        k = got @ values / (values @ values)
        self.near(got / k / values.max(), values / values.max(), what, limit)

    def fail(self, text):
        self.problems.append(text)


def rgb(text):
    return tuple(int(v) for v in re.findall(r'\d+', text)[:3])


def scale_color(name, t):
    stops = SCALES[name]
    return [np.interp(t, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)]


def colors(r, shapes, values, name, what, low=None, high=None):
    values = np.array(values, float)
    low, high = values.min() if low is None else low, values.max() if high is None else high
    want = np.array(scale_color(name, (values - low) / (high - low))).T
    r.near([rgb(s.color) for s in shapes], want, what + ' 색', 3)


def marks(d, kind, fill=True, color=None):
    return [s for s in d.shapes if s.clipped and s.kind == kind and s.fill == fill and s.color not in BACKGROUND and (color is None or s.color == color)]


def middle(s): return ((s.box[0] + s.box[2]) / 2, (s.box[1] + s.box[3]) / 2)
def middles(shapes): return [middle(s) for s in shapes]
def area(s):
    p = np.array(s.poly)
    return abs(np.dot(p[:, 0], np.roll(p[:, 1], 1)) - np.dot(p[:, 1], np.roll(p[:, 0], 1))) / 2


def panel(d, i):
    """i 번째 그림 영역만 본 그림"""
    view = copy.copy(d)
    x0, y0, x1, y1 = view.plot = d.clips[i]
    near = lambda x, y: x0 - 30 < x < x1 + 12 and y0 - 14 < y < y1 + 30
    view.texts = [t for t in d.texts if near(t.x, t.y)]
    view.shapes = [s for s in d.shapes if s.clipped == view.plot or s.clipped is None and s.box[0] >= x0 - 8 and s.box[2] <= x1 + 8 and near(*middle(s))]
    return view


def day(text):
    return datetime.date(*map(int, text[:10].split('-'))).toordinal()


def number(text):
    found = re.search(r'-?\d[\d,]*\.?\d*', text)
    return float(found.group().replace(',', '')) if found else None


# ---- 격자와 색 ----

def heatmap(d, data, r):
    x, y = d.ruler('bottom')[0], d.ruler('left', [f'{m}월' for m in range(1, 13)])[0]
    cells = marks(d, 'rect')
    places = [(j, i) for i in range(12) for j in range(24)]
    r.near(middles(cells), [(x(j), y(i)) for j, i in places], '칸 자리')
    colors(r, cells, np.ravel(data['temperature']), 'Jet', '칸')


def calendar(d, data, r):
    cells = marks(d, 'rect')
    r.linear([middle(s)[0] for s in cells], [i // 7 for i in range(len(data['mean']))], '주')
    r.linear([middle(s)[1] for s in cells], [i % 7 for i in range(len(data['mean']))], '요일')
    colors(r, cells, data['mean'], 'Jet', '날')


def image(d, data, r):
    want = np.array([[[int(row[i + k:i + k + 2], 16) for k in (0, 2, 4)] for i in range(0, len(row), 6)] for row in data['rows']])
    box, pixels = d.images[0]
    r.near(box, d.plot, '그림 자리')
    # 그림은 자료의 한 칸을 정수 배의 화소로 옮긴 것이다
    down, across = (max(1, pixels.shape[k] // want.shape[k]) for k in (0, 1))
    big = want.repeat(down, 0).repeat(across, 1)
    r.near(pixels.shape[:2], big.shape[:2], '그림 크기', 0.5)
    r.near(pixels[..., :3].reshape(-1, 3).tolist(), big.reshape(-1, 3).tolist(), '화소 색', 0.5)


def density(d, data, r):
    counts, _, _ = np.histogram2d(data['waiting'], data['duration'], 16)
    cells = marks(d, 'rect')
    k, _ = r.linear([middle(s)[0] for s in cells], [j for _ in range(16) for j in range(16)], '열')
    ys = [middle(s)[1] for s in cells]
    up = ys[0] > ys[-1]
    r.linear(ys, [i for i in range(16) for _ in range(16)], '행')
    if len(cells) == 256:
        # 위에서 아래로 그렸으면 첫 행이 가장 큰 값이다
        colors(r, cells, np.ravel(counts if up else counts[::-1]), 'Hot', '칸')


def contour(d, data, r):
    """선의 끝은 격자의 변 위에 있다. 그 자리의 높이가 같은 색끼리 같아야 한다."""
    x, y = d.ruler('bottom')[0], d.ruler('left')[0]
    lon, lat, z = np.array(data['longitude']), np.array(data['latitude']), np.array(data['elevation'], float)
    kx, ky = (x(127) - x(126)), (y(34) - y(33))
    levels = {}
    for s in marks(d, 'line', False):
        for px, py in s.points:
            u = np.interp(126 + (px - x(126)) / kx, lon, range(len(lon)))
            v = np.interp(33 + (py - y(33)) / ky, lat, range(len(lat)))
            i, j = min(int(v), len(lat) - 2), min(int(u), len(lon) - 2)
            a, b = v - i, u - j
            height = (z[i, j] * (1 - b) + z[i, j + 1] * b) * (1 - a) + (z[i + 1, j] * (1 - b) + z[i + 1, j + 1] * b) * a
            levels.setdefault(s.color, []).append(height)
    spread = [np.percentile(np.abs(np.array(v) - np.median(v)), 95) for v in levels.values()]
    r.near(spread, [0] * len(spread), '같은 선의 높이 차이(m)', 15)
    middle_of = [np.median(v) for v in levels.values()]
    r.linear(sorted(middle_of), range(len(middle_of)), '등고선 간격(m)', 15)
    want = np.array(scale_color('Viridis', (np.array(middle_of) - z.min()) / (z.max() - z.min()))).T
    r.near([rgb(c) for c in levels], want, '선 색', 8)


def table(d, data, r):
    body = [t for t in d.texts if t.size < 18]
    rows = {}
    for t in body:
        rows.setdefault(round(t.y), []).append(t)
    got = [[t.text for t in sorted(rows[y], key=lambda t: t.x)] for y in sorted(rows)]
    r.same(got, [data['headers']] + [[str(c) for c in row] for row in data['cells']], '표')


# ---- 각도와 반지름 ----

def spokes(d):
    """한 점에서 뻗은 선들: 중심과 끝"""
    lines = [s for s in d.shapes if s.kind == 'line' and s.clipped]
    starts = [s.points[0] for s in lines]
    # the hand of a gauge starts alone at the centre: among equals, the longest line's start
    center = max(set(starts), key=lambda p: (starts.count(p), max(math.dist(*s.points[:2]) for s in lines if s.points[0] == p)))
    return center, [s.points[1] for s in lines if s.points[0] == center]


def around(center, p):
    """중심에서 본 거리와 각도(3시에서 시계 반대 방향, 0..360)"""
    dx, dy = p[0] - center[0], center[1] - p[1]
    return math.hypot(dx, dy), math.degrees(math.atan2(dy, dx)) % 360


def at(center, radius, angle):
    a = math.radians(angle)
    return center[0] + radius * math.cos(a), center[1] - radius * math.sin(a)


def turn(a, b): return (b - a + 180) % 360 - 180


def radar(d, data, r):
    center, tips = spokes(d)
    tips = tips[:len(data['axes'])]
    names = [min(d.texts, key=lambda t: math.hypot(t.x - p[0], t.y + 8 - p[1])).text for p in tips]
    r.same(names, data['axes'], '축 이름')
    for name, scores in zip(data['countries'], data['scores']):
        dots = marks(d, 'circle', color=d.legend[name])
        want = [(center[0] + (p[0] - center[0]) * (v - 40) / 60, center[1] + (p[1] - center[1]) * (v - 40) / 60) for p, v in zip(tips, scores)]
        r.near([s.points[0] for s in dots], want, name)


def polar(d, data, r):
    center, _ = spokes(d)
    rings = [t for t in d.texts if t.anchor == 'start' and t.x >= center[0] and abs(t.y - center[1]) < 30 and t.size < 14]
    k, b = np.polyfit([number(t.text) for t in rings], [t.x - center[0] for t in rings], 1)
    r.near([b], [3], '반지름의 0', 1)
    for name, row in (('8월', data['humidity'][7]), ('1월', data['humidity'][0])):
        lines = marks(d, 'path', False, d.legend[name])
        r.near(lines[0].points[:25], [at(center, k * v, i * 15) for i, v in enumerate(row + row[:1])], name)


def polar_bar(d, data, r):
    rings = [s for s in d.shapes if s.kind == 'path' and s.clipped and not s.fill]
    center = middle(rings[0])
    labels = [t for t in d.texts if t.anchor == 'start' and abs(t.x - center[0] - 4) < 1]
    k = np.polyfit([number(t.text) for t in labels], [center[1] - t.y for t in labels], 1)[0]
    total = np.cumsum(data['hours'], 0)
    for i, name in enumerate(data['speeds']):
        wedges = marks(d, 'path', color=d.legend[name])
        r.near([max(around(center, p)[0] for p in w.poly) for w in wedges], k * total[i], name, 1.5)
        where = [around(center, np.mean([p for p in w.poly if around(center, p)[0] > 0.9 * max(around(center, q)[0] for q in w.poly)], 0))[1] for w in wedges]
        r.near([turn(90 - 22.5 * j, a) for j, a in enumerate(where)], [0] * 16, name + ' 방향(도)', 1.5)
    for j, name in enumerate(data['directions']):
        t = next((t for t in d.texts if t.text == name), None)
        if t is None:
            r.fail(f'방향 이름이 없음: {name}')
        elif abs(turn(90 - 22.5 * j, around(center, (t.x, t.y + t.size * 0.6))[1])) > 6:
            r.fail(f'방향 이름의 자리: {name}')


def ternary(d, data, r):
    frame = np.array(next(s for s in d.shapes if s.kind == 'path' and s.clipped).points[:3])
    top, left, right = frame[frame[:, 1].argmin()], frame[frame[:, 0].argmin()], frame[frame[:, 0].argmax()]
    a = np.array([data['agriculture'], data['industry'], data['services']], float)
    r.near([s.points[0] for s in marks(d, 'circle')], (a / a.sum(0)).T @ np.array([top, left, right]), '나라')


def smith(d, data, r):
    ring = next(s for s in d.shapes if s.kind == 'path' and s.clipped)
    (cx, cy), radius = middle(ring), (ring.box[2] - ring.box[0]) / 2
    z = np.array(data['resistance']) + 1j * np.array(data['reactance'])
    g = (z - 1) / (z + 1)
    r.near([s.points[0] for s in marks(d, 'circle')], np.array([cx + radius * g.real, cy - radius * g.imag]).T, '임피던스')


def needle_gauge(value_of, detail, stops=()):
    def check(d, data, r):
        value = value_of(data)
        center, tips = spokes(d)
        labels = [t for t in d.texts if re.fullmatch(r'\d+', t.text)]
        where = [around(center, (t.x, t.y + t.size * 0.67))[1] for t in labels]
        values = np.array([float(t.text) for t in labels])
        unrolled = np.unwrap(np.radians(where))
        k, b = np.polyfit(values, np.degrees(unrolled), 1)
        hand = around(center, tips[0])[1]
        r.near([turn(k * value + b, hand)], [0], '바늘(도)', 1)
        r.same(sum(t.text == detail.format(value) for t in d.texts), 1, '값 글자')
        arcs = [s for s in marks(d, 'path', False)]
        ends = [around(center, s.points[1])[1] for s in arcs]
        if stops:
            r.near([turn(k * v + b, a) for v, a in zip(stops, ends)], [0] * len(stops), '색 구간(도)', 1)
    return check


def sweep(center, arc):
    a = np.unwrap(np.radians([around(center, p)[1] for p in [arc.points[0]] + arc.poly[1:]]))
    return abs(math.degrees(a[-1] - a[0]))


def ring_gauge(field, full):
    def check(d, data, r):
        value = data[field][-1]
        track, bar = marks(d, 'path', False)
        center = middle(track) if full else marks(d, 'circle')[-1].points[0]
        r.near([sweep(center, bar)], [(360 if full else sweep(center, track)) * value / 100], '채운 각도', 1)
        if full:
            r.same(sum(t.text == f'{value}%' for t in d.texts), 1, '값 글자')
    return check


def linear_gauge(d, data, r):
    track, bar = marks(d, 'rect')
    wide = track.box[2] - track.box[0]
    r.near([bar.box[0], bar.box[2]], [track.box[0], track.box[0] + wide * data['internet'][-1] / 100], '막대')


def bullet(d, data, r):
    bands = marks(d, 'rect')
    x0, wide = bands[0].box[0], bands[2].box[2] - bands[0].box[0]
    r.near([(b.box[2] - x0) / wide * 100 for b in bands[:3]], [50, 75, 100], '구간', 0.3)
    r.near([bands[3].box[2]], [x0 + wide * data['scores'][0][2] / 100], '한국')
    r.near([marks(d, 'line', False)[-1].points[0][0]], [x0 + wide * data['scores'][1][2] / 100], '일본')


def indicator(field, against):
    def check(d, data, r):
        now, before = data[field][-1], data[field][-2]
        big = max(d.texts, key=lambda t: t.size)
        r.near([number(big.text)], [now], '값', abs(now) * 0.0005)
        if against:
            change = next((t.text for t in d.texts if t.text[0] in '▲▼'), '')
            r.same(change[:1], '▲' if now > before else '▼', '방향')
            r.near([number(change) or 0], [abs(now - before)], '증감', 1)
    return check


# ---- 비율과 관계 ----

def shares(d, r, names, values):
    """이름 옆에 적힌 백분율"""
    total = sum(values)
    for name, v in zip(names, values):
        found = [t.text for t in d.texts if t.text.startswith(name + ' ') and '%' in t.text]
        if not found:
            if v / total > 0.0005:
                r.fail(f'이름표가 없음: {name}')
        else:
            r.near([number(found[0][len(name):])], [v / total * 100], f'{name} 백분율', 0.051)


def donut(d, data, r):
    values = [row[3] for row in data['amounts']]
    shares(d, r, data['kinds'], values)
    slices = marks(d, 'path')
    boxes = np.array([s.box for s in slices])
    center = ((boxes[:, 0].min() + boxes[:, 2].max()) / 2, (boxes[:, 1].min() + boxes[:, 3].max()) / 2)
    got = []
    for s in slices:
        a = np.unwrap(np.radians([around(center, p)[1] for p in s.poly]))
        got.append(math.degrees(a.max() - a.min()))
    big = [i for i, v in enumerate(values) if v / sum(values) > 0.02]
    r.near([got[i] for i in big], [values[i] / sum(values) * 360 - 2 for i in big], '조각의 각도', 1)


def rose(power):
    def check(d, data, r):
        kinds = [(n, row[2]) for n, row in zip(data['kinds'], data['amounts'])]
        shares(d, r, *zip(*kinds))
        slices = marks(d, 'path')
        # 첫 꼭짓점과 마지막 안쪽 꼭짓점이 중심에서 같은 방향이다 - 두 변의 연장이 만나는 곳이 중심
        a, b = np.array(slices[0].points[0]), np.array(slices[0].points[3])
        c, e = np.array(slices[0].points[1]), np.array(slices[0].points[2])
        t = np.linalg.solve(np.array([b - a, -(e - c)]).T, c - a)
        center = a + t[0] * (b - a)
        outer = [around(center, s.points[0])[0] for s in slices]
        r.near([abs(turn(around(center, s.points[0])[1], around(center, s.points[1])[1])) for s in slices], [360 / len(slices)] * len(slices), '각도', 0.5)
        values = [v for _, v in kinds if v > 0]
        if len(values) != len(slices):
            return r.fail(f'조각 {len(slices)}개, 자료는 {len(values)}개')
        # 라이브러리가 정한 규칙: 값이 0 이어도 반지름의 35% 는 남고, 그 위가 값(또는 값의 제곱근)을 따른다
        want = 0.35 + 0.65 * (np.array(values) / max(values)) ** (1 / power)
        r.near(outer, want * max(outer), '반지름')
    return check


def funnel_ascending(d, data, r):
    pieces = marks(d, 'path')
    order = sorted(range(len(data['teams'])), key=lambda i: data['teams'][i])
    r.ratio([s.points[1][0] - s.points[0][0] for s in pieces], [data['teams'][i] for i in order], '너비')
    names = [min((t for t in d.texts if t.size < 18), key=lambda t: abs(t.y + 8 - middle(s)[1]) + 1000 * (t.y < 90)).text for s in pieces]
    r.same([n.split()[0] for n in names], [data['stages'][i].split()[0] for i in order], '단계 이름')
    last = pieces[-1].points
    if last[2][0] < last[1][0] - 2:
        r.fail(f'가장 넓은 단계가 아래에서 다시 좁아짐({last[1][0] - last[0][0]:.0f}px → {last[2][0] - last[3][0]:.0f}px)')


def children(parents):
    found = {}
    for i, p in enumerate(parents):
        found.setdefault(int(p), []).append(i)
    return found


def sunburst_tree(d, data, r):
    below = children(data['parents'])
    def total(i): return sum(map(total, below[i])) if i in below else data['values'][i]
    whole = sum(total(i) for i in below[-1])
    slices = marks(d, 'path')
    center = min((p for s in slices for p in s.points), key=lambda p: sum(abs(np.subtract(p, s.points[-1])).sum() for s in slices[:1]))
    center = slices[0].points[2]
    where, want = [], {}
    for s in slices:
        a = np.unwrap(np.radians([around(center, p)[1] for p in s.poly if around(center, p)[0] > 20]))
        ring = max(around(center, p)[0] for p in s.poly)
        where.append((round(ring), math.degrees(a.max() - a.min()), around(center, s.points[0])[1]))
    def walk(i, start, depth):
        turned = total(i) / whole * 360
        want[i] = (depth, turned, start)
        for c in sorted(below.get(i, []), key=lambda c: order.index(c)):
            walk(c, start - total(c) / whole * 360 * 0 - used.get(i, 0), depth + 1)
            used[i] = used.get(i, 0) + total(c) / whole * 360
    order, used, start = list(range(len(data['parents']))), {}, 90
    for i in below[-1]:
        walk(i, start, 0)
        start -= total(i) / whole * 360
    rings = sorted({w[0] for w in where})
    if len(where) != len(want):
        return r.fail(f'조각 {len(where)}개, 자료는 {len(want)}개')
    for i, w in want.items():
        best = min(where, key=lambda q: abs(turn(q[2], w[2])) + abs(q[1] - w[1]) + 1000 * (rings.index(q[0]) != w[0]))
        r.near([turn(best[2], w[2]), best[1]], [0, w[1]], data['labels'][i], 1)


def tree(d, data, r):
    """이름 곁의 점을 찾아, 선이 부모와 자식을 잇는지 본다"""
    dots = [s.points[0] for s in marks(d, 'circle')]
    texts = [t for t in d.texts if t.size < 18]
    r.same(sorted(t.text for t in texts), sorted(data['labels']), '이름')
    # 점은 뿌리부터 깊이 우선으로 그려진다고 보지 않고, 선으로 잇는다
    links = {}
    for s in marks(d, 'path', False):
        a, b = s.points[0], s.points[-1]
        links.setdefault(tuple(np.round(a, 1)), []).append(tuple(np.round(b, 1)))
    # 이름은 점과 같은 차례로 적힌다. 곁에 있는지도 본다.
    names = {tuple(np.round(p, 1)): t.text for p, t in zip(dots, texts)}
    r.near([label_gap(t, p) for p, t in zip(dots, texts)], [0] * len(dots), '점과 이름의 사이', 16)
    same = [t.text for i, t in enumerate(texts) if any(math.dist(dots[i], dots[j]) < 2 for j in range(len(dots)) if j != i)]
    if same:
        return r.fail(f'같은 자리에 겹친 점: {", ".join(same)}')
    got = sorted((names.get(a, '?'), names.get(b, '?')) for a, ends in links.items() for b in ends)
    r.same(got, sorted((data['labels'][int(p)], data['labels'][i]) for i, p in enumerate(data['parents']) if p >= 0), '부모와 자식')


def label_gap(t, p):
    """글자 상자에서 점까지"""
    wide = sum(1.0 if ord(c) > 0x1100 else 0.52 for c in t.text) * t.size
    left = t.x - {'start': 0, 'middle': wide / 2, 'end': wide}[t.anchor]
    dx, dy = max(left - p[0], 0, p[0] - left - wide), max(t.y - p[1], 0, p[1] - t.y - t.size * 1.3)
    return math.hypot(dx, dy)


def graph(d, data, r):
    dots = [s.points[0] for s in marks(d, 'circle')]
    r.same(len(dots), len(data['names']), '사람 수')
    want = [dots[int(a)] + dots[int(b)] for a, b in zip(data['sources'], data['targets'])]
    r.near([s.points[0] + s.points[1] for s in marks(d, 'line', False)], want, '이어진 두 사람', 0.1)


def wordcloud(d, data, r):
    sizes = {t.text: t.size for t in d.texts if t.size != 20 or t.text in data['words']}
    r.same(sorted(set(data['words']) - set(sizes)), [], '빠진 낱말')
    pairs = sorted((c, sizes[w]) for w, c in zip(data['words'], data['counts']) if w in sizes)
    if any(b[1] < a[1] - 0.01 or (a[0] == b[0]) != (abs(a[1] - b[1]) < 0.01) for a, b in zip(pairs, pairs[1:])):
        r.fail('글자 크기의 차례가 횟수의 차례와 다름')
    r.count += len(pairs)


# ---- 막대, 시계열 ----

def pictorial(d, data, r):
    x, y = d.ruler('bottom', data['stages'])[0], d.ruler('left')[0]
    r.near([((c[0] + c[2]) / 2, c[1]) for c in d.clips[1:]], [(x(i), y(v)) for i, v in enumerate(data['teams'])], '막대')


def equalizer(d, data, r):
    x, y = d.ruler('bottom', [f'{m}월' for m in range(1, 13)])[0], d.ruler('left')[0]
    lit = marks(d, 'rect', color=d.legend['2025년 강수량'])
    step = 14
    for i, v in enumerate(data['monthlyRain'][-1]):
        tops = [s.box[1] for s in lit if abs(middle(s)[0] - x(i)) < 3]
        r.near([min(tops, default=y(0))], [y(v)], f'{i + 1}월', step)


def wing(d, data, r):
    y = d.ruler('left', data['ages'])[0]
    bars = marks(d, 'rect')
    left, right = bars[0::2], bars[1::2]
    r.near([middle(s)[1] for s in left], [y(i) for i in range(17)], '나이')
    r.near([s.box[2] for s in left], [s.box[0] for s in right], '가운데')
    r.ratio([s.box[2] - s.box[0] for s in left + right], data['male'] + data['female'], '길이', 0.004)
    labels = [(number(t.text), t.x) for t in d.labels('bottom')]
    if labels:
        k = np.polyfit([v for v, _ in labels], [p for _, p in labels], 1)[0]
        r.near([right[0].box[2] - right[0].box[0]], [k * data['female'][0]], '가로 눈금')


def price_and_volume(d, data, r):
    prices, volumes = panel(d, 0), panel(d, 1)
    days = [day(t) for t in data['dates']]
    x, y = prices.ruler('bottom', dates=2025)[0], prices.ruler('left')[0]
    wicks, bodies = marks(prices, 'line', False), marks(prices, 'rect')
    r.near([s.box[1::2] for s in wicks], [(y(h), y(l)) for h, l in zip(data['high'], data['low'])], '고가와 저가')
    r.near([s.box[1::2] for s in bodies], [(y(max(o, c)), y(min(o, c))) for o, c in zip(data['open'], data['close'])], '시가와 종가')
    r.near([middle(s)[0] for s in wicks], [x(v) for v in days], '날짜')
    rising = [rgb(s.color)[1] > rgb(s.color)[0] for s in bodies]
    r.same(rising, [c >= o for o, c in zip(data['open'], data['close'])], '오름과 내림')
    x, y = volumes.ruler('bottom', dates=2025)[0], volumes.ruler('left')[0]
    r.near([(middle(s)[0], s.box[1]) for s in marks(volumes, 'rect')], [(x(t), y(v / 1000)) for t, v in zip(days, data['volume'])], '거래량')


def equivolume(d, data, r):
    y = d.ruler('left')[0]
    boxes = marks(d, 'rect')
    high, low, volume = (data[f][-60:] for f in ('high', 'low', 'volume'))
    r.near([s.box[1::2] for s in boxes], [(y(h), y(l)) for h, l in zip(high, low)], '고가와 저가')
    r.linear([s.box[2] - s.box[0] for s in boxes], volume, '너비와 거래량', 0.5)


def fast_line(d, data, r):
    x, y = d.ruler('bottom')[0], d.ruler('left')[0]
    hours = np.ravel(data['days'])
    line = np.array(marks(d, 'path', False)[0].points)
    k = x(1) - x(0)
    places = np.clip(np.round((line[:, 0] - x(0)) / k), 0, len(hours) - 1).astype(int)
    r.near(line[:, 1], y(hours[places]), '선의 점')
    # 줄여 그려도 자료의 모든 값이 그 앞뒤 12시간 안에 그어진 범위에 들어야 한다
    lost = 0
    for i, py in enumerate(y(hours)):
        close = line[np.searchsorted(places, i - 12):np.searchsorted(places, i + 12, 'right'), 1]
        lost = max(lost, close.min() - py, py - close.max())
    r.near([lost], [0], '빠진 봉우리', 1.5)


def theme_river(d, data, r):
    amounts = np.array(data['amounts'], float)
    bands = [np.array(s.points) for s in marks(d, 'path')]
    n = len(data['years'])
    if len(bands) != len(amounts) or len(bands[0]) < 2 * n:
        return r.fail(f'띠 {len(bands)}개, 자료는 {len(amounts)}개')
    r.linear(bands[0][:n, 0], data['years'], '해')
    thick = [np.abs(b[:n, 1] - b[n:2 * n, 1][::-1]) for b in bands]
    r.ratio(np.ravel(thick), np.ravel(amounts), '띠의 두께', 0.004)
    for lower, upper in zip(bands, bands[1:]):
        r.near(np.minimum(lower[:n, 1], lower[n:2 * n, 1][::-1]), np.maximum(upper[:n, 1], upper[n:2 * n, 1][::-1]), '맞닿은 띠')
    names = [t.text for t in sorted(d.texts, key=lambda t: -t.y) if t.size < 18]
    r.same(names, data['kinds'], '이름')


def top_axis(d, data, r):
    y, below = d.ruler('left')[0], d.ruler('bottom')[0]
    above = [t for t in d.texts if d.plot[1] - 25 < t.y < d.plot[1] and t.anchor == 'middle' and number(t.text) is not None]
    k, b = np.polyfit([number(t.text) for t in above], [t.x for t in above], 1)
    for name, field, x in (('분출 시간', 'duration', below), ('다음 분출까지', 'waiting', lambda v: k * v + b)):
        r.near([s.points[0] for s in marks(d, 'circle', color=d.legend[name])], [(x(v), y(i)) for i, v in enumerate(data[field][:60])], name)


def marked(d, data, r):
    x, y = d.ruler('bottom')[0], d.ruler('left')[0]
    income = np.array(data['gdpPerCapita'])
    growth = (income[1:] / income[:-1] - 1) * 100
    line = marks(d, 'path', False)[0]
    r.near(line.points, [(x(t), y(v)) for t, v in zip(data['years'][1:], growth)], '증가율')
    areas = [s for s in marks(d, 'rect') if s.box[3] - s.box[1] > 300]
    r.near([s.box[0::2] for s in areas], [(x(1997), x(1998)), (x(2008), x(2009))], '표시 영역')
    # 파선은 짧은 선들이다
    dashes = [s for s in d.shapes if s.kind == 'line' and s.points[0][1] == s.points[1][1] and s.color not in (*BACKGROUND, 'rgb(68,68,68)')]
    r.near([np.median([s.points[0][1] for s in dashes] or [0])], [y(growth.mean())], '평균선')
    r.near([min(s.box[0] for s in dashes), max(s.box[2] for s in dashes)], [d.plot[0], d.plot[2]], '평균선의 길이', 8)
    pin = [s for s in d.shapes if s.kind == 'path' and s.fill][-1]
    best = growth.argmax()
    r.near([(middle(pin)[0], pin.box[3])], [(x(data['years'][best + 1]), y(growth[best]))], '표시점', 6)
    texts = [t.text for t in d.texts]
    r.same([w in texts for w in (f'평균 {growth.mean():.1f}%', f'{growth[best]:.0f}%', '외환위기', '금융위기')], [True] * 4, '표시 글자')


def data_zoom(d, data, r):
    x, y = d.ruler('bottom', dates=2024)[0], d.ruler('left')[0]
    line = np.array(marks(d, 'path', False)[0].points)
    days = np.array([day(t) for t in data['dates']])
    places = np.array([(x(t), y(v)) for t, v in zip(days, data['rates'])])
    inside = (places[:, 0] > d.plot[0] - 0.5) & (places[:, 0] < d.plot[2] + 0.5)
    gap = [np.abs(line - p).max(1).min() for p in places[inside]]
    r.near(gap, [0] * len(gap), '보이는 날')
    span = days[-1] - days[0]
    k = x(1) - x(0)
    r.near([(d.plot[0] - x(days[0])) / k / span * 100, (d.plot[2] - x(days[0])) / k / span * 100], [40, 80], '보이는 범위(%)', 0.5)


def sub_plots(d, data, r):
    for i, field in enumerate(('lifeExpectancy', 'fertility', 'gdpPerCapita', 'internet')):
        view = panel(d, i)
        x, y = view.ruler('bottom')[0], view.ruler('left')[0]
        line = marks(view, 'path', False)[0].points
        want = [(x(t), y(v)) for t, v in zip(data['years'], data[field]) if v is not None]
        r.near(line, want, field)


def matrix(d, data, r):
    texts = [t.text for t in d.texts]
    r.same([n in texts for n in ('하루', '1월', '4월', '7월', '10월', '기온', '습도')], [True] * 7, '머리글')
    for i, field in enumerate(('temperature', 'humidity')):
        for j, month in enumerate((0, 3, 6, 9)):
            view = panel(d, i * 4 + j)
            line = np.array(marks(view, 'path', False)[0].points)
            r.linear(line[:, 0], range(24), f'{field} {month + 1}월 가로', 0.5)
            k, _ = r.linear(line[:, 1], data[field][month], f'{field} {month + 1}월')
            if k >= 0: r.fail(f'{field}: 위아래가 뒤집힘')


# ---- 가격의 흐름 ----

def renko_bricks(prices, size):
    """벽돌: 직전 벽돌의 끝에서 한 칸 넘게 움직일 때마다 하나. 되돌 때도 한 칸이면 쌓는다(라이브러리가 정한 규칙)."""
    last, bricks = prices[0], []
    for p in prices[1:]:
        while p - last >= size:
            bricks.append((last, last + size, True))
            last += size
        while last - p >= size:
            bricks.append((last - size, last, False))
            last -= size
    return bricks


def renko(d, data, r):
    y = d.ruler('left')[0]
    want = renko_bricks(data['rates'], 10)
    bricks = marks(d, 'rect')
    r.near([s.box[1::2] for s in bricks], [(y(b), y(a)) for a, b, _ in want], '벽돌')
    r.same([rgb(s.color)[1] > rgb(s.color)[0] for s in bricks], [up for *_, up in want], '오름과 내림')


def kagi(d, data, r):
    """되도는 값이 15 넘을 때만 꺾이는 선의 꺾인 값들"""
    turns, last, direction = [data['rates'][0]], data['rates'][0], 0
    for p in data['rates'][1:]:
        if direction == 0:
            if abs(p - last) >= 15:
                direction, last = (1 if p > last else -1), p
        elif (p - last) * direction > 0:
            last = p
        elif (last - p) * direction >= 15:
            turns.append(last)
            last, direction = p, -direction
    turns.append(last)
    y = d.ruler('left')[0]
    falls = [s for s in marks(d, 'line', False) if s.points[0][0] == s.points[1][0] and s.color != 'rgb(68,68,68)']
    # 어깨에서 굵기가 바뀌면 한 획이 둘로 나뉜다 - 같은 자리의 것을 잇는다
    strokes = {}
    for s in falls:
        strokes.setdefault(round(s.points[0][0], 1), []).extend([s.points[0][1], s.points[1][1]])
    got = [(v[0], v[-1]) for _, v in sorted(strokes.items())]
    r.near(got, [(y(a), y(b)) for a, b in zip(turns, turns[1:])], '획')


def point_figure(d, data, r):
    """X 는 오름, O 는 내림. 세 칸을 되돌아야 줄을 바꾼다."""
    size, y = 8, d.ruler('left')[0]
    crosses = [middle(s) for s in marks(d, 'line', False) if s.color != 'rgb(68,68,68)' and abs(s.box[2] - s.box[0]) > 4][0::2]
    rings = [middle(s) for s in marks(d, 'path', False)]
    columns = {}
    for kind, places in (('X', crosses), ('O', rings)):
        for px, py in places:
            columns.setdefault(round(px, 1), []).append((kind, py))
    k, b = y(1) - y(0), y(0)
    got = [(c[0][0], round((max(p for _, p in c) - b) / k), round((min(p for _, p in c) - b) / k), len(c)) for _, c in sorted(columns.items())]
    r.same([len({k for k, _ in c}) for c in columns.values()], [1] * len(columns), '줄마다 한 가지')
    r.same([kind for kind, *_ in got], ['XO'[(i + (got[0][0] == 'O')) % 2] for i in range(len(got))], '번갈아 섬')
    r.near([high - low for _, low, high, n in got], [(n - 1) * size for *_, n in got], '칸의 간격', 1)
    # 자료의 가장 높고 낮은 값이 칸 하나 안에 있다
    r.near([max(h for *_, h, _ in got), min(l for _, l, *_ in got)], [max(data['rates']), min(data['rates'])], '가장 높고 낮은 칸', size)
    # 줄은 세 칸보다 짧을 수 없다(처음과 끝은 빼고)
    if any(n < 3 for *_, n in got[1:-1]):
        r.fail('세 칸이 안 되는 줄이 있음')


def darvas(d, data, r):
    x, y = d.ruler('bottom')[0], d.ruler('left')[0]
    line = marks(d, 'path', False)[0]
    r.near(line.points, [(x(i), y(v)) for i, v in enumerate(data['close'])], '종가')
    close = np.array(data['close'])
    for s in [s for s in d.shapes if s.clipped and s.kind == 'rect' and s.color not in BACKGROUND and not s.fill]:
        a, b = ((v - x(0)) / (x(1) - x(0)) for v in s.box[0::2])
        a, b = math.ceil(a - 0.1), math.floor(b + 0.1)
        # 상자는 꼭대기부터 시작한다 - 거기까지 오르는 동안은 상자의 아래일 수 있다
        part = close[max(a, 0):b + 1]
        inside = y(part[part.argmax():])
        if len(inside) and (inside.min() < s.box[1] - 2 or inside.max() > s.box[3] + 2):
            r.fail(f'상자({a}~{b}일)를 벗어난 종가가 있음')
        r.count += 1


# ---- 분포, 여러 변수 ----

def symbols(d, data, r):
    x, y = d.ruler('bottom')[0], d.ruler('left')[0]
    for i, (name, kind) in enumerate(zip(data['species'], ('path', 'path', 'rect'))):
        shapes = marks(d, kind, color=d.legend[name])
        want = [(x(a), y(b)) for a, b in zip(data['beakLength'][i], data['beakDepth'][i])]
        r.near(middles(shapes), want, name, 2)
        r.same({len(set(s.points[:4])) for s in shapes if kind == 'path'}, {(3, 4)[i]} if i < 2 else set(), name + ' 모양')


def bell(d, data, r):
    x, y = d.ruler('bottom')[0], d.ruler('left')[0]
    a = np.array(data['august'])
    mean = a.mean()
    curve = np.array(marks(d, 'path', False)[0].points)
    def pdf(v, sd): return np.exp(-((v - mean) / sd) ** 2 / 2) / (sd * math.sqrt(2 * math.pi))
    vx = (curve[:, 0] - x(0)) / (x(1) - x(0))
    gaps = [np.abs(curve[:, 1] - y(pdf(vx, a.std(ddof=k)))).max() for k in (0, 1)]
    r.near([min(gaps)], [0], '정규분포 곡선', 2)
    r.count += len(curve)


def violin(d, data, r):
    x, y = d.ruler('bottom', data['species'])[0], d.ruler('left')[0]
    for i, (s, group) in enumerate(zip(marks(d, 'path'), data['flipperLength'])):
        g = np.array([v for v in group if v is not None], float)
        p = np.array(s.points)
        n = len(p) // 2
        edges = {}
        for px, py in p:
            edges.setdefault(round(py, 2), []).append(px)
        rows = sorted((py, max(v) - min(v), (max(v) + min(v)) / 2) for py, v in edges.items() if len(v) > 1)
        heights = np.array([q[0] for q in rows])
        wide = np.array([q[1] for q in rows])
        r.near([q[2] for q in rows], [x(i)] * len(rows), data['species'][i] + ' 대칭', 1)
        value = (heights - y(0)) / (y(1) - y(0))
        # 폭의 윤곽은 자료의 커널 밀도다. 띠폭은 정하기 나름이라 가장 맞는 것으로 견준다.
        best = 9
        for h in np.linspace(0.15, 1.2, 60) * g.std(ddof=1):
            k = np.exp(-((value[:, None] - g) / h) ** 2 / 2).sum(1)
            best = min(best, np.abs(wide / wide.max() - k / k.max()).max())
        r.near([best], [0], data['species'][i] + ' 폭의 윤곽', 0.03)


def splom(d, data, r):
    cells = [s for s in d.shapes if s.clipped and s.kind == 'rect' and not s.fill]
    dots = np.array([s.points[0] for s in marks(d, 'circle')])
    n, k = len(data['dimensions']), 0
    size = len(data['dimensions'][0])
    r.same(len(dots), n * (n - 1) * size, '점의 수')
    for i in range(n):
        for j in range(n):
            if i == j: continue
            part = dots[k:k + size]
            k += size
            a, _ = r.linear(part[:, 0], data['dimensions'][j], f'{i},{j} 칸 가로', 0.5)
            b, _ = r.linear(part[:, 1], data['dimensions'][i], f'{i},{j} 칸 세로', 0.5)
            if a <= 0 or b >= 0: r.fail(f'{i},{j} 칸이 뒤집힘')
    lost = [n for n in data['labels'] if not any(n in t.text for t in d.texts)]
    if lost: r.fail(f'변수 이름이 그려지지 않음: {", ".join(lost)}')


def parallel_coords(d, data, r):
    lines = [s.points for s in marks(d, 'path', False)]
    axes = sorted({s.points[0][0] for s in d.shapes if s.kind == 'line' and s.clipped})
    axis = next(s for s in d.shapes if s.kind == 'line' and s.clipped)
    bottom, top = max(p[1] for p in axis.points), min(p[1] for p in axis.points)
    for i, (name, values) in enumerate(zip(data['labels'], data['dimensions'])):
        v = np.array(values, float)
        want = bottom + (top - bottom) * (v - v.min()) / (v.max() - v.min())
        r.near([p[i] for p in lines], [(axes[i], w) for w in want], name)
        near = [t.text for t in d.texts if abs(t.x - axes[i]) < 5 or t.text == name]
        r.same([name in near, sorted(number(t) for t in near if t != name and number(t) is not None)], [True, [v.min(), v.max()]], name + ' 끝값')


def parallel_categories(d, data, r):
    """칸의 높이는 사람 수, 띠는 두 범주를 함께 가진 사람 수다. 띠의 두께는 양쪽 칸에서 저마다 잰다."""
    blocks, ribbons = marks(d, 'rect'), marks(d, 'path')
    rows = [[int(v) for v in row] for row in data['dimensions']]
    n, columns, k = len(rows[0]), [], 0
    for row in rows:
        kinds = sorted(set(row))
        columns.append(dict(zip(kinds, blocks[k:k + len(kinds)])))
        k += len(kinds)
    if len(blocks) != k:
        return r.fail(f'칸 {len(blocks)}개, 자료는 {k}개')
    for i, (row, column) in enumerate(zip(rows, columns)):
        r.ratio([s.box[3] - s.box[1] for s in column.values()], [row.count(v) for v in column], data['labels'][i] + ' 칸의 높이')
    got, want = {}, {}
    for i in range(len(rows) - 1):
        for pair in zip(rows[i], rows[i + 1]):
            want[(i, *pair)] = want.get((i, *pair), 0) + 1
    lost, used = 0, {}
    for s in ribbons:
        (x0, a0), (x1, b0), (_, b1), (_, a1) = s.points[:4]
        i = min(range(len(rows) - 1), key=lambda i: abs(next(iter(columns[i].values())).box[2] - x0))
        ends = [next((v for v, b in columns[c].items() if b.box[1] - 0.1 <= top and bottom <= b.box[3] + 0.1), None)
                for c, top, bottom in ((i, a0, a1), (i + 1, b0, b1))]
        if None in ends:
            lost += 1
            continue
        got[(i, *ends)] = [(bottom - top) / (columns[c][v].box[3] - columns[c][v].box[1]) * rows[c].count(v)
                           for c, v, top, bottom in ((i, ends[0], a0, a1), (i + 1, ends[1], b0, b1))]
        used.setdefault((i, 0, ends[0]), []).append((a0, a1))
        used.setdefault((i, 1, ends[1]), []).append((b0, b1))
    if lost:
        r.fail(f'띠 {lost}개가 칸 밖으로 넘침')
        return
    r.same(sorted(got), sorted(want), '띠가 잇는 범주')
    both = [key for key in want if key in got]
    r.near([got[key] for key in both], [[want[key]] * 2 for key in both], '띠의 사람 수', 0.5)
    for parts in used.values():
        parts.sort()
        if any(a[1] > b[0] + 0.1 for a, b in zip(parts, parts[1:])):
            r.fail('한 칸에서 띠가 서로 겹침')
    # 범주의 이름(1등실, 여성 ...)은 라이브러리에 넘길 길이 없어 보지 않는다
    missing = [name for name in data['labels'] if not any(name == t.text for t in d.texts)]
    if missing:
        r.fail(f'축 이름이 그려지지 않음: {", ".join(missing)}')


# ---- 지도 ----

def rings(feature):
    shape = feature['geometry']
    parts = [shape['coordinates']] if shape['type'] == 'Polygon' else shape['coordinates']
    return [ring for part in parts for ring in part[:1]]


def feature_name(feature): return feature['properties'].get('name')


def world(values=None, scale=None, named=False, track=False):
    def check(d, data, r):
        features = data['map']['features']
        drawn = marks(d, 'path')
        owners = [(f, ring) for f in features for ring in rings(f)]
        if len(drawn) != len(owners):
            return r.fail(f'도형 {len(drawn)}개, 자료는 {len(owners)}개')
        corner = np.array([(s.box[0], s.box[1], s.box[2], s.box[3]) for s in drawn])
        lon = np.array([(min(p[0] for p in ring), max(p[0] for p in ring)) for _, ring in owners])
        lat = np.array([(max(p[1] for p in ring), min(p[1] for p in ring)) for _, ring in owners])
        kx, bx = r.linear(corner[:, [0, 2]].ravel(), lon.ravel(), '경도')
        ky, by = r.linear(corner[:, [1, 3]].ravel(), lat.ravel(), '위도')
        if values:
            table = dict(zip(data['names'], data[values]))
            known = [i for i, (f, _) in enumerate(owners) if feature_name(f) in table]
            r.same(sorted(set(table) - {feature_name(f) for f in features}), [], '지도에 없는 이름')
            have = list(table.values())
            colors(r, [drawn[i] for i in known], [table[feature_name(owners[i][0])] for i in known], scale, '나라', min(have), max(have))
            others = {drawn[i].color for i in range(len(drawn)) if i not in known}
            if len(others) > 1: r.fail(f'자료 없는 곳의 색이 {len(others)}가지')
        if named:
            for f in features:
                t = next((t for t in d.texts if t.text == feature_name(f)), None)
                boxes = [s.box for s, (g, _) in zip(drawn, owners) if g is f]
                if t is None: r.fail(f'이름이 없음: {feature_name(f)}')
                elif not any(b[0] - 2 <= t.x <= b[2] + 2 and b[1] - 12 <= t.y + 7 <= b[3] + 12 for b in boxes): r.fail(f'이름이 제 땅 밖: {feature_name(f)}')
        if track:
            want = [(kx * a + bx, ky * b + by) for a, b in zip(data['longitude'], data['latitude'])]
            r.near([s.points[0] for s in marks(d, 'circle')], want, '경로의 점')
            r.near([s.points[0] + s.points[1] for s in marks(d, 'line', False)], [a + b for a, b in zip(want, want[1:])], '경로의 선')
    return check


# ---- 3차원 ----

class Scene:
    """그려진 상자의 여덟 꼭짓점으로 투영(3x4 행렬)을 풀고, 모서리의 눈금으로 값의 자를 만든다"""
    def __init__(self, d):
        lines = [s for s in d.shapes if s.kind == 'line' and s.color == 'rgb(187,187,187)'][:12]
        corners = [lines[i].points[0] for i in range(8)]
        cube = [(0, 0), (1, 0), (1, 1), (0, 1)]
        self.cube = [(a, b, c) for c in (0, 1) for a, b in cube]
        rows = []
        for (a, b, c), (u, v) in zip(self.cube, corners):
            rows.append([a, b, c, 1, 0, 0, 0, 0, -u * a, -u * b, -u * c, -u])
            rows.append([0, 0, 0, 0, a, b, c, 1, -v * a, -v * b, -v * c, -v])
        self.matrix = np.linalg.svd(np.array(rows))[2][-1].reshape(3, 4)
        self.residual = np.abs(self.place(self.cube) - corners).max()
        # 눈금: 작은 회색 점과 그 곁의 글자
        dots = [s.points[0] for s in d.shapes if s.kind == 'circle' and s.color == 'rgb(187,187,187)']
        groups = []
        for p in dots:
            value = number(min(d.texts, key=lambda t: math.hypot(t.x - p[0] - 3, t.y - p[1] + 6)).text)
            edges = self.edges(p)
            if groups:
                both = {e: v + [(value, edges[e])] for e, v in groups[-1].items() if e in edges and value > v[-1][0] and self.even(v + [(value, edges[e])])}
                if both:
                    groups[-1] = both
                    continue
            groups.append({e: [(value, at)] for e, at in edges.items()})
        # 눈금은 가로, 세로, 높이의 차례로 나온다
        self.order, self.rulers, self.straight = [], [None] * 3, 0
        for group in groups:
            (axis, _), ticks = next(iter(group.items()))
            if len(ticks) > 1:
                self.order.append(axis)
                self.rulers[axis] = np.polyfit([v for v, _ in ticks], [t for _, t in ticks], 1)
        if sorted(self.order) != [0, 1, 2] or self.order[2] != 2:
            raise ValueError('3차원 눈금을 읽지 못함')

    @staticmethod
    def even(ticks):
        v, t = np.array(ticks).T
        return len(v) < 3 or np.abs(np.polyval(np.polyfit(v, t, 1), v) - t).max() < 0.002

    def edges(self, p):
        """점이 놓인 모서리와 그 위의 자리(0..1)"""
        found = {}
        for axis in range(3):
            for start in self.cube:
                if start[axis] == 1: continue
                end = tuple(1 if i == axis else c for i, c in enumerate(start))
                a, b = self.matrix @ [*start, 1], self.matrix @ [*end, 1]
                k = int(abs(b[1] / b[2] - a[1] / a[2]) > abs(b[0] / b[2] - a[0] / a[2]))
                f, g = a[k] - p[k] * a[2], b[k] - p[k] * b[2]
                t = f / (f - g)
                if -0.001 <= t <= 1.001 and np.abs(self.place([[c + t * (axis == i) for i, c in enumerate(start)]])[0] - p).max() < 0.1:
                    found[axis, start] = t
        return found

    def place(self, points):
        p = np.c_[np.array(points, float), np.ones(len(points))] @ self.matrix.T
        return p[:, :2] / p[:, 2:]

    def project(self, x, y, z):
        cube = np.zeros((len(x), 3))
        for axis, values in zip(self.order, (x, y, z)):
            cube[:, axis] = np.polyval(self.rulers[axis], np.array(values, float))
        return self.place(cube)


def nearest(points, places):
    """자리마다 가장 가까운 점까지의 거리"""
    points, places = np.unique(np.round(np.array(points, float), 3), axis=0), np.array(places, float)
    out, order = np.empty(len(places)), places[:, 0].argsort()
    for part in np.array_split(order, len(places) // 200 + 1):
        # 가로로 5픽셀 안의 점만 먼저 보고, 거기에 없으면 모두 본다
        here = places[part]
        close = points[np.searchsorted(points[:, 0], here[0, 0] - 5):np.searchsorted(points[:, 0], here[-1, 0] + 5)]
        for among in (close, points):
            if len(among):
                out[part] = np.sqrt(((here[:, None] - among) ** 2).sum(2).min(1))
                if out[part].max() < 5: break
    return out


def scene(d, r):
    s = Scene(d)
    r.near([s.residual], [0], '상자', 0.5)
    return s


def solids(d, kind):
    """3차원 도형(자르지 않고 그린다)"""
    return [s for s in d.shapes if s.clipped is None and s.kind == kind and s.box[0] < d.width - 40 and s.color not in (*BACKGROUND, 'rgb(187,187,187)')]


def solid(points_of, kind='path', exact=None, layers=1):
    """자료의 자리마다 도형의 꼭짓점이 있는가, 거꾸로 도형이 모두 자료의 자리에 있는가"""
    def check(d, data, r):
        s = scene(d, r)
        want = s.project(*points_of(data))
        if kind == 'circle':
            # 거품은 빛나는 점 둘을 더 얹는다 - 가장 큰 원이 제자리다
            got = [m.points[0] for m in solids(d, 'circle')][::layers]
        elif kind == 'line':
            got = [p for m in solids(d, 'line') for p in m.points]
        else:
            got = [p for m in solids(d, 'path') for p in m.points]
        if exact and len(got) != exact(data): r.fail(f'도형 {len(got)}개, 자료는 {exact(data)}개')
        r.near(nearest(got, want), np.zeros(len(want)), '자료의 자리', 0.1)
        r.near(nearest(want, got), np.zeros(len(got)), '그린 자리', 0.1)
    return check


def grid_points(field, x=None, y=None):
    def points(data):
        z = np.array(data[field], float)
        xs = data[x] if x else range(z.shape[1])
        ys = data[y] if y else range(z.shape[0])
        return [v for _ in ys for v in xs], [v for v in ys for _ in xs], z.ravel()
    return points


def bars(layers_of, shade=None):
    """막대마다 바닥과 꼭대기의 네 귀가 제자리에 있는가. 막대는 칸의 가운데 70% 를 차지한다."""
    def check(d, data, r):
        s = scene(d, r)
        drawn = solids(d, 'path')
        got = [p for m in drawn for p in m.points]
        want = []
        for low, high in layers_of(data):
            for i, row in enumerate(high):
                for j, top in enumerate(row):
                    for z in (low[i][j], top):
                        want += [(j + a, i + b, z) for a in (0.15, 0.85) for b in (0.15, 0.85)]
        want = s.project(*zip(*want))
        r.near(nearest(got, want), np.zeros(len(want)), '막대의 귀', 0.1)
        r.near(nearest(want, got), np.zeros(len(got)), '그린 자리', 0.1)
    return check


def rain_bars(data):
    rows = data['monthlyRain'][-10:]
    return [([[0] * 12] * 10, rows)]


def power_bars(data):
    total = np.cumsum(data['amounts'][:5], 0)
    return [([low], [high]) for low, high in zip([np.zeros(len(total[0]))] + list(total), total)]


def pixel_bars(data):
    rows = data['rows'][::-1][::5][:len(data['rows']) // 5]
    high = [[sum(int(row[k + c:k + c + 2], 16) for c in (0, 2, 4)) / 3 for k in range(0, len(row) // 30 * 30, 30)] for row in rows]
    return [(np.zeros((len(high), len(high[0]))), high)]


def cones(d, data, r):
    """화살마다 몸통 하나와 촉 둘"""
    s = scene(d, r)
    lines = solids(d, 'line')
    n = len(data['longitude'])
    if len(lines) != 3 * n:
        return r.fail(f'선 {len(lines)}개, 자료는 {3 * n}개')
    # 깊이 차례로 그려져 순서가 섞인다 - 자리와 끝이 함께 맞는 선을 찾는다(바람 1m/s 가 0.05도)
    lon, lat, u, v = (np.array(data[f], float) for f in ('longitude', 'latitude', 'u', 'v'))
    want = np.c_[s.project(lon, lat, data['height']), s.project(lon + u * 0.05, lat + v * 0.05, data['height'])]
    got = np.array([m.points[0] + m.points[1] for m in lines])
    r.near(nearest(got, want), np.zeros(n), '화살의 자리와 끝', 0.1)
    speed = np.hypot(u, v)
    match = [lines[int(((got - w) ** 2).sum(1).argmin())] for w in want]
    # 먼 것은 어둡게 그린다(가장 먼 것이 0.65배) - 밝기는 풀어 주고 색조를 본다
    got = np.array([rgb(m.color) for m in match], float)
    want = np.array(scale_color('Jet', speed / speed.max())).T
    dim = (got * want).sum(1) / (want * want).sum(1)
    r.near(got, want * dim[:, None], '화살 색조', 3)
    r.near(np.clip(dim, 0.65, 1), dim, '화살 밝기', 0.02)


def bubble_points(data): return np.log10(data['gdpPerCapita']), data['lifeExpectancy'], data['fertility']


CHECKS = {
    'DrawHeatmap': (heatmap, [('temperature', 5, 10)]),
    'DrawCalendar': (calendar, [('mean', 100)]),
    'DrawImage': (image, [('rows', 80)]),
    'DrawDensity': (density, [('duration', 50)]),
    'DrawContour': (contour, [('elevation', 18, 18)]),
    'DrawTable': (table, [('cells', 3, 2)]),
    'DrawRadar': (radar, [('scores', 1, 3)]),
    'DrawPolar': (polar, [('humidity', 7, 9)]),
    'DrawPolarBar': (polar_bar, [('hours', 1, 4)]),
    'DrawTernary': (ternary, [('industry', 40)]),
    'DrawSmith': (smith, [('reactance', 12)]),
    'DrawGauge': (needle_gauge(lambda a: a['internet'][-1], '{}%'), [('internet', -1)]),
    'DrawGaugeSegments': (needle_gauge(lambda a: a['scores'][0][0], '{}점', (40, 70, 100)), [('scores', 0, 0)]),
    'DrawGaugeProgress': (ring_gauge('internet', True), [('internet', -1)]),
    'DrawGaugeCircular': (ring_gauge('lifeExpectancy', False), [('lifeExpectancy', -1)]),
    'DrawGaugeLinear': (linear_gauge, [('internet', -1)]),
    'DrawBullet': (bullet, [('scores', 0, 2), ('scores', 1, 2)]),
    'DrawIndicator': (indicator('population', False), [('population', -1)]),
    'DrawIndicatorDelta': (indicator('gdpPerCapita', True), [('gdpPerCapita', -1), ('gdpPerCapita', -2)]),
    'DrawDonut': (donut, [('amounts', 3, 3)]),
    'DrawRoseRadius': (rose(1), [('amounts', 1, 2)]),
    'DrawRoseArea': (rose(2), [('amounts', 1, 2)]),
    'DrawFunnelAscending': (funnel_ascending, [('teams', 1)]),
    'DrawSunburstTree': (sunburst_tree, [('values', 13)]),
    'DrawTree': (tree, [('parents', 20)]),
    'DrawTreeDown': (tree, [('parents', 10)]),
    'DrawTreeRadial': (tree, [('parents', 20)]),
    'DrawGraph': (graph, [('sources', 100)]),
    'DrawWordcloud': (wordcloud, [('counts', 5)]),
    'DrawPictorialBar': (pictorial, [('teams', 2)]),
    'DrawEqualizer': (equalizer, [('monthlyRain', -1, 7)]),
    'DrawWing': (wing, [('female', 8), ('male', 3)]),
    'DrawPriceAndVolume': (price_and_volume, [('high', 100), ('close', 200), ('volume', 50)]),
    'DrawEquiVolume': (equivolume, [('high', -20), ('volume', -30)]),
    'DrawFastLine': (fast_line, [('days', 30, 'max')]),
    'DrawThemeRiver': (theme_river, [('amounts', 1, 20)]),
    'DrawTopAxis': (top_axis, [('duration', 20), ('waiting', 20)]),
    'DrawMarks': (marked, [('gdpPerCapita', 30)]),
    'DrawDataZoom': (data_zoom, [('rates', 300)]),
    'DrawSubPlots': (sub_plots, [('fertility', 20), ('gdpPerCapita', 50)]),
    'DrawMatrix': (matrix, [('temperature', 3, 5), ('humidity', 9, 5)]),
    'DrawRenko': (renko, [('rates', 'max')]),
    'DrawKagi': (kagi, [('rates', 'max')]),
    'DrawPointFigure': (point_figure, [('rates', 'max')]),
    'DrawDarvas': (darvas, [('close', 100)]),
    'DrawSymbols': (symbols, [('beakDepth', 1, 30)]),
    'DrawBellCurve': (bell, []),
    'DrawViolin': (violin, []),
    'DrawSplom': (splom, [('dimensions', 2, 60)]),
    'DrawParallelCoords': (parallel_coords, [('dimensions', 3, 40)]),
    'DrawParallelCategories': (parallel_categories, [('dimensions', 1, 30)]),
    'DrawMap': (world('lifeExpectancy', 'Viridis'), [('lifeExpectancy', 50)]),
    'DrawKoreaMap': (world('temperature', 'Jet', named=True), [('temperature', 6)]),
    'DrawMapOverlay': (world(track=True), [('latitude', 20)]),
    'DrawSurface': (solid(grid_points('elevation', 'longitude', 'latitude')), [('elevation', 18, 18)]),
    'DrawSurfaceOrthographic': (solid(grid_points('temperature')), [('temperature', 6, 12)]),
    'DrawScatter3D': (solid(lambda a: (a['longitude'], a['latitude'], -np.array(a['depth'])), 'circle', lambda a: len(a['depth'])), [('depth', 700)]),
    'DrawLine3D': (solid(lambda a: (a['longitude'], a['latitude'], a['wind']), 'line'), [('wind', 25)]),
    'DrawBubble3D': (solid(bubble_points, 'circle', lambda a: len(a['fertility']), 3), [('fertility', 60)]),
    'DrawBar3D': (bars(rain_bars), [('monthlyRain', -4, 7)]),
    'DrawStackedBar3D': (bars(power_bars), [('amounts', 1, 3)]),
    'DrawColoredBar3D': (bars(pixel_bars), [('rows', 79)]),
    'DrawCone3D': (cones, [('u', 60), ('v', 100)]),
    'DrawMesh3D': (solid(lambda a: (a['longitude'], a['latitude'], a['elevation'])), [('elevation', 400)]),
}


def run(routine, drawing, data):
    r = Record()
    CHECKS[routine][0](drawing, data, r)
    return r


def spoiled(routine, data):
    """자료 하나를 그 항목 범위의 5% 만큼 틀리게 한 것들"""
    for path in CHECKS[routine][1]:
        wrong = copy.deepcopy(data)
        node = wrong
        for key in path[:-1]:
            node = node[key]
        last = max(range(len(node)), key=node.__getitem__) if path[-1] == 'max' else path[-1]
        if isinstance(node[last], str):
            node[last] = ('0' if node[last][0] == 'f' else 'f') + node[last][1:]
        else:
            row = [v for v in node if isinstance(v, (int, float))]
            step = (max(row) - min(row)) * 0.05
            node[last] += max(1, round(step)) if all(isinstance(v, int) for v in row) else step
        yield wrong
