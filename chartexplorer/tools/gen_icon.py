"""Draws src/ChartExplorer.ico: a pie with one slice pulled out, each size on its own pixels.

python tools/gen_icon.py
"""
import struct
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw

TEAL = (22, 132, 140, 255)
WHITE = (255, 255, 255, 255)
PALE = (190, 232, 234, 255)
SIZES = (16, 20, 24, 32, 40, 48, 64, 128, 256)
FINE = 8


def draw(size):
    image = Image.new('RGBA', (size * FINE, size * FINE), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    small = size < 32
    full = size * FINE
    edge = 0 if small else round(0.09 * size) * FINE
    pen.rounded_rectangle((edge, edge, full - edge - 1, full - edge - 1), 0.19 * full, TEAL)

    # the pie, and the slice between twelve and three o'clock a little way out of it
    radius = full * (0.36 if small else 0.29)
    middle = full / 2
    shift = full * (0.07 if small else 0.055)
    pen.pieslice((middle - radius - shift / 2, middle - radius + shift / 2, middle + radius - shift / 2, middle + radius + shift / 2), 0, 270, WHITE)
    pen.pieslice((middle - radius + shift / 2, middle - radius - shift / 2, middle + radius + shift / 2, middle + radius - shift / 2), 270, 360, PALE)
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
    target = Path(__file__).resolve().parents[1] / 'src' / 'ChartExplorer.ico'
    target.write_bytes(head + b''.join(pictures))
    print(target, offset, 'bytes')
    draw(256).save(target.parents[1] / 'out' / 'appicon.png')


if __name__ == '__main__':
    main()
