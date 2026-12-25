"""ChartExplorer 의 bin/data/*.json 을 공개 데이터에서 만든다.

    python -I build_data.py <받아 둘 폴더>

폴더에 없는 원본만 받고, 있으면 그대로 쓴다. numpy 와 Pillow 가 필요하다.
"""
import concurrent.futures, csv, datetime, io, json, math, pathlib, re, sys, urllib.parse, urllib.request
import numpy as np
from PIL import Image

RAW = pathlib.Path(sys.argv[1])
OUT = pathlib.Path(__file__).resolve().parent.parent / 'bin' / 'data'
RAW.mkdir(parents=True, exist_ok=True)
OUT.mkdir(parents=True, exist_ok=True)

VEGA = 'https://raw.githubusercontent.com/vega/vega-datasets/main/data/'
SEABORN = 'https://raw.githubusercontent.com/mwaskom/seaborn-data/master/'
WORLD_BANK = 'https://api.worldbank.org/v2/'
NATURAL_EARTH = 'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/'
USGS = 'https://earthquake.usgs.gov/fdsnws/event/1/query?format=csv&starttime=2016-01-01&endtime=2026-01-01'
ARCHIVE = 'https://archive-api.open-meteo.com/v1/archive?timezone=Asia%2FSeoul&wind_speed_unit=ms&'
GBIF = 'https://api.gbif.org/v1/species/'
SEOUL = 'latitude=37.57&longitude=126.98&'

INDICATORS = ['NY.GDP.MKTP.CD', 'NY.GDP.PCAP.CD', 'NY.GDP.PCAP.PP.CD', 'SP.POP.TOTL', 'SP.DYN.LE00.IN',
              'SP.DYN.TFRT.IN', 'IT.NET.USER.ZS', 'NV.AGR.TOTL.ZS', 'NV.IND.TOTL.ZS', 'NV.SRV.TOTL.ZS',
              'EN.GHG.CO2.PC.CE.AR5', 'EN.GHG.CO2.MT.CE.AR5', 'NE.CON.PRVT.CN', 'NE.CON.GOVT.CN', 'NE.GDI.TOTL.CN',
              'NE.EXP.GNFS.CN', 'NE.IMP.GNFS.CN', 'NY.GDP.MKTP.CN', 'AG.LND.FRST.ZS']
AGES = '0004 0509 1014 1519 2024 2529 3034 3539 4044 4549 5054 5559 6064 6569 7074 7579 80UP'.split()
WGI = {'VA': '언론과 책임', 'PV': '정치적 안정', 'GE': '정부 효율성', 'RQ': '규제의 질', 'RL': '법치', 'CC': '부패 통제'}
WIND_GRID = [(30 + i * 1.25, 121 + j * 1.25) for i in range(9) for j in range(11)]
LEVEL_GRID = [(30 + i * 2, 122 + j * 2) for i in range(6) for j in range(6)]
CITIES = {'KR-11': (37.57, 126.98), 'KR-26': (35.18, 129.08), 'KR-27': (35.87, 128.60), 'KR-28': (37.46, 126.71),
          'KR-29': (35.16, 126.85), 'KR-30': (36.35, 127.38), 'KR-31': (35.54, 129.31), 'KR-50': (36.48, 127.29),
          'KR-41': (37.27, 127.01), 'KR-42': (37.88, 127.73), 'KR-43': (36.64, 127.49), 'KR-44': (36.66, 126.67),
          'KR-45': (35.82, 127.15), 'KR-46': (34.81, 126.46), 'KR-47': (36.57, 128.51), 'KR-48': (35.23, 128.68),
          'KR-49': (33.50, 126.53)}


def points(grid):
    return 'latitude=%s&longitude=%s&' % (','.join(str(p[0]) for p in grid), ','.join(str(p[1]) for p in grid))


def tile_range(south, west, north, east, zoom):
    n = 2 ** zoom
    def tile(lat, lon):
        return (int((lon + 180) / 360 * n), int((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n))
    x0, y1 = tile(south, west)
    x1, y0 = tile(north, east)
    return x0, y0, x1, y1


TERRAIN = {'jeju': (33.10, 126.10, 33.60, 127.00, 10), 'ulleung': (37.44, 130.77, 37.57, 130.95, 12)}


def sources():
    yield 'miserables.json', VEGA + 'miserables.json'
    yield 'penguins.json', VEGA + 'penguins.json'
    yield 'cars.json', VEGA + 'cars.json'
    for name in ('iris', 'titanic', 'geyser'):
        yield name + '.csv', SEABORN + name + '.csv'
    yield 'slot.s1p', 'https://raw.githubusercontent.com/scikit-rf/scikit-rf/master/skrf/data/ring%20slot%20measured.s1p'
    yield 'wc2026.json', 'https://raw.githubusercontent.com/openfootball/worldcup.json/master/2026/worldcup.json'
    yield 'world.geojson', NATURAL_EARTH + 'ne_110m_admin_0_countries.geojson'
    yield 'prov.geojson', NATURAL_EARTH + 'ne_10m_admin_1_states_provinces.geojson'
    yield 'ibtracs.csv', ('https://www.ncei.noaa.gov/data/international-best-track-archive-for-climate-stewardship-ibtracs/'
                          'v04r01/access/csv/ibtracs.last3years.list.v04r01.csv')
    yield 'elec.csv', 'https://ourworldindata.org/grapher/electricity-prod-source-stacked.csv?csvType=full'
    yield 'quakes5.csv', USGS + '&minmagnitude=5'
    yield 'quakesjp.csv', USGS + '&minmagnitude=4.5&minlatitude=30&maxlatitude=46&minlongitude=128&maxlongitude=148'
    yield 'btc.json', ('https://data-api.binance.vision/api/v3/klines?symbol=BTCUSDT&interval=1d'
                       '&startTime=1735689600000&limit=365')
    yield 'eth.json', ('https://data-api.binance.vision/api/v3/klines?symbol=ETHUSDT&interval=1d'
                       '&startTime=1735689600000&limit=365')
    yield 'btcmin.json', ('https://data-api.binance.vision/api/v3/klines?symbol=BTCUSDT&interval=1m'
                          '&startTime=1767117600000&limit=720')
    yield 'krw.json', 'https://api.frankfurter.dev/v1/2024-01-01..2025-12-31?base=USD&symbols=KRW'
    yield 'seoul25.json', (ARCHIVE + SEOUL + 'start_date=2025-01-01&end_date=2025-12-31'
                           '&daily=temperature_2m_mean,temperature_2m_max,temperature_2m_min,precipitation_sum'
                           '&hourly=temperature_2m,relative_humidity_2m,wind_speed_10m,wind_direction_10m')
    yield 'seouldaily.json', (ARCHIVE + SEOUL + 'start_date=1996-01-01&end_date=2025-12-31'
                              '&daily=temperature_2m_mean,precipitation_sum')
    yield 'provinces.json', (ARCHIVE + points(CITIES.values()) + 'start_date=2025-01-01&end_date=2025-12-31'
                             '&daily=temperature_2m_mean')
    yield 'hinnamnor.json', (ARCHIVE + points(WIND_GRID) + 'start_date=2022-09-05&end_date=2022-09-06'
                             '&hourly=wind_speed_10m,wind_direction_10m,pressure_msl')
    levels = ','.join(f'wind_speed_{p}hPa,wind_direction_{p}hPa' for p in (850, 700, 500, 300))
    yield 'levels.json', ('https://historical-forecast-api.open-meteo.com/v1/forecast?timezone=Asia%2FSeoul'
                          '&wind_speed_unit=ms&' + points(LEVEL_GRID) +
                          'start_date=2023-08-09&end_date=2023-08-09&hourly=' + levels)
    yield 'marble.jpg', ('https://upload.wikimedia.org/wikipedia/commons/thumb/9/97/'
                         'The_Earth_seen_from_Apollo_17.jpg/330px-The_Earth_seen_from_Apollo_17.jpg')
    yield 'const.txt', 'https://ko.wikisource.org/w/index.php?curid=29641&action=raw'
    yield 'countries.json', WORLD_BANK + 'country?format=json&per_page=400'
    for i in INDICATORS:
        yield f'wb_{i}.json', WORLD_BANK + f'country/all/indicator/{i}?format=json&per_page=20000&date=1960:2025'
    for i in [f'SP.POP.{a}.{s}.5Y' for a in AGES for s in ('MA', 'FE')] + ['SP.POP.TOTL.MA.IN', 'SP.POP.TOTL.FE.IN']:
        yield f'kor_{i}.json', WORLD_BANK + f'country/KOR/indicator/{i}?format=json&per_page=100'
    for i in WGI:
        yield f'wgi_{i}.json', (WORLD_BANK + f'country/KOR;JPN;USA/indicator/GOV_WGI_{i}.SC'
                                '?format=json&per_page=100&source=3&date=2023')
    for name, box in TERRAIN.items():
        x0, y0, x1, y1 = tile_range(*box)
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                yield (f'tile_{name}_{box[4]}_{x}_{y}.png',
                       f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{box[4]}/{x}/{y}.png')


def fetch(url):
    request = urllib.request.Request(url, headers={'User-Agent': 'sample-data-fetch/1.0'})
    with urllib.request.urlopen(request, timeout=60) as reply:
        return reply.read()


def download(item):
    name, url = item
    if not (RAW / name).exists():
        (RAW / name).write_bytes(fetch(url))


def fetch_carnivora():
    if (RAW / 'carnivora.json').exists():
        return
    def children(key):
        reply = json.loads(fetch(f'{GBIF}{key}/children?limit=200'))
        return [c for c in reply['results'] if c.get('taxonomicStatus') == 'ACCEPTED']
    order = json.loads(fetch(GBIF + 'match?name=Carnivora&rank=ORDER&kingdom=Animalia'))['usageKey']
    families = [c for c in children(order) if c.get('rank') == 'FAMILY']
    rows = [[f['scientificName'], f.get('numDescendants'),
             [[g['canonicalName'], g.get('numDescendants')] for g in children(f['key']) if g.get('rank') == 'GENUS']]
            for f in families]
    (RAW / 'carnivora.json').write_text(json.dumps(rows), encoding='utf-8')


with concurrent.futures.ThreadPoolExecutor(6) as pool:
    list(pool.map(download, sources()))
fetch_carnivora()


def load(name):
    return json.loads((RAW / name).read_text(encoding='utf-8'))


def table(name):
    return list(csv.DictReader(io.StringIO((RAW / name).read_text(encoding='utf-8-sig'))))


def num(value, digits=2):
    if value is None or value == '' or value == 'NA':
        return None
    value = float(value)
    if math.isnan(value):
        return None
    value = round(value, digits)
    return int(value) if value == int(value) else value


def nums(values, digits=2):
    return [num(v, digits) for v in values]


def save(name, source, url, licence, **fields):
    body = {'source': {'name': source, 'url': url, 'license': licence}, **fields}
    lines = []
    for key, value in body.items():
        # 2차원 배열은 행마다 한 줄 — 소스 탭에서 읽을 수 있게
        if isinstance(value, list) and value and isinstance(value[0], list):
            rows = ',\n'.join('    ' + json.dumps(r, ensure_ascii=False) for r in value)
            text = '[\n' + rows + '\n  ]'
        else:
            text = json.dumps(value, ensure_ascii=False)
        lines.append(f'  {json.dumps(key)}: {text}')
    (OUT / f'{name}.json').write_text('{\n' + ',\n'.join(lines) + '\n}\n', encoding='utf-8', newline='\n')


WB = ('세계은행 World Development Indicators', 'https://data.worldbank.org', 'CC BY 4.0')
METEO = ('Open-Meteo (ERA5 재분석)', 'https://open-meteo.com', 'CC BY 4.0')
OWID = ('Our World in Data (Ember, Energy Institute)', 'https://ourworldindata.org/electricity-mix', 'CC BY 4.0')
QUAKE = ('USGS 지진 목록', 'https://earthquake.usgs.gov/fdsnws/event/1/', '퍼블릭 도메인')

# ---- 세계은행 ----------------------------------------------------------------------------------------------
world = load('world.geojson')
korean = {}
for f in world['features']:
    p = f['properties']
    for key in (p['ADM0_A3'], p['ISO_A3_EH']):
        korean[key] = p['NAME_KO']
SHORT = {'미국': '미국', '중화인민공화국': '중국', '대한민국': '한국', '사우디아라비아': '사우디', '아랍에미리트': 'UAE', '조선민주주의인민공화국': '북한', '중화민국': '대만', '터키': '튀르키예',
         '남아프리카 공화국': '남아공', '콩고 민주 공화국': '민주콩고', '오스트레일리아': '호주'}
country = {c['id']: c for c in load('countries.json')[1] if c['region']['id'] != 'NA'}


def name_of(code):
    name = korean.get(code) or country[code]['name']
    return SHORT.get(name, name)


wb = {}
for i in INDICATORS:
    wb[i] = {(r['countryiso3code'], int(r['date'])): r['value'] for r in load(f'wb_{i}.json')[1]
             if r['value'] is not None}


def at(indicator, code, year):
    return wb[indicator].get((code, year))


REGION = {'EAS': '동아시아·태평양', 'ECS': '유럽·중앙아시아', 'LCN': '중남미', 'MEA': '중동·북아프리카',
          'NAC': '북미', 'SAS': '남아시아', 'SSF': '사하라 이남 아프리카'}


def region_of(code):
    # 2025 년부터 아프가니스탄·파키스탄을 중동 묶음(MEA 의 새 코드)으로 옮긴 자료도 받아들인다
    text = country[code]['region']['value']
    for key, start in (('EAS', 'East Asia'), ('ECS', 'Europe'), ('LCN', 'Latin'), ('MEA', 'Middle East'),
                       ('NAC', 'North America'), ('SAS', 'South Asia'), ('SSF', 'Sub-Saharan')):
        if text.startswith(start):
            return REGION[key]
    raise SystemExit('모르는 지역: ' + text)


years = list(range(1960, 2025))
save('korea-history', *WB, years=years,
     lifeExpectancy=nums([at('SP.DYN.LE00.IN', 'KOR', y) for y in years]),
     fertility=nums([at('SP.DYN.TFRT.IN', 'KOR', y) for y in years], 3),
     gdpPerCapita=nums([at('NY.GDP.PCAP.CD', 'KOR', y) for y in years], 0),
     population=nums([(at('SP.POP.TOTL', 'KOR', y) or 0) / 1e6 for y in years]),
     internet=nums([at('IT.NET.USER.ZS', 'KOR', y) for y in years], 1))

rows = []
for code in country:
    row = [at(i, code, 2023) for i in ('NY.GDP.PCAP.PP.CD', 'SP.DYN.LE00.IN', 'SP.POP.TOTL', 'SP.DYN.TFRT.IN')]
    if None not in row and row[2] > 3e6:
        rows.append([code, region_of(code)] + row)
rows.sort(key=lambda r: -r[4])
save('world-2023', *WB, year=2023, countries=[name_of(r[0]) for r in rows], regions=[r[1] for r in rows],
     gdpPerCapita=nums([r[2] for r in rows], 0), lifeExpectancy=nums([r[3] for r in rows]),
     population=nums([r[4] / 1e6 for r in rows]), fertility=nums([r[5] for r in rows]))

# 인구 계층(지역 > 나라): 부모 번호 목록으로 푼 트리
groups = {}
for code in country:
    people = at('SP.POP.TOTL', code, 2024)
    if people and people > 5e7:
        groups.setdefault(region_of(code), []).append((people, code))
labels, parents, values = [], [], []
for region, members in sorted(groups.items(), key=lambda g: -sum(m[0] for m in g[1])):
    parent = len(labels)
    labels.append(region); parents.append(-1); values.append(0)
    for people, code in sorted(members, reverse=True):
        labels.append(name_of(code)); parents.append(parent); values.append(num(people / 1e6, 1))
save('world-population', *WB, year=2024, note='인구 5,000만 명이 넘는 나라, 단위 백만 명',
     labels=labels, parents=parents, values=values)

spans = list(range(1990, 2026, 5))
gdp = 'NY.GDP.MKTP.CD'
ranks = {y: sorted((c for c in country if at(gdp, c, y)), key=lambda c: -at(gdp, c, y)) for y in spans}
picks = ['USA', 'CHN', 'JPN', 'DEU', 'IND', 'GBR', 'FRA', 'KOR', 'BRA']
save('gdp-ranking', *WB, years=spans, countries=[name_of(c) for c in picks],
     ranks=[[ranks[y].index(c) + 1 if c in ranks[y] else None for y in spans] for c in picks])

year = 2024
parts = [('민간소비', 'NE.CON.PRVT.CN', 1), ('정부소비', 'NE.CON.GOVT.CN', 1), ('투자', 'NE.GDI.TOTL.CN', 1),
         ('수출', 'NE.EXP.GNFS.CN', 1), ('수입', 'NE.IMP.GNFS.CN', -1)]
amounts = [s * at(i, 'KOR', year) / 1e12 for _, i, s in parts]
save('korea-gdp', *WB, year=year, note='지출 측면, 단위 조 원', items=[p[0] for p in parts],
     amounts=nums(amounts, 1), gdp=num(at('NY.GDP.MKTP.CN', 'KOR', year) / 1e12, 1))

top = sorted((c for c in country if at('EN.GHG.CO2.MT.CE.AR5', c, 2024)), key=lambda c: -at('EN.GHG.CO2.MT.CE.AR5', c, 2024))[:12]
save('co2', *WB, year=2024, note='총배출량 단위 백만 톤, 1인당 단위 톤', countries=[name_of(c) for c in top],
     total=nums([at('EN.GHG.CO2.MT.CE.AR5', c, 2024) for c in top], 0),
     perCapita=nums([at('EN.GHG.CO2.PC.CE.AR5', c, 2024) for c in top], 1))

pair = ['KOR', 'CHN', 'IND', 'VNM', 'BRA', 'TUR', 'JPN', 'USA', 'EGY', 'ETH']
save('life-expectancy', *WB, years=[1960, 2024], countries=[name_of(c) for c in pair],
     before=nums([at('SP.DYN.LE00.IN', c, 1960) for c in pair], 1),
     after=nums([at('SP.DYN.LE00.IN', c, 2024) for c in pair], 1))

shares = []
for code in country:
    row = [at(i, code, 2023) for i in ('NV.AGR.TOTL.ZS', 'NV.IND.TOTL.ZS', 'NV.SRV.TOTL.ZS')]
    if None not in row and (at('SP.POP.TOTL', code, 2023) or 0) > 3e6:
        shares.append([code] + row)
save('economy-structure', *WB, year=2023, note='GDP 에서 차지하는 비중(%)', countries=[name_of(s[0]) for s in shares],
     agriculture=nums([s[1] for s in shares]), industry=nums([s[2] for s in shares]),
     services=nums([s[3] for s in shares]))

groups = ['USA', 'CHN', 'JPN', 'DEU', 'GBR', 'KOR', 'VNM', 'IND']
cells = [[name_of(c), f"{at('SP.POP.TOTL', c, 2024) / 1e6:,.1f}", f"{at('NY.GDP.PCAP.CD', c, 2024):,.0f}",
          f"{at('SP.DYN.LE00.IN', c, 2024):.1f}", f"{at('SP.DYN.TFRT.IN', c, 2024):.2f}",
          f"{at('EN.GHG.CO2.PC.CE.AR5', c, 2024):.1f}"] for c in groups]
save('country-table', *WB, year=2024,
     headers=['나라', '인구(백만)', '1인당 GDP($)', '기대수명(세)', '합계출산율', '1인당 CO₂(톤)'], cells=cells)


def korea(indicator, year):
    return next(r['value'] for r in load(f'kor_{indicator}.json')[1] if r['date'] == str(year))


ages = [a[:2].lstrip('0') + '~' + a[2:].lstrip('0') + '세' if a[0].isdigit() and a != '80UP' else '80세 이상' for a in AGES]
ages[0] = '0~4세'
save('korea-population', *WB, year=2024, note='단위 만 명', ages=ages,
     male=[num(korea(f'SP.POP.{a}.MA.5Y', 2024) / 100 * korea('SP.POP.TOTL.MA.IN', 2024) / 1e4, 1) for a in AGES],
     female=[num(korea(f'SP.POP.{a}.FE.5Y', 2024) / 100 * korea('SP.POP.TOTL.FE.IN', 2024) / 1e4, 1) for a in AGES])

scores = {i: {r['countryiso3code']: r['value'] for r in load(f'wgi_{i}.json')[1]} for i in WGI}
save('governance', '세계은행 Worldwide Governance Indicators', 'https://www.worldbank.org/en/publication/worldwide-governance-indicators',
     'CC BY 4.0', year=2023, axes=list(WGI.values()), countries=['한국', '일본', '미국'],
     scores=[nums([scores[i][c] for i in WGI], 1) for c in ('KOR', 'JPN', 'USA')])

# ---- 전력 ------------------------------------------------------------------------------------------------
KINDS = {'Coal': '석탄', 'Gas': '가스', 'Oil': '석유', 'Nuclear': '원자력', 'Hydropower': '수력', 'Solar': '태양광',
         'Wind': '풍력', 'Bioenergy': '바이오'}
power = table('elec.csv')
korea_rows = sorted((r for r in power if r['Entity'] == 'South Korea' and int(r['Year']) >= 1990), key=lambda r: int(r['Year']))
save('electricity-korea', *OWID, note='발전량, 단위 TWh', years=[int(r['Year']) for r in korea_rows],
     kinds=list(KINDS.values()), amounts=[[num(r[k] or 0) for r in korea_rows] for k in KINDS])
NATIONS = {'South Korea': '한국', 'Japan': '일본', 'Germany': '독일', 'France': '프랑스', 'United Kingdom': '영국',
           'Canada': '캐나다', 'Brazil': '브라질'}
latest = {n: next(r for r in power if r['Entity'] == n and r['Year'] == '2024') for n in NATIONS}
save('electricity-nations', *OWID, year=2024, note='발전량, 단위 TWh', countries=list(NATIONS.values()),
     kinds=list(KINDS.values()), amounts=[[num(latest[n][k] or 0) for n in NATIONS] for k in KINDS])

# ---- 날씨 ------------------------------------------------------------------------------------------------
seoul = load('seoul25.json')
daily, hourly = seoul['daily'], seoul['hourly']
save('seoul-daily', *METEO, place='서울', note='기온 °C, 강수량 mm', dates=daily['time'],
     mean=nums(daily['temperature_2m_mean'], 1), high=nums(daily['temperature_2m_max'], 1),
     low=nums(daily['temperature_2m_min'], 1), rain=nums(daily['precipitation_sum'], 1))
temperature = np.array(hourly['temperature_2m'], float).reshape(365, 24)
humidity = np.array(hourly['relative_humidity_2m'], float).reshape(365, 24)
month = np.array([int(d[5:7]) for d in daily['time']])
save('seoul-hourly', *METEO, place='서울', year=2025, note='temperature·humidity 는 월(행) × 시각(열)의 평균, days 는 날(행) × 시각(열)의 기온',
     temperature=[nums(temperature[month == m].mean(0), 1) for m in range(1, 13)],
     humidity=[nums(humidity[month == m].mean(0), 1) for m in range(1, 13)],
     days=[nums(row, 1) for row in temperature])
speed, direction = np.array(hourly['wind_speed_10m'], float), np.array(hourly['wind_direction_10m'], float)
bins = [(0, 2, '2 m/s 미만'), (2, 4, '2~4 m/s'), (4, 99, '4 m/s 이상')]
slot = ((direction + 11.25) // 22.5).astype(int) % 16
save('seoul-wind', *METEO, place='서울', year=2025, note='바람이 불어온 방향별 시간 수',
     directions='북 북북동 북동 동북동 동 동남동 남동 남남동 남 남남서 남서 서남서 서 서북서 북서 북북서'.split(),
     speeds=[b[2] for b in bins],
     hours=[[int(((slot == s) & (speed >= lo) & (speed < hi)).sum()) for s in range(16)] for lo, hi, _ in bins])
long = load('seouldaily.json')['daily']
days = [datetime.date.fromisoformat(d) for d in long['time']]
mean, rain = np.array(long['temperature_2m_mean'], float), np.array(long['precipitation_sum'], float)
ys, ms = np.array([d.year for d in days]), np.array([d.month for d in days])
span = range(1996, 2026)
save('seoul-climate', *METEO, place='서울', note='monthlyRain 은 해(행) × 달(열)의 강수량 합(mm), monthlyMean·monthlySpread 는 30년 월평균 기온과 표준편차(°C)',
     years=list(span), yearlyMean=[num(mean[ys == y].mean()) for y in span],
     monthlyRain=[[num(rain[(ys == y) & (ms == m)].sum(), 0) for m in range(1, 13)] for y in span],
     monthlyMean=[num(mean[ms == m].mean(), 1) for m in range(1, 13)],
     monthlySpread=[num(np.std([mean[(ys == y) & (ms == m)].mean() for y in span], ddof=1)) for m in range(1, 13)],
     august=nums(mean[ms == 8], 1))


def vector(speed, direction):
    # 기상 풍향은 불어오는 쪽이다 — 화살표는 가는 쪽
    angle = math.radians(direction)
    return -speed * math.sin(angle), -speed * math.cos(angle)


grid = load('hinnamnor.json')
moment = grid[0]['hourly']['time'].index('2022-09-06T00:00')
flow = [vector(g['hourly']['wind_speed_10m'][moment], g['hourly']['wind_direction_10m'][moment]) for g in grid]
save('typhoon-wind', *METEO, title='태풍 힌남노', time='2022-09-06 00:00', note='격자 위경도의 10 m 바람(m/s)과 해면기압(hPa). pressure 는 위도(행) × 경도(열)',
     longitude=[p[1] for p in WIND_GRID], latitude=[p[0] for p in WIND_GRID], u=nums([f[0] for f in flow]), v=nums([f[1] for f in flow]),
     gridLongitude=[121 + j * 1.25 for j in range(11)], gridLatitude=[30 + i * 1.25 for i in range(9)],
     pressure=[nums([grid[i * 11 + j]['hourly']['pressure_msl'][moment] for j in range(11)], 1) for i in range(9)])
HEIGHT = {850: 1.5, 700: 3.0, 500: 5.6, 300: 9.2}
cone = {k: [] for k in ('longitude', 'latitude', 'height', 'u', 'v')}
for (lat, lon), g in zip(LEVEL_GRID, load('levels.json')):
    for p, h in HEIGHT.items():
        u, v = vector(g['hourly'][f'wind_speed_{p}hPa'][21], g['hourly'][f'wind_direction_{p}hPa'][21])
        for key, value in zip(cone, (lon, lat, h, num(u), num(v))):
            cone[key].append(value)
save('typhoon-levels', 'Open-Meteo (과거 예보 자료)', 'https://open-meteo.com', 'CC BY 4.0', title='태풍 카눈', time='2023-08-09 21:00',
     note='기압면(850·700·500·300 hPa)의 바람 m/s, height 는 표준대기의 대략적인 고도(km)', **cone)
track = [r for r in table('ibtracs.csv') if r['SEASON'] == '2023' and r['NAME'] == 'KHANUN' and r['ISO_TIME'][11:16] in ('00:00', '06:00', '12:00', '18:00')]
winds = [r['TOKYO_WIND'].strip() or r['WMO_WIND'].strip() for r in track]
track = [(r, w) for r, w in zip(track, winds) if w]
save('typhoon-track', 'NOAA IBTrACS v04r01', 'https://www.ncei.noaa.gov/products/international-best-track-archive', '퍼블릭 도메인',
     title='태풍 카눈', season=2023, note='6시간 간격(UTC), wind 는 최대 풍속(m/s)', times=[r['ISO_TIME'][:16] for r, _ in track],
     longitude=[num(r['LON']) for r, _ in track], latitude=[num(r['LAT']) for r, _ in track],
     wind=[num(float(w) * 0.514444, 1) for _, w in track])

# ---- 시세 ------------------------------------------------------------------------------------------------
candles = load('btc.json')
save('bitcoin', 'Binance 공개 시세 (BTC/USDT 일봉)', 'https://data.binance.vision', '공개 시세 자료', note='가격 달러, 거래량 BTC. ethereum 은 같은 날의 ETH/USDT 종가',
     dates=[datetime.datetime.fromtimestamp(c[0] / 1000, datetime.timezone.utc).date().isoformat() for c in candles],
     **{key: nums([c[i] for c in candles], 0) for i, key in ((1, 'open'), (2, 'high'), (3, 'low'), (4, 'close'), (5, 'volume'))},
     ethereum=nums([c[4] for c in load('eth.json')], 0))
minutes = load('btcmin.json')
save('bitcoin-minutes', 'Binance 공개 시세 (BTC/USDT 1분봉)', 'https://data.binance.vision', '공개 시세 자료',
     note='2025-12-30 18:00 ~ 2025-12-31 05:59 (UTC), 가격 달러, 거래량 BTC',
     dates=[datetime.datetime.fromtimestamp(c[0] / 1000, datetime.timezone.utc).strftime('%Y-%m-%d %H:%M') for c in minutes],
     **{key: nums([c[i] for c in minutes], 1) for i, key in ((1, 'open'), (2, 'high'), (3, 'low'), (4, 'close'))},
     volume=nums([c[5] for c in minutes], 2))
rates = load('krw.json')['rates']
save('usd-krw', '유럽중앙은행 기준환율 (Frankfurter API)', 'https://frankfurter.dev', '공개 자료', note='1달러의 원화 값',
     dates=list(rates), rates=[num(r['KRW']) for r in rates.values()])

# ---- 지진 ------------------------------------------------------------------------------------------------
quakes = [q for q in table('quakes5.csv') if q['type'] == 'earthquake']
big = [q for q in quakes if float(q['mag']) >= 7.5]
save('earthquakes', *QUAKE, note='2016~2025년 규모 5.0 이상', longitude=nums([q['longitude'] for q in quakes], 1),
     latitude=nums([q['latitude'] for q in quakes], 1), magnitude=nums([q['mag'] for q in quakes], 1))
save('earthquakes-major', *QUAKE, note='2016~2025년 규모 7.5 이상', dates=[q['time'][:10] for q in big], places=[q['place'] for q in big],
     longitude=nums([q['longitude'] for q in big]), latitude=nums([q['latitude'] for q in big]), magnitude=nums([q['mag'] for q in big], 1))
near = [q for q in table('quakesjp.csv') if q['type'] == 'earthquake' and float(q['mag']) >= 4.7]
save('earthquakes-japan', *QUAKE, note='2016~2025년 일본 부근 규모 4.7 이상, depth 는 깊이(km)', longitude=nums([q['longitude'] for q in near]),
     latitude=nums([q['latitude'] for q in near]), depth=nums([q['depth'] for q in near], 0), magnitude=nums([q['mag'] for q in near], 1))

# ---- 통계 견본 --------------------------------------------------------------------------------------------
birds = [b for b in load('penguins.json') if b['Body Mass (g)'] and b['Flipper Length (mm)'] and b['Beak Length (mm)']]
kinds = {'Adelie': '아델리', 'Chinstrap': '턱끈', 'Gentoo': '젠투'}
pick = lambda key: [nums([b[key] for b in birds if b['Species'] == s], 1) for s in kinds]
save('penguins', 'Palmer Penguins (Horst, Hill, Gorman)', 'https://allisonhorst.github.io/palmerpenguins/', 'CC0', species=list(kinds.values()),
     bodyMass=pick('Body Mass (g)'), flipperLength=pick('Flipper Length (mm)'), beakLength=pick('Beak Length (mm)'), beakDepth=pick('Beak Depth (mm)'))
iris = table('iris.csv')
save('iris', 'Iris (R. A. Fisher, 1936)', 'https://archive.ics.uci.edu/dataset/53/iris', 'CC BY 4.0', labels=['꽃받침 길이', '꽃받침 너비', '꽃잎 길이', '꽃잎 너비'],
     dimensions=[nums([r[k] for r in iris], 1) for k in ('sepal_length', 'sepal_width', 'petal_length', 'petal_width')])
cars = [c for c in load('cars.json') if None not in c.values() and c['Origin'] == 'Japan']
save('cars', 'Auto MPG (UCI, vega-datasets)', 'https://archive.ics.uci.edu/dataset/9/auto+mpg', 'CC BY 4.0', note='1970~82년 일본 차',
     labels=['연비(mpg)', '기통', '배기량', '마력', '무게(lb)', '0-60mph(초)'],
     dimensions=[nums([c[k] for c in cars], 1) for k in ('Miles_per_Gallon', 'Cylinders', 'Displacement', 'Horsepower', 'Weight_in_lbs', 'Acceleration')])
ship = table('titanic.csv')
codes = {'pclass': {'1': 0, '2': 1, '3': 2}, 'sex': {'female': 0, 'male': 1}, 'survived': {'1': 0, '0': 1}}
save('titanic', 'Titanic 승객 명단 (seaborn-data)', 'https://github.com/mwaskom/seaborn-data', '공개 자료',
     labels=['객실 등급', '성별', '생존'], categories=[['1등실', '2등실', '3등실'], ['여성', '남성'], ['생존', '사망']],
     dimensions=[[codes[k][r[k]] for r in ship] for k in codes])
geyser = table('geyser.csv')
save('old-faithful', '올드 페이스풀 간헐천 (Azzalini, Bowman 1990)', 'https://github.com/mwaskom/seaborn-data', '공개 자료', note='분출 시간과 다음 분출까지 기다린 시간(분)',
     duration=nums([g['duration'] for g in geyser], 3), waiting=nums([g['waiting'] for g in geyser], 0))
people = load('miserables.json')
index = {n.get('index', i): i for i, n in enumerate(people['nodes'])}
save('miserables', '레 미제라블 등장인물 (D. E. Knuth, The Stanford GraphBase)', 'https://github.com/vega/vega-datasets', '공개 자료', note='같은 장에 함께 나온 인물끼리 잇는다',
     names=[n['name'] for n in people['nodes']], sources=[index[l['source']] for l in people['links']], targets=[index[l['target']] for l in people['links']])
stage = {'본선': None, '32강': 'Round of 32', '16강': 'Round of 16', '8강': 'Quarter-final', '4강': 'Semi-final', '결승': 'Final'}
matches = load('wc2026.json')['matches']
group = {m[s] for m in matches if m.get('group') for s in ('team1', 'team2')}
save('world-cup-2026', 'openfootball/worldcup.json', 'https://github.com/openfootball/worldcup.json', 'CC0', note='단계마다 남은 나라 수',
     stages=list(stage), teams=[len(group) if r is None else len({m[s] for m in matches if m['round'] == r for s in ('team1', 'team2')}) for r in stage.values()])
ohms = []
for line in (RAW / 'slot.s1p').read_text().splitlines():
    if line and line[0] not in '!#':
        frequency, real, imaginary = map(float, line.split())
        z = (1 + complex(real, imaginary)) / (1 - complex(real, imaginary))
        ohms.append((num(frequency, 2), num(z.real, 4), num(z.imag, 4)))
ohms = ohms[::3]
save('ring-slot', 'scikit-rf 의 링 슬롯 측정값', 'https://github.com/scikit-rf/scikit-rf', 'BSD 3-Clause', note='50 Ω 으로 정규화한 임피던스', frequency=[o[0] for o in ohms],
     resistance=[o[1] for o in ohms], reactance=[o[2] for o in ohms])

# ---- 글·역사·생물 -------------------------------------------------------------------------------------------
law = (RAW / 'const.txt').read_text(encoding='utf-8')
words = '법률 대통령 국회 국민 국가 국무총리 국무위원 헌법 권리 의무 자유 선거 재판 법관 헌법재판소 대법원 감사원 정부 임기 의원 의결 정당 탄핵 예산 조약 안전 평화 민주 교육 근로자 경제 법원 군사 공무원 지방자치단체 노력 보호 보장 비상 국토 문화 환경 가족 양심 학문 예술 평등 행복'.split()
count = {}
rest = law
for w in sorted(words, key=len, reverse=True):   # 긴 낱말부터 세고 지워 「국민」이 다른 낱말 안에서 또 세지지 않게
    count[w] = rest.count(w)
    rest = rest.replace(w, ' ')
words = sorted((w for w in words if count[w] > 1), key=lambda w: -count[w])
save('constitution', '대한민국헌법 제10호 (위키문헌)', 'https://ko.wikisource.org/wiki/대한민국헌법_(제10호)', '저작권 없음(법령)', note='낱말이 나온 횟수',
     words=words, counts=[count[w] for w in words])
kings = '''태조 1392 1398;정종 1398 1400;태종 1400 1418;세종 1418 1450;문종 1450 1452;단종 1452 1455;세조 1455 1468;예종 1468 1469;성종 1469 1494;
연산군 1494 1506;중종 1506 1544;인종 1544 1545;명종 1545 1567;선조 1567 1608;광해군 1608 1623;인조 1623 1649;효종 1649 1659;현종 1659 1674;숙종 1674 1720;
경종 1720 1724;영조 1724 1776;정조 1776 1800;순조 1800 1834;헌종 1834 1849;철종 1849 1863;고종 1863 1907;순종 1907 1910'''.replace('\n', '').split(';')
kings = [k.split() for k in kings]
save('joseon-kings', '조선왕조 국왕의 재위 연대', 'https://sillok.history.go.kr', '사실 자료', names=[k[0] for k in kings],
     starts=[int(k[1]) for k in kings], ends=[int(k[2]) for k in kings])
FAMILY = {'Canidae': '개과', 'Felidae': '고양이과', 'Ursidae': '곰과', 'Hyaenidae': '하이에나과', 'Otariidae': '물개과', 'Mephitidae': '스컹크과', 'Ailuridae': '레서판다과'}
def carnivora(name, note, limit):
    labels, parents = ['식육목'], [-1]
    for scientific, _, genera in load('carnivora.json'):
        family = scientific.split()[0]
        if family in FAMILY:
            parent = len(labels)
            labels.append(FAMILY[family]); parents.append(0)
            for genus, size in sorted(genera, key=lambda g: -(g[1] or 0))[:limit]:
                labels.append(genus); parents.append(parent)
    save(name, 'GBIF Backbone Taxonomy', 'https://www.gbif.org/species/732', 'CC BY 4.0', note=note, labels=labels, parents=parents)


carnivora('carnivora', '과마다 하위 분류가 많은 속 다섯(화석 속 포함)', 5)
carnivora('carnivora-small', '과마다 하위 분류가 많은 속 하나(화석 속 포함)', 1)

# ---- 지형·지도·그림 ------------------------------------------------------------------------------------------
def terrain(name):
    box = TERRAIN[name]
    x0, y0, x1, y1 = tile_range(*box)
    zoom = box[4]
    sheet = np.vstack([np.hstack([np.asarray(Image.open(RAW / f'tile_{name}_{zoom}_{x}_{y}.png').convert('RGB'), float) for x in range(x0, x1 + 1)]) for y in range(y0, y1 + 1)])
    height = sheet[..., 0] * 256 + sheet[..., 1] + sheet[..., 2] / 256 - 32768
    n = 2 ** zoom * 256
    def sample(lat, lon):
        px = (lon + 180) / 360 * n - x0 * 256
        py = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n - y0 * 256
        return height[int(py) - 1:int(py) + 2, int(px) - 1:int(px) + 2].mean()
    return sample


TILES = ('AWS Terrain Tiles (SRTM 등)', 'https://registry.opendata.aws/terrain-tiles/', '출처 표시')
height = terrain('jeju')
lats, lons = [33.29 + i * 0.004 for i in range(37)], [126.44 + j * 0.005 for j in range(37)]
save('hallasan', *TILES, note='한라산 일대의 해발 고도(m), 위도(행) × 경도(열)', longitude=nums(lons, 4), latitude=nums(lats, 4),
     elevation=[[num(max(0, height(lat, lon)), 0) for lon in lons] for lat in lats])
height = terrain('ulleung')
lats, lons = [37.455 + i * 0.003 for i in range(34)], [130.785 + j * 0.0038 for j in range(38)]
land = np.array([[height(lat, lon) for lon in lons] for lat in lats])
number, vx, vy, vz, faces = {}, [], [], [], []
def vertex(i, j):
    if (i, j) not in number:
        number[i, j] = len(vx)
        vx.append(num(lons[j], 4)); vy.append(num(lats[i], 4)); vz.append(num(max(0, land[i, j]), 0))
    return number[i, j]
for i in range(len(lats) - 1):
    for j in range(len(lons) - 1):
        a, b, c, d = (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)
        for three in ((a, b, c), (a, c, d)):
            if max(land[p] for p in three) > 3:   # 바다뿐인 삼각형은 뺀다 — 섬 모양만 남는다
                faces.append([vertex(*p) for p in three])
save('ulleungdo', *TILES, note='울릉도 지형의 꼭짓점과 삼각형(faceI·J·K 는 꼭짓점 번호)', longitude=vx, latitude=vy, elevation=vz,
     faceI=[f[0] for f in faces], faceJ=[f[1] for f in faces], faceK=[f[2] for f in faces])


def rounded(node, digits):
    return [rounded(c, digits) for c in node] if isinstance(node[0], list) else [round(c, digits) for c in node[:2]]


def thin(ring, step):
    # 거의 붙은 점을 걷는다
    kept = [ring[0]]
    for p in ring[1:-1]:
        if math.dist(p, kept[-1]) >= step:
            kept.append(p)
    return kept + [ring[-1]]


def simple(geometry, step, least):
    polygons = [geometry['coordinates']] if geometry['type'] == 'Polygon' else geometry['coordinates']
    result = [[thin(p[0], step)] for p in polygons]
    result = [p for p in result if len(p[0]) >= 4]
    result = [p for p in result if np.ptp([q[0] for q in p[0]]) * np.ptp([q[1] for q in p[0]]) >= least]
    return result


EARTH = ('Natural Earth', 'https://www.naturalearthdata.com', '퍼블릭 도메인')
shapes, names, lives = [], [], []
for f in world['features']:
    if f['properties']['ADM0_A3'] == 'ATA':
        continue
    name = SHORT.get(f['properties']['NAME_KO'], f['properties']['NAME_KO'])
    shapes.append({'type': 'Feature', 'properties': {'name': name}, 'geometry': {'type': f['geometry']['type'], 'coordinates': rounded(f['geometry']['coordinates'], 1)}})
    life = at('SP.DYN.LE00.IN', f['properties']['ISO_A3_EH'], 2024)
    if life:
        names.append(name); lives.append(num(life, 1))
save('world-map', EARTH[0] + ' · 세계은행', EARTH[1], '퍼블릭 도메인 · CC BY 4.0', year=2024, names=names, lifeExpectancy=lives,
     map={'type': 'FeatureCollection', 'features': shapes})
PROVINCE = {'KR-42': '강원', 'KR-45': '전북', 'KR-41': '경기', 'KR-44': '충남', 'KR-43': '충북', 'KR-46': '전남', 'KR-47': '경북', 'KR-48': '경남', 'KR-49': '제주',
            'KR-11': '서울', 'KR-26': '부산', 'KR-27': '대구', 'KR-28': '인천', 'KR-29': '광주', 'KR-30': '대전', 'KR-31': '울산', 'KR-50': '세종'}
warmth = {c: np.mean(r['daily']['temperature_2m_mean']) for c, r in zip(CITIES, load('provinces.json'))}
shapes, paths, codes = [], [], []
for f in load('prov.geojson')['features']:
    code = f['properties'].get('iso_3166_2')
    if code in PROVINCE:
        parts = simple(f['geometry'], 0.01, 0.0009)
        if code == 'KR-49':
            jeju = parts[0][0]
        codes.append(code)
        shapes.append({'type': 'Feature', 'properties': {'name': PROVINCE[code]}, 'geometry': {'type': 'MultiPolygon', 'coordinates': rounded(parts, 3)}})
        paths.append((code, parts))
save('korea-map', EARTH[0] + ' · ' + METEO[0], EARTH[1], '퍼블릭 도메인 · CC BY 4.0', year=2025, note='도청·시청 소재지의 연평균 기온(°C)',
     names=[PROVINCE[c] for c in codes], temperature=[num(warmth[c], 1) for c in codes], map={'type': 'FeatureCollection', 'features': shapes})
save('jeju-outline', *EARTH, title='제주도 해안선', longitude=nums([p[0] for p in jeju], 4), latitude=nums([p[1] for p in jeju], 4))
fills = ['#4C78A8', '#72B7B2', '#54A24B', '#EECA3B', '#F58518', '#E45756', '#B279A2', '#9D755D']
svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 500 600">']
for n, (code, parts) in enumerate(paths):
    d = ''.join('M' + 'L'.join(f'{(x - 125.6) * 121:.1f} {(38.75 - y) * 107:.1f}' for x, y in p[0]) + 'Z' for p in parts if min(x for x, _ in p[0]) > 125.6 and max(x for x, _ in p[0]) < 129.7)
    svg.append(f'<path d="{d}" fill="{fills[n % 8]}" stroke="#FFFFFF" stroke-width="1"/>')
save('korea-svg', *EARTH, title='대한민국 시도', svg=''.join(svg) + '</svg>')
photo = Image.open(RAW / 'marble.jpg').convert('RGB').resize((165, 165), Image.LANCZOS)
pixel = np.asarray(photo)
save('blue-marble', 'NASA, 아폴로 17호가 찍은 지구 (1972-12-07)', 'https://commons.wikimedia.org/wiki/File:The_Earth_seen_from_Apollo_17.jpg', '퍼블릭 도메인',
     note='한 줄이 가로 한 줄, 여섯 글자가 한 점(RRGGBB)', rows=[''.join('%02X%02X%02X' % tuple(p) for p in row) for row in pixel.tolist()])

# ---- JSON 만으로 그리는 그림 ---------------------------------------------------------------------------------
def write_figure(name, origin, key, figure):
    body = {'source': dict(zip(('name', 'url', 'license'), origin)), key: figure}
    text = json.dumps(body, ensure_ascii=False, indent=2)
    text = re.sub(r'\[\s+([^\[\]{}]*?)\s+\]', lambda m: '[' + re.sub(r'\s*\n\s*', ' ', m.group(1)) + ']', text)   # 숫자 목록은 한 줄로
    (OUT / f'{name}.json').write_text(text + '\n', encoding='utf-8', newline='\n')


people = nums([at('SP.POP.TOTL', 'KOR', y) / 1e6 for y in years], 1)
write_figure('figure-css', WB, 'figure', {
    'data': [{'type': 'area', 'name': '인구(백만 명)', 'x': years, 'y': people, 'fillcolor': '#8E6C8A', 'line': {'color': '#5B3F57'}}],
    'layout': {'title': {'text': '한국의 인구', 'subtext': '1960~2024년'}, 'showlegend': False,
               'xaxis': {'title': '연도'}, 'yaxis': {'title': '백만 명'},
               'css': '.title { color: #5B3F57; font-size: 24px; font-weight: bold } .subtitle { color: #A07C9B; font-size: 13px } '
                      '.paper { background-color: #FBF7F4 } .plot { background-color: #F3EAF1 } '
                      '.axis-title { color: #5B3F57; font-weight: bold } .axis-label { color: #7A5C76; font-size: 11px }'}})
colors = {'KOR': '#1F77B4', 'JPN': '#FF7F0E', 'USA': '#2CA02C'}
write_figure('figure-plotly', WB, 'figure', {
    'data': [{'type': 'scatter', 'mode': 'lines', 'name': name_of(c), 'x': years, 'y': nums([at('SP.DYN.LE00.IN', c, y) for y in years], 1),
              'line': {'color': colors[c], 'width': 2}} for c in colors],
    'layout': {'title': '세 나라의 기대수명', 'showlegend': True, 'xaxis': {'title': '연도', 'range': [1960, 2024]}, 'yaxis': {'title': '세'}}})
write_figure('figure-echarts', METEO, 'option', {
    'title': {'text': '서울의 기온과 강수량', 'subtext': '1996~2025년 월평균'}, 'legend': {}, 'tooltip': {'trigger': 'axis'},
    'xAxis': {'type': 'category', 'data': [f'{m}월' for m in range(1, 13)]},
    'yAxis': [{'type': 'value', 'name': 'mm'}, {'type': 'value', 'name': '°C'}],
    'series': [{'type': 'bar', 'name': '강수량', 'data': [num(np.mean([rain[(ys == y) & (ms == m)].sum() for y in span]), 0) for m in range(1, 13)]},
               {'type': 'line', 'name': '기온', 'yAxisIndex': 1, 'smooth': True, 'data': [num(mean[ms == m].mean(), 1) for m in range(1, 13)]}]})
write_figure('million-points', ('차트 탐색기가 만든 견본', '', '실제 자료 아님'), 'note', '자료를 받지 않는다. 점 100만 개는 차트를 그리는 코드가 만든다.')
write_figure('graph-gl', ('차트 라이브러리가 만든 견본', '', '실제 자료 아님'), 'note', '이 차트만 자료를 받지 않는다. 노드와 선은 라이브러리가 안에서 만든다.')

# 태풍 경로를 얹을 동아시아 지도 — 나라 모양과 경로를 한 파일에
asia = [s for s in json.loads((OUT / 'world-map.json').read_text(encoding='utf-8'))['map']['features']
        if s['properties']['name'] in ('한국', '북한', '일본', '대만', '필리핀')]
storm = json.loads((OUT / 'typhoon-track.json').read_text(encoding='utf-8'))
save('typhoon-map', 'NOAA IBTrACS v04r01 · Natural Earth', 'https://www.ncei.noaa.gov/products/international-best-track-archive', '퍼블릭 도메인', title='태풍 카눈',
     longitude=storm['longitude'], latitude=storm['latitude'], wind=storm['wind'], map={'type': 'FeatureCollection', 'features': asia})
print([s['properties']['name'] for s in asia])

total = sum(f.stat().st_size for f in OUT.glob('*.json'))
print(len(list(OUT.glob('*.json'))), '개', total // 1024, 'KB')
