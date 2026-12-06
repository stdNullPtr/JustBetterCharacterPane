# CurseForge listing

The text for the project page, kept here so the page and the repository say the same thing.
Change it here first, then paste it into CurseForge.

## Project fields

| Field | Value |
|---|---|
| Name | JustBetter Character Pane |
| Game | World of Warcraft, game version Forever |
| Summary | Item level and enchant next to every gear slot on Blizzard's own character pane and inspect window, with a red marker for missing enchants. Nothing restyled. |
| Licence | All Rights Reserved |
| Source | https://github.com/stdNullPtr/JustBetterCharacterPane |
| Issues | https://github.com/stdNullPtr/JustBetterCharacterPane/issues |

## Description

**JustBetter Character Pane** adds to Blizzard's character pane and inspect window what they
do not show, and changes nothing else about them. Same window, same size, same tabs.

At each gear slot you get:

- **Item level**, in the corner of the slot's box, coloured by how good the item is for the
  character's level: grey for gear long outgrown, through white, green and blue, up to purple
  for the best. One look shows the slot to upgrade next.
- **Enchant**, beside the slot, in short text: "Crusader", "+7 Sta", "+4 SP, +24 Armor".
- **No enchant**, in red, where an item could be enchanted and is not. It knows what is new in
  Forever: necklace enchants, off-hand enchants, Arcanums on head and legs, armor kits.

The stats list gets an **Item Level** section at the top, the way retail has it: the average
item level of everything worn, in the same colours. On the inspect window that average stands
beside the trinkets.

It works the same on the inspect window, so you can read another player's gear at a glance.

### Good to know

- Missing enchants are marked at level 60 only. Below that, gear is replaced too fast to enchant.
- Rings, trinkets, belts and shoulders are never marked: nothing, or nothing of general use,
  goes on them in the current phase.
- Enchant text comes from the game's own tooltips, so new enchants show up without an update.
  Short forms ("Sta", "SP") are English for now; other languages show the game's full text.
- No settings window yet. `/jbcp color quality` colours item levels by item quality instead,
  `/jbcp color level` switches back. `/jbcp` lists the commands.

### Part of JustBetter

JustBetter addons each take one of Blizzard's windows and make it just better, without
replacing it.

### Found a problem?

Open an issue on GitHub (link above). The form there says how to attach what `/jbcp dump`
saves, which shows what the addon read from the game.

## For 0.2.0 (not released yet)

The text above describes 0.1.1. When 0.2.0 is released, replace the last "Good to know" item
with this one:

- Everything can be switched in the game's Options window, under AddOns: each text on or off,
  item levels coloured by level or by item quality, the text size, missing enchants below
  level 60 too, and which slots should have an enchant. `/jbcp` lists the commands.

and change the first "Good to know" item to: "Missing enchants are marked at level 60 only
unless you choose otherwise. Below that, gear is replaced too fast to enchant."
