"""Bear Cave • 16px sprites, using the same two-bit palette layout as the pass."""
from pixel_sheets import ASSETS, frames, grid, join, mirror, write


def monster(name, color, poses, fps):
    sheet = []
    clips = {}
    for direction, (rest, step) in zip(('down', 'up', 'left', 'right'),
                                        [*poses, tuple(map(mirror, poses[2]))], strict=True):
        sheet += join(rest, step)
        clips[direction] = [('idle', fps, [(0, 1), (1, 1)]),
                            ('walk', fps + 3, [(0, 1), (1, 1)])]
    frames(ASSETS/'overworld/monsters'/name, sheet, 16, clips, color)


violet = 'b59bf2'
bat = grid("""
................
................
..#..........#
.##.#......#.##
#w#.##....##.#w#
#w##wo####ow##w#
#ww#wwwwwwww#ww#
#wo#w#wwww#w#ow#
#oo#w#wwww#w#oo#
###wwwo##owww###
#..##wwwwww##..#
....##wwww##
....#o####o#
.....#....#
................
................
""")
flap = grid("""
................
....#......#
....##....##
...#wo####ow#
...#wwwwwwww#
...#w#wwww#w#
..##w#wwww#w##.
.#ww#wo##ow#ww#
.#wo#wwwwww#ow#
#woo##wwww##oow#
#w##.o####o.##w#
##...#....#...##
#..............#
................
................
................
""")


def bat_pose(pose, start, head):
    return pose[:start] + [row[:4] + face + row[12:]
                            for row, face in zip(pose[start:start+4], head)] + pose[start+4:]


rear = ['wwwwwwww', 'wwwwwwww', 'wwwwwwww', 'wwwwwwww']
profile = ['wwwwwwww', '#ww#wwww', '#ww#wwww', 'o#owwwww']
monster('bat', violet, [(bat, flap), (bat_pose(bat, 6, rear), bat_pose(flap, 4, rear)),
                        (bat_pose(bat, 6, profile), bat_pose(flap, 4, profile))], 6)

moss = '93c95d'
snake = grid("""
................
................
....######
...#wwowww#
..#wwowowww#
..#w#www#ww#
..#w#www#ww#
..#ooooooow#..#
...####o#w#..#w#
......#oww#..#w#
...####oww###w#
..#wwww#owwoww#
.#wwowww###ww#
.#wowowwwowww#
..#oooooooow#
...#########
""")
coil = grid("""
................
................
................
.....######
....#wwowww#
...#wwowowww#
...#w#www#ww#
...#w#www#ww#
...#ooooooow#
....##o#o#w#..##
.....o.ooww###w#
..#####oww#www#
.#wwowww##woww#
.#wowowwwowwww#
..#ooooooooow#
...##########
""")
back = snake[:4] + grid("""
..#wwowowww#
..#wwwwwwww#
..#wwwowwww#
..#wwowowww#..#
...##wwwww#..#w#
.....#woww#..#w#
...###wwww###w#
..#wwwwoowwoww#
""") + snake[12:]
side = snake[:2] + grid("""
...#####
.##wwoww#
#wwwowoww#
#ww#wwwww#
#ww#wwwww#
#ooooo#ww#....#
.#####oww#...#w#
.....#oww#...#w#
...###oww####w#
..#www#owwwoww#
""") + snake[12:]
flick = side[:8] + grid("""
.o####oww#
oo...#oww#....##
...###oww#####w#
..#www#owwwoww#
""") + coil[12:]
monster('snake', moss, [(snake, coil), (back, back[:12]+coil[12:]), (side, flick)], 2)

lime = '5bde9a'
frog = grid("""
................
................
................
...###....###
..#www#..#www#
..#w#w####w#w#
..#w#wwwwww#w#
.#wwwwwwwwwwww#
.#wo########ow#
..#oooooooooo#
.##woooooooow##
#wow#wwwwww#wow#
#www#woooow#www#
.##w#w#oo#w#w##
.#wwww####wwww#
.#####....#####
""")
rear = frog[:5] + grid("""
..#www####www#
..#wwwwwwwwww#
.#wwowwwwwwoww#
.#woowwoowwwow#
..#wwwwoowwww#
.##wwwwwwwwww##
#wow#wwwwww#wow#
#www#wwwwww#www#
.##ww######ww##
""") + frog[14:]
side = frog[:3] + grid("""
..###..###
.#www##www#
.#w#www#ww#
.#w#www#ww##
#wwwwwwwwwww#
#ow#####wwwww#
.#oooooww###ww#
..#oooww#wow#w#
...#oww#wwwww##
...#oww##wwww#
...##ww#.##ww#
..#wwww##wwwww#
..#############
""")


def crouch(pose):
    return ['.'*16] + pose[:10] + pose[11:]


monster('frog', lime, [(p, crouch(p)) for p in (frog, rear, side)], 3)

umber = 'a95838'
bear = grid("""
..###......###
.#wow######wow#
.#owwwwwwwwwwo#
..#wwwwwwwwww#
.#ww#wwwwww#ww#
.#www#woow#www#
.#wwwo####owww#
.#wwwoooooowww#
..#wwwo##owww#
.##wwwwwwwwww##
#ww#woooooow#ww#
#ww#wwooooww#ww#
#oo#wwwowwww#oo#
.##www####www##
..#ooo#..#ooo#
..#####..#####
""")
rear = bear[:4] + grid("""
.#wwwwwwwwwwww#
.#wwwwwwwwwwww#
.#wwwwwwwwwwww#
.#wwwwwwwwwwww#
..#wwwwwwwwww#
.##wwwwwwwwww##
#ww#wwwwwwww#ww#
#ww#ww####ww#ww#
#oo#ww#ww#ww#oo#
.##wwww##wwww##
""") + bear[14:]
side = grid("""
....###..###
...#www##wow#
..#wwwwwwwoow#
..#w#wwwwwwww#
.#www#wwwwwww#
##ooowwwwwwww#
#oooowwwwwwww##
.#o#owwwwwwwww#
..##wwwwwwwwww#
...#ooww###www#
..#woow#www#ww#
..#woow#www#ww##
..##wwww#oo#ww##
...#wwwww##ww#
..#ooow##ooow#
..#####.#####
""")


def stride(pose):
    return ['.'*16] + pose[:12] + pose[13:]


monster('bear', umber, [(p, stride(p)) for p in (bear, rear, side)], 2)


def icon(name, accent, pixels):
    rows = grid(pixels)
    write(ASSETS/'items'/f'{name}.png', rows + ['.'*16] * (16-len(rows)), accent)


icon('bat_wings', violet, """
................
..#..........#
..##........##
.#ww##....##ww#
.#wwww#..#wwww#
#ww#www##www#ww#
#wow#ww##ww#wow#
#woow#w##w#woow#
#o#oow#..#woo#o#
##.#ow#..#wo#.##
#..#ow#..#wo#..#
....#ow##wo#
.....#o##o#
......#..#
""")
icon('snake_venom', moss, """
.....######
.....#oooo#
....########
....#wwwwww#
.....#....#
....#......#
...#..w.....#
..#..w.......#
..#.w..ww..ww#
..#..wwwwwwww#
..#wwwwww#www#
..#www#wwwwww#
...#wwwwwwww#
....########
""")
icon('snake_hide', moss, """
................
.........#####
........#wowww#
.......#owow#o#
......#wwow#o#
.....#wwww###
....#wwoww#
...#wwowow#
..#wowwoww#
..#owowwww#
..#wowwoww#
..#wwwowow#
...###wow#
......###
""")
icon('frog_legs', lime, """
................
....###.###
...#www#www#
..#wwow#woww#
..#woow#woow#
..#wow#.#wow#
...#ww#.#ww#
....#w#.#w#
...#ow#.#wo#
..#ow#...#wo#
..#w#.....#w#
.#ww#.....#ww#
#o#oo#...#oo#o#
.#.##.....##.#
""")
icon('bear_hide', umber, """
....##....##
....#w####w#
.##.#wwwwww#.##
#ow#woowwoow#wo#
#owwwwooooowwwo#
.#wwwwwoowwwww#
..#wwwwwwwwww#
...#wwwwwwww#
..#wwwwwwwwww#
.#wwwwwwwwwwww#
#owwww####wwwwo#
#oww##....##wwo#
.###........###
""")
icon('bear_claw', 'fff5d6', """
................
.......######
......#ooooow#
.....#oowwwow#
....#owwwwwoo#
....#wwwwwwoo#
...#wwwwwwwo#
...#wwwwwwo#
...#wwwwoo#
..#wwwwo#
..#wwwo#
..#wwo#
.#ww#
.#w#
.##
""")

# These two details sit on top of the pass's cave floor.
ice = grid("""
.......w
......www
.....wwwww
.....wwwoo
..w..owwwo
.wwwoowwoo...w
.wwwoowwoo..www
..wwoowwoo.wwwwo
..owwowwoo.wwwo#
..owwoowo#wwwo#
...ow#owo#wwo#
..#oo#owo#wo##
.#wow#oo##owwo#
#wooo##o#owoo##
.#####ooo###..
.....#####
""")
track = grid("""
................
................
................
.......#.#......
.....#.#.#.#....
.....#.....#....
.......###......
......#####.....
......#####.....
.......#.#......
................
................
................
................
................
................
""")
write(ASSETS/'overworld/whitewolf/den.png', join(ice, track), 'fffefd')
