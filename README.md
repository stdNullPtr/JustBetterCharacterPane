# JustBetter Character Pane

An addon for **World of Warcraft: Forever** that shows item levels and enchants on every gear
slot of the character pane and the inspect window. It adds to the default window and does not
restyle or replace it.

![The character pane with item levels, enchants and the Item Level section](docs/images/character-pane.webp)

## Features

- **Item level** in the corner of each slot, coloured by how good the item is for the
  character's level: grey for outgrown gear, then white, green and blue, up to purple.
- **Enchant** beside each slot, in short text: "Crusader", "+7 Sta", "+4 SP, +24 Armor".
- **Missing enchants** marked with a red "No enchant" on every item that can be enchanted in
  Forever, including necklaces, off-hand items, Arcanums on head and legs, and armor kits.
- **Average item level** of the worn gear, as an "Item Level" section at the top of the stats
  list and beside the trinkets on the inspect window.
- **Inspect window** support: read another player's gear at a glance.
- **Control panel** that stays open next to the character pane, so every change is visible
  as you make it.
- **Minimap button**, compatible with addons that collect minimap buttons.

## Screenshots

| Inspect window | Control panel |
|---|---|
| ![The inspect window with item levels, enchants and the average item level](docs/images/inspect-window.webp) | ![The control panel](docs/images/control-panel.webp) |

## Installation

1. Download the latest zip from the
   [releases page](https://github.com/stdNullPtr/JustBetterCharacterPane/releases).
2. Unpack it into `World of Warcraft\_forever_\Interface\AddOns`, so that the folder
   `JustBetterCharacterPane` sits there.
3. Restart the game, or type `/reload` if it is running.

## Usage

Open the character pane or inspect a player. There is nothing to set up.

To change what is shown, open the control panel in any of these ways:

- click the minimap button,
- type `/jbcp`,
- press the button on the addon's page under **Options > AddOns**.

Drag the control panel anywhere; it remembers its position. Drag the minimap button around
the minimap's edge to move it.

## Configuration

| Setting | Default | Description |
|---|---|---|
| Item level in each slot | On | Shows the item level inside each slot. |
| Coloured by quality | Off | Colours item levels by item quality instead of by how high they are for the character's level. |
| Average of the worn gear | On | Shows the average item level. |
| Enchant beside each slot | On | Shows the enchant text. |
| Mark missing enchants | On | Shows the red "No enchant" marker. |
| Below the level cap too | Off | Marks missing enchants at every level, not only at the level cap. |
| Slots that should have an enchant | All except shoulders | Chooses which slots are checked for a missing enchant. |
| Text size | 10 | Size of the enchant text, 8 to 14. The item level is one size larger. |
| Minimap button | On | Shows the minimap button. |

**Defaults** in the control panel restores all of the above.

## Commands

| Command | Description |
|---|---|
| `/jbcp` | Opens or closes the control panel. |
| `/jbcp help` | Lists the commands. |
| `/jbcp color level` | Colours item levels by how high they are for the character. |
| `/jbcp color quality` | Colours item levels by item quality. |
| `/jbcp refresh` | Reads every slot again. |
| `/jbcp log [n]` | Shows the last `n` log lines (default 10). |
| `/jbcp dump` | Saves what the game reports for every slot, for a bug report. |

## Notes

- Enchant text comes from the game's own tooltips, so new enchants appear without an update.
  The short forms ("Sta", "SP") are English; other languages show the game's full text.
- Rings, trinkets and belts are never marked: nothing can be put on them in the current phase.
- The control panel closes with its own button, the minimap button or `/jbcp`, not with Escape.

## Reporting issues

Open an [issue](https://github.com/stdNullPtr/JustBetterCharacterPane/issues). The issue form
explains how to attach the output of `/jbcp dump`, which shows what the addon read from the
game.

## About JustBetter

JustBetter addons each take one of Blizzard's windows and make it better without replacing it.

## License

All rights reserved; see [LICENSE](LICENSE). You may download the addon from its official pages
and use it free of charge. The source is published for transparency.

World of Warcraft is a trademark of Blizzard Entertainment, Inc. This addon is not affiliated
with or endorsed by Blizzard Entertainment.
