# Changelog

## Unreleased

- A settings page in the game's Options window, under AddOns. It has a switch for each thing
  the addon shows (item level, enchant, average item level, the "No enchant" marker), the
  choice between colouring item levels by level or by quality, the text size, whether missing
  enchants are also marked below the level cap, and which slots should have an enchant. Every
  change shows at once.
- The "No enchant" marker and the enchant text can be switched off separately.
- `/jbcp options` says where the settings are.

## 0.1.1 (2026-12-06)

- The item level now stands inside each slot's box, in its top left corner. The enchant keeps
  its place beside the slot.
- The average item level has moved. On the character pane it is now an "Item Level" section at
  the top of the stats list, the way retail shows it, and it scrolls away with the list. On
  the inspect window it is a figure with a small label beside the trinkets. (In 0.1.0 it was
  one line in the lower right corner of the character pane and on the header line of the
  inspect window.)
- An enchant written as a name with an amount in brackets shows the amount alone: a scope is
  "+7 Dmg".
- The text of the main hand and ranged weapon ends short of a button another addon puts beside
  it (Pawn's), instead of running over it.

## 0.1.0 (2026-12-05)

The first release.

- Item level and enchant text next to each gear slot of the character pane and the inspect
  window.
- The item level is coloured by how high it is for the character's level, from grey through
  white, green and blue to purple. `/jbcp color quality` uses the item's quality colour instead.
- The average item level of the worn gear, in the same colours: in the lower right corner of
  the character pane and on the header line of the inspect window.
- A red "No enchant" on items that could be enchanted in Forever and are not, at the level cap.
- A long enchant wraps onto a second line; an enchant with two effects lists both
  ("+4 SP, +24 Armor").
- Commands: `/jbcp color`, `/jbcp refresh`, `/jbcp log`, `/jbcp dump`.
