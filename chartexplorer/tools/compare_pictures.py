"""그려진 차트가 기준과 달라졌는지 본다. 자료와 맞는지는 verify_charts.py 가 보고, 이것은 무엇이 바뀌었는지만 말한다.

    ChartExplorer.exe --render=<폴더>
    python -X utf8 -I compare_pictures.py <폴더> [--accept[=DrawBar,DrawPie]]

기준은 tools/pictures.json 이다: 차트마다 SVG 의 지문과 요소의 개수. 같은 소스는 늘 같은 SVG 를 그린다.
--accept 는 지금 그림을 기준으로 삼는다(이름을 주면 그 차트만). 그때 그림도 out/pictures 에 남긴다 - 저장소에는
넣지 않는다. 그 그림이 있으면 화면 그림(PNG)도 견주고, 바뀐 차트마다 전, 후, 다른 자리를 나란히 놓은 그림을
out/changed 에 만든다.
글꼴이 다른 컴퓨터에서는 글자의 너비가 달라 모두 바뀐 것으로 나올 수 있다.
다른 탐색기는 환경 변수 CHART_EXPLORER 로 그 폴더를 준다. 바뀐 것이 있으면 종료 코드는 1 이다.
"""
import collections, hashlib, json, os, pathlib, re, shutil, sys
import numpy as np
from PIL import Image

HOME = pathlib.Path(os.environ.get('CHART_EXPLORER') or pathlib.Path(__file__).resolve().parent.parent)
BASE = HOME / 'tools' / 'pictures.json'
KEPT = HOME / 'out' / 'pictures'
CHANGED = HOME / 'out' / 'changed'
TAG = re.compile(rb'<([a-z]\w*)')


def routine(file):
    """001-DrawLinesGL.svg -> DrawLinesGL: 번호는 차트를 더하면 밀린다"""
    return file.stem.split('-', 1)[1]


def print_of(file):
    data = file.read_bytes()
    counts = collections.Counter(tag.decode() for tag in TAG.findall(data))
    return {'svg': hashlib.sha256(data).hexdigest()[:16], 'parts': dict(sorted(counts.items()))}


def pixels(file):
    return np.array(Image.open(file).convert('RGB'), int)


def beside(name, before, after):
    """전, 후, 다른 자리(붉은색)"""
    high, wide = (max(before.shape[k], after.shape[k]) for k in (0, 1))
    a, b = (np.full((high, wide, 3), 255) for _ in range(2))
    a[:before.shape[0], :before.shape[1]] = before
    b[:after.shape[0], :after.shape[1]] = after
    differs = (a != b).any(2)
    where = 200 + b // 5
    where[differs] = (220, 0, 0)
    CHANGED.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.hstack([a, b, where]).astype(np.uint8)).save(CHANGED / f'{name}.png')
    return int(differs.sum())


def compare(name, now, base, png):
    """바뀐 것을 적은 줄. 그대로면 None"""
    notes = []
    if now['svg'] != base['svg']:
        parts = [f'{tag} {base["parts"].get(tag, 0)}->{now["parts"].get(tag, 0)}' for tag in sorted(now['parts'].keys() | base['parts'].keys())
                 if now['parts'].get(tag, 0) != base['parts'].get(tag, 0)]
        notes.append('SVG: ' + (', '.join(parts) or '개수는 같고 자리, 색, 글자가 다름'))
    kept = KEPT / f'{name}.png'
    # 남긴 그림이 지금의 기준을 그린 것일 때만 견준다
    mark = kept.with_suffix('.txt')
    if kept.exists() and mark.exists() and mark.read_text() == base['svg']:
        if kept.read_bytes() != png.read_bytes():
            before, after = pixels(kept), pixels(png)
            if before.shape != after.shape or (before != after).any():
                notes.append(f'화면: {beside(name, before, after)} 화소')
    elif notes:
        notes.append('(전 그림이 없음)')
    return ' | '.join(notes) or None


def accept(names, files, now, base):
    KEPT.mkdir(parents=True, exist_ok=True)
    for name in names:
        base[name] = now[name]
        shutil.copyfile(files[name].with_suffix('.png'), KEPT / f'{name}.png')
        (KEPT / f'{name}.txt').write_text(now[name]['svg'])
    if names == list(files):
        base = {name: base[name] for name in files}      # 없어진 차트는 뺀다
    lines = ',\n'.join(f'  {json.dumps(name)}: {json.dumps(base[name])}' for name in sorted(base))
    BASE.write_text('{\n' + lines + '\n}\n', encoding='utf-8', newline='\n')
    print(f'기준으로 삼음: {len(names)}개')


def main():
    folder = pathlib.Path(next(a for a in sys.argv[1:] if not a.startswith('--')))
    files = {routine(f): f for f in sorted(folder.glob('*.svg'))}
    if not files:
        sys.exit(f'그림이 없음: {folder}')
    now = {name: print_of(f) for name, f in files.items()}
    base = json.loads(BASE.read_text(encoding='utf-8')) if BASE.exists() else {}
    for word in sys.argv[1:]:
        if word.startswith('--accept'):
            names = word.partition('=')[2].split(',') if '=' in word else list(files)
            if unknown := [n for n in names if n not in files]:
                sys.exit(f'그런 차트가 없음: {", ".join(unknown)}')
            return accept(names, files, now, base)
    for old in CHANGED.glob('Draw*.png'):
        old.unlink()
    found = [f'{name}: 기준에 없음' for name in files if name not in base]
    found += [f'{name}: 없어짐' for name in base if name not in files]
    for name in files:
        if name in base and (note := compare(name, now[name], base[name], files[name].with_suffix('.png'))):
            found.append(f'{name}: {note}')
    print(*found, sep='\n', end='\n' if found else '')
    print(f'차트 {len(files)}개 가운데 바뀐 것 {len(found)}개' + (f', 전후 그림은 {CHANGED}' if CHANGED.exists() and any(CHANGED.iterdir()) else ''))
    sys.exit(1 if found else 0)


if __name__ == '__main__':
    main()
