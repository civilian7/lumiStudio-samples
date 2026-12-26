"""그려진 차트가 자료와 맞는지 본다.

    ChartExplorer.exe --render=<폴더>
    python -I verify_charts.py <폴더> [--self-test] [--only=DrawBar]

SVG 를 사람이 차트를 읽듯이 읽는다. 눈금 글자의 자리로 자를 만들고 범례로 색을 찾아, 도형의 좌표를 값으로 되돌려
bin/data 의 JSON 과 견준다. 라이브러리의 좌표 계산은 쓰지 않는다.
  값   : 자료의 점마다 그 자리에 도형이 있는가(오차는 픽셀), 도형의 크기가 값에 비례하는가
  축이 없는 차트(색, 각도, 비율, 지도, 3차원)는 chart_checks.py 가 본다.
  모양 : 모든 차트 - 제목, 글자 겹침, 캔버스나 그림 영역을 벗어난 것, 비어 있는 그림
--self-test 는 자료를 일부러 하나씩 틀리게 바꿔, 검사가 그것을 잡는지 본다.
"""
import base64, collections, datetime, io, json, math, os, pathlib, re, sys
import xml.etree.ElementTree as ET
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))   # -I 는 이 폴더를 빼 놓는다
import chart_checks

HOME = pathlib.Path(os.environ.get('CHART_EXPLORER') or pathlib.Path(__file__).resolve().parent.parent)   # 이 탐색기를 바탕으로 만든 다른 탐색기의 폴더
DATA = HOME / 'bin' / 'data'
TOLERANCE = 1.5            # 픽셀
BASELINE = 1.09            # 글자의 윗변에서 밑줄까지, 글자 크기의 배수
TOO_BIG = 12_000_000       # 이보다 큰 SVG(수십만 도형)는 읽지 않는다
NUMBER = re.compile(r'[-+]?(?:\d[\d,]*\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')
TOKEN = re.compile(r'([MLCAZHVQ])|(-?\d+\.?\d*(?:[eE][-+]?\d+)?)', re.I)

Text = collections.namedtuple('Text', 'text x y size anchor angle')
Shape = collections.namedtuple('Shape', 'kind color fill points box poly clipped')


def arc_points(p, q, r, large, sweep):
    dx, dy = q[0] - p[0], q[1] - p[1]
    d = math.hypot(dx, dy)
    if d < 1e-9 or r <= 0:
        return [q]
    r = max(r, d / 2)
    h = math.sqrt(max(0, r * r - d * d / 4))
    side = -1 if large == sweep else 1
    cx, cy = (p[0] + q[0]) / 2 - side * h * dy / d, (p[1] + q[1]) / 2 + side * h * dx / d
    a, b = math.atan2(p[1] - cy, p[0] - cx), math.atan2(q[1] - cy, q[0] - cx)
    turn = b - a
    if sweep and turn < 0: turn += 2 * math.pi
    if not sweep and turn > 0: turn -= 2 * math.pi
    n = max(2, int(abs(turn) * 40))
    return [(cx + r * math.cos(a + turn * i / n), cy + r * math.sin(a + turn * i / n)) for i in range(1, n + 1)]


def read_path(d):
    """꼭짓점(자료가 놓이는 자리)과 곡선을 편 다각형"""
    numbers, command, vertices, polygon = [], '', [], []
    need = {'M': 2, 'L': 2, 'C': 6, 'A': 7}
    for letter, number in TOKEN.findall(d):
        if letter:
            command, numbers = letter.upper(), []
            continue
        numbers.append(float(number))
        if len(numbers) == need.get(command, 2):
            end = (numbers[-2], numbers[-1])
            if command == 'A':
                polygon += arc_points(vertices[-1], end, numbers[0], numbers[3] == 1, numbers[4] == 1)
            else:
                polygon.append(end)
            vertices.append(end)
            numbers = []
    return vertices, polygon


class Drawing:
    def __init__(self, file):
        self.texts, self.shapes, self.legend, self.images = [], [], {}, []      # images: (자리, 화소의 배열[행, 열, RGBA])
        root = ET.parse(file).getroot()
        self.width, self.height = float(root.get('width')), float(root.get('height'))
        clips = {}
        for node in root.iter():
            if node.tag.endswith('clipPath'):
                for r in node:
                    if r.tag.endswith('rect'):
                        clips[node.get('id')] = self.box(r)
        self.clips = list(clips.values())
        self.plot = next(iter(self.clips), (0, 0, self.width, self.height))
        for child in root:
            self.walk(child, None, clips)
        self.find_legend(root)

    @staticmethod
    def box(r):
        x, y = float(r.get('x')), float(r.get('y'))
        return (x, y, x + float(r.get('width')), y + float(r.get('height')))

    def walk(self, node, clip, clips):
        tag = node.tag.split('}')[1]
        if tag == 'defs':
            return
        if tag == 'g':
            name = re.search(r'#(\w+)', node.get('clip-path') or '')
            for child in node:
                self.walk(child, clips.get(name.group(1)) if name else clip, clips)
            return
        if tag == 'text':
            turn = re.search(r'rotate\((-?[\d.]+)', node.get('transform') or '')
            angle = float(turn.group(1)) if turn else 0
            # y 는 글자의 밑줄(베이스라인)이다. 아래의 검사는 글자의 윗변으로 센다 - 맑은 고딕은 크기의 1.09배 위다
            size, a = float(node.get('font-size')), math.radians(angle)
            self.texts.append(Text(''.join(node.itertext()), float(node.get('x')) + BASELINE * size * math.sin(a),
                                   float(node.get('y')) - BASELINE * size * math.cos(a), size, node.get('text-anchor') or 'start', angle))
            return
        if tag == 'image':
            data = next(v for k, v in node.attrib.items() if k.endswith('href')).split('base64,')[1]
            self.images.append((self.box(node), np.array(Image.open(io.BytesIO(base64.b64decode(data))).convert('RGBA'))))
            return
        fill = node.get('fill')
        filled = fill not in (None, 'none')
        color = fill if filled else node.get('stroke')
        if tag == 'rect':
            x0, y0, x1, y1 = self.box(node)
            mx, my = (x0 + x1) / 2, (y0 + y1) / 2
            points = [(mx, y0), (mx, y1), (x0, my), (x1, my), (x0, y0), (x1, y0), (x0, y1), (x1, y1)]
            polygon = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        elif tag in ('circle', 'ellipse'):
            points = [(float(node.get('cx')), float(node.get('cy')))]
            r = float(node.get('r') or node.get('rx'))
            polygon = [(points[0][0] + r * math.cos(a), points[0][1] + r * math.sin(a)) for a in np.linspace(0, 6.2832, 24)]
        elif tag == 'line':
            points = polygon = [(float(node.get('x1')), float(node.get('y1'))), (float(node.get('x2')), float(node.get('y2')))]
        elif tag == 'path':
            points, polygon = read_path(node.get('d'))
        else:
            return
        if points:
            xs, ys = [p[0] for p in polygon], [p[1] for p in polygon]
            self.shapes.append(Shape(tag, color, filled, points, (min(xs), min(ys), max(xs), max(ys)), polygon, clip))

    def find_legend(self, root):
        previous = None
        for node in root:
            if previous is not None and node.tag.endswith('text') and previous.tag.endswith('rect'):
                x0, y0, x1, y1 = self.box(previous)
                if abs(x1 - x0 - 12) < 0.1 and abs(y1 - y0 - 12) < 0.1:
                    self.legend[''.join(node.itertext())] = previous.get('fill')
            previous = node

    # ---- 자 만들기 ----

    def labels(self, side):
        x0, y0, x1, y1 = self.plot
        if side == 'bottom':
            row = [t for t in self.texts if y1 < t.y < y1 + 30 and t.anchor == 'middle']
            first = min((t.y for t in row), default=0)
            return [t for t in row if abs(t.y - first) < 2]
        if side == 'left':
            return [t for t in self.texts if t.anchor == 'end' and x0 - 25 < t.x < x0 and y0 - 14 < t.y < y1 + 4]
        return [t for t in self.texts if t.anchor == 'start' and x1 < t.x < x1 + 25 and y0 - 14 < t.y < y1 + 4 and t.size < 14]

    def ruler(self, side, names=None, log=False, dates=None):
        """값 -> 픽셀. 눈금 글자의 값과 자리에 직선을 맞춘다."""
        found = []
        for t in self.labels(side):
            if names is not None:
                if t.text not in names: raise ValueError(f'눈금 이름이 자료에 없음: {t.text}')
                value = names.index(t.text)
            elif dates:
                value = day(t.text if t.text[:2] == '20' else f'{dates}-{t.text}')
            else:
                match = NUMBER.search(t.text)
                if not match: continue
                value = float(match.group().replace(',', ''))
                if log: value = math.log10(value)
            place = t.x if side == 'bottom' else t.y
            if side == 'bottom' and t.angle % 90:
                # 기울인 글자는 끝을 눈금에 대므로 기준점이 비껴 있다 - 가까운 세로 격자선이 그 눈금이다
                lines = [q.points[0][0] for q in self.shapes if len(q.points) == 2 and abs(q.points[0][0] - q.points[1][0]) < 0.01 and high(q) > 100]
                place = min(lines, key=lambda x: abs(x - t.x), default=t.x)
            found.append((value, place))
        if len(found) < 2:
            raise ValueError(f'{side} 눈금을 읽지 못함')
        values, places = np.array(found).T
        k, b = np.polyfit(values, places, 1)
        if side != 'bottom':
            # 글자는 눈금선보다 반 줄 위에서 시작한다 - 격자선에 맞춰 그만큼 내린다
            lines = np.array([s.points[0][1] for s in self.shapes if len(s.points) == 2 and abs(s.points[0][1] - s.points[1][1]) < 0.01])
            if len(lines):
                gaps = [lines[(lines > p) & (lines < p + 16)] - p for p in places]
                gaps = [float(g[np.argmin(abs(g - 8))]) for g in gaps if len(g)]
                b += np.median(gaps) - 0.25
        if np.abs(np.polyval(np.polyfit(values, places, 1), values) - places).max() > 1:
            raise ValueError(f'{side} 눈금이 고르지 않음')
        return (lambda v: k * (math.log10(v) if log else v) + b), abs(k)


def day(text):
    parts = [int(p) for p in text[:10].split('-')]
    return datetime.date(*(parts + [1])[:3]).toordinal()


# ---- 차트마다 자료가 놓여야 할 자리 ---------------------------------------------------------------------------------

def points(xs, ys, name=None, loose=0, side='left', kinds=None, count=None):
    """loose: 가로로 이만큼(자료 단위)은 어긋나도 됨 - 나란히 선 막대"""
    return dict(name=name, pts=[(x, y) for x, y in zip(xs, ys) if x is not None and y is not None], loose=loose, side=side, kinds=kinds, count=count)


def flipped(ys, xs, **kw):
    return points(xs, ys, **kw)


def running(rows):
    total, result = np.zeros(len(rows[0])), []
    for row in rows:
        total = total + np.array(row, float)
        result.append(total.tolist())
    return result


def index(values):
    return list(range(len(values)))


def dated(d, field, first=0, last=None):
    return points([day(t) for t in d['dates'][first:last]], d[field][first:last])


def years(field, name):
    return lambda d: dict(series=[points(d['years'], d[field], name)])


def kinds(*numbers):
    return lambda d: dict(series=[points(d['years'], d['amounts'][i], d['kinds'][i]) for i in numbers])


def bars(field, names):
    return lambda d: dict(x=d[names], series=[points(index(d[field]), d[field], kinds=('rect',))])


def waterfall(d):
    tops = np.cumsum(d['amounts']).tolist()
    return dict(x=d['items'], series=[points(index(tops), tops, kinds=('rect',)), points(index(tops), [0] + tops[:-1], kinds=('rect',))])


def pareto(d):
    order = sorted(index(d['total']), key=lambda i: -d['total'][i])
    share = (np.cumsum([d['total'][i] for i in order]) / sum(d['total']) * 100).tolist()
    return dict(x=[d['countries'][i] for i in order], series=[points(index(order), [d['total'][i] for i in order], kinds=('rect',)),
                points(index(share), share, '누적 %', side='right')], right='%')


def trend(d):
    k, b = np.polyfit(d['duration'], d['waiting'], 1)
    ends = [min(d['duration']), max(d['duration'])]
    return dict(series=[points(d['duration'], d['waiting'], '분출', kinds=('circle',), count=len(d['waiting'])), points(ends, [k * e + b for e in ends], '회귀선')])


def penguins(x, y):
    return lambda d: dict(series=[points(d[x][i], d[y][i], n, kinds=('circle',), count=len(d[x][i])) for i, n in enumerate(d['species'])])


def price_range(d, body=None, wick=None):
    n = -90
    days = [day(t) for t in d['dates'][n:]]
    return dict(dates=2025, series=[points(days, d[f][n:], kinds=k) for f, k in (('open', body), ('high', wick), ('low', wick), ('close', body))])


def histogram(d):
    counts, edges = np.histogram(d['waiting'], 18)
    return dict(series=[points(((edges[1:] + edges[:-1]) / 2).tolist(), counts.tolist(), kinds=('rect',))])


def box(d):
    # 수염은 자료의 끝이 아니라 1.5 IQR 안쪽일 수도 있다 - 상자의 세 선만 본다
    rows = [np.percentile(g, q).item() for q in (25, 50, 75) for g in d['bodyMass']]
    return dict(x=d['species'], series=[points([0, 1, 2] * 3, rows, loose=0.3)])


MONTHS = [f'{m}월' for m in range(1, 13)]
POINTS = {
    'DrawLine': years('lifeExpectancy', '기대수명'),
    'DrawLinesMarkers': kinds(0, 1, 2, 3),
    'DrawSmoothLine': lambda d: dict(x=MONTHS, series=[points(range(12), d['monthlyMean'])]),
    'DrawStepLine': lambda d: dict(dates=2024, series=[dated(d, 'rates', 1, 23)]),
    'DrawDashedLines': kinds(5, 6, 7),
    'DrawGradientLine': lambda d: dict(dates=2025, series=[dated(d, 'mean')]),
    'DrawColoredLine': lambda d: dict(dates=2025, series=[dated(d, 'high')]),
    'DrawEndLabels': lambda d: dict(series=[points(d['years'], row) for row in d['amounts'][:4]]),
    'DrawBump': lambda d: dict(series=[points(d['years'], r, n, kinds=('circle',)) for r, n in zip(d['ranks'], d['countries'])]),
    'DrawArea': years('gdpPerCapita', None),
    'DrawBandedArea': years('gdpPerCapita', None),
    'DrawStackedArea': lambda d: dict(fills=True, series=[points(d['years'], row, n) for row, n in zip(running(d['amounts']), d['kinds'])]),
    'DrawAreaH': lambda d: dict(y=d['ages'], series=[flipped(index(d['ages']), d['female'])]),
    'DrawAreaRange': lambda d: dict(dates=2025, series=[dated(d, 'low'), dated(d, 'high'), dated(d, 'mean')]),
    'DrawBar': bars('perCapita', 'countries'),
    'DrawColoredBar': bars('perCapita', 'countries'),
    'DrawPointerAndTools': bars('perCapita', 'countries'),
    'DrawBarLabels': bars('perCapita', 'countries'),
    'DrawBarBackground': lambda d: dict(x=d['axes'], series=[points(range(6), d['scores'][0], '한국', kinds=('rect',))]),
    'DrawLegendAndBorder': lambda d: dict(x=d['axes'], series=[points(range(6), s, n, 0.4, kinds=('rect',), count=6) for s, n in zip(d['scores'], d['countries'])]),
    'DrawGroupedBar': lambda d: dict(x=d['countries'], series=[points(range(10), d['before'], '1960년', 0.4, kinds=('rect',), count=10),
                                                            points(range(10), d['after'], '2024년', 0.4, kinds=('rect',), count=10)]),
    'DrawStackedBar': lambda d: dict(x=d['countries'], series=[points(range(7), r, n, kinds=('rect',)) for r, n in zip(running(d['amounts']), d['kinds'])]),
    'DrawStackedBarH': lambda d: dict(y=d['countries'], series=[flipped(range(7), r, name=n, kinds=('rect',)) for r, n in zip(running(d['amounts']), d['kinds'])]),
    'DrawBarH': lambda d: dict(y=d['countries'], series=[flipped(range(12), d['total'], kinds=('rect',))]),
    'DrawBarRange': lambda d: dict(x=MONTHS, series=[points(range(12), [f(r) for r in d['temperature']], kinds=('rect',)) for f in (min, max)]),
    'DrawDumbbell': lambda d: dict(x=d['countries'], series=[points(range(10), d[f], kinds=('circle',)) for f in ('before', 'after')]),
    'DrawLollipop': lambda d: dict(x=d['countries'], series=[points(range(12), d['perCapita'], kinds=('circle',), count=12)]),
    'DrawWaterfall': waterfall,
    'DrawPareto': pareto,
    'DrawGantt': lambda d: dict(y=d['names'], series=[flipped(range(27), d[f], kinds=('rect',)) for f in ('starts', 'ends')]),
    'DrawScatter': penguins('flipperLength', 'bodyMass'),
    'DrawBubble': lambda d: dict(log='x', series=[points(d['gdpPerCapita'], d['lifeExpectancy'], kinds=('circle',), count=len(d['countries']))]),
    'DrawEffectScatter': lambda d: dict(series=[points(d['longitude'], d['latitude'], kinds=('circle',))]),
    'DrawTrendline': trend,
    'DrawErrorBars': lambda d: dict(x=MONTHS, series=[points(range(12), [m + s * e for m, e in zip(d['monthlyMean'], d['monthlySpread'])]) for s in (-1, 0, 1)]),
    'DrawHistogram': histogram,
    'DrawBoxPlot': box,
    'DrawCandlestick': lambda d: price_range(d, ('rect',), ('line',)),
    'DrawOHLC': price_range,
    'DrawBeeswarm': lambda d: dict(x=d['species'], series=[points([i] * len(g), g, loose=0.45, kinds=('circle',)) for i, g in enumerate(d['beakLength'])]),
    'DrawCarpet': lambda d: dict(series=[points([v for m in d['temperature'][2:7] for v in m[6:15]], [v for m in d['humidity'][2:7] for v in m[6:15]])]),
    'DrawArrows': lambda d: dict(series=[points(d['longitude'], d['latitude'])]),
    'DrawPolygon': lambda d: dict(series=[points(d['longitude'], d['latitude'])]),
    'DrawLogAxis': lambda d: dict(log='y', series=[points(d['years'], d['gdpPerCapita'])]),
    'DrawTwoAxes': lambda d: dict(x=MONTHS, right='°C', series=[points(range(12), d['monthlyRain'][-1], '2025년 강수량', kinds=('rect',)),
                                                              points(range(12), d['monthlyMean'], '30년 평균 기온', side='right')]),
    'DrawAxisStyle': years('fertility', None),
    'DrawTickUnits': lambda d: dict(dates=2025, thousand=True, series=[dated(d, 'volume')]),
    'DrawVisualMap': lambda d: dict(dates=2025, series=[dated(d, 'mean')]),
    'DrawGraphics': years('internet', None),
    'DrawDraggable': lambda d: dict(x=MONTHS, series=[points(range(12), d['monthlyMean'], kinds=('circle',), count=12)]),
    'DrawPen': lambda d: dict(series=[points(d['longitude'], d['latitude'], kinds=('circle',), count=len(d['wind']))]),
    'DrawCss': lambda d: dict(series=[points(t['x'], t['y']) for t in d['figure']['data']]),
    'DrawPlotlyJson': lambda d: dict(series=[points(t['x'], t['y'], t['name']) for t in d['figure']['data']]),
    'DrawEChartsJson': lambda d: dict(x=MONTHS, series=[points(range(12), d['option']['series'][0]['data'], '강수량', kinds=('rect',)),
                                                      points(range(12), d['option']['series'][1]['data'], '기온', side='right')]),
}


def area(shape):
    p = np.array(shape.poly)
    return abs(np.dot(p[:, 0], np.roll(p[:, 1], 1)) - np.dot(p[:, 1], np.roll(p[:, 0], 1))) / 2


def wide(shape): return shape.box[2] - shape.box[0]
def high(shape): return shape.box[3] - shape.box[1]


def column(country): return lambda d: [row[country] for row in d['amounts']]
def leaves(d): return [v for v in d['values'] if v]


# 크기가 값에 비례하는 차트: 값, 재는 것, 도형 종류
SIZES = {
    'DrawPie': (column(0), area, 'path'),
    'DrawHalfDonut': (column(4), area, 'path'),
    'DrawTreemap': (lambda d: d['total'], area, 'rect'),
    'DrawTreemapTree': (leaves, area, 'rect'),
    'DrawSunburst': (lambda d: d['total'], area, 'path'),
    'DrawIcicle': (lambda d: d['total'], wide, 'rect'),
    'DrawFunnel': (lambda d: d['teams'], wide, 'path'),
    'DrawSankey': (lambda d: [sum(r) for r in d['amounts']] + np.sum(d['amounts'], 0).tolist(), high, 'rect'),
}


def check_points(drawing, spec):
    problems, errors, total = [], [], 0
    x, x_scale = drawing.ruler('bottom', spec.get('x'), spec.get('log') == 'x', spec.get('dates'))
    sides = {}
    for series in spec['series']:
        side = series['side']
        if side not in sides:
            sides[side], _ = drawing.ruler(side, spec.get('y') if side == 'left' else None, spec.get('log') == 'y')
        color = None
        if series['name']:
            color = drawing.legend.get(series['name'])
            if color is None:
                problems.append(f"범례에 없음: {series['name']}")
                continue
        grid = ('rgb(229,229,229)', 'rgb(136,136,136)')
        shapes = [s for s in drawing.shapes if s.clipped and (color is None or s.color == color) and s.color not in grid
                  and (not series['kinds'] or s.kind in series['kinds'])]
        if spec.get('fills'):
            shapes = [s for s in shapes if s.kind == 'path']
        if series['count'] and len(shapes) != series['count']:
            problems.append(f"{series['name'] or '도형'} {len(shapes)}개, 자료는 {series['count']}개")
        marks = np.array([p for s in shapes for p in s.points])
        if not len(marks):
            problems.append(f"{series['name'] or '자료'}: 그린 것이 없음")
            continue
        unit = 1000 if spec.get('thousand') else 1
        for vx, vy in series['pts']:
            px, py = x(vx), sides[side](vy / unit)
            away = np.abs(marks - (px, py))
            slack = series['loose'] * x_scale
            error = float(np.hypot(np.maximum(away[:, 0] - slack, 0), away[:, 1]).min())
            errors.append(error)
            total += 1
            if error > TOLERANCE and len(problems) < 4:
                problems.append(f"{series['name'] or ''}({vx}, {vy}) 자리에 없음: {error:.1f}px")
        # 거꾸로, 자료에 없는 점을 그리지는 않았나
        if series['count'] and series['kinds'] == ('circle',):
            places = np.array([(x(vx), sides[side](vy / unit)) for vx, vy in series['pts']])
            stray = [m for m in marks if np.hypot(*(places - m).T).min() > TOLERANCE]
            if stray:
                problems.append(f"{series['name'] or '점'}: 자료에 없는 점 {len(stray)}개")
        # 그림 영역 밖에 놓인 자료 - 잘려서 안 보인다
        x0, y0, x1, y1 = drawing.plot
        lost = sum(1 for vx, vy in series['pts'] if not (y0 - 1 <= sides[side](vy / unit) <= y1 + 1 and x0 - 1 <= x(vx) <= x1 + 1))
        if lost:
            problems.append(f"{series['name'] or '자료'}: {lost}개가 그림 영역 밖(잘림)")
    if spec.get('right') and any(spec['right'] not in t.text for t in drawing.labels('right')):
        problems.append(f"오른쪽 눈금에 {spec['right']} 가 없음")
    if spec.get('fills') or 'items' in spec:
        ys = [sides['left'](v) for s in spec['series'] for _, v in s['pts']]
        used = (drawing.plot[3] - min(ys)) / (drawing.plot[3] - drawing.plot[1])
        if used < 0.55:
            problems.append(f'그림이 높이의 {used:.0%} 만 씀(축 범위가 너무 큼)')
    return problems, total, max(errors, default=0)


def check_sizes(drawing, values, measure, kind):
    x0, y0, x1, y1 = drawing.plot
    shapes = [s for s in drawing.shapes if s.clipped and s.fill and s.kind == kind and s.color not in ('rgb(243,243,243)',)]
    if len(shapes) != len(values):
        # 흐름 같은 다른 도형은 빼고, 노드만큼
        return [f'도형 {len(shapes)}개, 자료는 {len(values)}개'], len(values), 0
    sizes, values = sorted(measure(s) for s in shapes), sorted(values)
    sizes, values = np.array(sizes), np.array(values, float)
    k = sizes @ values / (values @ values)
    off = np.abs(sizes - k * values) / (k * values.max())
    return ([f'크기가 값에 비례하지 않음: 가장 큰 어긋남 {off.max():.1%}'] if off.max() > 0.01 else []), len(values), off.max()


def text_box(t):
    wide = sum(1.0 if ord(c) > 0x1100 else 0.55 for c in t.text) * t.size * 0.92
    shift = {'start': 0, 'middle': -wide / 2, 'end': -wide}[t.anchor]
    corners = [(shift, t.size * 0.25), (shift + wide, t.size * 0.25), (shift, t.size * 1.1), (shift + wide, t.size * 1.1)]
    a = math.radians(t.angle)
    turned = [(t.x + u * math.cos(a) - v * math.sin(a), t.y + u * math.sin(a) + v * math.cos(a)) for u, v in corners]
    return (min(p[0] for p in turned), min(p[1] for p in turned), max(p[0] for p in turned), max(p[1] for p in turned))


def tool_icons(drawing):
    """그림 영역 위 오른쪽의 작은 도형들을 아이콘으로 묶어 모양을 견준다"""
    small = [s for s in drawing.shapes if s.clipped is None and s.box[3] < 34 and s.box[0] > drawing.width - 180 and wide(s) < 20]
    icons = []
    for s in sorted(small, key=lambda s: s.box[0]):
        if icons and s.box[0] < icons[-1][1] + 2:
            icons[-1][0].append(s); icons[-1][1] = max(icons[-1][1], s.box[2])
        else:
            icons.append([[s], s.box[2]])
    return [tuple(sorted((s.kind, round(s.box[0] - g[0].box[0]), round(s.box[1]), round(wide(s)), round(high(s))) for s in g)) for g, _ in icons]


def check_look(drawing, title):
    problems, notes = [], []
    if title and not any(t.text == title for t in drawing.texts):
        problems.append(f'제목이 없음: {title}')
    if not drawing.shapes:
        problems.append('빈 그림')
    boxes = [(t, text_box(t)) for t in drawing.texts if t.text.strip()]
    outside = [t.text for t, b in boxes if b[0] < -4 or b[1] < -4 or b[2] > drawing.width + 4 or b[3] > drawing.height + 4]
    if outside:
        problems.append(f'캔버스를 벗어난 글자 {len(outside)}개: {outside[0]}')
    hits = []
    if len(boxes) < 400:
        for i, (t, a) in enumerate(boxes):
            for u, b in boxes[i + 1:]:
                if t.angle % 90 or u.angle % 90: continue
                w, h = min(a[2], b[2]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[1], b[1])
                small = min((a[2] - a[0]) * (a[3] - a[1]), (b[2] - b[0]) * (b[3] - b[1]))
                if w > 0 and h > 0 and w * h > 0.25 * small and t.text != u.text:
                    hits.append(f'{t.text}/{u.text}')
    if hits:
        notes.append(f'겹친 글자 {len(hits)}쌍: ' + ', '.join(hits[:3]))
    turned = [t.text for t, b in boxes if t.angle % 90 and b[1] < drawing.plot[3] - 1 and b[3] > drawing.plot[3] and t.size < 14]
    if turned:
        problems.append(f'축선을 덮은 기울인 글자 {len(turned)}개')
    # 잘려 나간 도형: 그림 영역을 넘은 채워진 사각형
    x0, y0, x1, y1 = drawing.plot
    cut = [s for s in drawing.shapes if s.clipped == drawing.plot and s.kind == 'rect' and s.fill and (s.box[1] < y0 - 2 or s.box[3] > y1 + 2)]
    if cut:
        problems.append(f'그림 영역을 세로로 넘은 사각형 {len(cut)}개')
    icons = tool_icons(drawing)
    if len(icons) > len(set(icons)):
        problems.append(f'도구 아이콘 {len(icons)}개 가운데 모양이 다른 것은 {len(set(icons))}개')
    return problems, notes


def catalog():
    """차트 목록은 소스의 List.Add 줄에서 읽는다"""
    found = {}
    for unit in (HOME / 'src').glob('Charts.*.pas'):
        for title, routine, data in re.findall(r"\.Add\('([^']*)', '(\w+)', '([\w-]+)'", unit.read_text(encoding='utf-8-sig')):
            found[routine] = (title, data)
    return found


def spoiled(spec):
    """자료 하나를 세로 범위의 2.5% 만큼 틀리게 한 것들 - 계열마다 하나씩"""
    every = [p[1] for s in spec['series'] for p in s['pts']]
    step = (max(every) - min(every)) * 0.025
    for i, series in enumerate(spec['series']):
        middle = len(series['pts']) // 2
        x, y = series['pts'][middle]
        changed = series['pts'][:middle] + [(x, y + step)] + series['pts'][middle + 1:]
        yield {**spec, 'series': spec['series'][:i] + [{**series, 'pts': changed}] + spec['series'][i + 1:]}


def verify(job):
    file, title, data_name, self_test = job
    routine = file.stem[4:]
    if file.stat().st_size > TOO_BIG:
        return routine, 'skip', [], 0, 0, None, []
    drawing = Drawing(file)
    data = json.loads((DATA / f'{data_name}.json').read_text(encoding='utf-8'))
    title = title.split(':', 1)[-1].strip()
    if 'figure' in data or 'option' in data:
        given = (data.get('figure') or data.get('option'))
        title = (given.get('layout') or given).get('title')
        title = title['text'] if isinstance(title, dict) else title
    problems, notes = check_look(drawing, title)
    level, count, error, caught = 'look', 0, 0, None
    try:
        if routine in POINTS:
            level = 'value'
            spec = POINTS[routine](data)
            found, count, error = check_points(drawing, spec)
            problems = found + problems
            if self_test and not found:
                tries = list(spoiled(spec))
                caught = (sum(bool(check_points(drawing, s)[0]) for s in tries), len(tries))
        elif routine in SIZES:
            level = 'value'
            values, measure, kind = SIZES[routine]
            found, count, error = check_sizes(drawing, values(data), measure, kind)
            problems = found + problems
            if self_test and not found:
                wrong = sorted(values(data)); wrong[-1] *= 0.95
                caught = (int(bool(check_sizes(drawing, wrong, measure, kind)[0])), 1)
        elif routine in chart_checks.CHECKS:
            level = 'value'
            found = chart_checks.run(routine, drawing, data)
            count, error = found.count, found.error
            problems = found.problems + problems
            if self_test and not found.problems and chart_checks.CHECKS[routine][1]:
                caught = [0, 0]
                for wrong in chart_checks.spoiled(routine, data):
                    caught[1] += 1
                    try:
                        caught[0] += bool(chart_checks.run(routine, drawing, wrong).problems)
                    except (ValueError, IndexError):
                        caught[0] += 1
    except (ValueError, IndexError, TypeError, StopIteration) as problem:
        problems.insert(0, f'읽지 못함: {type(problem).__name__} {problem}')
    return routine, level, problems, count, error, caught, notes


if __name__ == '__main__':
    folder = pathlib.Path(sys.argv[1])
    only = next((a[7:] for a in sys.argv if a.startswith('--only=')), None)
    charts = catalog()
    jobs = [(f, *charts[f.stem[4:]], '--self-test' in sys.argv) for f in sorted(folder.glob('*.svg')) if not only or f.stem[4:] == only]
    with ProcessPoolExecutor(6) as pool:
        results = list(pool.map(verify, jobs, chunksize=4))
    bad = [r for r in results if r[2]]
    for routine, level, problems, *_ in bad:
        print(f'{routine}: ' + ' | '.join(problems))
    print('\n눈으로 볼 것')
    for r in results:
        if r[6]:
            print(f'  {r[0]}: ' + ' | '.join(r[6]))
    levels = collections.Counter(r[1] for r in results)
    print(f"\n차트 {len(results)}개: 값까지 {levels['value']}개(자료 {sum(r[3] for r in results)}개), 모양만 {levels['look']}개, 너무 커서 안 봄 {levels['skip']}개")
    print(f'값이 어긋난 정도: 점 최대 {max((r[4] for r in results if r[0] in POINTS), default=0):.2f}px, 크기 최대 {max((r[4] for r in results if r[0] in SIZES), default=0):.2%}')
    print(f'문제 {len(bad)}개')
    absent = sorted(set(charts) - {r[0] for r in results})
    if absent and not only:
        print('그림이 없는 차트:', ', '.join(absent))
    if '--self-test' in sys.argv:
        tries = [r[5] for r in results if r[5]]
        print(f'일부러 틀린 자료 {sum(t[1] for t in tries)}개 가운데 {sum(t[0] for t in tries)}개를 잡음; 놓친 차트:', [r[0] for r in results if r[5] and r[5][0] < r[5][1]])
    sys.exit(bool(bad))
