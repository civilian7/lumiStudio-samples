"""Draws src/SimpleLedger.ico: a ruled account book with a won sign on it, each size on its own pixels.

python tools/gen_icon.py
"""
import struct
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw

GREEN = (22, 128, 92, 255)
WHITE = (255, 255, 255, 255)
SIZES = (16, 20, 24, 32, 48, 64, 256)
FINE = 8


def draw(size):
    image = Image.new('RGBA', (size * FINE, size * FINE), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    small = size < 32

    def at(part):
        """a part of the side, on a whole pixel"""
        return round(part * size) * FINE

    def box(left, top, right, bottom, color, radius=0.0):
        pen.rounded_rectangle((left, top, right - 1, bottom - 1), radius * size * FINE, color)

    edge = 0 if small else at(0.09)
    box(edge, edge, size * FINE - edge, size * FINE - edge, GREEN, 0.19)

    # the book, and its spine cut out of it
    left, top, right, bottom = at(0.25), at(0.19), at(0.77), at(0.81)
    box(left, top, right, bottom, WHITE, 0.05)
    line = max(1, round(size * 0.045)) * FINE
    spine = left + max(2 if small else 1, round(size * 0.085)) * FINE
    pen.rectangle((spine, top, spine + line - 1, bottom - 1), GREEN)

    inner = spine + line
    margin = max(1, round(size * 0.055)) * FINE
    if small:
        # only the rules: nothing else is read at this size
        gap = (bottom - top) // FINE
        for part in (0.3, 0.62):
            y = top + round(gap * part) * FINE
            pen.rectangle((inner + margin, y, right - margin - 1, y + line - 1), GREEN)
    else:
        # a won sign over two rules
        x0, x1 = inner + margin, right - margin
        y0, y1 = top + round(size * 0.10) * FINE, top + round(size * 0.32) * FINE
        width = x1 - x0
        thick = round(size * 0.042 * FINE)
        points = [(x0 + thick / 2 + (width - thick) * p, y1 if low else y0)
                  for p, low in ((0, 0), (0.25, 1), (0.5, 0), (0.75, 1), (1, 0))]
        pen.line(points, GREEN, thick, joint='curve')
        middle = y0 + round((y1 - y0) * 0.45 / FINE) * FINE
        pen.rectangle((x0, middle, x1 - 1, middle + max(FINE, round(size * 0.03) * FINE) - 1), GREEN)
        for part in (0.41, 0.50):
            y = top + round(size * part) * FINE
            pen.rectangle((x0, y, x1 - 1, y + max(1, round(size * 0.035)) * FINE - 1), GREEN)
    return image.resize((size, size), Image.BOX)


def main():
    pictures = []
    for size in SIZES:
        data = BytesIO()
        draw(size).save(data, 'PNG')
        pictures.append(data.getvalue())
    offset = 6 + 16 * len(SIZES)
    head = struct.pack('<HHH', 0, 1, len(SIZES))
    for size, data in zip(SIZES, pictures):
        head += struct.pack('<BBBBHHII', size % 256, size % 256, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    target = Path(__file__).resolve().parents[1] / 'src' / 'SimpleLedger.ico'
    target.write_bytes(head + b''.join(pictures))
    print(target, offset, 'bytes')


if __name__ == '__main__':
    main()
