# JustBetter Character Pane

An addon for **World of Warcraft: Forever**. It adds to Blizzard's own character pane and
inspect window what they do not show, and changes nothing else about them.

At each gear slot:

- the **item level**, in the corner of the slot's box, coloured by how good the item is for the
  character's level: grey for gear long outgrown, through white, green and blue, up to purple
  for the best;
- the **enchant** beside the slot, in short text: "Crusader", "+7 Sta", "+4 SP, +24 Armor";
- a red **No enchant** where Forever allows an enchant and the item has none. This covers what
  is new in Forever: necklace enchants, off-hand enchants, Arcanums on head and legs, armor kits.

And the **average item level** of the worn gear, in the same colours: as an "Item Level" section
at the top of the character pane's stats list, the way retail shows it, and as a small figure
beside the trinkets on the inspect window.

The window keeps its look, its size and its tabs. Missing enchants are marked at the level cap
only, where gear is kept long enough to enchant, unless you choose otherwise.

## Settings

From version 0.2.0 the addon has a page in the game's Options window, under AddOns. Every
change shows at once.

- A switch each for the item level, the enchant text, the average item level and the
  "No enchant" marker.
- Item levels coloured by how high they are for the character (the default) or by the item's
  quality.
- The text size.
- Missing enchants marked below the level cap too.
- Which slots should have an enchant: tick shoulders once you have a use for the mantles,
  untick a slot you never enchant.

## Install

Download the zip of the latest version from the
[releases page](https://github.com/stdNullPtr/JustBetterCharacterPane/releases) and unpack it
into `World of Warcraft\_forever_\Interface\AddOns`, so that the folder
`JustBetterCharacterPane` sits there. A CurseForge page is on its way.

## Commands

| Command | What it does |
|---|---|
| `/jbcp` | Lists the commands |
| `/jbcp options` | Says where the settings page is (from 0.2.0) |
| `/jbcp color quality` | Colours item levels by the item's quality instead |
| `/jbcp color level` | Colours item levels by how high they are for the character (default) |
| `/jbcp refresh` | Reads every slot again |
| `/jbcp log [n]` | Shows the addon's last log lines |
| `/jbcp dump` | Saves what the game reports for every slot, for a bug report |

## Part of JustBetter

JustBetter addons each take one of Blizzard's windows and make it just better, without
replacing it.

## Licence

All rights reserved; see [LICENSE](LICENSE). You may download the addon from its official pages
and use it, free of charge. The code is public so you can read what you run.

World of Warcraft is a trademark of Blizzard Entertainment, Inc. This addon is not affiliated
with or endorsed by Blizzard Entertainment.
