"""Shellbell Beach • original 2-bit grids. Run from the project root with python3 -B."""
from pixel_sheets import ASSETS, grid, join, mirror, write

monsters = ASSETS / 'overworld/monsters'
beach = ASSETS / 'overworld/beach'
beach.mkdir(exist_ok=True)


def resident(name, color, rows):
    write(monsters / f'{name}.png', rows, color)
    # A single icon follows the field's facing conventions and doubles as the battler.
    resource = ['[gd_resource type="SpriteFrames" format=3]',
                f'[ext_resource type="Texture2D" path="res://assets/overworld/monsters/{name}.png" id="icon"]',
                '[resource]']
    clips = [f'{{"frames": [{{"duration": 1.0, "texture": ExtResource("icon")}}], '
             f'"loop": false, "name": &"idle_{face}", "speed": 1.0}}'
             for face in ('down', 'up', 'right', 'left')]
    resource.append('animations = [\n' + ',\n'.join(clips) + '\n]')
    (monsters / f'{name}.tres').write_text('\n\n'.join(resource) + '\n')


def symmetric(source, width=8):
    left = grid(source, width)
    return join(left, mirror(left))


resident('sand_crab', 'ed454d', symmetric("""
........
........
........
.##.....
#o#.#...
#ow#####
#www#o#o
.#w##o#o
..####ww
.##wwooo
#o#w#ooo
.##wwwo#
#o#wwwoo
.#o#####
.#.#o#..
....#...
"""))

resident('hermit_crab', 'ad8ce4', grid("""
................
........#####
......##wwwww#
.....#wwwwwwww#
....#ww####wwww#
....#w#wwww#www#
..####ww##ww#ww#
.#o##o##ww#w#ww#
.#o##o#wwww#www#
..#ooow####www#.
.#ooooo#wwwww#..
#o#oo#oo######
#oo##oo##oo#o#
.#oooo#oo#oo##
..####o##.##
.....##.........
"""))

resident('seagull', 'fffdf1', grid("""
................
................
....#####
...#wwwww#
..#wwwwwww#
..#w#wwwww#
.#ow#wwwww#...#
#ooo#wwwww####w#
####www###wwww#
..#www#wwwwww##
..#wwww#www##w#
...#wwww######
....#######....
.....#o##o#
....#oo#oo#
....#######
"""))

resident('sandcastle_mimic', 'ffe29a', grid("""
.......####
.......#oo##
.......####
....##.#.##
....#w###o#
....#wwwwo#
.##.#w##wo#.##
.#w##w##wo##o#
.#wwwwwwwwwwo#
.#wo#wwww#owo#
.#ww######wwo#
.#w#w#ww#w#wo#
#ww########wo##
#wwwowooowwwoo#
#owwwwwwwwwowoo#
.##############
"""))

# The crown, shell ridges and oversized pincers distinguish the monarch.
resident('giant_crab', 'd63058', symmetric("""
...............#
..............#o
..........##..#o
..........#o##oo
...##.....#ooooo
..#wo#.....#o#o#
.#wwo#..#..#oooo
#woow#.#w#..####
#woww##ow#.##www
#wwwwwww#.#wwoow
#wwwwww#.#wwowww
.#wwww###wwwwwww
..####o#wwwwwwww
...#wo##wwwwowww
...#ww#wwwwoowww
....##wwwwwwwwww
..###wwwooowwwww
.#wo#wwwooo#wwwo
#ww#wwwoooo##woo
#w##wwoooooo##oo
.##wwwoooo#ooooo
..#wwwoooo#oooo#
.##wwwwoooo####o
#ow#wwwwoooooooo
#w#o#wwwwwoooooo
##oww##wwwwwwwww
.#ww#ow#########
..##oww#.#oo#...
..#www#.#oww#...
..#ww#..#ww#....
..###...#w#.....
........##......
""", 16))


def item(name, color, source):
    write(ASSETS / 'items' / f'{name}.png', grid(source), color)


item('crab_claw', 'e7384d', """
................
........#####
......##owww#
.....#ooww##....
....#woww#...##
....#www#...#w#
....#www####ww#
...#wwwwwwwww#
...#wwwwwwww#
...#wwwwww##...
..#o######....
.#wwwo#.........
.#www#
..###
................
................
""")
item('bucket_of_sand', '68c8ed', """
................
.......###
.....##ooo##
...##ooooooo#
..############
.#wwwwwwwwwwww#
.##############
.#w#wwwwwwww#w#
.#w#wwwwwwww#w#
..##wwwwwwww##
...##wwwwww##
...#w######w#
...#wwwwwwww#
....#wwwwww#
.....######
................
""")
item('shell', 'ffb6cd', """
................
......####
...###wwww###
..#ww#wwww#ww#
.#www#wwww#www#
.#wwww#ww#wwww#
.#w#ww#ww#ww#w#
.#ww#w#ww#w#ww#
..#ww#owwo#ww#
...#wwooooww#
....#woooow#
.....#oooo#
....#wwwwww#
....########
................
................
""")
item('raw_bird_meat', 'f77189', """
................
.........####
.......##wwww#
......#woowwww#
.....#wowwwwww#
.....#wwwwwwww#
.....#wwwwwww#
....#owwwwww#
....#ooww###
.###o####
#ooo#
#ooo#
.##oo#
..#oo#
...##
................
""")
item('feather', 'e1f7ff', """
................
.........#####
.......##wwww#
......#wwww#w#
.....#wwww#w#
.....##ww#ww#
....#www#w##
....#ww#ww#
...#ww#w##
...#w#ww#
...##w##
...#o#
..#o#
.#o#
..#
................
""")
item('hot_dog', 'cf3445', """
................
..........###
........##ooo##
.......#ooo#ww#
......#oo##ww##
.....#oo#ww#oo#
....#oo#ww#ooo#
...#oo#wwoo#o#
..#oo#ww#ooo#
.#oo#ww#ooo#
.#o#ww#ooo#
.##ww#ooo#
.#ww#ooo#
..##oo##
....##
................
""")
item('royal_carapace', 'cf3053', """
.......##
.....##oo##
..###oowwoo###
.#oowwwwwwwwoo#
.#owwwwoowwwwo#
.#owoowoowoowo#
.#owwoooooowwo#
.#owwoowwoowwo#
..#owwoooowwo#
..#owwwwwwwwo#
...#oww##wwo#
...#oowwwwoo#
....##owwo##
......#oo#
.......##
................
""")

# The terrain shader maps these ink, peach and cream indices to local colors.
sand = ['w' * 16] * 16
flecks = grid("""
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwoowwwwwwwwwww
wwwwwwowwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwoww
wwwwwwwwww#owwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwww
""")
dune = grid("""
................
................
................
................
................
................
................
........ooooo...
.....ooo........
...oo...woooooo.
..o..oooo.......
...oo.........oo
............oo..
................
................
................
""")
wave = grid("""
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooowwwooooooo
oooowwoooooowwoo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
""")
glint = grid("""
oooooooooooooooo
ooooooooowoooooo
oooooooowwwooooo
ooooooooowoooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
ooowoooooooooooo
owwwwwoooooooooo
ooowoooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
""")
foam = grid("""
................
................
................
...........####.
.........##wwww#
#.......#wwwowww
ww######wwooooow
wwwowwwwwooooooo
ooowowwooooooowo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
ooooowwooooooooo
oooooooooooooooo
oooooooooooooooo
""")
# Slope from the middle of this tile to the middle of the next one down.
slope = grid("""
................
................
................
................
................
##..............
ww#.............
www#............
ooww#...........
ooowww##........
owoowwww#.......
oooooowww#......
ooooooowww#.....
oooooowoow#.....
oooooooooww#....
ooooooooooww#...
""")
foot = grid("""
ooooooooooww#...
oooooooooooww#..
ooooowoooooww#..
oooooooooowoww#.
oooooooooooowww#
ooooooooooooowww
ooooooooooooooow
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
""")
rock = grid("""
................
................
................
.....#####
...##wwwww##
..#wwwwwowwo#
.#wwwwooowwoo#
.#wwwwooooooo#
#owwoooooooo#o#
#oooowwoooo#oo#
#oooowwooo#ooo#
.#oooooo##ooo#
.#######oo###
...#######......
................
................
""")
sprig = grid("""
................
................
................
................
.........##.....
.....##.#w#.....
.....#w#ww#..##.
..##.#wwwo#.#w#.
..#w#owwo#.#ww#.
...#w#owo##ww#..
.#.#ww#wo#wo#...
.#w#owwowwo####.
..#wwwoooooow#..
...##ooooo##....
.....####.......
................
""")
star = grid("""
................
................
................
.........w......
........ww......
.......www......
...wwwwwwwwww...
....wowwwwwwo...
.....wwowwwo....
.....wwwwww.....
....wwo..ww.....
....wo....wo....
....o......o....
................
................
................
""")
conch = grid("""
................
................
................
................
.......www......
.....wwwwow.....
....wowowoww....
....wowowoww....
.....wwowwo.....
......wwwo......
.....woooo......
.....oooo.......
................
................
................
................
""")
swell = grid('''
oooooooooooooooo
oooooooooooooooo
oooooooooooooooo
ooooo######ooooo
ooo##########ooo
oo############oo
o##############o
####wwwww#######
###www##########
################
################
################
################
################
################
################
''')
deep = grid('''
################
################
################
################
################
################
################
################
##########ooo###
########oo######
################
################
################
################
################
################
''')
write(beach / 'shore.png', join(sand, flecks, dune, wave, glint, foam, slope, foot,
                               rock, sprig, star, conch, ['o' * 16] * 16, swell, deep,
                               ['#' * 16] * 16))

palm = grid("""
..........####......###.........
........##wwww#...##www##.......
.......#wwwwwwo#.#wwwwwww#......
......#wwwoooowo#wwwooowww#.....
.....#ww##wwwoowwooowww##ww#....
.....###..##wwowoowww##..###....
......######owwoowoow####.......
....##wwwwwwooowoowwwwwww##.....
...#wwwwwoowwooooowoooowwww#....
..#wwwwowwoo##ooo##wwooowwww#...
.#www#owwo##oo###oo##wwoow#ww#..
.#ww#wwwo#wooo#o#ooo#owwo#w#w#..
#ww##ww#wo#oo#ooo#o#wo#wwo#ww#..
#w#.#w#wo#w##wooo##oow##wo##ww#.
##..#w#wo#woo#oo#.#wow#.#w#.#w#.
....##wo#woo#o##o#.#wow#.##..##.
.....#w#woo#.##wo#..#ww#........
.....###wo#..#woo#...#w#........
.......#w#...##oo#....##........
.......##....#w###..............
............#wwoo#..............
............##woo#..............
............#o###...............
............#wwo#...............
...........##woo#...............
...........#o####...............
...........#wwoo#...............
..........##wwoo#...............
..........#o#####...............
.........#wwoooo#...............
........##wooo#oo##.............
........###########.............
""", 32)
write(beach / 'palm.png', palm)

# A tiny crenellated keep with a pennant and an arched doorway.
castle = grid("""
................
.......#www.....
.......#wwwwo...
.......#........
.....#o#o#o.....
.....#wwww#.....
.#o#o#w#wo#o#o#.
.#wwwwwwwwwwwwo.
.#w#owooooow#oo.
.#wwoowwwwoowoo.
.#wwwow##wowwoo.
.#woww####wwowo.
.#wwwo####owwoo.
.ooooo####ooooo.
................
................
""")
# Match the 32px board and incoming tray, with one 2x2 square per source pixel.
write(ASSETS / 'blocks/sandcastle.png',
      [''.join(p * 2 for p in row) for row in castle for _ in range(2)], 'ffebac')

write(beach / 'south.png', grid("""
.......##
......#oo#
..############
.#wwwwwwwwwwww#
.#wooow##wooow#
.#wwwww##wwwww#
.#www######www#
.#owww####wwwo#
.#oooww##wwooo#
..############
......#wo#
......#oo#
......#wo#
.....##oo##
....#oooooo#
.....######
"""), 'fff5ce')

parasol = grid("""
................#...............
...............#w#..............
............#######.............
.........###wwwoooo###..........
.......##wwwwwooooooow##........
......#owwwwwoooooooowww#.......
.....#owwwwwooooooooowwww#......
....#oowwwwooooooooooowwww#.....
...#oowwwwoooooooooooowwwwo#....
..#ooowwwwooooooooooooowwwwo#...
..#oowwwwoooooooooooooowwwwo#...
.#ooowwwwoooooooooooooowwwwwo#..
.#oowwwwoooooooooooooooowwwwo#..
#ooowwwwoooooo####oooooowwwwwo#.
#ooowwwwoooo##....##oooowwwwwo#.
#ooowwww####...##...####wwwwwo#.
.#######......#wo#......######..
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
..............#wo#..............
...............##...............
""", 32)
write(beach / 'parasol.png', parasol)

write(beach / 'towel.png', grid("""
................
................
.wwwwwwwwwwwwww.
.woowwwwwwwwoow.
.wowowowowowwow.
.woowowowowooww.
.woowwwwwwwwoow.
.woowwwwwwwwoow.
.woowwwwwwwwoow.
.woowwwwwwwwoow.
.woowowowowooww.
.wowowowowowwow.
.woowwwwwwwwoow.
.wwwwwwwwwwwwww.
................
................
"""))
