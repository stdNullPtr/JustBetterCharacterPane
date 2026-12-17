# JustBetter Character Pane

An addon for **World of Warcraft: Forever** that shows item levels and enchants on every gear slot of the character pane and the inspect
window.

![The character pane with item levels, enchants and the Item Level section](docs/images/character-pane.png)

## Features

- **Item level** in the corner of each slot, coloured by how good the item is for the character's level: grey for outgrown gear, then white,
  green and blue, up to purple.
- **Enchant** beside each slot, in short text: "Crusader", "+7 Sta", "+4 SP, +24 Armor".
- **Missing enchants** marked with a red "No enchant" on every item that can be enchanted in Forever, including necklaces, off-hand items,
  Arcanums on head and legs, and armor kits.
- **Average item level** of the worn gear, as an "Item Level" section at the top of the stats list and beside the trinkets on the inspect
  window.
- **Inspect window** support: read another player's gear at a glance.
- **Control panel** that stays open next to the character pane, so every change is visible as you make it.
- **Minimap button**, compatible with addons that collect minimap buttons.

## Screenshots

| Inspect window | Control panel |
|----------------|---------------|
| ![The inspect window with item levels, enchants and the average item level](docs/images/inspect-window.png) | ![The control panel](docs/images/control-panel.png) |

## Installation

Install it from [CurseForge](https://www.curseforge.com/wow/addons/justbetter-character-pane), with the CurseForge app or by downloading the
file from the page.

To install it by hand:

1. Download the latest zip from CurseForge or from the [releases page](https://github.com/stdNullPtr/JustBetterCharacterPane/releases).
2. Unpack it into `World of Warcraft\_forever_\Interface\AddOns`, so that the folder `JustBetterCharacterPane` sits there.
3. Restart the game.

## Usage

Open the character pane or inspect a player. There is nothing to set up.

To change what is shown, open the control panel in any of these ways:

- click the minimap button,
- type `/jbcp`,
- press the button on the addon's page under **Options > AddOns**.

Drag the control panel anywhere; it remembers its position. Drag the minimap button around the minimap's edge to move it.

## Configuration

The settings as the control panel lists them:

<!-- generated:settings:start -->

| Section    | Setting               | Default      | Description                                                                                                                                                                 |
|------------|-----------------------|--------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Item level | Show item levels      | On           | Shows each item's level inside its slot, on the character pane and the inspect window.                                                                                      |
| Item level | Colour by quality     | Off          | Off: an item level is coloured by how high it is for the character's level, from grey through white, green and blue to purple. On: it has the colour of the item's quality. |
| Item level | Average               | On           | Shows the average item level of the worn gear: as an Item Level section at the top of the character pane's stats, and beside the trinkets on the inspect window.            |
| Enchants   | Show enchants         | On           | Shows each item's enchant in short text beside its slot.                                                                                                                    |
| Enchants   | Mark missing enchants | On           | Shows a red "No enchant" beside an item that could be enchanted and is not.                                                                                                 |
| Enchants   | Also below max level  | Off          | Off: missing enchants are marked only on a character at the level cap, since gear is replaced quickly before that. On: they are marked at every level.                      |
| General    | Text size             | 10 (8 to 14) | The size of the enchant text. The item level is one size larger.                                                                                                            |
| General    | Minimap button        | On           | Shows the button on the minimap's edge that opens this window. Without it, /jbcp opens the window, and so does the addon's page in the game's Options.                      |

<!-- generated:settings:end -->

**Defaults** in the control panel restores all of the above.

## Commands

<!-- generated:commands:start -->

| Command               | Description                                                          |
|-----------------------|----------------------------------------------------------------------|
| `/jbcp`               | Open or close the control panel.                                     |
| `/jbcp help`          | List the commands.                                                   |
| `/jbcp log [n]`       | Show the last n log lines (default 10).                              |
| `/jbcp refresh`       | Read every slot again.                                               |
| `/jbcp color level`   | Colour item levels by how high they are for the character (default). |
| `/jbcp color quality` | Colour item levels by the item's quality.                            |
| `/jbcp dump`          | Save what the game reports for every slot (for bug reports).         |

<!-- generated:commands:end -->

## Notes

- Enchant text comes from the game's own tooltips, so new enchants appear without an update. The short forms ("Sta", "SP") are English;
  other languages show the game's full text.
- Rings, trinkets and belts are never marked: nothing can be put on them in the current phase.
- The control panel closes with its own button, the minimap button or `/jbcp`, not with Escape.

## Reporting issues

Open an [issue](https://github.com/stdNullPtr/JustBetterCharacterPane/issues). The issue form explains how to attach the output of
`/jbcp dump`, which shows what the addon read from the game.

## License

All rights reserved; see [LICENSE](LICENSE). You may download the addon from its official pages and use it free of charge. The source is
published for transparency.

World of Warcraft is a trademark of Blizzard Entertainment, Inc. This addon is not affiliated with or endorsed by Blizzard Entertainment.
