"""Run with Python and ImageMagick to rebuild town.png and town.tres.
Each row of the atlas contains eight 16px tiles. Dots are transparent.
"""
from pathlib import Path
import subprocess

tiles = []
def tile(colors, rows):
    palette = dict(zip('oab', (bytes.fromhex(c+'ff') for c in colors.split())))
    palette['.'] = bytes(4)
    grid = rows.split()
    assert len(grid) == 16 and all(len(r)==16 for r in grid), grid
    tiles.append([b''.join(palette[c] for c in r) for r in grid])

stone = '42384b b3a4a1 fce8bb'
wood = '38283e b96448 ffe1a3'
tile('827578 c5afa0 eed6ad','''
obbbbbboobbbbboo
baaaaaaobaaaaaao
aaaaaaaobaaaaaao
oaaaaaooaaaaaaoo
aoooobbbboooooba
aaaobaaaaaaaoaaa
aaaobaaaaaaaoaaa
aaooaaaaaaaooaaa
oobbbooooooobbbo
obaaaaaaoobaaaao
obaaaaaaobaaaaao
ooaaaaaaoaaaaaoo
aaooooooobbbooba
aaaaaaoobaaaaoaa
aaaaaaaoaaaaaoaa
oooooaooaaaaoooo''')
tile(stone,'''
obbbbboo..obbbbo
obbbbaao..obbbao
obbbbaao..obbbao
oaaaaaaoooaaaaao
obbbbbbbbbbbbbbo
baaaaaaaaaaaaaaa
oooooooooooooooo
aaaaaaaaoaaaaaaa
bbbbbbbaobbbbbbb
bbbbbbaaobbbbbbb
aaaaaaaaoaaaaaaa
oooooooooooooooo
aaaaoaaaaaaaaaaa
bbbaobbbbbbbbbbb
bbaaobbbbbbbbbbb
aaaaoaaaaaaaaaaa''')
tile(stone,'''
oooooooooooooooo
bbbbbbbbbaobbbbb
bbbbbbbbaaobbbbb
aaaaaaaaaaoaaaaa
oooooooooooooooo
bbbbaobbbbbbbbba
bbbbaobbbboobbba
aaaaoaaaaaooaaaa
oooooooooooooooo
bbbbbbaobbbbbbbb
bbbbbaaobbbbbbbb
aaaaaaaoaaaaaaaa
oooooooooooooooo
aaaaaaaaaaaaaaaa
aaaaoaaaaaaaoaaa
oooooooooooooooo''')
tile(stone,'''
obbbbbbbbbbbbbbo
obbaaaaaaaaabaab
obbooooooooooabo
oboaaaaaaaaaaobo
ooaobbbbbbbbaoao
oaobboooooobboao
oabao......oabao
oabo........obao
obo..........obo
obo..........obo
oo............oo
oo............oo
o..............o
o..............o
................
................''')
tile('33293d 796176 ecd1a1','''
oaoooaoooaoooaoo
oaoboaoaoaoboaoa
oaoboaoaoaoboaoa
aaaaaaaaaaaaaaaa
oooooooooooooooo
oaoboaoaoaoboaoa
oaoboaoaoaoboaoa
oaoboaoaoaoboaoa
aaaaaaaaaaaaaaaa
oooooooooooooooo
oaoboaoaoaoboaoa
oaoboaoaoaoboaoa
oaoboaoaoaoboaoa
oaoboaoaoaoboaoa
.o...o...o...o..
................''')
tile(wood,'''
ooaaaaaaaaaaaaoo
oaooooooooooooao
oaaobbbbbbbboaao
oaaoabbbbbboaaoo
oaoaoabbbboaooao
oaobaoabboaoobao
oaobbaoaaoabbbao
oaobbboaobbbbbao
oaobbboaobbbbbao
oaobbboaobbbbbao
oaobbboaobbbbbao
oaobbboaobbbbbao
oaaaaaaaaaaaaaao
oooooooooooooooo
baaaaoabaaaaaaoa
oooooooooooooooo''')
tile(wood,'''
oooooooooooooooo
bbbaaooooooaabbb
bbaooaaaaaaooabb
baooabaabaaaooab
baoaaabaabaaaoab
baoaaoaaaoaaaoab
baooooooooooooab
baoaaoaaaoaaaoab
baoaaoaaaoabboab
baoaaoaaaoaaaoab
baoaaoaaaoaaaoab
baooooooooooooab
aaoaaoaaaoaaaoaa
oooooooooooooooo
oabbbbbbbbbbbbao
oooooooooooooooo''')
tile('38283e 6f90af ffe1a3','''
oooooooooooooooo
bbbbbbbbbbbbbbbb
bboooooooooooobb
bboabbbobbbbaobb
bboabbboabbbaobb
bboaabbobbaaaobb
bboooooooooooobb
bboabbbobbbaaobb
bboaabbobbaaaobb
bboaaaaoaaaaaobb
boooooooooooooob
boaabbbaabbbaaob
oobooooooooooboo
aaaoaabbbbaaoaaa
aaaoaaaaaaaaoaaa
oooooooooooooooo''')

roofs = ['38283e b83749 ff9865','30283e 41659a 91b8ce','293344 338679 aade88','362542 805088 eb9aba']
for roof in roofs:
    tile(roof,'''
aaoaaaaaaaoaaaaa
aaaoaaaaaoaoaaaa
aaaaoooooaaaoooo
aaaabbbbaaaabbbb
aaaoaaaaaaaoaaaa
aaoaaaaaaaoaaaaa
aooaaaaaaaooaaaa
oaaaoaaaaoaaoaaa
oaaaaooooaaaaooo
bbaaabbbbaaaabbb
aaaaoaaaaaaaoaaa
aaaoaaaaaaaoaaaa
aaoaaaaaaaoaaaaa
aaaoaaaaaoaoaaaa
oooaoooooaaaoooo
bbbaabbbbaaabbbb''')
    tile(roof,'''
........o.......
.......obo......
.......obo......
......obbao.....
.....obabaao....
.....obaaao.....
....obaaaaoo....
...obaaaooaao...
...obaoobbaao...
..obaaabaaaaao..
.oobaaoaaaaaaao.
.obaaaoaaaaaaao.
obaaaoaoaaaaaaao
obaaaoaaoaaaaaao
oaaaoaaaaoooooao
oooooooooooooooo''')

for color, icon in [
('453149 c93648 ffe6a2','''
bb......bb
bbb....bbb
.bbboobbb.
..bbbbbb..
...bbbb...
...bbbb...
..bb..bb..
.b.bb.bb.b
bb......bb
b........b'''),
('342939 716274 ffe4aa','''
..........
....bbbbbb
bbbbbbbbbb
.bbbbbbbb.
..aaaaaa..
....bb....
....bb....
...bbbb...
..bbbbbb..
..........'''),
('30293e 359571 fff1ba','''
...bbbb...
....bb....
....bb....
...baab...
..baaaab..
.bbbbbbbb.
.babbbaab.
.baabbaab.
..bbbbbb..
..........'''),
('34243d 884b90 ffde85','''
....b.....
....b.....
...bbb....
..bbbbb...
bbbbbbbbb.
..bbbbb...
...bbb....
....b...b.
....b..bbb
........b.''')]:
    tile(color,'\n'.join(['..oooooooooooo..','.obbbbbbbbbbbbo.','.oaaaaaaaaaaaao.']+
        ['.oa'+r.replace('.','a')+'ao.' for r in icon.split()]+
        ['.oaaaaaaaaaaaao.','..oaaaaaaaaaao..','...oooooooooo...']))
tile(stone,'''
..oooooooooooo..
..obbbbbbbbbbo..
..oaaaaaaaaaao..
...oooooooooo...
...obbbbaobbo...
...oaaaaaoaao...
...oooooooooo...
...obabbbbbbo...
...oaoaaaaaao...
...oooooooooo...
...obbbbbaobo...
...oaaaaaaoao...
...oooooooooo...
...obbaobbbbo...
...oaaaoaaaao...
...oooooooooo...''')
tile('39243d cf4539 ffd265','''
obbbbbbbbbbbbbbo
oaaaaaaaaaaaaaao
oaaaooooooooaaao
oaaooooooooooaao
oaaooooaoooooaao
oaaooooaaooooaao
oaaooaaabaoaoaao
oaaoaababbaaoaao
oaaoaabbbbaaoaao
oaaoabbbbbbaoaao
oaaaaaaaaaaaaaao
oooooooooooooooo
obbbbbbbbbbbbbbo
oaaaaaoaaaaaaoao
oaaaaaoaaaaaaoao
oooooooooooooooo''')
tile('394439 518453 a4bf78','''
................
................
................
................
.....oooo.......
..oooabbaooo....
.oabbabaabbao...
.obbaaaaabbbooo.
oaaaaooaaaaabbao
oaaaoaabbaaabaao
oaaoaabbaaoaaaao
.ooaaaaaaoaaoao.
.oaaaoaaoaaaaoo.
..oooaaaoaaooo..
....ooooooo.....
................''')
tile('452a3d bc3642 ffe88f','''
......oooo......
......obbo......
.....obbbbo.....
......oaao......
....oooooooo....
....obbbbbbo....
....obaooabo....
....obaooabo....
....obbbbbbo....
....oabbbbao....
.....oooooo.....
......oaao......
......oaao......
......oaao......
.....oaaaao.....
.....oooooo.....''')

# Outer roof corners, flipped horizontally on the right eave.
for roof in roofs:
    tile(roof, """
..........oooooo
.........obbbbbb
.........obaaaaa
........obaaaooo
........obaaabbb
.......obaaaoaaa
.......obaaaoaaa
......obaaaoaoaa
......obaaoaaaoo
.....obaaaoaaabb
.....obaaaoaaaaa
....obaaaoaoaaaa
....obaaoaaaoaaa
...obaaaoaaaaooo
...obaaaoaaaabbb
..obaaaoaoaaaaaa""")
    tile(roof, """
..obaaaoaaoaaaaa
..obaaaoaaaoaaaa
..obaaoaaaaaoooo
.obaaaoaaaaabbbb
.obaaaoaaaaaoaaa
.obaaaoaaaaoaaaa
.obaaaoaaaoaaaaa
obaaaoaoaaoaaaaa
obaaoaaaooaoaaaa
obaaaooobbbaoooo
obaaabbbaaabbbbb
obaaaaaaaaaaaaaa
oooooooooooooooo
obbbbbbbbbbbbbbb
oaaaaaaaaaaaaaaa
oooooooooooooooo""")

base = Path(__file__).resolve().parents[2] / 'assets/overworld/southgate'
pixels = b''.join(tiles[i+x][y] for i in range(0,len(tiles),8) for y in range(16) for x in range(8))
subprocess.run(['magick','-size','128x64','-depth','8','rgba:-','-strip',str(base/'town.png')],input=pixels,check=True)
(base/'town.tres').write_text('''[gd_resource type="TileSet" format=3]

[ext_resource type="Texture2D" path="res://assets/overworld/southgate/town.png" id="atlas"]

[sub_resource type="TileSetAtlasSource" id="town"]
texture = ExtResource("atlas")
'''+''.join(f'{i%8}:{i//8}/0 = 0\n' for i in range(len(tiles)))+'''
[resource]
sources/0 = SubResource("town")
''')
