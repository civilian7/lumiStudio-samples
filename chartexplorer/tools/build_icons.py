"""Draws the tree's icons: one small picture a chart, in the shape of that chart.

    python -X utf8 tools/build_icons.py            writes bin/icons/<procedure>.svg
    python -X utf8 tools/build_icons.py --sheet F  also writes all of them, enlarged, to the file F (to look at)

A picture is 16 by 16 and is named after the procedure that draws the chart. Every procedure a Charts.* unit
registers has to have one; the script stops when one is missing or when a picture has no chart.
"""
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
B, G, Y, R, C, P, O, A = '#5470C6', '#6BB04A', '#E8B226', '#E05252', '#4FAFD4', '#9A60B4', '#F08040', '#8A8F98'
LIGHT = '#C9CED6'
ICONS = {}


def n(value):
    return ('%.2f' % value).rstrip('0').rstrip('.')


def rect(x, y, w, h, fill, stroke=None, width=1.0):
    extra = f' stroke="{stroke}" stroke-width="{n(width)}"' if stroke else ''
    return f'<rect x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}" fill="{fill}"{extra}/>'


def dot(x, y, r, fill, stroke=None, width=1.0):
    extra = f' stroke="{stroke}" stroke-width="{n(width)}"' if stroke else ''
    return f'<circle cx="{n(x)}" cy="{n(y)}" r="{n(r)}" fill="{fill}"{extra}/>'


def path(d, stroke=None, width=1.4, fill='none', dash=None):
    extra = f' stroke="{stroke}" stroke-width="{n(width)}" stroke-linecap="round" stroke-linejoin="round"' if stroke else ''
    if dash:
        extra += f' stroke-dasharray="{dash}"'
    return f'<path d="{d}" fill="{fill}"{extra}/>'


def line(points, stroke, width=1.4, dash=None, close=False, fill='none'):
    d = 'M' + ' L'.join(f'{n(x)} {n(y)}' for x, y in points) + (' Z' if close else '')
    return path(d, stroke, width, fill, dash)


def shape(points, fill, stroke=None, width=1.0):
    return line(points, stroke, width, None, True, fill)


def at(cx, cy, r, degrees):
    """a point of a circle; 0 degrees is up, the angle grows clockwise"""
    a = math.radians(degrees - 90)
    return cx + r * math.cos(a), cy + r * math.sin(a)


def wedge(cx, cy, inner, outer, start, end, fill):
    large = 1 if end - start > 180 else 0
    x0, y0 = at(cx, cy, outer, start)
    x1, y1 = at(cx, cy, outer, end)
    d = f'M{n(x0)} {n(y0)} A{n(outer)} {n(outer)} 0 {large} 1 {n(x1)} {n(y1)}'
    if inner > 0:
        x2, y2 = at(cx, cy, inner, end)
        x3, y3 = at(cx, cy, inner, start)
        d += f' L{n(x2)} {n(y2)} A{n(inner)} {n(inner)} 0 {large} 0 {n(x3)} {n(y3)} Z'
    else:
        d += f' L{n(cx)} {n(cy)} Z'
    return path(d, fill=fill)


def arc(cx, cy, r, start, end, stroke, width=1.6):
    large = 1 if end - start > 180 else 0
    x0, y0 = at(cx, cy, r, start)
    x1, y1 = at(cx, cy, r, end)
    return path(f'M{n(x0)} {n(y0)} A{n(r)} {n(r)} 0 {large} 1 {n(x1)} {n(y1)}', stroke, width)


def bars(heights, fills, x=1.5, w=2.5, gap=1.0, base=14.5):
    fills = fills if isinstance(fills, list) else [fills] * len(heights)
    return ''.join(rect(x + i * (w + gap), base - h, w, h, fills[i]) for i, h in enumerate(heights))


def bars_across(lengths, fills, y=1.5, h=2.5, gap=1.0, base=1.5):
    fills = fills if isinstance(fills, list) else [fills] * len(lengths)
    return ''.join(rect(base, y + i * (h + gap), l, h, fills[i]) for i, l in enumerate(lengths))


def candle(x, high, top, bottom, low, fill, w=2.4, hollow=False):
    wick = line([(x, high), (x, low)], fill, 0.9)
    if hollow:
        return wick + rect(x - w / 2, top, w, bottom - top, '#FFFFFF', fill, 0.9)
    return wick + rect(x - w / 2, top, w, bottom - top, fill)


def candles(hollow=False, low_part=False):
    k = 0.62 if low_part else 1.0
    rows = [(3, 6, 8, 12, 14, B), (7, 4, 6, 10, 12, R), (11, 2, 3, 8, 10, R), (14.2, 3, 5, 9, 11, B)]
    return ''.join(candle(x, a * k, b * k, c * k, d * k, f, 2.2, hollow) for x, a, b, c, d, f in rows)


def icon(name, *parts):
    ICONS['Draw' + name] = ''.join(parts)


AXES = path('M1.5 1.5V14.5H14.5', A, 0.9)
WAVE = [(1.5, 11), (4.5, 6), (7.5, 9), (10.5, 3.5), (14.5, 6.5)]
LOWER = [(1.5, 13), (4.5, 10.5), (7.5, 12), (10.5, 8.5), (14.5, 10)]
CLOUD = [(3, 11), (4.5, 7.5), (6, 9.5), (8, 6), (9.5, 8.5), (11, 4.5), (12.5, 6.5), (13.5, 3)]

# bars
icon('Bar', bars([6, 10, 8, 12], B))
icon('ColoredBar', bars([6, 10, 8, 12], [B, G, Y, R]))
icon('GroupedBar', bars([7, 10], [B, G], 1.5, 2, 0.3), bars([5, 8], [B, G], 6.2, 2, 0.3), bars([9, 12], [B, G], 10.9, 2, 0.3))
icon('StackedBar', bars([12, 9, 13, 10], Y), bars([8, 6, 9, 6], G), bars([4, 3, 5, 2.5], B))
icon('BarH', bars_across([8, 12, 6, 10], B))
icon('StackedBarPercent', bars([13, 13, 13, 13], Y), bars([9, 6, 10, 7], G), bars([4, 3, 6, 2.5], B))
icon('StackedBarH', bars_across([13, 10, 12, 9], Y), bars_across([9, 6, 8, 5], G), bars_across([4, 3, 5, 2.5], B))
icon('BarBackground', bars([13, 13, 13, 13], LIGHT), bars([6, 10, 8, 12], B))
icon('PictorialBar', *[shape([(x, 14.5), (x + 2, 14.5 - h), (x + 4, 14.5)], f) for x, h, f in ((0.8, 7, B), (4.3, 12, G), (7.8, 9, B), (11.2, 11, G))])
icon('BarRange', rect(1.5, 7, 2.5, 6, B), rect(5, 4, 2.5, 6, B), rect(8.5, 2, 2.5, 7, B), rect(12, 5, 2.5, 8, B))
icon('Pareto', bars([11, 7, 4.5, 2.5], B), line([(2.7, 9), (6.2, 5), (9.7, 3), (13.2, 2)], R, 1.2), *[dot(x, y, 1.0, R) for x, y in ((2.7, 9), (6.2, 5), (9.7, 3), (13.2, 2))])

# fields
HEAT = ['#2C4A9E', '#5B8ED6', '#F2C14E', '#E0663C', '#5B8ED6', '#F2C14E', '#E0663C', '#B8322A', '#9CC3E8', '#5B8ED6', '#F2C14E',
        '#E0663C', '#2C4A9E', '#9CC3E8', '#5B8ED6', '#F2C14E']
GREENS = ['#DCEFD2', '#A9D992', '#6BB04A', '#3E7F2A']


def arrow(x, y, dx, dy, stroke):
    tip = (x + dx, y + dy)
    back = math.atan2(dy, dx) + math.pi
    head = [(tip[0] + 2 * math.cos(back + s), tip[1] + 2 * math.sin(back + s)) for s in (0.5, -0.5)]
    return line([(x, y), tip], stroke, 1.1) + line([head[0], tip, head[1]], stroke, 1.1)


RING = [at(8, 8.4, 6.6, a) for a in range(0, 360, 72)]

# finance
icon('Candlestick', candles())
icon('OHLC', *[line([(x, a), (x, d)], f, 1.1) + line([(x - 1.4, b), (x, b)], f, 1.1) + line([(x, c), (x + 1.4, c)], f, 1.1)
               for x, a, b, c, d, f in ((3, 6, 12, 8, 14, R), (7, 4, 10, 6, 12, R), (11, 2, 4, 8, 10, B), (14, 3, 9, 5, 11, R))])
icon('PriceAndVolume', candles(False, True), bars([2, 3.5, 2.5, 4], [B, R, R, B], 1.9, 2.2, 1.7))


def cross(x, y, stroke):
    return line([(x - 1.2, y - 1.2), (x + 1.2, y + 1.2)], stroke, 1.0) + line([(x - 1.2, y + 1.2), (x + 1.2, y - 1.2)], stroke, 1.0)



# gauges
icon('Sparkline', line([(1.5, 10), (4, 7.5), (6.5, 9.5), (9, 5.5), (11.5, 7), (13.5, 4)], B, 1.3), dot(13.5, 4, 1.5, R))
FOUR = [(6.4, 12.6), (6.4, 3.4), (2, 9.6), (7.8, 9.6)]
TWO = [(9.4, 5), (10.4, 3.5), (12.6, 3.5), (13.6, 5), (9.4, 12.6), (14, 12.6)]

# lines
icon('Line', line(WAVE, B))
icon('LinesMarkers', line(WAVE, B, 1.1), *[dot(x, y, 1.5, B) for x, y in WAVE])
icon('SmoothLine', path('M1.5 11C4 3 6 3 8 8C10 13 12 13 14.5 4', B))
icon('StepLine', line([(1.5, 12), (4.5, 12), (4.5, 8), (8, 8), (8, 10.5), (11, 10.5), (11, 4), (14.5, 4)], B))
icon('DashedLines', line([(1.5, 4), (14.5, 4)], B), line([(1.5, 8), (14.5, 8)], G, 1.4, '3 2.4'), line([(1.5, 12), (14.5, 12)], R, 1.4, '0.1 2.6'))
icon('GradientLine', *[line([WAVE[i], WAVE[i + 1]], f) for i, f in enumerate((B, C, Y, R))])
icon('ColoredLine', line([(1.5, 7.5), (14.5, 7.5)], A, 0.7, '1.5 1.5'), line([(1.5, 12), (4.2, 7.5)], B), line([(4.2, 7.5), (6.5, 3.5), (8.8, 7.5)], R), line([(8.8, 7.5), (10.5, 10.5), (12, 7.5)], B),
     line([(12, 7.5), (14.5, 3)], R))
icon('EndLabels', line([(1.5, 11), (5, 6), (10, 4.5)], B), line([(1.5, 13), (5, 11.5), (10, 11)], R), rect(10.6, 3, 4, 3, B), rect(10.6, 9.5, 4, 3, R))
icon('FastLine', line([(1.5 + i * 0.93, 8 + (4.8 if i % 2 else -4.8) * (0.45 + 0.55 * abs(math.sin(i * 0.9)))) for i in range(15)], B, 0.9))
icon('Area', shape(WAVE + [(14.5, 14.5), (1.5, 14.5)], '#5470C670'), line(WAVE, B))
icon('StackedAreaPercent', rect(1.5, 2.5, 13, 12, '#F6E3A8'), shape(WAVE + [(14.5, 14.5), (1.5, 14.5)], '#9DB0E6'), shape(LOWER + [(14.5, 14.5), (1.5, 14.5)], B))
icon('StackedArea', shape(WAVE + [(14.5, 14.5), (1.5, 14.5)], '#9DB0E6'), shape(LOWER + [(14.5, 14.5), (1.5, 14.5)], B))
icon('AreaH', shape([(1.5, 1.5), (7, 1.5), (11, 4.5), (8, 8), (13.5, 11), (9, 14.5), (1.5, 14.5)], '#5470C670'), line([(7, 1.5), (11, 4.5), (8, 8), (13.5, 11), (9, 14.5)], B))
UPPER = [(1.5, 8), (4.5, 3), (7.5, 6), (10.5, 1.8), (14.5, 4)]
icon('AreaRange', shape(UPPER + LOWER[::-1], '#5470C655'), line([((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(UPPER, LOWER)], B))
icon('BandedArea', shape([(1.5, 11), (4.5, 6), (6, 7.5), (6, 14.5), (1.5, 14.5)], G), shape([(6, 7.5), (7.5, 9), (10.5, 3.5), (10.5, 14.5), (6, 14.5)], Y),
     shape([(10.5, 3.5), (14.5, 6.5), (14.5, 14.5), (10.5, 14.5)], R))

# options
icon('LogAxis', AXES, *[line([(0.4, y), (1.5, y)], A, 0.8) for y in (13.5, 9.5, 7.4, 6, 3.6, 2.4)], path('M2.5 13.5C7 13 11 9 14 2.5', B))
icon('TwoAxes', line([(1.5, 1.5), (1.5, 14.5)], B, 1.0), line([(14.5, 1.5), (14.5, 14.5)], R, 1.0), line([(1.5, 14.5), (14.5, 14.5)], A, 0.9), bars([5, 8, 6], '#9DB0E6', 3.2, 2.4, 1.2, 14),
     line([(4.4, 6), (8, 3), (11.6, 7)], R, 1.3))
icon('TopAxis', path('M1.5 14.5V1.5H14.5', A, 0.9), *[line([(x, 0.4), (x, 1.5)], A, 0.8) for x in (5, 8.5, 12)], *[dot(x, y, 1.3, B) for x, y in ((4.5, 6), (7.5, 10), (10, 5.5), (12.5, 11.5))])
icon('AxisSides', path('M1.5 1.5H14.5V14.5', A, 0.9), *[line([(14.5, y), (15.6, y)], A, 0.8) for y in (5, 8.5, 12)], line([(2, 11), (5, 6.5), (8, 9), (12.5, 4)], B))
icon('SecondAxisBelow', line([(1.5, 10.6), (14.5, 10.6)], A, 0.9), line([(1.5, 14.2), (14.5, 14.2)], B, 0.9), *[line([(x, 10.6), (x, 11.8)], A, 0.8) for x in (3.5, 8, 12.5)],
     *[line([(x, 14.2), (x, 15.4)], B, 0.8) for x in (5, 10)], *[dot(x, y, 1.2, R) for x, y in ((3.5, 6.5), (6.5, 3.5), (9.5, 7), (12.5, 2.8))])
icon('AxisStyle', path('M2.5 2V13.5H14', '#333A45', 1.2), line([(1.2, 3.6), (2.5, 1.6), (3.8, 3.6)], '#333A45', 1.1), line([(12.4, 12.2), (14.4, 13.5), (12.4, 14.8)], '#333A45', 1.1),
     *[line([(x, 13.5), (x, 15)], R, 0.9) for x in (5.5, 8.5, 11.5)], *[line([(1, y), (2.5, y)], R, 0.9) for y in (6, 9, 12)], *[line([(2.5, y), (13, y)], LIGHT, 0.6, '1.2 1.2') for y in (6, 9)])
icon('TickUnits', AXES, bars([4, 9, 6, 11], B, 3.2, 2, 0.9, 14), *[line([(0.4, y), (1.5, y)], R, 1.0) for y in (4, 9)])
icon('Marks', rect(9, 1.5, 3.5, 13, '#F2C14E55'), line([(1.5, 6), (14.5, 6)], R, 0.9, '2 1.6'), line([(1.5, 12), (5, 8.5), (8, 10.5), (11, 3.5), (14.5, 7)], B, 1.2), dot(11, 3.5, 1.7, R))
icon('BarLabels', bars([5, 9, 7, 10.5], B), *[line([(x, y), (x + 2.5, y)], '#333A45', 1.0) for x, y in ((1.5, 8), (5, 4), (8.5, 6), (12, 2.5))])
icon('StackGroups', bars([10, 6.5], Y, 1.5, 2.6, 0.4), bars([5, 3], B, 1.5, 2.6, 0.4), bars([12, 8], Y, 9.2, 2.6, 0.4), bars([7, 3.5], B, 9.2, 2.6, 0.4))
icon('MillionPoints', *[dot(1.6 + (i * 37 % 26) * 0.5, 2 + ((i * 53 + i * i * 7) % 24) * 0.5, 0.55, B) for i in range(70)])
icon('DataZoom', line([(1.5, 8), (4.5, 4), (7.5, 6.5), (10.5, 2.5), (14.5, 5)], B, 1.2), rect(1.5, 11, 13, 3, '#E3E6EB'), rect(5, 11, 6, 3, '#9DB0E6'), rect(4.4, 10.4, 1.2, 4.2, B), rect(10.4, 10.4, 1.2, 4.2, B))
icon('VisualMap', line([(1.5, 12), (4, 9)], B), line([(4, 9), (6.5, 5.5)], Y), line([(6.5, 5.5), (9, 2.5)], R), line([(9, 2.5), (11, 7)], Y), rect(13, 1.5, 1.8, 4.3, R), rect(13, 5.8, 1.8, 4.3, Y),
     rect(13, 10.1, 1.8, 4.4, B))
icon('PointerAndTools', bars([6, 10, 8, 12], '#9DB0E6'), line([(6.2, 1.5), (6.2, 14.5)], R, 0.9, '1.6 1.4'), line([(1.5, 4.5), (14.5, 4.5)], R, 0.9, '1.6 1.4'), dot(6.2, 4.5, 1.3, R))
icon('LegendAndBorder', rect(1.2, 1.2, 13.6, 13.6, 'none', A, 1.0), bars([4, 7, 5], B, 2.8, 2.2, 0.8, 13.4), rect(9, 3, 1.6, 1.6, B), rect(9, 5.6, 1.6, 1.6, G), line([(11.2, 3.8), (13.4, 3.8)], A, 0.9),
     line([(11.2, 6.4), (13.4, 6.4)], A, 0.9))
icon('Graphics', shape([(1.5, 12), (5, 8), (8, 10), (14.5, 5), (14.5, 14.5), (1.5, 14.5)], '#9DB0E6'), rect(2, 1.8, 8, 4.6, '#FFFFFF', R, 0.9), line([(3.4, 3.4), (8.6, 3.4)], A, 0.9),
     line([(3.4, 4.9), (7, 4.9)], A, 0.9))
icon('SubPlots', *[rect(x, y, 6, 6, 'none', A, 0.8) for x in (1.3, 8.7) for y in (1.3, 8.7)], line([(2.2, 6), (4, 3.4), (6.4, 4.8)], B, 1.0), bars([2, 3.6, 2.8], G, 9.5, 1.2, 0.5, 6.9),
     dot(3, 12.4, 0.8, R), dot(5, 10.6, 0.8, R), dot(6, 13.4, 0.8, R), wedge(11.7, 11.7, 0, 2.3, 0, 230, Y), wedge(11.7, 11.7, 0, 2.3, 230, 360, B))
icon('Matrix', rect(1.3, 1.3, 13.4, 13.4, 'none', A, 0.8), line([(1.3, 8), (14.7, 8)], A, 0.8), line([(8, 1.3), (8, 14.7)], A, 0.8), line([(2.4, 6), (4.4, 3.4), (6.6, 5)], B, 1.0),
     line([(9.2, 3.6), (11.2, 6), (13.6, 3)], R, 1.0), line([(2.4, 11), (4.4, 12.8), (6.6, 10)], G, 1.0), line([(9.2, 12.6), (11.2, 10.4), (13.6, 12)], Y, 1.0))
icon('Draggable', line([(1.5, 12), (5, 9.5), (8.5, 5), (14.5, 8)], B, 1.1), dot(8.5, 5, 2.1, '#FFFFFF', R, 1.2), line([(8.5, 0.8), (8.5, 2)], R, 1.0), line([(8.5, 8), (8.5, 9.4)], R, 1.0),
     line([(7.4, 1.8), (8.5, 0.7), (9.6, 1.8)], R, 0.9), line([(7.4, 8.6), (8.5, 9.7), (9.6, 8.6)], R, 0.9))
icon('Pen', line([(2, 13), (4.5, 9.5), (7, 11)], B, 1.1), *[dot(x, y, 1.1, B) for x, y in ((2, 13), (4.5, 9.5), (7, 11))], shape([(8, 9.6), (12.6, 2.4), (14.6, 3.7), (10, 10.9), (7.6, 12)], Y, '#333A45', 0.8))
BRACES = path('M4.5 2C3 2 3 3.5 3 5C3 6.5 2.6 7.6 1.6 8C2.6 8.4 3 9.5 3 11C3 12.5 3 14 4.5 14', A, 1.1) + path('M11.5 2C13 2 13 3.5 13 5C13 6.5 13.4 7.6 14.4 8C13.4 8.4 13 9.5 13 11C13 12.5 13 14 11.5 14', A, 1.1)
icon('Css', BRACES, dot(6.2, 6, 1.1, R), dot(6.2, 10, 1.1, B), line([(8.2, 6), (10.6, 6)], A, 1.0), line([(8.2, 10), (10.6, 10)], A, 1.0))
icon('PlotlyJson', BRACES, line([(5, 10.5), (7, 6.5), (9, 8.5), (11, 5)], B, 1.2))
NODES = [(3 + (i * 29 % 11), 2.6 + (i * 17 % 11)) for i in range(16)]

# plots under one another
SPLIT = line([(1.5, 9.4), (14.5, 9.4)], A, 0.8)
FRAME = rect(1.2, 1.2, 13.6, 13.6, 'none', A, 0.8)
icon('PricePanes', FRAME, SPLIT, *[candle(x, a, b, c, d, f, 1.8) for x, a, b, c, d, f in ((4, 3, 4, 7, 8, B), (8, 2.4, 3, 5.6, 7, R), (12, 2.6, 4, 6.4, 8, R))],
     bars([2, 3.4, 2.6], [B, R, R], 3.1, 1.8, 2.2, 14.2))
icon('ThreePanes', FRAME, line([(1.5, 5.6), (14.5, 5.6)], A, 0.8), line([(1.5, 10.2), (14.5, 10.2)], A, 0.8), line([(2.5, 4.4), (6, 2.6), (9.5, 3.8), (13.5, 2.2)], B, 1.0),
     line([(2.5, 8.8), (6, 7), (9.5, 8.6), (13.5, 6.8)], G, 1.0), line([(2.5, 12), (6, 13.4), (9.5, 11.6), (13.5, 13)], R, 1.0))
icon('PanesWithRightAxis', line([(1.5, 1.5), (1.5, 14.5)], B, 1.1), line([(14.5, 1.5), (14.5, 14.5)], R, 1.1), line([(1.5, 8), (14.5, 8)], A, 0.8), line([(3.5, 6), (6.5, 3), (9.5, 5), (12.5, 2.6)], R, 1.0),
     bars([3, 4.6, 2.4, 4], '#9DB0E6', 3.2, 1.8, 0.9, 14.2))
icon('PanesAxisAbove', line([(1.5, 1.8), (14.5, 1.8)], '#333A45', 1.1), *[line([(x, 0.5), (x, 1.8)], '#333A45', 0.8) for x in (4, 8, 12)], line([(1.5, 9), (14.5, 9)], A, 0.8),
     line([(2.5, 7), (6, 4.4), (9.5, 6.2), (13.5, 3.6)], B, 1.0), bars([2, 3.6, 2.6, 3.2], '#9DB0E6', 2.8, 1.8, 1.2, 14.2))

# parts of a whole
PIE = ((0, 130, B), (130, 215, G), (215, 290, Y), (290, 360, R))
icon('Pie', *[wedge(8, 8, 0, 6.5, a, b, f) for a, b, f in PIE])
icon('Donut', *[wedge(8, 8, 3.4, 6.5, a, b, f) for a, b, f in PIE])
icon('HalfDonut', *[wedge(8, 11.5, 3.6, 7, a, b, f) for a, b, f in ((-90, -25, B), (-25, 30, G), (30, 62, Y), (62, 90, R))])
icon('RoseRadius', *[wedge(8, 8, 1, r, a, a + 58, f) for a, r, f in ((0, 6.8, B), (60, 5.2, G), (120, 4, Y), (180, 6, R), (240, 3.2, C), (300, 4.6, P))])
icon('RoseArea', *[wedge(8, 8, 0, r, a, b, f) for a, b, r, f in ((0, 110, 6.8, B), (110, 190, 5.4, G), (190, 260, 4.2, Y), (260, 320, 3.4, R), (320, 360, 2.6, C))])
RINGS = ((0, 150, B, '#9DB0E6'), (150, 255, G, '#A9D992'), (255, 360, Y, '#F6E3A8'))
NET = [(8, 7.5), (3, 3.5), (13, 3), (2.6, 11.5), (12.6, 12.5), (8, 13.6)]

# points
icon('Scatter', *[dot(x, y, 1.3, B) for x, y in CLOUD])
icon('Symbols', dot(4.3, 4.3, 2.3, B), rect(9.6, 2, 4.4, 4.4, G), shape([(4.3, 9.4), (6.9, 14), (1.7, 14)], Y), shape([(11.8, 9.2), (14.4, 11.8), (11.8, 14.4), (9.2, 11.8)], R))
icon('Bubble', dot(5, 10.5, 3.2, '#5470C6B0'), dot(10.6, 5.6, 4, '#E05252B0'), dot(12.4, 12.4, 1.8, '#6BB04AB0'), dot(4, 4, 1.4, '#E8B226B0'))
icon('Trendline', *[dot(x, y, 1.1, B) for x, y in CLOUD], line([(1.5, 11.6), (14.5, 3.4)], R, 1.2))
icon('Histogram', bars([2.5, 6, 11, 12.5, 8, 4, 1.5], B, 1.4, 1.75, 0.15))
icon('BellCurve', bars([2, 5.5, 10, 11.5, 7.5, 3.5, 1.5], '#9DB0E6', 1.4, 1.75, 0.15), path('M1.5 13.5C5 13.5 5.4 2.4 8 2.4C10.6 2.4 11 13.5 14.5 13.5', R, 1.2))


def box(x, top, q3, median, q1, bottom, fill):
    return line([(x, top), (x, bottom)], fill, 0.9) + line([(x - 1.2, top), (x + 1.2, top)], fill, 0.9) + line([(x - 1.2, bottom), (x + 1.2, bottom)], fill, 0.9) + \
        rect(x - 1.9, q3, 3.8, q1 - q3, '#FFFFFF', fill, 1.0) + line([(x - 1.9, median), (x + 1.9, median)], fill, 1.2)




def violin(x, fill):
    return path(f'M{x} 1.8C{x + 0.6} 5 {x + 3} 6 {x + 3} 8.6C{x + 3} 11 {x + 0.8} 12 {x} 14.4C{x - 0.8} 12 {x - 3} 11 {x - 3} 8.6C{x - 3} 6 {x - 0.6} 5 {x} 1.8Z', fill=fill)



# three dimensions
CUBE = line([(2, 13), (2, 5), (8, 2), (14, 5), (14, 13)], A, 0.7) + line([(2, 13), (8, 15), (14, 13)], A, 0.7) + line([(8, 2), (8, 10), (2, 13)], A, 0.5) + line([(8, 10), (14, 13)], A, 0.5)
FLOOR = line([(1.5, 11.5), (8, 14.6), (14.5, 11.5), (8, 8.6)], A, 0.7, None, True)
MESH = [(8, 2), (3, 7), (13, 6.5), (8, 9), (2, 12.5), (14, 12), (8, 14.5)]


def cone(x, y, dx, dy, fill):
    side = math.atan2(dy, dx) + math.pi / 2
    w = 1.9
    return shape([(x + w * math.cos(side), y + w * math.sin(side)), (x + dx, y + dy), (x - w * math.cos(side), y - w * math.sin(side))], fill)




def block(x, base, h, fill, side, top):
    return shape([(x, base), (x + 2.6, base + 1.1), (x + 2.6, base + 1.1 - h), (x, base - h)], fill) + shape([(x + 2.6, base + 1.1), (x + 4.4, base), (x + 4.4, base - h), (x + 2.6, base + 1.1 - h)], side) + \
        shape([(x, base - h), (x + 2.6, base + 1.1 - h), (x + 4.4, base - h), (x + 1.8, base - 1.1 - h)], top)





def registered():
    names = []
    for unit in sorted((HERE / 'src').glob('Charts.*.pas')):
        names += re.findall(r"\.Add\('[^']*',\s*'(\w+)'", unit.read_text(encoding='utf-8'))
    return names


def opaque(match):
    """the library's icons take no colour with an alpha: the colour as it looks on white"""
    red, green, blue, alpha = (int(match.group(1)[i:i + 2], 16) for i in (0, 2, 4, 6))
    return '#' + ''.join('%02X' % round(255 + (part - 255) * alpha / 255) for part in (red, green, blue))


def svg(body, size=16):
    body = re.sub(r'#([0-9A-Fa-f]{8})\b', opaque, body)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 16 16">{body}</svg>\n'


def main():
    charts = registered()
    missing = [name for name in charts if name not in ICONS]
    idle = [name for name in ICONS if name not in charts]
    if missing or idle:
        sys.exit(f'no picture: {missing}\nno chart: {idle}')

    folder = HERE / 'bin' / 'icons'
    folder.mkdir(exist_ok=True)
    for old in folder.glob('*.svg'):
        old.unlink()
    for name in charts:
        (folder / f'{name}.svg').write_text(svg(ICONS[name]), encoding='utf-8', newline='\n')
    print(f'{len(charts)} pictures in {folder}')

    if '--sheet' in sys.argv:
        across, cell = 15, 64
        cells = ''.join(f'<g transform="translate({(i % across) * cell + 8} {(i // across) * cell + 8}) scale(3)">{ICONS[name]}</g>'
                        f'<g transform="translate({(i % across) * cell + 40} {(i // across) * cell + 44})">{ICONS[name]}</g>' for i, name in enumerate(charts))
        width, height = across * cell, ((len(charts) - 1) // across + 1) * cell
        sheet = f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}"><rect width="{width}" height="{height}" fill="#FFFFFF"/>{cells}</svg>'
        Path(sys.argv[sys.argv.index('--sheet') + 1]).write_text(sheet, encoding='utf-8')


if __name__ == '__main__':
    main()
