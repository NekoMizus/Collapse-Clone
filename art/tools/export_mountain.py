"""Hand-drawn 2-bit sheets for White Wolf Mountain. Run with Python 3."""
from pathlib import Path
import struct
import zlib

ASSETS = Path(__file__).resolve().parents[2] / 'assets'
MOUNTAIN = ASSETS / 'overworld/whitewolf'
MOUNTAIN.mkdir(exist_ok=True)
INK = '000001'
SKIN = 'f89850'
WHITE = 'fffefd'


def grid(source, width=16):
    rows = source.strip().splitlines()
    assert all(len(row) <= width for row in rows), [r for r in rows if len(r) > width]
    return [row.ljust(width, '.') for row in rows]


def chunk(key, data):
    return struct.pack('>I', len(data)) + key + data + struct.pack('>I', zlib.crc32(key + data))


def write(path, rows, accent=WHITE):
    w, h = len(rows[0]), len(rows)
    assert w % 4 == h % 16 == 0, (path,w,h)
    raw = bytearray()
    for row in rows:
        assert len(row) == w
        raw.append(0)
        for i in range(0, w, 4):
            raw.append(sum('.#ow'.index(row[i+j]) << (6-j*2) for j in range(4)))
    palette = bytes.fromhex('000000' + INK + SKIN + accent)
    path.write_bytes(b'\x89PNG\r\n\x1a\n' +
                     chunk(b'IHDR', struct.pack('>II5B', w, h, 2, 3, 0, 0, 0)) +
                     chunk(b'PLTE', palette) + chunk(b'tRNS', b'\0') +
                     chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))


def join(*tiles):
    return [''.join(row) for row in zip(*tiles, strict=True)]


def mirror(rows):
    return [r[::-1] for r in rows]


front = grid("""
..#.........#
..##.......##
..#w##...##w#
..#wow###wow#
..#oowwwwwow#
..#wwwwwwwww#
.#ww#wwwww#ww#
.#www#www#www#
#wwww#www#wwww#
.##www###www##.#
.#wwwwo#owwww#w#
..##wwwwwww##ww#
...#w#www#w#ww#
...#ww###ww###
..#www#.#www#
..#####.#####
""")
back = grid("""
..#.........#
..##.......##
..#w##...##w#
..#www###www#
..#wwwwwwwww#
..#wwwwwwwww#
.#wwwwwwwwwww#
.#wwwwwwwwwww#
#wwwwwwwwwwwww#
.##wwwwwwwww##.#
.#ww#www#wwww#w#
..##w###www##ww#
...#wwww##wwwo#
...#ww#wwwwwoo#
..#www####ww##
..#####..####
""")
side = grid("""
.....#
....##.#.
...#w###.
..#wo#w#
..#owww#
.#wwwwww####
.#w#wwwwwwww#..#
###wwww#wwwww#w#
#wwwww#wwwwwwww#
.###o#wwwwwwwww#
...#wwwwww#ww#o#
...##ww###ww#o##
...#w#w#.#ww##
...#w#w#.#w#w#
..#ww#ww#ww#w#
..###########
""")

# A crouched, three-quarter stance with the tail held high.
battle = grid("""
....#...............#
....##.............##
....#w#...........#w#
....#ww##.......##ww#
....#woww#######wwow#
....#woowwwwwwwwwoow#
....#woowwwwwwwwwoow#
....#wwwwwwwwwwwwwww#
...#wwwwwwwwwwwwwwwww#.......#
...#www#wwwwwwwww#www#......##
..#wwwww##wwwww##wwwww#....#w#
..#wwww#ow#www#wo#wwww#...#ww#
.#wwwww#o#wwwww#o#wwwww#..#ww#
#wwwwww###wwwww###wwwwww##www#
.##wwwwwwww###wwwwwwww##wwwww#
..#wwwwwww#####wwwwwww#wwwwww#
.#wwwwwwwww###wwwwwwwww#wwwww#
#wwwwwwwwwww#wwwwwwwwwww#wwww#
.###wwwww#ww#ww#wwwww###wwww#
...#wwwwwow###wowwwww#wwwww#
..#ww#wwwww###wwwww#ww#www##
.#wwww##wwwwwwwww##wwww#ww#
..##www#wwwwwwwww#www##ww#
...#wwww#www#www#wwww#ww#
..#ww#www#ww#ww#wwww#ww#
...##wwwww##w##ww#www###
....#wwww#ww#www#wwww#
....#wwww##www###wwww#
...#wwwww#.###..#wwwww#
..#wwwwww#......#wwwwww#
..#ww#w#w#......#w#w#ww#
..########......########
""", 32)


def frames(path, sheet, size, animations):
    write(path.with_suffix('.png'), sheet)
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


for name in ['wolf', 'alpha']:
    face, rear, flank, pose = front.copy(), back.copy(), side.copy(), battle.copy()
    if name == 'alpha':
        face[4:7] = grid("""
..#oowooowoo#
..#wwwwowwww#
.#wo#wwwww#ow#
""")
        flank[4:6] = grid("""
..#ooww#
.#owwwow####
""")
        rear[9:11] = grid("""
.##oowwwwwoo##.#
.#wwooooowwww#w#
""")
        pose[4:10] = grid("""
....#woww#######wwow#
....#woowwwoooowwoow#
....#woowwoowooowoow#
....#wwwwoowwwoowwww#
...#wwoooooowooooooww#.......#
...#www#wwwoowwww#www#......##
""", 32)
        pose[20:23] = grid("""
..#wo#wwwww###wwwww#ow#www##
.#wwow##wwwwwwwww##woww#ww#
..##oow#wwwwwwwww#woo##ww#
""", 32)
    steps = grid("""
...#ww###w#ww#
..#www#.#ww###
..#####..###
...#w#www#w###
...#ww###ww#
....###.####
""")
    front_walk = join(face, face[:13]+steps[:3], face[:13]+steps[3:])
    rear_walk = join(rear, rear[:14]+steps[1:3], rear[:14]+steps[4:])
    left_walk = join(flank, flank[:12]+grid("""
..#w#w#..#ww#
.#ww#ww#.#ww#
.###.##.#ww#ww#
........#######
"""), flank[:12]+grid("""
...#ww#..#ww#
...#ww#.#ww#w#
..#www#.###.##
..#####
"""))
    right_walk = join(*(mirror([row[x:x+16] for row in left_walk]) for x in (0, 16, 32)))
    walk = [('idle', 1, [(0, 1)]), ('walk', 10, [(0, 1), (1, 1), (0, 1), (2, 1)])]
    frames(ASSETS/'overworld/monsters'/name, front_walk+rear_walk+left_walk+right_walk,
           16, dict.fromkeys(('down', 'up', 'left', 'right'), walk))
    blink = pose.copy()
    blink[11:14] = grid("""
..#wwwwwwwwwwwwwwwwwww#...#ww#
.#wwwww###wwwww###wwwww#..#ww#
#wwwwwwwwwwwwwwwwwwwwwww##www#
""", 32)
    low = ['.'*32] + pose[:26] + pose[27:]
    frames(ASSETS/'battlers'/name, join(pose, low, blink), 32, {
        'down': [('idle', 10, [(0, 6), (1, 7), (0, 5), (2, 1), (1, 6)])]})

write(MOUNTAIN/'sign.png', grid("""
................
......###.......
......#o#.......
.############...
.#oooooooowwo#..
.#ooooo#ooowo#..
.#wwww####ooo#..
.#ooooo#oooo#...
.###########....
......#o#.......
......#o#.......
......#o#.......
......#o#.......
.....##o##......
....#oo#oo#.....
....#######.....
"""))

icons = {
    'white_wolf_pelt': """
................
..##........##..
.#ww#......#ww#.
.#www######www#.
..#wwwwwwwwww#..
..#wwwoowwwww#..
...#wwwwwoow#...
...#wwwwwwww#...
...#wwowwwww#...
..#wwwwwwwoww#..
.#wwwowwwwwww#..
.#ww#wwww#wwww#.
..##.##ww#o#ww#.
......#ww#..##..
.......##.......
................
""",
    'frostfang': """
................
.......#####....
......#wwwww#...
.....#wwwoow#...
.....#woowww#...
.....#wwwww#....
.....#wwwww#....
.....#wwwow#....
....#wwwwo#.....
....#wwwo#......
...#wwwo#.......
..#wwoo#........
..#oo##.........
..###...........
................
................
""",
    'alphafang': """
.........#......
.....#..#o#..#..
....#o##ooo##o#.
....#oooowoooo#.
.....#oowowoo#..
.....########...
.....#wwwwow#...
.....#wwwwow#...
.....#wwwoo#....
....#wwwwow#....
....#wwwoo#.....
...#wwwo##......
..#wwoo#........
.#woo##.........
.####...........
................
""",
    'silver_whisker': """
................
.......######...
....###wwwwww#..
...#www######...
..#ww##.....##..
.#ww#...####ww#.
.#w#..##wwww##..
.#w#.#ww####....
.#w##ww#....###.
.#w#ww#..###ww#.
.#oww#.##ww###..
..#ow##ww##.....
..#ooow##.......
...#oo#.........
....##..........
................
""",
    'bandage': """
................
................
................
.....######.....
...##wwwwww##...
..#www####www#..
.#www#woo#wwww#.
.#wwww####wwww#.
.#w##wwwwww##w#.
.#www######www#.
.#wwwwwwwwwwww#.
..#www######ww#.
...##wwwwwwww#..
.....###wwwwww#.
........#######.
................
"""}
for key, source in icons.items():
    write(ASSETS/'items'/f'{key}.png', grid(source))

snow = ['w'*16]*16
drift = grid("""
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwowww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwooowwwwww
wwwwoowwwwwwwwww
wwowwwwwwwwwwwww
wwwwwwwwwwwwowww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
""")
tracks = grid("""
................
..........#.#...
.........#...#..
..........###...
..........o#o...
................
................
................
................
...#.#..........
..#...#.........
...###..........
...o#o..........
................
................
................
""")
lip = grid("""
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwowwwwwwwwwwww
wwwwwwwwwwwwwwoo
owwwwwwwwwwwoooo
oooowwwwwwoo####
###ooooowoo#oooo
oo#o##oo#o#ooooo
ooo#oo#o##oooooo
ooo#oo##o#oooo##
#ooo#o#oo#o###oo
o#oo#o#oo##ooooo
oo#o###oo#oooooo
oo##oo#o##oooooo
""")
stone = grid("""
oo#ooo#o#oooooo#
##oooo###oooo##o
oooooo#ooooo#ooo
ooooo##ooooo#ooo
oooo#o#oooo##ooo
##o#oo#ooo#o#ooo
oo#ooo#ooo#oo###
oo#ooo##o#ooo#oo
o#o#oo#o#oooo#oo
o#oo#o#o#ooo##oo
o#ooo##o#oo#oooo
o#oooo####oooooo
#wwwoo##o#ooooww
wwwwwwoowowwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
""")
stairs = grid("""
wwwwwwwwwwwwwwww
woooooooooooooow
################
oooooooooooooooo
wwwwwwwwwwwwwwww
oooooooooooowwww
################
oooooooooooooooo
wwwwwwwwwwwwwwww
owwwoooooooooooo
################
oooooooooooooooo
wwwwwwwwwwwwwwww
oooooooooooooowo
################
oooooooooooooooo
""")
rock = grid("""
................
................
................
......#####.....
....##wwwww#....
...#wwwwwwww#...
..#wwwwwwwww#...
..#wwowwwwoo#...
.#owoooo##oo#...
.#oo##o#ooooo#..
.#o#oo#oooooo#..
#o#ooo#oooo##...
#ooooo#oo##.....
.##ooo###.......
...###..........
................
""")
pine = grid("""
.......##.......
.......#w#......
......#ww#......
......#www#.....
.....#wwww#.....
.....#wwwww#....
....#wwwoww#....
....#wooooww#...
...#oo#ww#oo#...
...###wwwwo##...
....#wwwwww#....
...#wwwwwwww#...
...#wwwowwww#...
..#wwwooowwww#..
..#wwoo#oooww#..
.#ooo##ww#oooo#.
.####wwwww####..
...#wwwwwww#....
..#wwwwwwwww#...
..#wwwwwwwoww#..
.#wwwoowwooww#..
.#wwooowoowwww#.
#wwwooooooowww#.
#woooo##oooooww#
#ooo##oo##ooooo#
.###oooooo##ooo#
..#oo##o#ooo###.
..###.#o####....
......#o#.......
.....##oo#......
....#oo#oo#.....
....#######.....
""")
# A stone wolf over the den, with snow hanging from its fangs.
arch = grid("""
wwwwwwwww##wwwwwwwwwwwww
wwwwwwwww#w#wwwwwwwwwwww
wwwwwwwww#ww#wwwwwwwwwww
wwwwwwwww#www##wwwwwwwww
wwwowwwww#wwwww##wwwwwww
wwwwwwwww#wowwwww#######
owwwwwwww#woowwwwwwwwwww
ooowwwwww#woooowwwwwwwww
###ooooow#woooowwwwwwwww
oo#o##oo#owowwwwwwwwwwww
ooo#oo##o#wwwwwwwwwwwwww
ooo#oo#o#wwwwwwwwwwwwwww
#ooo#oo#wwwww##wwwwwwwww
o#oo#o#wwwwwwww##wwwwwww
oo#o##wwwwwwwww#o##wwwww
oo###wwwwwwwwww#wo#wwwww
oo##wwwwwwwwwwww##wwwwww
oo####wwwwwwwwwwwwwww###
oooo##wwwwwwwwwwwww#####
ooo##wwwwwwwwwwwwwwwo###
#o##wwwwwwwwwwwwwwwwwo##
o#wwwwwwwwwwwwwwwooooww#
oo####wwwwwwwwooo####ooo
oo#o##wwwwwooo##########
oo##wwwwwooo####www#####
oo#wwwwooo######owo#####
o#wwwoo##########w######
o#woo############w######
#ooo####################
wooo####################
wwowwoo#################
wwwwwowwwwwww###########
""", 24)
ice = grid("""
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwo
owwwwwwwwwwwwwwo
owwwwoowwwwwwooo
#wwow##owwwwwo##
oowow#oowowwoo#o
oowow#oowowo#ooo
#owow#oowo#o#ooo
o#wow#oo#o##oooo
o#wow#oo#o#oo###
oo#ow#oo#o###ooo
oo#ow#oo#o#ooooo
""")
slabs = grid("""
oo#o#ooo#o#oooo#
##oo#ooo###ooo#o
oooo#ooo##ooo#oo
oooo#oo#ooooo#oo
ooo#oo#oooo##ooo
###oo#oooo#oo###
oo###ooo##oooooo
ooo#oo##oooooo##
#ooo##oooowwwwoo
o#oo#ooowwwwoooo
o###oowwoooo####
o#owwwwoo###oooo
#wwwwwo##ooooooo
wwwwwwwwwwooooww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
""")
mouth = grid("""
wwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwwowwwwwwwwwww
wwwwwwwwwwwwwwwwwwwoowww
owwwwwwwwwwwwwwwwoooooow
oooowwwwwwwwwwooowoo####
###ooooowwwwoo##ow##oooo
oo#o##ooowoo##oo#w#ooooo
ooo#oo##owo#oooo##oooooo
ooo#oo#o#w#ooooo#oooo###
#ooo#o#oo#ooooo#ooo#####
o#oo#o##oooooo#oo#######
oo#o##oo#ooooo##########
oo###oooo#oo############
oo##oooooo##############
##ooooooo###############
oooooo###o##############
oooo##ooo###############
ooo#oooo################
###ooooo################
oo#ooooo################
oo#oooo#################
o#o#ooo#################
o#oo###o################
#ooo#ooo################
ooo#ooo#################
owo#ooo#################
wwwoowoo############oooo
wwwwwwwoooooooooooooowww
wwwwwwwwwwwwwwwwwwwwwwww
""", 24)
skeleton = grid("""
................
................
................
................
................
................
...####.........
.##wwww##.......
#wwwwwwww#......
#wwwwwwwww#.....
#w##wwwwww#.....
#w##www##o#.....
.#www#w##o#.....
..#owwwwo#......
...#w#w#w#......
....##o#####....
...#wwwwwwow#...
..#wo##w##oo#...
..#o#wwwwww#w#..
.#w##o#w#o##o#..
.#o##wwwwww#w#..
.#w##o#w#o##o#..
#ow###www##ow#..
###.##ooo####...
..##wwwwwow##...
.#ow##ooo##wo#..
.#w#..####.#w#..
#w##.......##w#.
#o#.........#o#.
#ww#.......#ww#.
####.......####.
................
""")
bag = grid("""
................
................
................
................
.....#####......
....#o###o#.....
..###ooooo###...
.#owwwwoooooo#..
.#ooooooooooo#..
.#oo#######oo#..
.#o#oo#ww#oo#o#.
.#o#oo####oo#o#.
.#o#ooooooo#o#..
.##ooooooooo##..
..###########...
................
""")
floor = ['o'*16]*16
grit = grid("""
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
ooooooo##ooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
ooo#oooooooooooo
ooooooooooooo#oo
ooooooooooo##ooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
""")
wall = grid("""
################
################
#########oo#####
####oo##ooo#####
##oooo#ooooo##oo
#ooooo#ooooo#ooo
#ooooo#ooooo#ooo
ooooo#oooooo#ooo
ooooo#ooooo##ooo
ooo##oooo##o#ooo
###oo####ooo#ooo
oooo#ooooooo#ooo
ooo#ooooooo#oooo
ooo#ooooooo#oooo
oo#ooooooo#ooooo
################
""")
edge = grid("""
######oo##ooooo#
#####ooo#ooooo##
#####ooo#oooo#oo
####oooo#oooo#oo
####ooo#ooooo#oo
#####oo#oooo#ooo
#######ooooo#ooo
####ooo####ooooo
###ooo#oooo#oooo
##oooo#oooo#oooo
##oooo#oooo#oooo
###oo#oooo#ooooo
####o#oooo#ooooo
#####ooooo#ooooo
#####oooo#oooooo
######oo##oooooo
""")
exit_light = grid("""
oooooooooooooooo
oooooooooooooooo
ooooooooooooowoo
ooowwooooooooooo
oooooooowooooooo
oooooooooooooooo
owwooooooooowwoo
owwwwwoowwwwwwwo
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
""")
blank = ['.'*16]*16
write(MOUNTAIN/'terrain.png',
      join(snow, drift, tracks, lip, stone, stairs, rock, pine[:16], blank, arch[:16], mirror(arch[:16]))
      + join(blank, blank, blank, ice, slabs, mirror(lip), mirror(stone), pine[16:], blank,
             arch[16:], mirror(arch[16:]))
      + join(blank, blank, blank, mouth[:16], mirror(mouth[:16]), floor, blank,
             skeleton[:16], bag, wall, exit_light)
      + join(blank, blank, blank, mouth[16:], mirror(mouth[16:]), grit, blank,
             skeleton[16:], blank, edge, mirror(edge)))
