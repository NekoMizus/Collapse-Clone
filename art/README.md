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
