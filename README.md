# Pocket Parade

A one-level, classic-style puzzle game built in Godot 4.8. [Watch the gameplay preview](art/classic_demo.gif).

Open `project.godot` in Godot and press **F5** to play.

| Control | Action |
| --- | --- |
| Click the book to the left of Pause | Open **How to play**. **Close book** or **Esc** returns to the round in its previous state. |
| Hover over a group | Highlight matching faces that can be cleared |
| Click or tap a group | Clear three or more matching faces connected along their edges |
| Click the next-row tray or **Raise row**, or press **Space** | Send the entire incoming row up early |
| Click **Ⅱ** or **▶**, or press **P** or **Esc** | Freeze or resume play in place |
| Click the circular **Restart** arrow | Start the level again with three rows and zero points |
| Click the **Escape** door-and-arrow icon | Exit the demo |

The 12 × 16 board opens with three full rows. The incoming row fills from left to right over eight seconds. Raise 20 rows to win. A bump that pushes a block above the top loses the round, including on the twentieth bump.

Each cleared block scores 100 points. Emptying the whole board in one clear earns another 1,000 points. Blocks fall into gaps, and empty columns close toward the center.

Each character has a quiet, rising cue that plays once when its group clears. Three blocks play at the original pitch. Each additional block raises the cue by two semitones, up to two octaves at 15 blocks. Pressing a lone block or a matching pair plays a softer, descending pluck. [Sound credits and licenses](assets/audio/CREDITS.md)

## Run the rules tests

From the project directory, import assets once and run the GUT 9.6.0 suite.

```sh
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gexit
```
