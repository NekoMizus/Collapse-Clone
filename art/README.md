# Pocket Parade art

Browse [editable originals](source/) and [previews](previews/) by subject. The [export scripts](tools/) write to [assets](../assets/), where Godot loads the finished art. Run the commands below from the project root. The [gameplay guide](guide/) has its own captions and description.

## Character blocks & pastel board art

[View the asset sheet at native board size](previews/board/block_sheet.png).

Each character has two 32 × 32 px PNGs with a centered pivot at (16, 16). The frame tags in [character_blocks.aseprite](source/board/character_blocks.aseprite) match the PNG filenames. Hide **Enamel tile** and **Hover glints** to export just the heads. The character references are in `.ai/characters/`.

| Character | Default | Destroyable hover |
| --- | --- | --- |
| Patricia | [patricia.png](../assets/blocks/patricia.png) | [patricia_hover.png](../assets/blocks/patricia_hover.png) |
| Riku | [riku.png](../assets/blocks/riku.png) | [riku_hover.png](../assets/blocks/riku_hover.png) |
| Stoica | [stoica.png](../assets/blocks/stoica.png) | [stoica_hover.png](../assets/blocks/stoica_hover.png) |
| Yui | [yui.png](../assets/blocks/yui.png) | [yui_hover.png](../assets/blocks/yui_hover.png) |

Use the hover texture for every block in the group the pointer can clear. Use the default texture for an ineligible block or when the pointer leaves the group. [Compare the states on a sample board](previews/board/block_hover_preview.png).

Slimed face tiles use a translucent green coating with a dripping edge. The four columns follow the board’s character order, and the coat has its own editable layer. [Aseprite source](source/board/slimed_blocks.aseprite) · [Godot sheet](../assets/blocks/slimed_faces.png)

Story battles also use four 32 × 32 enamel suits. Each character has a compact portrait that leaves the outline visible. Blank versions carry a small stamped suit in the center. [Compare the suits and squares](previews/board/suit_blocks_preview.png).

The suit atlas groups its columns by spade, diamond, club and heart. Each group contains Patricia, Riku, Stoica and Yui in that order. From top to bottom the rows show blank, highlighted blank, face, highlighted face and slimed face. The artwork uses the project’s character designs and block colors. The editable file separates the enamel, stamps, portraits, glints and slime into layers. [Aseprite source](source/board/suit_blocks.aseprite) · [Godot atlas](../assets/blocks/suit_blocks.png)

[Color bombs](previews/board/bombs_preview.png) use the same four character columns, with normal, hover and slimed rows. Render the [editable pixel grids](source/board/bombs.json) in Pixel Art Studio with four columns and zero padding to rebuild the [16 × 16 tile atlas](../assets/blocks/bombs.png). The board displays each tile at double size.

The [black bomb](previews/board/black_bomb_preview.png) uses a dark body and a cream hover ring. Render its [16 × 16 grids](source/board/black_bomb.json) with two columns and zero padding for the [normal and hover atlas](../assets/blocks/black_bomb.png).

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

[pastel_ui.aseprite](source/ui/pastel_ui.aseprite) contains named slices for all nine UI textures. The frame and button slices store their nine-patch centers. The [shared theme](../assets/ui/) sits alongside the [board pieces](../assets/ui/board/), [icons](../assets/ui/icons/) and [cursor textures](../assets/ui/cursor/).

The pastel cursor uses a 27 × 28 arrow and pointing glove with click points at (1, 1) and (8, 1). A separate 11 × 11 star takes its color from the particle emitter. The three named slices export directly to the UI textures. [Aseprite source](source/ui/pastel_cursor.aseprite) · [Idle star rain preview](previews/ui/cursor_preview.gif)

## Story gear

The [empty gear slots](previews/ui/story_gear.png) use three original 16 × 16 icons in muted plum, rose and cream. Edit the indexed grids in [export_gear_slots.py](tools/export_gear_slots.py) and run `python3 -B art/tools/export_gear_slots.py` to rebuild them. The [slot scene](../game/story/party/gear_slot.tscn) centers the icons at 3× scale and swaps in [full-color items](previews/ui/story_gear_equipped.png) when worn.

## Flint’s Forge

The [blacksmith’s workshop](previews/southgate/blacksmith.png) uses Southgate’s interior tiles, hearth and crossed swords. [The scene](../game/story/overworld/southgate/blacksmith.tscn) places Flint behind the anvil and hammer, with the four wearable pieces on the wall and table. Flint faces down with his feet at (8, 16).

Edit the original 16 × 16 two-bit grids in [export_blacksmith.py](tools/export_blacksmith.py) and run `python3 -B art/tools/export_blacksmith.py` to rebuild all eight PNGs. Both shops share the coin icon. The [forge menu](previews/ui/forge_menu.png), bag and character sheet use the same gear icons.

## Ivy’s Apothecary

[Ivy’s shop](previews/southgate/apothecary.png) uses the Southgate interior tiles with two 32 × 16 bottle shelves and a 16 × 16 mortar. Ivy faces down with her feet at (8, 16). The [counter menu](previews/ui/medicine_menu.png) and bag share the 16 × 16 Mint Salve and Star Elixir icons.

Edit the original two-bit grids in [export_apothecary.py](tools/export_apothecary.py) and run `python3 -B art/tools/export_apothecary.py` to rebuild all six PNGs. The [shop scene](../game/story/overworld/southgate/apothecary.tscn) places the sprites over the tile layers.

## Mission board

The [Guild notices](previews/ui/mission_board.png) show the boss’s existing overworld portrait over a 76 × 32 landscape at 3× scale. Each landscape uses three inks and transparency over the destination’s sky color. Edit the pixel grids in [export_missions.py](tools/export_missions.py) and run `python3 -B art/tools/export_missions.py` to rebuild the [four backgrounds](../assets/ui/missions/). The [card scene](../game/story/missions/mission_card.tscn) keeps the portrait, labels and controls separate.

## Overworld party

[Preview all five party sprites](previews/overworld/overworld_preview.gif). Each character has a 48 × 64 indexed PNG with 16 × 16 cells. The rows face down, up, left and right. Each row contains the standing pose and two steps. The walking loop plays columns 1, 2, 1, 3 at 160 ms per frame. The feet share a bottom-center anchor at (8, 16).

| Character | Identifying details | Accent | Sheet | Editable source |
| --- | --- | --- | --- | --- |
| Yui | Long pigtails, cheek patch and skates | Pink `#F39BAE` | [PNG](../assets/overworld/party/yui.png) | [Aseprite](source/overworld/yui_overworld.aseprite) |
| Stoica | Floppy ears, wand and bell sleeves | Blue `#5048F8` | [PNG](../assets/overworld/party/stoica.png) | [Aseprite](source/overworld/stoica_overworld.aseprite) |
| Patricia | Jeweled tiara, long hair and neck bow | Red `#F83808` | [PNG](../assets/overworld/party/patricia.png) | [Aseprite](source/overworld/patricia_overworld.aseprite) |
| Riku | Cat-eared hood, scarf and sword | Gray `#686868` | [PNG](../assets/overworld/party/riku.png) | [Aseprite](source/overworld/riku_overworld.aseprite) |
| Kuro (Riku’s cat form) | Black fur, rose collar and bell | Rose `#E88F98` | [PNG](../assets/overworld/party/cat.png) | [Aseprite](source/overworld/cat_overworld.aseprite) |

The 2-bit PNGs use transparent index 0, ink `#000001`, skin `#F89850` and one accent. Kuro uses the skin color for his eyes and bell.

Each Aseprite file has four walk tags. The first and third frames of each tag share the standing pose through linked cels. To rebuild the PNG, export frames 1, 2, 4 / 5, 6, 8 / 9, 10, 12 / 13, 14, 16 in three columns without trimming or padding. Keep the four palette entries in order when packing the PNG at 2 bits per pixel.

For Godot, assign the character’s [SpriteFrames resource](../assets/overworld/party/) to an AnimatedSprite2D. Play `idle_down` or `walk_down`, substituting `up`, `left` or `right` for the other facings. With Centered enabled, an Offset of (0, -8) places the node origin at the feet.

## Ember Slime rescue

[Watch the rescue](previews/overworld/ember_rescue.gif) or play [the scene](../game/story/cutscenes/ember_rescue.tscn) with **F6** in Godot. The [Aseprite file](source/overworld/ember_rescue.aseprite) uses the same pixel scale as the walk cycles, with extra space for the fall and raised wand. Export the [sheet](../assets/overworld/alderfall/ember_rescue.png) in five columns without trimming. Each 24 × 20 pose has a bottom-center anchor at (12, 20). Frames 1–6 show Yui falling, 7–10 cover Stoica’s cast, 11–14 show the kiss, and 15 is the floating heart. Frames 16–18 show Stoica sagging after the spell and 19–23 show her tired steps to the right and down toward Yui’s skates. Godot draws the spell separately.

## Stoica’s special attack

[Watch the battle cut-in](previews/battle/stoica_special.gif). Stoica fires a beam to the right and doubles over as the last of her mana fades. Yui skates over. The camera cuts in for their kiss, then pulls back as Stoica’s wand lights up again.

The [Aseprite timeline](source/battle/stoica_special.aseprite) keeps the backdrop, Stoica, Yui and magic on separate layers. Each character uses black, white, a skin tone and one accent plus transparency. The figures fit 56 × 56 cells in the wide shot and double in size for the close-up. The [battle overlay](../game/story/battle/stoica_cut_in.gd) plays 80 frames at 20 fps. The chime starts on frame 46, the first frame of the kiss.

Export the [transparent sheet](../assets/effects/stoica_special.png) in eight columns with no trimming or padding. Keep the opening blank frame so the sound stays in sync.

```sh
aseprite -b art/source/battle/stoica_special.aseprite --sheet-type rows --sheet-columns 8 --sheet assets/effects/stoica_special.png
```

## Yui’s special attack

[04 Heel Roll](previews/battle/yui_star_skip/04-heel-roll.gif) is Yui’s
[battle cut-in](../game/story/battle/yui_cut_in.gd). Her heart charges on
frame 11, the beam fires on frame 21 and the peace sign starts on frame 42.
The board waits until the 48th frame finishes before clearing Yui’s blocks.

Export the [selected Aseprite timeline](source/battle/yui_star_skip/04-heel-roll.aseprite)
with the Petal Wish layer visible for the [game sheet](../assets/effects/yui_special.png).

```sh
aseprite -b art/source/battle/yui_star_skip/04-heel-roll.aseprite --sheet-type rows --sheet-columns 8 --sheet assets/effects/yui_special.png
```

### Star Skip revisions

[Compare the five revisions](previews/battle/yui_star_skip/index.html)
with the original Star Skip or [view the pose sheet](previews/battle/yui_star_skip/comparison.png).
The viewer opens on frame 13 of Heel Roll. Choose a frame under **Takeoff**, **Landing**
or **Peace sign**, then press **1–5** to switch versions or **0** to see
the original. **Replay** plays the full attack from frame 1.

In the [layered timelines](source/battle/yui_star_skip/), frames 9, 11–13
and 34–35 change Yui’s legs and skates. Frames 42–48 shorten the fingers
around her winking eye. The other 35 frames match the original. Each
version runs for 3.84 seconds on the same Petal Wish background.
Use the export commands below with `yui_star_skip` in both paths and
the matching filename, such as `01-soft-glide`.

### Five full-body takes on Petal Wish

[Play the five animations](previews/battle/yui_petal/index.html) or
[compare their poses](previews/battle/yui_petal/comparison.png). Pick a
moment below the player, then use the arrow keys to compare it across
takes. **Yui only** hides the effects. Switch off **Petal Wish** to see
the transparent areas.

Each [Aseprite timeline](source/battle/yui_petal/) keeps Yui at the scale
of Stoica’s wide shot. The five openings are a twirl, a skating dash, a hop,
a spin and a hover. All five end with a wink and a peace sign. Each frame
lasts 80 ms. The GIFs include the sky from take 05 of the first set.
The foreground and Yui sheets use black, white, skin `#F49A69`, pink
`#E43D79` and transparency. These are previews for choosing an animation.

Export untrimmed 224 × 92 frames in eight columns. Keep the layer filters
before the Aseprite filename.

```sh
name=01-star-skip
source_file="art/source/battle/yui_petal/$name.aseprite"
out=art/previews/battle/yui_petal
aseprite -b --ignore-layer "Petal Wish" "$source_file" \
  --sheet-type rows --sheet-columns 8 --sheet "$out/frames/${name%%-*}.png"
aseprite -b --ignore-layer "Petal Wish" --ignore-layer "Petals" --ignore-layer "Floor" \
  --ignore-layer "Heart and beam" --ignore-layer "Sparkles" "$source_file" \
  --sheet-type rows --sheet-columns 8 --sheet "$out/poses/${name%%-*}.png"
aseprite -b "$source_file" --scale 4 --save-as "$out/$name.gif"
```

### First ten takes

Open the [ten takes](previews/battle/yui_special/index.html) locally or
[compare the three main poses](previews/battle/yui_special/comparison.png).
Pick **Heart**, **Beam**, **Recoil**, **Peace** or **Wink** to pause at that
moment. Use the arrow keys to compare it across takes. Turn off **Battle
backdrop** to see the transparent areas. The battle and colored bands appear
only in the viewer and comparison sheet.

The [Aseprite timelines](source/battle/yui_special/) reuse Yui’s proportions,
skates and backpack from Stoica’s cut-in. Each take plays once at 20 fps.
The GIF previews loop at 4× scale. The drawings and spells share black,
white, skin `#F49A69` and pink `#E43D79`, with a separate transparent index.
The game does not load these alternatives.

To re-export a take, use ten columns of 224 × 92 pixels. Keep the center at
(112, 46) and include both empty end frames. If you change the timing,
update the frame count and pause positions in the viewer’s `takes` list.

```sh
name=01-valentine
source_file="art/source/battle/yui_special/$name.aseprite"
out=art/previews/battle/yui_special
aseprite -b "$source_file" --sheet-type rows --sheet-columns 10 --sheet "$out/frames/${name%%-*}.png"
aseprite -b "$source_file" --scale 4 --save-as "$out/$name.gif"
```

## Bestiary

[Watch the four walk cycles](previews/overworld/bestiary.gif) · [Compare field and battle idles](previews/battle/bestiary.gif) · [See a battle](previews/battle/story_battle.png)

The three slimes, two wolves, two foxes, rabbit, three crabs, seagull and sandcastle mimic each have two sheets. The same filename pairs a creature’s [overworld animations](../assets/overworld/monsters/) with its [battler](../assets/battlers/). The king crab design plays the Giant Crab in Shellbell Beach and uses the filename `giant_crab`.

| Aseprite source | PNG layout | Godot animation | Time per pose |
| --- | --- | --- | --- |
| [Overworld](source/overworld/monsters/) | 32 × 64, two 16 × 16 cells per row | `idle_down`, `idle_up`, `idle_left`, `idle_right` | 320 ms, 240 ms |
| Same sheet | Down, up, left, right from top to bottom | `walk_down`, `walk_up`, `walk_left`, `walk_right` | 160 ms each |
| [Battle](source/battle/monsters/) | 112 × 56, two 56 × 56 cells | `idle_down` | 640 ms, 320 ms |

Export each timeline in two columns with no trimming or padding. Preserve the 2-bit palette order of transparency, ink, warm light and creature color. Godot shares the two poses between idle and walk. The overworld foot anchor is (8, 16). The Alpha Wolf and Giant Crab use double scale. For menu icons, take the first frame of `idle_down` or the seagull’s `idle_left`.

Original creature artwork and animation by Codex for Pocket Parade, using the project’s palettes and the GSC pixel-art skill.

## Portrait damage

The opponent’s slash plays once over the struck party portrait. Its five 32 × 32 cells share a center pivot at (16, 16) and run for 285 ms. The portrait animation controls the shake and damage number separately. [In-game preview](previews/battle/portrait_hit.gif) · [Editable Aseprite source](source/battle/slash.aseprite) · [Godot sprite sheet](../assets/effects/slash.png)

## Femme Futile, the succubus nurse

[Watch both animations](previews/battle/succubus_nurse.gif). Her heart badge, swept horns and cherry hair carry across both sizes. The 2-bit sheets use ink `#000001`, peach `#FFD7AA`, cherry red `#E81F3E` and transparency. Peach doubles as the light color for the uniform and glass barrel.

| Use | Aseprite source | PNG sheet | Godot SpriteFrames |
| --- | --- | --- | --- |
| Overworld | [Four directions](source/overworld/succubus_nurse.aseprite) | [3 × 4 cells of 16 × 16](../assets/overworld/monsters/succubus_nurse.png) | [Idle and walk](../assets/overworld/monsters/succubus_nurse.tres) |
| Battle | [Syringe rider](source/battle/succubus_nurse.aseprite) | [4 cells of 56 × 56](../assets/battlers/succubus_nurse.png) | [Hover and wink](../assets/battlers/succubus_nurse.tres) |

Export both sheets without trimming or padding. The overworld rows face down, up, left and right, with the same foot pivot (8, 16) and 160 ms steps as the party. The battle sheet stores the center, low, high and winking poses. The `idle_down` animation uses a center pivot (28, 28) and plays two rises and falls with one wink every 2.56 seconds.

The [Guild Hall scene](previews/southgate/femme_futile.png) also uses a [16 × 8 syringe](source/southgate/time_syringe.aseprite) and a [16 × 24 older Stoica](source/southgate/stoica_older.aseprite). Stoica’s feet stay planted as the clock turns. The [cutscene script](../game/story/cutscenes/femme_futile.gd) draws the hands and hour marks and reverses their motion on victory. [See the battle](previews/battle/femme_futile.png).

<details>
<summary>Pose studies and prompts</summary>

Built-in ImageGen supplied the two design studies. The game sprites were redrawn on the native pixel grids in Aseprite.

**Battle**

> Design a single original retro JRPG battle sprite of an adult red-haired succubus nurse riding a gigantic flying syringe sidesaddle like a witch rides a broom. Charming mischievous smile, head turned three quarters toward viewer, black swept horns framing a folded nurse's cap with a red heart badge, full scarlet hair with windswept curls, pointed ear, black bat wings, tailored light nurse's dress with short puff sleeves, high collar, red piping, flared hem, little dark boots. One hand braced on the barrel, the other raised in a friendly wave. Clear seated pose, knees together, boots swinging forward. Needle points to the left and slightly up, thick glass barrel with red potion and measurement ticks, plunger sticking out at right. Strong iconic silhouette. Authentic chunky 8-bit JRPG pixel art as if a 56x56 sprite enlarged with nearest neighbor. Strictly THREE flat colors total, black ink, pale peach for skin, uniform and glass, and cherry red. Hand-placed bold black pixel outline one logical pixel thick, graphic pixel clusters. Transparent background. Center the whole sprite including the tip and plunger with clear padding. No shadow, scenery, separate decorations, letters or text.

**Overworld**

> Make one separate, very tiny, front-facing RPG overworld sprite of the same adult fantasy nurse on foot. Design a 16 by 16 pixel sprite shown at a large integer zoom. Authentic NES pixel art. Extremely simple chunky black pixel outline. The sprite is as wide as it is tall, head half of height, two dot eyes. In the 16x16 grid suggest the two black horns, heart badge on a nurse cap, cherry red locks, a light buttoned nurse's dress, dark shoes, tiny black bat wings. Use THREE flat colors only, black, peach and cherry red. Standing still with hands lowered, looking straight at us. No syringe, scenery, text, decoration, shading, frames or shadows. Transparent background.

</details>

## Alderfall Wood

[The High Hollow](source/maps/alderfall.tmj) uses the [Acorn Brook sheet](../assets/overworld/alderfall/acorn_brook.png). The [Godot tileset](../assets/overworld/alderfall/acorn_brook.tres) animates the brook and the well. Open [the playable forest](../game/story/overworld/alderfall/forest.tscn) with **F6** to check the opening path.

In Tiled, enable **Waypoints** to see the entrances, six glades and southern clearing. The **High ground** layers show the two terraces leading to the hut. Paint **Collision** on blocked cells and leave both lanes of each bridge and stair open. The [forest script](../game/story/overworld/alderfall/forest.gd) uses the named points for arrivals and slime positions. The opening rockfalls and return-visit signs live in the playable scene.

## Forest tileset sample

[View the clearing with the party at overworld scale](previews/overworld/forest_preview.png). Open [the sample scene](../game/story/overworld/alderfall/forest_clearing.tscn) and press **F6** to inspect it in Godot. Assign [forest.tres](../assets/overworld/alderfall/forest.tres) to a TileMapLayer to paint another map.

Paint the meadow first. On a layer above it, choose **Terrains → Dirt trail → Connect** for bends, branches and wider clearings. The 47 trail shapes cover outer and inner corners. Grass tufts, leaf litter, flower drifts and loose stones can be painted over either surface.

The **Alders and undergrowth** source includes a single alder, a staggered two-tree brush and a young fir. For a continuous grove, place the left edge, repeat the center brush and finish with the right edge. The two deep-canopy fills extend the grove to the north. Place the tall brushes and the split boulder by their bottom-left cell. Their texture offsets position the crowns and rock faces above that cell.

### Wooden houses

[View the roof courses and wall panels side by side](previews/overworld/forest_house_modules.png). The **Log cabin** and **Timber cottage** use the same coordinates. Keep walls and roofs on separate layers to replace either part independently.

| Part | Atlas coordinates, starting at (0, 0) | Assembly |
| --- | --- | --- |
| Roof ridge | (0, 0), (1, 0), (2, 0) | Place the left end, repeat the middle to the desired width, then place the right end. An optional chimney replaces one middle tile at (5, 1). |
| Roof slope | (0, 1), (1, 1), (2, 1) | Insert this course between ridge and eave. Repeat it vertically for a taller roof. |
| Roof eave | (0, 2), (1, 2), (2, 2) | Finish with this roof-only course. Place the wall row directly below it. |
| Ground-floor wall | (0–4, 3) | Place left and right ends around any combination of blank, windowed and doored interior panels (columns 1–3). |
| Windowed ends | (3, 1), (4, 1) | Use these left and right end panels to fit windows in a narrow house. |
| Upper wall | (3, 0), (4, 0), (5, 0) | Repeat the middle between the end posts for an extra story. A window panel can replace a middle bay. |

The [Aseprite master](source/overworld/forest_tiles.aseprite) has a named slice for each of the seven atlas textures. Each exported sheet reserves one index each for transparency, ink `#000001`, warm light `#F89850`, and one accent from the overworld reference. The authoring grid is 16 × 16 with no gutters. After editing the slices, run `python3 art/tools/export_forest.py` with Aseprite and ImageMagick on the path to rebuild the 2-bit PNGs.

## Guild residents

[Watch the guildmaster make his rounds](previews/southgate/guildmaster_walk.gif) or see his [conversation portrait](previews/southgate/guildmaster.png). The [editable walk frames](source/southgate/guildmaster.json) use a 16 × 16 grid with a foot pivot at (8, 16). Export three columns without padding. The [SpriteFrames resource](../assets/overworld/southgate/guildmaster.tres) loops poses 0, 1, 0, 2 at 160 ms each. The [portrait](source/southgate/guildmaster_portrait.json) has its own 32 × 32 grid.

[Stoica’s recruitment](previews/southgate/stoica_recruitment.png) uses her existing overworld sprite and character portrait. The [bookshelf choice](previews/southgate/yui_bookshelf.png) adds the star-covered volume from [item_icons.json](source/ui/item_icons.json) to Yui’s bag if she takes it.

[Patricia’s introduction](previews/southgate/patricia_recruitment.png) uses the same silk ribbon motif as the crates in [her room](previews/southgate/patricia_room.png). Look for the crown over her bed and on the left door in the [upstairs hall](previews/southgate/upstairs_hall.png). Run `python3 -B art/tools/export_patricia.py` to rebuild the [two 16 × 16 tiles](../assets/overworld/southgate/patricia.png) from the [editable grids](tools/export_patricia.py). The tiles use Patricia’s three overworld colors and transparency.

## Editing overworld maps in Tiled

Open a source map in Tiled 1.12.2. The embedded tilesets reference the game's PNGs.
Alderfall and Southgate use their sheet colors directly. Godot applies the other
outdoor palettes with shaders. The game loads the saved scenes directly.

| Source | Godot scene | Layers that block movement |
| --- | --- | --- |
| [alderfall.tmj](source/maps/alderfall.tmj) | [Alderfall Wood](../game/story/overworld/alderfall/alderfall.tscn) | Collision, plus opening rockfalls or trail signs |
| [town.tmj](source/maps/town.tmj) | [Southgate](../game/story/overworld/southgate/town.tscn) | Collision, plus actors in the town script |
| [beach.tmj](source/maps/beach.tmj) | [Shellbell Beach](../game/story/overworld/beach/beach.tscn) | Water, Dunes and Palms |
| [mountain.tmj](source/maps/mountain.tmj) | [White Wolf Mountain and its side cave](../game/story/overworld/whitewolf/mountain.tscn) | Rocks and CaveWalls |
| [den.tmj](source/maps/den.tmj) | [Bear Cave](../game/story/overworld/whitewolf/den.tscn) | Walls and Crystals |

After saving in Tiled, close the corresponding scene in Godot and run the following
from the repository root. Replace `town` with `alderfall`, `beach`, `mountain` or `den` as needed.
On a fresh checkout, run `godot --headless --import` once first.

```sh
godot --headless --script art/tools/import_maps.gd -- town
```

The [importer](tools/import_maps.gd) replaces the painted cells in matching
TileMapLayer nodes and updates existing named props and spawn positions. Commit
both the TMJ and TSCN. Reimporting overwrites Godot edits to those placements.
Keep the finite 16 × 16 grid, uncompressed CSV tile data, embedded tilesets
and layer names. Use horizontal or vertical flips. Choose the full scenery
pieces for multi-cell trees and the summit den.

Enable **Spawns** or Alderfall’s **Waypoints** in Tiled to see placement points. Keep node names in sync
with Godot. Materials, actor animations and cameras live in the scenes.
Doors, gates, interactive props and NPC dialogue have matching
cells in the field scripts. Update those coordinates too if moving them.
Edit indoor rooms directly in Godot.

## Southgate

[See the town at 2×](previews/southgate/southgate.png). The 74 × 58
[Swanheart layout](source/maps/town.tmj) uses Pocket Parade’s
[Rosebank atlas](../assets/overworld/southgate/rosebank.png) and matching
[Godot TileSet](../assets/overworld/southgate/rosebank.tres). Each 16 × 16
tile has up to three visible colors. The four extra rows at the bottom of
the atlas stagger the water and ripple cycles. Keep the animation frames
and durations in sync between the embedded tileset and the Godot resource.
The older `export_town.py` builds the retired town sheet.

Paint static obstacles on the hidden **Collision** layer. Keep all three
bridge decks and the two lanes under the south gate clear. The town script
reserves cells for the family, the practice teams and Bram. Bram follows
the **Streets** layer beside the Guild fountain.

Near the farm, [Nora](previews/southgate/nora_house.png) keeps ferns
by her open windows. Outside, [Poppy and Milo play keep-away with their
dad, Theo](previews/southgate/noras_family.gif). [Ben](previews/southgate/ben_house.png)
keeps his shutters closed against the morning noise. Follow the northwest lane east
to [Iris’s cottage](previews/southgate/iris_cottage.png). Wisteria hangs
under the eaves. [Inside](previews/southgate/iris_house.png),
the same vines hang above her books and bed. Inspect the album on the table
for a memory of the two neighbors as children.

Run `python3 -B art/tools/export_neighbors.py` to rebuild the six neighbors,
the ball, the dormer, the wisteria, the album and the heart rug from the
[editable grids](tools/export_neighbors.py). Each
16 × 16 character doubles as a dialogue portrait. Feet sit at (8, 16) and
the ball is centered at (8, 8). In [town.gd](../game/story/overworld/southgate/town.gd),
`PASS_SECONDS` sets the time for one throw. Two throws complete the loop.

Run `python3 art/tools/export_sparring.py` with ImageMagick installed to rebuild the [sparring animation](../assets/overworld/southgate/sparring.tres). The [training grounds](previews/southgate/sparring_grounds.png) sit southwest of the lake. The flags and runners use the **Spawns** points. Their dialogue cells are relative to `PITCH` in `town.gd`.

## White Wolf Mountain

[See the alpha at the summit](previews/overworld/white_wolf_mountain.png). Run
`python3 art/tools/export_mountain.py` to rebuild the terrain, sign and
item icons from their pixel grids. The [pass layout](source/maps/mountain.tmj)
uses 16-pixel cells. The [mountain shader](../game/story/overworld/whitewolf/mountain_ink.tres)
maps the three inks to snow, stone and fir colors by atlas column.

[See the lower cave](previews/overworld/bear_cave.png). Edit the 16 × 16 grids in
[export_cave.py](tools/export_cave.py) and run `python3 art/tools/export_cave.py`
to rebuild the cave monsters, loot, crystals and paw prints. Each monster
uses the same two-frame loops in the field and in battle. The [cave map](source/maps/den.tmj)
places the new details over the mountain’s existing rock and floor tiles.

## Shellbell Beach

[Preview the beach entrance at 3×](previews/overworld/shellbell_beach.png).
Run `python3 -B art/tools/export_beach.py` to rebuild the original
[2-bit grids](tools/export_beach.py) for the coast, drops and
sandcastle block. The five beach creatures and summoned guards use the
[bestiary sheets](#bestiary).

The [map](source/maps/beach.tmj) places sand and surf
beneath shells, starfish and dunes. Palms and the parasol sort by their
bases. The [terrain shader](../game/story/overworld/beach/beach_ink.tres)
maps the three inks by column of the [16-tile strip](../assets/overworld/beach/shore.png).
