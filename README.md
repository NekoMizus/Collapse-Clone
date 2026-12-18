# Pocket Parade

Pocket Parade combines a forest RPG with a rising-block puzzle game in Godot 4.8.

Press **F5** to open the title menu. Choose a mode with the arrow keys and **Enter**, or click or tap a card. **Settings** adjusts master, music, and sound effects volume independently and remembers each setting. **Delete all save data** clears every Story slot and Arcade unlock and restores all volumes to 100% after confirmation. [Preview the opening menu](art/opening_menu.png).

## Story mode

[Preview the forest opening](art/story_opening.png).

Choose one of three save slots to enter Alderfall Wood with Yui and her black cat, Kuro. **Save & exit** returns to the slot list. Choose **Delete** beside a saved story and confirm to free that slot for a new adventure. Story checkpoints keep your location, party, items, skill experience, and defeated enemies. Closing during a battle resumes from the forest checkpoint before the encounter.

Yui’s dialogue appears one syllable at a time with her voice. Press **Enter** or **Space**, or click anywhere on the map (including **Show line**), to reveal the rest immediately. Once the line is complete, press again to advance. Walk with **WASD**, the **arrow keys**, or a swipe across the map. Open **?** or press **Esc** while exploring for controls. Kuro follows Yui’s previous square around each turn.

Three slimes roam the 30 × 40 forest. The Fern, Dew and Ember Slimes have 48, 60 and 72 HP respectively. All three spot Yui within two walkable steps ahead or to either side, but only one step behind. Enemy sight increases by one step at Attack levels 10, 20, 30 and 40, up to six steps. A slime must be at least three tiles inside the screen to chase her. Face a slime at contact to deal 1 opening damage. If it catches Yui from behind, each conscious party member loses 1 HP. Side contact starts an even fight. Clear groups to attack. Each timed or manual row rise lets the slime strike a random conscious party member.

Face blocks use the pictured character’s Attack and the slime’s Defence. Damage is the number of blocks × Attack ÷ Defence, rounded to the nearest integer, with a minimum of 1. Each destroyed block independently has a 1 in 100 chance to count twice for damage, including plain blocks. Score and XP use the actual block count. Slimes use the same formula with a base of 1 and the target’s Defence. Each plain block deals 1 base damage. A fallen character’s color uses plain blocks until they recover.

Each slime attack independently rolls a **1 in 50** chance to double its damage and a **1 in 20** chance to slime its target. Slime blocks ordinary matches of that character’s color for three more successful row rises, automatic or manual. A fresh application resets the countdown. The status lasts only for that encounter.

Each recruit has a **special attack meter** in their battle stats. Clearing a block of their color adds 1%, and each HP they lose adds 3%. Every 50 steps in the forest adds 1% to each recruit’s meter. Charge and progress toward the next 50 steps carry between encounters and are saved with the party.

At 100%, a conscious character’s portrait catches fire. Click or tap it, or focus it and press **Enter**, to clear every block of their color on the board, including isolated and slimed blocks. The incoming row stays in the tray. The attack spends the meter and earns 1% back per block it clears. If the board has no blocks of that color, the character keeps their charge.

Click **Escape** in battle to try to return to the forest. Each point of Speed gives its side one chance in the draw. All recruited characters contribute their Speed, including fallen allies. If the enemy wins the roll, one random conscious ally loses exactly 1 HP.

Open **Bag** or press **I** while exploring to pause the forest and use items. Battles share the same 5×5 bag, accessible beside **Hint**. The bag starts empty. Each defeated slime drops one Gelatin. Select it and choose a recruit to restore up to 3 HP, including from 0 HP. In the forest, each use saves immediately, and the bag stays open until you select **Close** or press **I** or **Esc**. [Preview the bag](art/story_bag.png).

Each recruit’s maximum HP equals **10 × their HP level**. Recruits start with 10 HP. When a recruit’s HP level increases, their HP refills to the new maximum. Current HP carries through victories, retreats, board overflows and retries within the Story run. If the whole party falls, each recruit recovers to full HP. Against Fern or Dew, victory clears the slime from the forest. After a loss or retreat, Yui steps back to a nearby free square.

**The Ember Slime ends the opening.** Winning, losing all HP, overflowing the board or successfully escaping starts [Stoica’s rescue](art/ember_rescue.gif). You keep the skill XP you earned and receive Gelatin only for a win. The story pauses on Kuro’s line over black. Press **Enter** or **Space**, or tap to return to the slots. Choose **Replay rescue** to watch again. The trip to the Guild happens offscreen.

Edit the [map layers](game/story/alderfall.tscn) to paint the forest and the [actors](game/story/forest.tscn) to move slimes or tune their health. The [Story battle scene](game/story/battle.tscn) has its own [round rules](game/story/battle_round.gd) and [encounter settings](game/story/slime_encounter.tres).

### Battle experience

Match three or more connected blocks of one color. A group can contain any mix of shapes. Each suited face trains the pictured character and grants XP equal to the enemy’s level in that stat.

| Shape | Stat |
| --- | --- |
| ♠ Spade | Attack |
| ♦ Diamond | Speed |
| ♣ Club | Defence |
| ♥ Heart | HP |
| Square | No XP |

For example, clearing two Yui spades, one Yui diamond and one Yui square against the Dew Slime earns **4 Attack XP and 3 Speed XP for Yui**. All four blocks deal damage. The five shapes have equal draw odds. Unrecruited and fallen characters’ colors use blank versions of every shape. Blank blocks match, score and deal damage, and award zero XP. [Preview the block shapes](art/suit_blocks_preview.png).

A skill starts at level 1. The next level costs **10 × its current level** XP. Excess XP carries forward. XP is awarded on the clear and stays with the party across encounters, retreats and retries for the current Story run. Hover or tap a party portrait to see its levels and progress. Hover or tap the enemy to see its skill levels and XP multipliers. [Preview the battle stat panel](art/story_battle.png).

## Arcade mode

Choose **Arcade mode → Classic** to open the level grid. Level 1 starts with the original 20-row goal and an eight-second rise timer. Each of the next 11 levels adds two rows to the goal and one row per minute to the rise speed. Clearing a level immediately saves the unlock for the next one. Cleared levels can be replayed. The door icon returns to level selection.

Arcade deals squares, spades, diamonds, clubs and hearts with equal odds. Each block has a one-in-five chance to appear blank. Clear three or more blocks of one color joined along their edges, in any mix of shapes, blanks and faces. Every block scores 100 points, with a 1,000-point bonus for a full-board sweep. Arcade clears award no XP.

The opening menu’s **Styles** list takes an [ArcadeStyle resource](game/menu/classic.tres) for each available style. Each style has its own progress, round scene, and difficulty settings.

## Standalone Classic

Open [the Classic scene](game/main.tscn) and press **F6** to play its original row-survival challenge. [Watch the gameplay preview](art/classic_demo.gif).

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

## Classic encounters

Duplicate [the default encounter](game/classic_default.tres), edit it in the Godot Inspector and assign it to **Encounter** on the Classic scene root. Each new round takes a snapshot of the resource.

| Setting | Default | Meaning |
| --- | --- | --- |
| Rise speed | 7.5 | Rows per minute, equivalent to eight seconds per row |
| Rise increase | 0 | Extra rows per minute after every five successful raises, automatic or manual |
| Rows | 20 | Successful raises required to win |
| Favor | Neutral | Equal draw weights. A favored protagonist gets two tickets among five, and each other protagonist gets one |
| Grid X / Grid Y | 12 / 16 | Board width (3–32 columns) and height (4–32 cells) |
| Hint multiplier | 0.5 | Fraction of the best clear’s reward charged for the hint, including the sweep bonus. Zero makes hints free |

The **Enemy Stats** dictionary stores named integer values for the RPG battle system. For example, an encounter can carry a different health value for each enemy.

[Overworld sprites and animation reference](art/README.md#overworld-party)

## Run the rules tests

From the project directory, import assets once and run the GUT 9.6.0 suite.

```sh
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gexit
```

## Configuring overworld monsters

Select a monster in the Godot Inspector. **Pursues** lets it chase a visible party independently of its **Movement** setting. Turn pursuit off for a monster that follows its routine even when Yui approaches. Contact still triggers a battle.

Choose **Roam**, **Stand Still**, **Turn In Place** or **Patrol**. Turning rotates clockwise. Patrol visits **Patrol Offsets** in order and repeats. Each offset counts tiles from the spawn point. For example, `(2, 0)` followed by `(0, 0)` sends the monster two tiles east and back. Use walkable destinations. A monster waits if its next waypoint is occupied.

**Vision** sets front, right, back and left sight as percentages of the Attack-based range, rounded down to whole steps. Set a direction to zero for a blind spot. Directions rotate with the sprite. Exact diagonals use the front or back setting.
