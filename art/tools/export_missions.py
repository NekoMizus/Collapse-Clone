"""Guild notice illustrations. Run python3 -B art/tools/export_missions.py."""
from pixel_sheets import ASSETS, grid, mirror, write

folder = ASSETS / 'ui/missions'
folder.mkdir(exist_ok=True)


def landscape(name, ink, shade, light, layers):
    # Three inks on the card's tinted paper. Leave the middle for the boss.
    paper = [list('.' * 76) for _ in range(32)]
    for x, y, tile in layers:
        for j, row in enumerate(tile, y):
            for i, pixel in enumerate(row, x):
                if pixel != '.' and 0 <= i < 76 and 0 <= j < 32:
                    paper[j][i] = pixel
    write(folder / f'{name}.png', paper, light, ink=ink, shade=shade)


glint = grid("""
..w
..w
wwwww
..w
..w
""", 5)
cloud = grid("""
......wwww
.....wwwwww
..wwwwwwwwww..ww
.wwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwwwwww
""", 20)
fir = grid("""
.......w
.......wo
......woo
......wooo
.....wooooo
....wwwoooo#
......woo#
.....woooo#
....woooooo#
...woooooooo#
..wwwoooooo###
.....woooo#
....woooooo#
...wooooooo##
..wooooooo####
.woooooooo#####
wwwoo#oo####o###
....o...##..#
.......###
.......###
""")
grove = grid("""
...o......o
..ooo.....o...o
..ooo....ooo.ooo
.ooooo..oooo.ooo
.ooooo.oooooooooo
ooooooooooooooooooo
oooooooooooooooooooo
oooooooooooooooooooo
""", 20)
grass = grid("""
...o....oo......oo
ooooo.oooooo.oooooo....oo
ooooooooooooooooooooooooooooo
oooooowwooooooooooooowoooooooooooooo
ooooooooooooowoooo..oooooooooooooooooo
..ooo#ooo.oooooowoooooooo..ooooooooooo
#o..ooo.oo#ooooooo..ooooooooooooowwooo
##o#ooooooo#oooo.ooo#ooowooooooooooooo
####ooo##ooooooo#oooo#oooooowooooooooo
######o######o#####ooooooo..oooowooooo
""", 38)
flower = grid("""
..w
.wow
#.w.#
.###
..#
""", 5)
landscape('wood', '55947c', '9fd5a3', 'fffceb', [
    (8, 5, cloud), (57, 9, cloud), (48, 3, glint), (22, 13, glint),
    (8, 16, grove), (49, 15, mirror(grove)), (0, 22, grass), (38, 22, mirror(grass)),
    (6, 5, fir), (-4, 8, fir), (56, 7, fir), (65, 2, fir),
    (14, 25, flower), (63, 23, flower), (57, 27, flower),
])

peak = grid("""
..............w
.............ww#
............www#o
...........wwww##o
..........wwwww##o
.........wwwwww###o
........wwwwwww####o
........wwwooowwo#woo
.......wwwoooowwoowwoo
......wwwoo#oooowoo#ooo
.....wwooow#ooooooo##ooo
....wooooww##ooo#ooo##oooo
....oooowww##ooo##ooo##oooo
...oooowww####ooo###oo###oooo
..oooowwww####ooo####oo###oooo
.oooowwww######ooo####oo####ooo
oooowwww#######ooo#####oo####ooo
""", 32)
snow = grid("""
.....www
.wwwwwwwww........wwww
wwwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwwwwwwwwwwwwwww
oooowwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
wwooooowwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwoowwwwwww.wwwwwwwwwwwwwwwww
wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwoooww
wwwoowwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
wwwwwwwwwwwwwoooowwwwwwwwwwwwwwwwwwwww
""", 38)
landscape('mountain', '647eae', 'a4c6ea', 'fbffff', [
    (18, 7, cloud), (41, 11, cloud), (-10, 9, peak), (45, 8, peak),
    (5, 4, mirror(peak)), (55, 3, peak), (-4, 20, grove), (57, 18, mirror(grove)),
    (0, 22, snow), (38, 22, mirror(snow)), (-7, 8, fir), (64, 7, fir),
    (9, 2, glint), (51, 4, glint), (11, 16, glint), (60, 13, glint),
])

rock = grid("""
######################oooooo
###################ooooo.oo
##############oo#oooo....o
#############ooo#oo
##########o##o.ooo
########ooo#o...o
######ooooo#o...o
######oo..oo
#####ooo..o
####ooo...o
####oo
###oo
###oo
##oo
##oo
##o....o
#oo...ooo
#oo...oooo
#o...oooooo
#o..ooooooo.oo
##ooooooooooooo..o
###ooooooooooooooo
####o##ooooooooooooo..ooo
#########ooooooooooooooooooo
##########oooooooooooooooooooooo
############oooooooooooooooooooooooooo
##########ooooooooo.oooooooooooooooooo
######ooooooo##oooooooooooooo...oooooo
#########ooooooooooooo...ooooooooooooo
#############ooo##ooooooooooooooo##ooo
#################ooooo##ooo##ooooooooo
########################ooooooo##ooooo
""", 38)
crystal = grid("""
.......w
......wwo
.....wwwo#
.....wwwo#
.....owwo#...w
.w...owwo#..ww#
.wwo..owo#.wwo#
.wwwo.owo#wwo#
..wwooowowwo#
...owoowo#oo#
...#owoowoo#
...##oo#oo##
..###########o
""")
landscape('cave', '6a588d', 'ae94d2', 'fffbf1', [
    (0, 0, rock), (38, 0, mirror(rock)), (3, 15, crystal), (56, 14, mirror(crystal)),
    (68, 18, crystal), (15, 9, glint), (55, 6, glint), (49, 17, glint),
    (21, 19, glint), (30, 3, ['w']), (48, 6, ['w']),
])

palm = grid("""
...........##.......####
..........#oo##...##oooo#
.........#ooooo#.#ooooooo#
.........#oo##oo#oo###ooo#
....######o##.#o#o#...##o#.
...#oooooo##..####......##
..#ooooooooo##o##o######.#
.#ooo####ooo##ooooo#oooo##
.#oo#....###oo##oooooooooo#
#oo#.....##oo#.##ooo####ooo#
#o#.....#ooo##.#o##oo#..##oo#
#o#....#ooo#..#oo#.#oo#...#o#
##....#ooo#...#oo#..#oo#...##
#.....#oo#...#oo#...#oo#....#
......#o#....#oo#....#o#
......##....#o##......##
......#.....#oo#.......#
...........#ooo#
...........##o#
...........#oo#
..........#ooo#
..........#o###
..........#ooo#
.........#oooo#
.........######
.........#oooo#
........#ooooo#
.......#########
""", 29)
surf = grid("""
oooooooooooooooooooooooooooooooooooooo
ooowwoooooooooooooowoooooooooowwwwoooo
oooooooooowwooooooooooooowwooooooooooo
ooowwooooooooooooooooowoooooooowoooooo
wooooowwoooooooooooooooooooowwoooooooo
owwoowwwwwwooowwwoooowwwwooowwwoooooow
.wwww.....wwwwwwwwwww....www...wwowww.
....w........w......w...........www...
""", 38)
shell = grid("""
..w.w
.wowow
.wwwww
..ooo
""", 6)
landscape('beach', '418b86', '78d4ce', 'ffffef', [
    (0, 13, surf), (38, 13, mirror(surf)), (10, 5, cloud), (57, 7, cloud),
    (-4, 0, palm), (54, 2, mirror(palm)), (15, 25, shell), (50, 27, shell),
    (22, 11, glint), (49, 4, glint), (66, 24, glint),
])
