# Character blocks & pastel board art

[View the asset sheet at native board size](preview.png).

Each character has two 32 × 32 px PNGs with a centered pivot at (16, 16). The frame tags in [character_blocks.aseprite](character_blocks.aseprite) match the PNG filenames. Hide **Enamel tile** and **Hover glints** to export just the heads. The character references are in `.ai/characters/`.

| Character | Default | Destroyable hover |
| --- | --- | --- |
| Patricia | [patricia.png](../assets/blocks/patricia.png) | [patricia_hover.png](../assets/blocks/patricia_hover.png) |
| Riku | [riku.png](../assets/blocks/riku.png) | [riku_hover.png](../assets/blocks/riku_hover.png) |
| Stoica | [stoica.png](../assets/blocks/stoica.png) | [stoica_hover.png](../assets/blocks/stoica_hover.png) |
| Yui | [yui.png](../assets/blocks/yui.png) | [yui_hover.png](../assets/blocks/yui_hover.png) |

Use the hover texture for every block in the group the pointer can clear. Use the default texture for an ineligible block or when the pointer leaves the group. [Compare the states on a sample board](block_hover_preview.png).

Slimed face tiles use a translucent green coating with a dripping edge. The four columns follow the board’s character order, and the coat has its own editable layer. [Aseprite source](slimed_blocks.aseprite) · [Godot sheet](../assets/blocks/slimed_faces.png)

Story battles also use four 32 × 32 enamel suits. Each character has a compact portrait that leaves the outline visible. Blank versions carry a small stamped suit in the center. [Compare the suits and squares](suit_blocks_preview.png).

The suit atlas groups its columns by spade, diamond, club and heart. Each group contains Patricia, Riku, Stoica and Yui in that order. From top to bottom the rows show blank, highlighted blank, face, highlighted face and slimed face. The artwork uses the project’s character designs and block colors. The editable file separates the enamel, stamps, portraits, glints and slime into layers. [Aseprite source](suit_blocks.aseprite) · [Godot atlas](../assets/blocks/suit_blocks.png)

[Color bombs](bombs_preview.png) use the same four character columns, with normal, hover and slimed rows. Render the [editable pixel grids](bombs.json) in Pixel Art Studio with four columns and zero padding to rebuild the [16 × 16 tile atlas](../assets/blocks/bombs.png). The board displays each tile at double size.

The [black bomb](black_bomb_preview.png) uses a dark body and a cream hover ring. Render its [16 × 16 grids](black_bomb.json) with two columns and zero padding for the [normal and hover atlas](../assets/blocks/black_bomb.png).

## Playfield layout

| Piece | Native layout | Artwork |
| --- | --- | --- |
| Playfield | 12 × 16 cells, 384 × 512 px inside a 404 × 532 px frame | Tile `board_cell.png` under the blocks. Keep a 10 px frame on each side. |
| Next-up row | 12 × 1 cells, 384 × 32 px inside a 396 × 44 px frame | Align the first cell with the first board column. Keep a 6 px frame on each side. |
| Raise control | 16 × 16 px double-chevron icon | Center `raise_arrow.png` on the button skin. Keep an 8 px border on each side. |
| Bow | 34 × 21 px | Center on the upper frame edge as a separate sprite. |

For the next-up row, tile `next_cell.png` across the tray and draw the incoming heads in a separate clipped layer. The preview shows a left-to-right reveal. The full tray and the arrow can share the raise-row action when gameplay is added.

## Godot & Aseprite

Assign [pastel.tres](../assets/ui/pastel.tres) to a parent Control. Use the **BoardFrame** and **NextRowFrame** theme variations on Panel nodes and **RaiseButton** on a Button. The theme includes the nine-patch margins, three button states, and keyboard focus outline. Set the parent’s texture filter to **Nearest** and display the art at integer scales.

[pastel_ui.aseprite](pastel_ui.aseprite) contains named slices for all nine UI textures. The frame and button slices store their nine-patch centers. The individual [UI PNGs](../assets/ui/) are ready to import.

The pastel cursor uses a 27 × 28 arrow and pointing glove with click points at (1, 1) and (8, 1). A separate 11 × 11 star takes its color from the particle emitter. The three named slices export directly to the UI textures. [Aseprite source](pastel_cursor.aseprite) · [Idle star rain preview](cursor_preview.gif)

## Overworld party

[Preview the four walk cycles](overworld_preview.gif). Each character has a 48 × 64 indexed PNG with 16 × 16 cells. The rows face down, up, left and right. Each row contains the standing pose and two steps. The walking loop plays columns 1, 2, 1, 3 at 160 ms per frame. The feet share a bottom-center anchor at (8, 16).

| Character | Pose reference on the supplied Characters sheet¹ | Identifying details | Accent | Editable source |
| --- | --- | --- | --- | --- |
| Patricia | Row 18, wide-brimmed walker | Jeweled tiara, long hair and neck bow | Red `#F83808` | [Aseprite](patricia_overworld.aseprite) |
| Riku | Row 70, blue-clad short-haired walker | Cat-eared hood, sword and raised tail | Gray `#686868` | [Aseprite](riku_overworld.aseprite) |
| Stoica | Row 8, brown bobbed figure | Floppy ears, wand and bell sleeves | Blue `#5048F8` | [Aseprite](stoica_overworld.aseprite) |
| Yui | Row 23, twin-bun walker | Pigtails, hair clips and wheeled skates | Pink `#F39BAE` | [Aseprite](yui_overworld.aseprite) |

¹ Count character rows from one, starting with the first red-capped figure. Built-in ImageGen supplied standing studies from the four project portraits. The game poses were drawn on the native grid in Aseprite. Patricia’s tiara and hair share a layer, and Riku’s hood can be edited separately from the sword and tail. The PNGs use the reference figures’ ink `#000001`, skin `#F89850`, one accent and a transparent index. Yui’s pink comes from her [character block](../assets/blocks/yui.png).

For Godot, assign the character’s [SpriteFrames resource](../assets/overworld/) to an AnimatedSprite2D. Play `idle_down` or `walk_down`, substituting `up`, `left` or `right` for the other facings. With Centered enabled, an Offset of (0, -8) places the node origin at the feet.

Kuro, Yui’s black cat, uses the same bottom-center pivot, four facings and walk timing. Its amber eyes and rose collar distinguish the head and neck at map scale. [Editable cat frames](cat_overworld.aseprite) · [Godot animations](../assets/overworld/cat.tres)

## Ember Slime rescue

[Watch the rescue](ember_rescue.gif) or play [the scene](../game/story/ember_rescue.tscn) with **F6** in Godot. The [Aseprite file](ember_rescue.aseprite) uses the same pixel scale as the walk cycles, with extra space for the fall and raised wand. Export the [sheet](../assets/overworld/ember_rescue.png) in five columns without trimming. Each 24 × 20 pose has a bottom-center anchor at (12, 20). Frames 1–6 show Yui falling, 7–10 cover Stoica’s cast, 11–14 show the kiss, and 15 is the floating heart. Frames 16–18 show Stoica sagging after the spell and 19–23 show her tired steps to the right and down toward Yui’s skates. Godot draws the spell separately.

## Overworld slimes

Each slime has a 48 × 64 sheet of 16 × 16 cells. Rows face down, up, left and right. The three columns show the resting, squashed and stretched poses, held for 160, 200 and 160 ms. The base stays at the bottom-center anchor (8, 16) throughout the loop. [Preview the three slimes in motion](slime_bounce.gif).

Assign the [green](../assets/overworld/monsters/slime_green.tres), [blue](../assets/overworld/monsters/slime_blue.tres) or [red](../assets/overworld/monsters/slime_red.tres) SpriteFrames to an AnimatedSprite2D and play `idle_down`, `idle_up`, `idle_left` or `idle_right`. The editable source has a three-frame tag for each color and facing. [Open in Aseprite](overworld_slimes.aseprite).

## Slime battlers

Each down-facing battler has a 56 × 56 still and a three-frame horizontal strip. The body squashes and stretches two pixels at the crown while its base stays at (28, 56). The loop uses the overworld timing of 160, 200 and 160 ms. [Preview the battle idles](slime_battlers.gif).

Play `idle_down` on the [green](../assets/battlers/slime_green.tres), [blue](../assets/battlers/slime_blue.tres) or [red](../assets/battlers/slime_red.tres) SpriteFrames. The [Aseprite source](slime_battlers.aseprite) has a tag for each battler and separate layers for the body, reflections, expression and head ornament.

The opponent’s slash plays once over the struck party portrait. Its five 32 × 32 cells share a center pivot at (16, 16) and run for 285 ms. The portrait animation controls the shake and damage number separately. [In-game preview](portrait_hit.gif) · [Editable Aseprite source](slash.aseprite) · [Godot sprite sheet](../assets/effects/slash.png)

## Forest tileset

[View the clearing with the party at overworld scale](forest_preview.png). Open [the sample scene](../game/forest_clearing.tscn) and press **F6** to inspect it in Godot. Assign [forest.tres](../assets/overworld/forest/forest.tres) to a TileMapLayer to paint another map.

Paint the meadow first. On a layer above it, choose **Terrains → Dirt trail → Connect** for bends, branches and wider clearings. The 47 trail shapes cover outer and inner corners. Grass tufts, leaf litter, flower drifts and loose stones can be painted over either surface.

The **Alders and undergrowth** source includes a single alder, a staggered two-tree brush and a young fir. For a continuous grove, place the left edge, repeat the center brush and finish with the right edge. The two deep-canopy fills extend the grove to the north. Place the tall brushes and the split boulder by their bottom-left cell. Their texture offsets position the crowns and rock faces above that cell.

### Wooden houses

[View the roof courses and wall panels side by side](forest_house_modules.png). The **Log cabin** and **Timber cottage** use the same coordinates. Keep walls and roofs on separate layers to replace either part independently.

| Part | Atlas coordinates, starting at (0, 0) | Assembly |
| --- | --- | --- |
| Roof ridge | (0, 0), (1, 0), (2, 0) | Place the left end, repeat the middle to the desired width, then place the right end. An optional chimney replaces one middle tile at (5, 1). |
| Roof slope | (0, 1), (1, 1), (2, 1) | Insert this course between ridge and eave. Repeat it vertically for a taller roof. |
| Roof eave | (0, 2), (1, 2), (2, 2) | Finish with this roof-only course. Place the wall row directly below it. |
| Ground-floor wall | (0–4, 3) | Place left and right ends around any combination of blank, windowed and doored interior panels (columns 1–3). |
| Windowed ends | (3, 1), (4, 1) | Use these left and right end panels to fit windows in a narrow house. |
| Upper wall | (3, 0), (4, 0), (5, 0) | Repeat the middle between the end posts for an extra story. A window panel can replace a middle bay. |

The [Aseprite master](forest_tiles.aseprite) has a named slice for each of the seven atlas textures. Each exported sheet reserves one index each for transparency, ink `#000001`, warm light `#F89850`, and one accent from the overworld reference. The authoring grid is 16 × 16 with no gutters. After editing the slices, run `python3 art/export_forest.py` with Aseprite and ImageMagick on the path to rebuild the 2-bit PNGs.

## Guild residents

[Watch the guildmaster make his rounds](guildmaster_walk.gif) or see his [conversation portrait](guildmaster.png). The [editable walk frames](guildmaster.json) use a 16 × 16 grid with a foot pivot at (8, 16). Export three columns without padding. The [SpriteFrames resource](../assets/overworld/guildmaster.tres) loops poses 0, 1, 0, 2 at 160 ms each. The [portrait](guildmaster_portrait.json) has its own 32 × 32 grid.

[Stoica’s recruitment](stoica_recruitment.png) uses her existing overworld sprite and character portrait. The [bookshelf choice](yui_bookshelf.png) adds the star-covered volume from [item_icons.json](item_icons.json) to Yui’s bag if she takes it.

## Southgate

[See the town at 2×](southgate.png). Edit the 16 × 16 pixel grids in
[export_town.py](export_town.py) and run `python3 art/export_town.py`
with ImageMagick installed to rebuild [the atlas](../assets/overworld/town/town.png)
and [Godot TileSet](../assets/overworld/town/town.tres). Each tile has three
ink colors and transparency. The rows contain street and wall pieces, roofs,
signs and props, then paired roof corners. Flip the corners for right eaves.

[The layout](../game/story/town.gd) uses the project's Alderfall meadow,
flower and tree tiles under the buildings. Each house uses its door as the
anchor. The street layer is walkable and building tiles block movement.

## White Wolf Mountain

[See the alpha at the summit](white_wolf_mountain.png). Run
`python3 art/export_mountain.py` to rebuild the indexed sheets, animation
resources and item icons from their pixel grids. The [pass layout](../game/story/mountain.gd)
uses 16-pixel cells. The [mountain shader](../game/story/mountain_ink.tres)
maps the three inks to snow, stone and fir colors by atlas column.
