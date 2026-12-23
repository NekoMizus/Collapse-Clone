# Pocket Parade

Pocket Parade combines a forest RPG with a rising-block puzzle game in Godot 4.8.

Press **F5** to open the [title menu](art/previews/ui/opening_menu.png). Choose a mode with the arrow keys and **Enter**, or click or tap a card. To quit, choose **Exit game** below Settings and confirm.

**Settings** lets you change [Story difficulty](#story-difficulty) per save and adjust master, music and sound effects volume independently. **Delete all save data** clears every Story slot and Arcade unlock and restores all volumes to 100% after confirmation.

## Where to find things

In Godot’s FileSystem dock, start in **game** for scenes, scripts and settings. Open **assets** for the graphics and sounds those scenes use.

| To work on | Open |
| --- | --- |
| Title screen, mode selection and settings | [game/menu/opening_menu.tscn](game/menu/opening_menu.tscn) |
| Saves, music volume and cursor | [game/autoload/](game/autoload/) |
| Shared board rules, bombs and standalone Classic | [game/board/](game/board/) · [classic.tscn](game/board/classic.tscn) |
| Arcade levels and tutorial | [game/arcade/](game/arcade/) · [style settings](game/arcade/styles/) |
| Battle mode | [Practice scenes and setup](game/practice/) · [Enemy catalog](game/story/battle/enemy_catalog.gd) |
| Story progression | [game/story/story.gd](game/story/story.gd) · [story notes](STORY.md) |
| Daily missions | [Board and cards](game/story/missions/) · [Job details and daily selection](game/story/missions/missions.gd) |
| Maps, movement and NPCs | [game/story/overworld/](game/story/overworld/) · [sprites and tiles](assets/overworld/) |
| Locations | [Alderfall Wood](game/story/overworld/alderfall/) · [Southgate](game/story/overworld/southgate/) · [White Wolf Mountain and Bear Cave](game/story/overworld/whitewolf/) · [Shellbell Beach](game/story/overworld/beach/) |
| Combat and enemy stats | [game/story/battle/](game/story/battle/) · [encounters](game/story/battle/encounters/) |
| Party, skills and inventory | [party](game/story/party/) · [bag and hidden items](game/story/items/) · [item definitions](game/story/items/definitions/) |
| Conversations and story sequences | [dialogue](game/story/dialogue/) · [cutscenes](game/story/cutscenes/) |
| Music and sound effects | [assets/audio/](assets/audio/) · [credits](assets/audio/CREDITS.md) |
| Automated tests | [test/unit/](test/unit/) · [test/integration/](test/integration/) |

Outside Godot, [art/](art/README.md) holds [editable originals](art/source/), [export scripts](art/tools/) and [previews](art/previews/). Keep new scenes and their scripts together in the folder for the feature they belong to.

## Story mode

Explore Alderfall Wood with Yui and her cat, Kuro. In battle, clear groups of matching blocks to attack and build your party’s skills.

Left-click anywhere during a special attack or transformation to skip the animation. The move still takes effect.

Yui leads the party, followed by Kuro, Stoica and Patricia as they join. Riku travels as Kuro. The slowest recruit sets the walking pace. Speed adds 5% at level 2, about 9% at level 3 and 25% at level 10. The bonus approaches 50% at high levels. Pursuing monsters use the same curve.

Entering the Guild revives fallen allies and refills the whole party’s HP and special meters.

Once Stoica joins, inspect the [mission board](art/previews/ui/mission_board.png) to the right of the Guild Hall entrance. Compare three jobs, choose one and report to the Guildmaster after beating its boss. Sleep in Yui’s bed to see the next day’s postings. [Routes and rewards](STORY.md#daily-guild-missions)

Choose a save slot to start or continue. While exploring, press **Esc** or tap **?** to see the controls. Face an adjacent object and press **X**, click the map or use the controller’s bottom face button to inspect it. You can also search the tile underfoot for hidden items.

Outside battle, tap a character’s card at the bottom of the screen. The [empty gear slots](art/previews/ui/story_gear.png) show a sword, shield and breastplate for **Weapon**, **Shield** and **Armor**. Hover over a square to see the slot name. If you’ve [equipped an item](art/previews/ui/story_gear_equipped.png), the tooltip also shows its name and bonus.

Tap a square, pick a [matching item](art/previews/ui/story_gear_picker.png) from the bag and press **Equip**. Replacing gear or choosing **Unequip** returns it to the bag. Each change saves immediately.

Claws raise Attack. Shields and hides raise Defence. The Royal Carapace also grants the party +1 Defence while in the bag or worn by an active member. This extra bonus applies once across all copies. To make a drop wearable, set its **Gear Slot** and **Gear Bonus** under **Gear** in the item’s Inspector.

To change an item’s price, open its `.tres` file in [item definitions](game/story/items/definitions/) and expand **Guild Bench** in Godot’s Inspector. Set **Sale Price** to the number of coins paid per copy and save. The default is 5 coins. Enable **Key Item** to prevent sales at any price. Only the Magical Girl Manga has this enabled.

To change when hidden items return, open [hidden_items.tres](game/story/items/hidden_items.tres) in Godot. Under **Replenish** in the Inspector, set the number of nights each spot takes to refill after collection. Use **0** for a one-time find or **1** for the next morning. By default, the forest boulder and guild stool give Gelatin once. The guild crate and bag beside the skeleton in the mountain cave refill daily.

[Preview the forest](art/previews/overworld/story_opening.png) · [Preview a battle](art/previews/battle/story_battle.png)

### Crafting in Southgate

Enter either shop in [Southgate](art/previews/southgate/southgate.png) and face the shopkeeper or counter. Press **X** to see your coins, each recipe’s fee and where to find the materials. Red numbers show what you’re short of. To earn coins overnight, leave spare items on the Guild bench before bed.

**Make one** and **Forge one** each spend the listed coins and materials, put one item in your bag and save immediately. Equipped gear and goods on the bench stay put. To tune fees independently of resale prices, edit `RECIPES` in [story_party.gd](game/story/party/story_party.gd).

### Flint’s Forge

Cross the west bridge from the Guild and look for the [blacksmith](art/previews/southgate/blacksmith.png) by the glowing forge. The [forge menu](art/previews/ui/forge_menu.png) shows the slot and bonus for each piece. Tap a character’s card to equip it.

| Gear | Materials | Coins | Slot and bonus |
| --- | --- | ---: | --- |
| Coral Axe | 2 Crab Claws | 20 | Weapon, +2 Attack |
| Tide Shield | 2 Shells and 1 Crab Claw | 25 | Shield, +2 Defence |
| Scale Mail | 2 Snake Hides and 1 Bear Hide | 40 | Armor, +3 Defence |
| Frost Saber | 1 Frostfang and 1 Bear Claw | 50 | Weapon, +3 Attack |

### Ivy’s Apothecary

Cross the east bridge and look for the green flask sign above [Ivy’s shop](art/previews/southgate/apothecary.png). Her [recipe menu](art/previews/ui/medicine_menu.png) lists the effect of each dose.

| Medicine | Ingredients for one dose | Coins | Effect on one ally |
| --- | --- | ---: | --- |
| Mint Salve | 2 Gelatin | 5 | Restores 10 HP. |
| Bandage | 1 White Wolf Pelt | 5 | Stops bleeding in battle. |
| Mana Potion | 1 pair of Bat Wings and 1 Feather | 10 | Adds 25 points of special charge. |
| Star Elixir | 1 Snake Venom and 1 Silver Whisker | 20 | Restores 20 HP and adds 50 points of special charge. |

Use the salve, potion and elixir from your bag while exploring or fighting. The elixir works when either HP or special charge is low. If both are full, you keep the dose.

### Story difficulty

Pick an empty slot and choose a difficulty. **Normal** is selected by default. Backing out leaves the slot empty. To change an existing story, open **Settings** on the title screen and choose its slot under **Story difficulty**. Older saves start on Easy to preserve their original battles.

| Mode | How it plays |
| --- | --- |
| Easy | Original enemy stats and board timing. |
| Normal | Most enemies have 1.5× HP and timed rows rise 1.5× as fast as on Easy. |
| Hard | Twice Normal’s HP and row speed in most battles. |
| Scaled | Stronger active teammates face tougher enemies and faster rows. Resting companions sit out the calculation. |
| Adaptive | Starts with Scaled. Winning with little damage raises the challenge, especially if you clear large groups. Defeats and costly wins ease it. |

[Battle difficulty](game/story/battle/story_difficulty.gd) is set when the fight starts, so leveling up still helps during that fight. Adaptive remembers a rating per slot and adjusts the next battle by up to 30% above or 20% below Scaled. Escapes and fleeing enemies leave the rating unchanged.

Strategy still raises one row per clear. The Giant Crab and its guards get smaller HP increases because every hit summons another guard. Femme Futile already matches the party, so her HP and clock get smaller increases too. Difficulty leaves XP per block, drops and Arcade levels unchanged.

### Stolen time

Enter the [Guild Hall](art/previews/southgate/femme_futile.png) on days **5–7** to meet Femme Futile. Stoica joins this fight even if you left her upstairs. After a defeat, leave the hall and come back by the end of day 7 for a rematch. Victory ends the event for that save slot. Your assignment and any unclaimed reward carry over.

The [battle header](art/previews/battle/femme_futile.png) counts five rises per style. Look above Femme’s name to see what comes next.

- **Classic** raises a row every two seconds on Easy and faster at higher difficulties.
- **Strategy** starts with two damaging rows in quick succession. They count toward the five. Each clear raises another row.
- **Panic** brings back the timer and drops a block after each clear. Classic follows Panic.

Switching into Panic or back into Classic freezes your attacks for three seconds. Rows keep coming, so make room before the fifth rise.

### Lady Patricia

After beating Femme Futile, sleep in Yui’s bed and enter the Guild Hall to [meet Patricia](art/previews/southgate/patricia_recruitment.png). She joins the party at the end of the conversation. If you skip a day, she’ll wait for your next visit.

When companions go upstairs, invite them back in their rooms. In the [upstairs hall](art/previews/southgate/upstairs_hall.png), Patricia’s crown door is on the left, Yui’s bow door is in the middle and Stoica’s moon door is on the right.

## Battle mode

Choose **Battle mode** on the title screen to practice against any enemy or boss. Pick a region, then [select an opponent](art/previews/ui/battle_mode.png) or use **Random Enemy**. Crowns mark bosses. Press **Battle!** to start. Your Story saves and Arcade unlocks stay unchanged.

In [Change Setup](art/previews/ui/battle_setup.png), tap Patricia or Stoica to add them to Yui’s party. Choose a preset to set everyone’s skills, then adjust individual levels with **−** and **+**. Tap the options below to cycle through difficulty, opening, Kuro rescue, special meters and bag contents. Stoica always joins against Femme Futile.

Leave **Seed** blank for a random board or enter up to nine digits. **Rematch** restores the starting party, bag, difficulty and seed. The door icon ends practice even in the Guild Hall. Adaptive difficulty carries over between fights until you leave Battle mode.

## Bombs

In Arcade styles with rising rows and in Story, each block has a 1 in 60 chance of being a [color bomb](art/previews/board/bombs_preview.png). Tap the bomb itself to destroy every block of its color on the board. Tapping a regular block in the same horde clears the horde and consumes the bomb without detonating it. Hover to see which blocks will go. The incoming row stays out of the blast.

A blast counts as one clear. In Story, slime locks bombs of the affected color. Bombs deal damage and charge specials like squares, and cleared suits earn their usual XP.

### Black bombs

Tap a [black bomb](art/previews/board/black_bomb_preview.png) to clear a square around it, including diagonals. Hover to preview the affected blocks. Black bombs have their own 1 in 60 chance per block wherever color bombs appear. The blast stops at board edges, respects slime locks and consumes other bombs in its area without setting them off. A Strategy blast raises one row.

To test different sizes, double-click [black_bomb_settings.tres](game/board/black_bomb_settings.tres) in Godot’s FileSystem dock. Set **Radius** in the Inspector. The default of 1 covers 3×3 cells, 2 covers 5×5, and 3 covers 7×7. Enable **Force Opening Bomb**, save and run the game. Every new round except Puzzle starts with a black bomb in the middle of the opening stack. Turn off the checkbox and save when finished.

## Arcade mode

Choose **Classic**, **Strategy**, **Panic**, **Puzzle**, **Relapse**, **Slider**, **Gravity** or **Shuffle**. Each style has 12 levels with separate unlocks. Clearing a level immediately saves the unlock for the next one. Cleared levels can be replayed. The door icon returns to level selection.

Clear three or more blocks of one color joined along their edges. Every block scores 100 points, with a 1,000-point bonus for a full-board sweep. Arcade clears award no XP.

### Puzzle

Start with [Flower](art/previews/board/puzzle.png) and clear the whole picture within the click limit. Only successful clears spend a click. Blocks fall and empty columns close toward the center. No new blocks arrive, and there are no bombs or timers. You win if your last click empties the board. If blocks remain when you run out of clicks or matches, you lose.

Hints highlight the highest-scoring group and cost 10× the usual points. Try bringing smaller groups together before you clear them. Each [picture and click limit](game/arcade/puzzle_levels.gd) has a [tested winning sequence](test/unit/test_puzzle_round.gd).

### Rising rows

Each rising-row style starts with a replayable tutorial. Follow the yellow outlines to make a match and try both bombs. In Shuffle, find one more match on your own to finish. In the other styles, push the incoming row or rows. The opening layout, incoming rows, shuffles and Panic drops repeat on every tutorial restart. Timed rises wait until the last step. In Slider the rows move sideways from the start. In Gravity, keep playing through the first flip and push a row from the top.

Regular play starts at level 2 with a goal of 22 pushes. Each new level adds two pushes to the goal.

- **Classic** raises rows on a timer. The tutorial gives you eight seconds for the final row. Each level increases the speed by one row per minute.
- **Strategy** shows the entire next row and waits for your move. Each group you clear raises one row, regardless of group size. If you run out of matches, click the tray or **Raise row**, or press **Space**.
- **Panic** keeps Classic’s timed rows. Each successful clear, including a bomb blast, drops one random block into a column with room. It can be a color bomb or a black bomb. Clearing the whole board still earns the sweep bonus before the new block lands.
- **[Relapse](art/previews/board/relapse.png)** uses Classic’s timer. Each push brings in one row from the top and one from the bottom. Tap either tray, click **Push both** or press **Space** to push early. After a clear, blocks settle toward their own edge. Both stacks can pass the middle. You lose when they meet in any column, including when a column slides sideways. Red outlines mark gaps the next push will close. Clear blocks above or below them to make room.
- **[Slider](art/previews/board/slider.gif)** keeps Classic’s rising rows. Neighboring rows glide continuously in opposite directions. Blocks wrap around the sides and fall into gaps as they line up. Tap a moving group to clear it. When a block straddles the border, either half works.
- **[Gravity](art/previews/board/gravity.gif)** plays like Strategy. Each clear or manual push counts as one turn. After turn 10, the tray moves to the top and the blocks slide up to meet it. New rows push down until the tray returns to the bottom after turn 20. This cycle repeats. Each column keeps its block order, so uneven columns can form new matches. You lose if a push sends a block past the edge opposite the tray.
- **[Shuffle](art/previews/board/shuffle.gif)** waits for you to clear a group or tap a bomb. One row rises, then all the blocks trade places, including the new row. The stack keeps its shape. The tray shows what’s coming, and only a clear can raise it. If a shuffle leaves no moves, three blocks of one color come together to make a match.

These seven styles deal squares, spades, diamonds, clubs and hearts with equal odds. Each ordinary block has a one-in-five chance to appear blank. Any mix of shapes, blanks and faces can match by color.

The opening menu’s **Styles** list takes an [ArcadeStyle resource](game/arcade/styles/classic.tres) for each available style. Each style has its own progress, round scene, and difficulty settings.

## Standalone Classic

Open [the Classic scene](game/board/classic.tscn) and press **F6** to play its original row-survival challenge. [Watch the gameplay preview](art/previews/board/classic_demo.gif).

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

Duplicate [the default encounter](game/board/classic_default.tres), edit it in the Godot Inspector and assign it to **Encounter** on the Classic scene root. Each new round takes a snapshot of the resource.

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

Set **Species** to the exact opponent name in the [enemy catalog](game/story/battle/enemy_catalog.gd). Story and Battle mode share the entry’s combat sprite, base HP and encounter rules. The map sprite and movement settings belong to the overworld scene.

Select a monster in the Godot Inspector. **Pursues** lets it chase a visible party independently of its **Movement** setting. Turn pursuit off for a monster that follows its routine even when Yui approaches. Contact still triggers a battle.

Choose **Roam**, **Stand Still**, **Turn In Place** or **Patrol**. Turning rotates clockwise. Patrol visits **Patrol Offsets** in order and repeats. Each offset counts tiles from the spawn point. For example, `(2, 0)` followed by `(0, 0)` sends the monster two tiles east and back. Use walkable destinations. A monster waits if its next waypoint is occupied.

**Vision** sets front, right, back and left sight as percentages of the Attack-based range, rounded down to whole steps. Set a direction to zero for a blind spot. Directions rotate with the sprite. Exact diagonals use the front or back setting.
