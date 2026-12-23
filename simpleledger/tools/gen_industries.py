"""Makes src/engine/industries.txt of the National Tax Service's workbook of industry codes and expense rates.

The workbook comes each spring for the year before, on nts.go.kr as "0000년 귀속 기준(단순)경비율.xlsx". The names in the notice
itself ("소매 / 전자상거래업") are only in the notice, "0000년 귀속 경비율 고시.hwpx"; the codes and the rates of both must agree.

python -I tools/gen_industries.py <workbook.xlsx> <notice.hwpx>
Then RatesYear in src/engine/Ledger.Industries.pas is the new year.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree
import zipfile

SHEET = '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'


def workbook_rows(path):
    with zipfile.ZipFile(path) as book:
        shared = [''.join(part.text or '' for part in item.iter(SHEET + 't'))
                  for item in ElementTree.fromstring(book.read('xl/sharedStrings.xml'))]
        for row in ElementTree.fromstring(book.read('xl/worksheets/sheet1.xml')).iter(SHEET + 'row'):
            cells = {}
            for cell in row.iter(SHEET + 'c'):
                value = cell.find(SHEET + 'v')
                if value is not None:
                    column = re.match('[A-Z]+', cell.get('r')).group()
                    cells[column] = shared[int(value.text)] if cell.get('t') == 's' else value.text
            yield cells


def notice_rows(path):
    def kind(element):
        return element.tag.split('}')[1]

    with zipfile.ZipFile(path) as notice:
        for name in notice.namelist():
            if not re.match(r'Contents/section\d+\.xml', name):
                continue
            for row in ElementTree.fromstring(notice.read(name)).iter():
                if kind(row) == 'tr':
                    yield [''.join(''.join(text.itertext()) for text in cell.iter() if kind(text) == 't').strip()
                           for cell in row if kind(cell) == 'tc']


def tenths(rate):
    return round(float(rate or 0) * 10)


def main():
    names = {row[0]: row for row in notice_rows(sys.argv[2]) if row and re.fullmatch(r'\d{6}', row[0])}
    lines = []
    for cells in workbook_rows(sys.argv[1]):
        code = cells.get('B', '')
        if not re.fullmatch(r'\d{6}', code):
            continue
        rates = [tenths(cells.get(column)) for column in 'HIJ']
        notice = names.pop(code)
        assert rates == [tenths(rate) for rate in notice[2:5]], f'{code}: the rates differ'
        description = '\\n'.join(re.sub(r'[ \t]+', ' ', line).strip() for line in cells.get('G', '').strip().split('\n'))
        fields = [code, *map(str, rates), cells['C'], cells['E'], notice[1], cells['F'], description]
        fields = [re.sub(r'\s+', ' ', field).strip() for field in fields]
        lines.append('\t'.join(fields))
    assert lines and not names, f'only in the notice: {sorted(names)}'
    lines.sort()
    target = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'engine', 'industries.txt')
    with open(target, 'w', encoding='utf-8', newline='\n') as output:
        output.write('\n'.join(lines))
    print(len(lines), 'industries')


main()
