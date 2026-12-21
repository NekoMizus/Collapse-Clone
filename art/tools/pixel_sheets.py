"""Render indexed pixel grids and Godot animation resources."""
from pathlib import Path
import struct
import zlib

ASSETS = Path(__file__).resolve().parents[2] / 'assets'
INK = '000001'
SKIN = 'f89850'
WHITE = 'fffefd'


def grid(source, width=16):
    rows = source.strip().splitlines()
    assert all(len(row) <= width for row in rows), [r for r in rows if len(r) > width]
    return [row.ljust(width, '.') for row in rows]


def chunk(key, data):
    return struct.pack('>I', len(data)) + key + data + struct.pack('>I', zlib.crc32(key + data))


def write(path, rows, accent=WHITE, *, ink=INK, shade=SKIN):
    w, h = len(rows[0]), len(rows)
    assert w % 4 == h % 16 == 0, (path,w,h)
    raw = bytearray()
    for row in rows:
        assert len(row) == w
        raw.append(0)
        for i in range(0, w, 4):
            raw.append(sum('.#ow'.index(row[i+j]) << (6-j*2) for j in range(4)))
    palette = bytes.fromhex('000000' + ink + shade + accent)
    path.write_bytes(b'\x89PNG\r\n\x1a\n' +
                     chunk(b'IHDR', struct.pack('>II5B', w, h, 2, 3, 0, 0, 0)) +
                     chunk(b'PLTE', palette) + chunk(b'tRNS', b'\0') +
                     chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))


def join(*tiles):
    return [''.join(row) for row in zip(*tiles, strict=True)]


def mirror(rows):
    return [r[::-1] for r in rows]


def frames(path, sheet, size, animations, accent=WHITE):
    write(path.with_suffix('.png'), sheet, accent)
    src = f'res://assets/{path.relative_to(ASSETS)}.png'
    parts = ['[gd_resource type="SpriteFrames" format=3]',
             f'[ext_resource type="Texture2D" path="{src}" id="sheet"]']
    clips = []
    for y, (direction, cycle) in enumerate(animations.items()):
        for x in range(len(sheet[0]) // size):
            parts.append(f'[sub_resource type="AtlasTexture" id="{direction}{x}"]\n'
                         'atlas = ExtResource("sheet")\n'
                         f'region = Rect2({x*size}, {y*size}, {size}, {size})')
        for action, speed, sequence in cycle:
            poses = ', '.join(f'{{"duration": {duration}, "texture": SubResource("{direction}{i}")}}'
                              for i, duration in sequence)
            clips.append(f'{{"frames": [{poses}], "loop": true, "name": &"{action}_{direction}", "speed": {speed}}}')
    parts.append('[resource]\nanimations = [\n' + ',\n'.join(clips) + '\n]')
    path.with_suffix('.tres').write_text('\n\n'.join(parts) + '\n')
