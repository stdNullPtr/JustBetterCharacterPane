# JustBetter Character Pane

A World of Warcraft: Forever addon, the first of the owner's **JustBetter** series: one of
Blizzard's own windows, kept as it is, with the information players miss added to it. Public
repository, published on CurseForge. This file is the working agreement for Claude Code, which
writes and maintains the code and answers for its quality.

## Product

- On the stock **character pane** and the **inspect window**, at each gear slot: the item level
  inside the slot's box (top left corner, where bag addons draw it on bag items), and beside the
  slot the enchant in short text ("Crusader", "+10 Sta") or a red "No enchant" where Forever
  allows an enchant and the item has none. The average item level is a section in the stats
  list (character pane) or a badge by the trinkets (inspect window).
- **Blizzard's window stays as it is.** No reskin, no moved tabs, no replaced frames. The addon
  adds text, and one thing more that the owner asked for: the "Item Level" section retail has at
  the top of the stats list. That section is built from Blizzard's own template, art and font,
  and the stats list starts lower to make room. Whatever is added must look as if Blizzard had
  put it there (the owner: "it must blend like the current interface"). A feature that needs
  more than that is out of scope.
- **Standalone.** No dependency on, or code shared with, any other addon or any other project of
  the owner. **No code copied from other addons**: learn what the game's API does from them,
  write our own.
- Forever only (`## Interface: 16001`). No compatibility code for other game versions.
- Why it exists (CurseForge, 2026-12-04): the addons for Forever either mark a missing enchant
  without saying which enchant an item has, or show the enchant and restyle the whole window.

### Milestones

1. **0.1.1, released 2026-12-06** (tag `v0.1.1`, GitHub release with the zip; 0.1.0 of
   2026-12-05 was superseded a day later and is not the one for CurseForge): both windows,
   item level in the slot's box, enchant text beside it, missing marker, colour ramp, average
   item level, log and `/jbcp dump`. How the owner steered it, for the taste it shows:
   - Second layout pass (wider text, two-line wrap): "Looks good".
   - Asked for the item-level colour ramp ("from how shitty the item is up to some darkish
     purple"); saw it working.
   - Asked for a total and chose the **average item level** over a GearScore-style sum. Claude
     first put it on the header line; the owner, before seeing it: "Nah let's have it where the
     usual gearscore addon had it, lower right looks pretty nice". On the character pane it now
     hangs below the second trinket, under the spot where Pawn puts its button: "Looks right".
   - The inspect window has no room in that corner (38 below the second trinket, taken by the
     ranged weapon's text and Pawn's button), so there the average stays on the header line.
     The owner has not said anything about that window's placement.
   - The log of the approving session was not on disk when 0.1.0 was tagged; read afterwards,
     it is clean (no errors, no warnings).
   - **After the release the owner rejected the corner** (with a screenshot of
     "Item level 59.5" under Pawn's button): "hm no i dont like it, usually it sits good right
     on the left of the first trinket you know, right where the WOTLK gearscore addon was".
     Built as a figure with a small grey label, centred 63 left of the first trinket.
   - **The owner saw that and found it "somehow off"** (it floated over the model's legs), then:
     "OOH wait maybe retail style - edit the character stats pane and add a whole Item Level
     section blizzard style?? and the inspect screen keeps the same but closer to the corner?",
     and, with a screenshot of the stats pane: "it must blend like the current interface".
     Now: on the character pane the average is an Item Level section at the top of the stats
     list (`Average.lua`); on the inspect window the badge is right-aligned 26 left of the
     slots, around the gap between the two trinkets (lower would hit the ranged weapon).
     Seen in game 2026-12-05: "i think it looks good", health and mana rows intact.
   - Then two more requests. (1) "the section is fixed on top and not scrolled out of view
     with the scroll bar there, can we make it more natural": the section now slides with the
     wheel and hides while the list is scrolled (see `Average.lua`). (2) On the inspect window
     a hunter's "Scope (+7 Dmg)" ran over Pawn's button, and the owner asked whether the whole
     inspect window could be made larger. Answered: scaling adds no room and a true resize is
     a rebuild of Blizzard's window; fixed instead by showing such enchants as "+7 Dmg" and by
     narrowing an outer weapon's text when another addon's button is in its way.
     The scrolling was seen in game 2026-12-05 ("it does scroll now"), with one flaw: "at
     first the bar is not leveled with the new element". Blizzard's scroll bar hangs from the
     list's top edge; its top now hangs from a fixed frame of ours with the list's original
     rect, so it spans the box whatever the section does.
   - **A rule the owner had not asked for, added and removed the same day.** Those screenshots
     showed "Item Level 0.3" on a new character (the game counts empty slots as zero), and
     Claude, unasked, hid the average below level 10 (Blizzard's own
     `MIN_PLAYER_LEVEL_FOR_ITEM_LEVEL_DISPLAY`). The owner was testing the scroll bar on that
     very character: "uhhh its gone". Removed; the section shows at every level. **Do not
     change what the owner sees beyond what was asked, however sensible it looks: say what you
     noticed and ask.**
   - The pinned scroll bar was seen in game 2026-12-06: "the bar is not weird but it gets
     bigger as I scroll the new thing out of view", and "I guess its good enough if you cant
     do it perfectly". **Accepted limit:** the bar's handle grows over the first two notches,
     because its size is Blizzard's measure of how much of the list is in view, and the list's
     view grows as the section slides out. A handle that keeps its size needs a scroll bar of
     our own driving Blizzard's list, i.e. scrolling their list from our code: not safe here
     (see rule 10). Do not reopen this without a new idea.
   - In the same message the owner asked for the item level inside the item's box ("I think it
     will look better"). Done: top left corner of the slot, the corner Bagnon uses in the
     owner's bags; the enchant alone stays beside the slot, centred on it.
     Seen in game 2026-12-06: "Looks right". Released as 0.1.1 on that.
   - **Not confirmed by the owner or by a log at release time:** the inspect window's fixes
     (the scope shown as "+7 Dmg", weapon text ending short of Pawn's button). They are covered
     by tests only. The log does show the game's text for the scope, "Enchanted: Scope (+7
     Damage)", and no error or warning in any session up to 2026-12-06, the last one on a new
     client build (71309).
   - Lesson: three placements of the average were built before the right one; for anything
     that adds to the window, describe the placement and get a yes before building.
   - Not on CurseForge yet: the owner creates the project (see "Release").
2. **Settings page, built 2026-12-06 as 0.2.0-dev, not yet seen in game** (the owner: "Yes,
   build it"). A page "JustBetter Character Pane" in the game's Settings window, under AddOns
   (`Options.lua`): Gear slots (item level, colour by quality, enchant, text size 8 to 14),
   Average item level, Missing enchants (mark them, below the level cap too), and one switch
   per slot kind that can hold an enchant (12; waist, finger and trinket have none). Every
   change shows at once through `ns.ApplySettings()`.
   - The enchant text and the missing-enchant marker now have a switch each. Before, both hung
     on `showEnchant`, which had no switch.
   - A slot switch is saved only while it differs from `Rules.defaults`, so untouched slots
     follow the addon when a later phase changes what is expected.
   - With the average off at start-up nothing is built in the stats box; the section is built
     the first time the switch goes on. Known gap: built while the stats list is scrolled away
     from its top, the section is in view until the next scroll puts it right (our code may
     not ask the list where it is, rule 10).
   - To check in game: the page is there and its controls work; the log line
     `options|settings page registered, rows made ...` says whether the client has
     `CreateSecureDelegate`; no "action blocked" message after using the page and then the
     game's own settings search; the slider shows its number.
   - Still owed after the owner's yes: **pictures in the README** (owner, 2026-12-06: "let's
     put some images in the end, don't forget. In the README"): ask for fresh screenshots of
     the character pane, the inspect window and the settings page, crop out other players'
     names, keep them in `docs/images/`.
   - At the 0.2.0 release the CurseForge text changes too: see the end of `docs/curseforge.md`.
3. Packager and languages: wire the BigWigs packager once the CurseForge project id exists, word
   lists for other languages, screenshots for the listing.

## Rules

1. **Every commit passes `tools/check.ps1`.** The pre-commit hook and CI run it. Never use
   `--no-verify`, never weaken a check to get a commit through, never disable a diagnostic per
   file. A real gap in the type definitions gets one documented entry in `.luarc.json`.
2. **No hardcoded game data when the game can tell us.** Enchant text comes from the item's
   tooltip, item levels and quality colours from the API. Where the game exposes nothing (which
   slots can be enchanted), the value goes in one data file with its source and date (`Rules.lua`).
3. **Verify before building on it.** Forever is not Classic. A fact comes from the pinned API
   lists, Blizzard's UI source or a run in game, and is recorded under "Client facts" with which
   of the three it was.
4. **No outside libraries** (no Ace3, no LibStub).
5. **No Node, npm or Python.** Tools are PowerShell and LuaJIT scripts, pinned by version and
   SHA-256 in `tools/setup.ps1`.
6. **Every string the player sees comes from `Locales/enUS.lua`.** A test fails for an undefined
   or unused key.
7. **Logic the game is not needed for is pure and tested** (`ItemLink`, `EnchantText`, `Rules`,
   `Log`). Game calls live in `Gear`, `Pane`, `Average`, `Options`, `Debug`, and
   `tests/smoke_spec.lua` runs all of it
   against a stand-in client (`tests/fake_game.lua`). Add what a new feature calls to the
   stand-in; it is strict, so a missing method fails the test.
8. **Log state changes, not events.** Nothing per frame, nothing per raw event. A development
   build (`dev` in the TOC version) also logs each change of what a slot shows and saves a dump
   of every slot when a window first opens; a release build does neither.
9. **Stay cheap inside Blizzard's updates.** The addon runs in a hook on Blizzard's slot redraw,
   which fires for every slot on every bag update. The unchanged case must stay one table lookup
   and one comparison (`show` in `Pane.lua`). No `OnUpdate`.
10. **Never taint.** No writes to Blizzard's frames or tables, no replaced functions (only
    `hooksecurefunc` and `HookScript`), and no call that opens a Blizzard panel from our code.
    One exception, in `Average.lua`: the top anchor of the stats list is moved, to make room for
    the Item Level section and to slide that section in and out, and the top anchor of the
    list's scroll bar is hung from a frame of ours so that the bar keeps its full height. **Never add an entry to
    Blizzard's stat tables or to the list's data** (`PAPERDOLL_STATCATEGORIES`, the scroll
    box's element data): Blizzard's stat code would read it and run tainted from then on, and
    on this client tainted code may not touch hidden values, which health and mana are. For the
    same reason **never ask the stats list for a size or position from our code** (`GetHeight`,
    `GetDerivedScrollOffset` and the like): Blizzard's own comment says such calls can
    dispatch the list's `OnSizeChanged` on the spot, which would lay the list out, and fill
    its rows, inside our tainted call. What our code needs to know about the list's scrolling
    it is told through the list's `OnScroll` callback.
    **The settings page gets its rows only through `Settings.RegisterInitializer`**, never
    through `Settings.CreateCheckbox`, `CreateSlider` or `CreateDropdown`: those add the row
    to the page from our own code, and the game's settings search then reads a page an addon
    wrote (see "Client facts"). The stand-in client has none of the three, so a test fails
    for them.
11. Follow Blizzard's addon policy: free of charge, readable code, no in-game ads.

### Code style

- StyLua decides formatting (4 spaces, 120 columns, double quotes). Do not hand-format.
- Each file starts `local ADDON_NAME, ns = ...` (or `local _, ns`). The only globals written are
  `JustBetterCharacterPaneDB` and the slash command names. A global that may not exist is read
  with `ns.Global(name)`.
- Comments say why, or what the game does that is not obvious. No comments restating code.

## Commands

All from the repo root (`powershell -NoProfile -ExecutionPolicy Bypass -File ...`).

| Command | Purpose |
|---|---|
| `tools/setup.ps1` | Download pinned tools into `tools/bin` and `tools/vendor`, set the git hook path. Run once per clone. |
| `tools/check.ps1` | Format check, lint, type check, tests. `-Fix` reformats. |
| `tools/link.ps1` | Junction `AddOns\JustBetterCharacterPane` -> `JustBetterCharacterPane/`. `-Remove` undoes it. |
| `tools/package.ps1` | Build the release zip in `dist/` from the TOC's version. |
| `luajit tools/gen-globals.lua` | Regenerate `.luacheck-wow.lua` after changing the pinned API-list commit. |
| `luajit tools/saved.lua log [n]` | Read the addon's log from the game's saved file. |
| `luajit tools/saved.lua debug` | Read the slot dumps: slot positions, item strings, tooltip lines, text shown. |

In game: `/jbcp` (help), `/jbcp color level` or `quality`, `/jbcp log [n]`, `/jbcp refresh`,
`/jbcp dump`, `/jbcp options` (says where the settings page is; it does not open it, rule 10).
`luajit tools/saved.lua settings` prints the saved settings.

## Layout

- `JustBetterCharacterPane/` is the addon and the junction target. Only files the game needs.
  - `Core.lua`: start-up, saved data and default settings, `ns.On`, `ns.Command`, `ns.Safe`
    (every entry point runs through it; an error is logged once, never raised into Blizzard's code).
  - `ItemLink.lua`, `EnchantText.lua`, `Rules.lua`, `LevelColor.lua`, `Log.lua`: pure.
    `LevelColor` is the ramp for the item level's colour: item level minus the wearer's level,
    blended through the client's five quality colours (grey at -15, white -10, green -5, blue 0,
    purple +10 and above). The owner asked for it ("from how shitty the item is up to some
    darkish purple", as GearScore-style addons do); the quality colour stays available.
  - `Gear.lua`: reads one equipped item. `Pane.lua`: the text next to the slots, for both windows.
  - `Average.lua`: the average item level. Character pane: the Item Level section above the
    stats list, made to behave like the list's first section (the wheel slides it out before
    the list scrolls and back in beyond the list's top; it hides while the list is scrolled
    and returns at the top). Inspect window (no stats list): a badge beside the trinkets.
  - `Options.lua`: the page in the game's Settings window. Each control is a proxy setting
    whose get and set read and write `db.settings`; a set that changes something logs it and
    calls `ns.ApplySettings()` (`Pane.lua`: text sizes, the average's place, then every slot
    read again).
  - `Debug.lua`: the dump. `Locales/enUS.lua`: all text and the word list for shortening.
- `tests/`: `*_spec.lua`, run by `tests/run.lua`. `fake_game.lua` is the stand-in client.
- `.luacheck-wow.lua`: generated list of every global Forever defines. A call to a function that
  does not exist in Forever fails the lint.

## Dev loop

1. Edit, run `tools/check.ps1`.
2. In game: `/reload`, open the character pane, wait two seconds (the dump), press Print Screen,
   `/reload` again. The game writes saved data only on `/reload`, logout or exit, and the file on
   disk was written by the code that ran *before* that reload.
3. Read `luajit tools/saved.lua log` and `debug`, and the newest file in
   `C:\Program Files (x86)\World of Warcraft\_forever_\Screenshots`. Claude cannot see the game:
   the owner does the in-game step.

## Client facts

Source in brackets: [api] the pinned API lists, [ui] Blizzard's UI source (`Gethe/wow-ui-source`,
branch `forever`, read 2026-12-04), [game] seen in game, [sim] the wowsims Forever item database.

- [api] The global `GetDetailedItemLevelInfo` and `GetItemInfo` do **not** exist; the `C_Item`
  versions do. Present: `C_TooltipInfo.GetHyperlink`, `GetInventoryItemLink` / `Quality` / `ID`,
  `issecretvalue`, `GetMaxLevelForPlayerExpansion`, `C_AddOns`, `C_Timer`, `hooksecurefunc`.
- [ui] `Enum.TooltipDataLineType.ItemEnchantmentPermanent` is 15.
- [ui] The character pane is the modern two-pane window, not Classic's: `CharacterFrame` with
  `LeftPaneHost` (398 wide) and `RightPaneHost` (233). `PaperDollItemsFrame` has frame level 100,
  `CharacterModelScene` 50, so text on a slot draws over the model. Slots are 6 apart: left
  column from x 24 (Head, Neck, Shoulder, Back, Chest, Shirt, Tabard, Wrist), right column at
  -20 (Hands, Waist, Legs, Feet, Finger0/1, Trinket0/1), weapons at the bottom (y 30): MainHand
  40 left of centre (60 for a class that uses ammo), then SecondaryHand and Ranged.
  `CharacterAmmoSlot` (27 wide, 19 right of Ranged) is shown only when `UnitUsesAmmo("player")`.
- [ui] Blizzard redraws a slot with the global `PaperDollItemSlotButton_Update(button)`, on
  equipment, inventory, bag and cooldown events while the slot is shown. Bag buttons use it too.
  A slot button's id (`GetID`) is the inventory slot id; an unused slot keeps 0.
- [ui] The inspect window is the load-on-demand `Blizzard_InspectUI`, an older narrow frame:
  `InspectFrame.unit`, slots `Inspect<Slot>Slot` (no ammo slot), model 231 wide, MainHand at
  bottom left 108,16, weapons 5 apart. It redraws a slot with
  `InspectPaperDollItemSlotButton_Update(button)`, on show, `INSPECT_READY` and
  `UNIT_INVENTORY_CHANGED`.
- [game, from saved data of another addon] An item string looks like
  `item:271668::::::::60:1484::75:::::::`: enchant in field 2, a random suffix is a bonus id from
  field 14 on.
- [sim] Enchants by slot: see the header of `Rules.lua`. The owner's brief said shoulders take
  nothing; the database lists the Argent Dawn resistance mantles for them (phase 1), so the slot
  is "not expected" by default instead of impossible.

- [game, 2026-12-04, build 71139, level 60 paladin, out of combat] The first run worked:
  - `C_TooltipInfo.GetHyperlink` on an item string marks the enchant line with type 15, for the
    player's and an inspected player's items. The comparison fallback in `Gear.lua` did not run.
  - `ENCHANTED_TOOLTIP_LINE` is "Enchanted: %s". The wording after it is mixed: "+5 Agility" but
    "Defense +5", "Stamina +8", "Spell Power +4 and Armor +24" (an armor kit), "Thorium Spike
    (20-30)", "Minor Speed Increase", "Crusader". `tests/enchanttext_spec.lua` keeps these.
  - `GetMaxLevelForPlayerExpansion()` is 60. `C_Item.GetDetailedItemLevelInfo` gives the levels
    the tooltip shows.
  - Other line types seen: 22 item name, 20 binding, 21 equip slot, 43 "Requires Level", 42 an
    inactive set line, 45 and 46 equip and proc effects, 1 blank.
  - Measured (window units, from the top left): character pane 631 x 484, slots 37 x 37, columns
    at x 24 and 341 from y 80 with pitch 43 (wrist and second trinket at y 381), weapons at y 417
    from x 140 with pitch 43, ammo slot at x 282. Inspect window 338 x 424, columns at x 8 and 291
    from y 62 with pitch 41 (wrist at y 349), weapons at y 371 from x 108 with pitch 42, so the
    weapon row overlaps the wrist row's height and has only 63 on each side; a horizontal line
    of the frame's art runs through the middle of the weapon row.

- [api, ui] For a total: `GetAverageItemLevel()` (second return: equipped),
  `C_PaperDollInfo.GetInspectItemLevel(unit)` and the event `PLAYER_AVG_ITEM_LEVEL_UPDATE` exist.
  Forever's own stats pane does not show an average (its General block is health, mana and
  movement speed). The header texts are `CharacterLevelText`, in the plain frame
  `PaperDollLevelInfo` (strata HIGH), and `InspectLevelText`, 220 wide in a `ResizeLayoutFrame`.
- [ui] The stats list is `CharacterStatsPaneScrollBox` (a child of `CharacterFrame`, shown only
  with the stats sidebar), with the list itself in its `.ScrollBox` (anchored 10, -8 and -30,
  30 inside the box) and a border drawn by the box. `UpdateStats` rebuilds the list from the
  global `PAPERDOLL_STATCATEGORIES` every time. A category header is
  `CharacterStatFrameCategoryTemplate` (40 high, its text in `.Title`), a row is 23 high with
  the stripe atlas `UI-Character-Info-Line-Bounce2` on odd rows. Retail's own item level block
  still exists in the hidden, unused `CharacterStatsPane`: a header titled
  `STAT_AVERAGE_ITEM_LEVEL` and a 29-high row with the atlas `UI-Character-Info-ItemLevel-Bounce`
  and the font `Game15Font_o1`. Ours copies that composition.
- [ui] Blizzard's scroll box (`Blizzard_SharedXML/Shared/Scroll/`): one wheel notch scrolls by
  the pan extent times 2, two rows here. Every update triggers the event
  `BaseScrollBoxEvents.OnScroll` with the scroll percentage (0 at the top). Callbacks are
  registered with `RegisterCallback(event, func, owner)`; `CallbackRegistry.lua` inserts and
  runs them behind taint barriers (`SecureInsertEvent`, `secureexecuterange`), so this is the
  safe way for an addon to follow a scroll box.
- [game, 2026-12-05] Moving the stats list's top anchor at start-up left the list working:
  health and mana rows drew correctly with the section above them.
- [ui, 2026-12-06] The Settings window (`Blizzard_Settings_Shared`): addons reach it through a
  taint barrier, `SettingsInbound` (an attribute delegate). These cross it:
  `Settings.RegisterVerticalLayoutCategory(name)`, `Settings.RegisterProxySetting(category,
  variable, variableType, name, default, get, set)` (the default's type must be the variable
  type; get and set run under `securecallfunction`), `Settings.CreateCheckboxInitializer(setting,
  options, tooltip)` (asserts a boolean), `Settings.CreateSliderInitializer(setting, options,
  tooltip)` (asserts a number and options), `CreateSettingsListSectionHeaderInitializer(name)`,
  `Settings.RegisterInitializer(category, initializer)`, `Settings.RegisterAddOnCategory(category)`.
  These do not: `Settings.CreateCheckbox`, `CreateSlider`, `CreateDropdown` call
  `SettingsPanel:GetLayout(category):AddInitializer(...)` in the caller's own context.
  `Settings.CreateSliderOptions(min, max, rate)` and `options:SetLabelFormatter(
  MinimalSliderWithSteppersMixin.Label.Right)` give a slider that shows its value.
  `Settings.OpenToCategory` opens the window from the caller's context: not used.
- [other addon's code, 2026-12-06, not checked by us] ShortestPathForever's settings code says
  rows added with the three helpers above tainted the game's settings search and got a
  protected button blocked, and it makes its rows through `CreateSecureDelegate(fn)` where
  that exists. `CreateSecureDelegate(luaFunction)` returning a caller is in the pinned API
  annotations; whether the live client has it is logged by `Options.lua` at start-up.
- Why not GearScore: its formula (read in TacoTip's source, 2026-12-05) is item level adjusted
  by quality times a slot weight, summed, with colour brackets retuned per game version (1000
  per bracket in Wrath, 200 in Classic). Using its tables would be copying, and our own weights
  would give a number no other addon shows.

### Not yet seen in game

0. `GetAverageItemLevel()` works for the player [game, 2026-12-05]: its second return was
   59.50 for sixteen slots averaging exactly 59.5 plus a libram of 65, so the game leaves the
   ranged slot out. An empty slot counts as zero: a new character with a few level 1 to 5
   items got 0.31, 0.62, 0.94 (sixteenths). `C_PaperDollInfo.GetInspectItemLevel` works too
   [game, 2026-12-05]: 34.00 and 57.00 for two inspected players. Right after login the
   player's call can give nothing for a moment; then our own average (also without the ranged
   slot, but over worn items only) is shown until the game's arrives. Still open: how the game
   counts a two-hander. A development build logs the game's number next to our own.
1. The hunter's layout: ammo slot shown, main hand 20 further left, scope text on the ranged slot.
2. Is anything about worn gear Hidden in combat or in an instance?
3. Are held-in-off-hand items really enchantable (the database has three "Enchant Off-Hand").
4. Other addons put buttons on the pane. Pawn (read in its code, 2026-12-05) hangs its button
   from the second trinket's bottom right corner: 18 below and 4 to the right on Forever's
   character pane, 8 below on the inspect window, about 43 x 21, and it parents the button to
   `PaperDollItemsFrame` because the model covers `PaperDollFrame`'s own children. Long text on
   the ranged slot could reach it.

## Release

- Public repository `stdNullPtr/JustBetterCharacterPane` from the first commit.
- Licence: all rights reserved, the strictest the owner could ask for ([LICENSE](LICENSE)). GitHub's
  terms still let anyone view and fork a public repository on GitHub itself; the licence says so.
  The addon itself must stay free of charge under Blizzard's policy.
- `## Version` in the TOC carries `-dev` between releases. Keep `CHANGELOG.md` current.
- The listing text for CurseForge is [docs/curseforge.md](docs/curseforge.md): change it there
  first.
- A release, in order:
  1. The owner has seen the build in game and said so. Never tag on tests alone.
  2. TOC `## Version` to the release number; in `CHANGELOG.md` the "Unreleased" heading becomes
     the version and date. `tools/check.ps1`, commit.
  3. `tools/package.ps1` writes `dist/JustBetterCharacterPane-<version>.zip` (the addon folder
     alone; it refuses a `-dev` version).
  4. Tag `v<version>`, push the tag, `gh release create` with the zip and the changelog section.
  5. The zip goes to CurseForge. By hand until the project id and an API token exist; then wire
     the BigWigs packager (v2.7.0 knows Forever: interface 16xxx, TOC suffix `_Camelot`) with
     `## X-Curse-Project-ID` in the TOC and the token as a repository secret.
  6. TOC `## Version` to the next number with `-dev`, commit, so the owner's linked copy logs
     again.

## Git

- **A new feature is built on its own branch and reaches `main` as one squash-merged pull
  request**, so that each feature is a single commit on `main` (the owner's rule, 2026-12-06:
  "new features always through branches with a squash merge at the end. So features end up as
  single commits"). The repository allows squash merges only (set that day; merge commits and
  rebase merges are off).
  - Branch `feature/<name>` from `main`. Commit after each working step with the hook passing,
    and push the branch.
  - Open the pull request when there is something to look at. Its title and body become the
    one commit's message, so write them as that.
  - The owner's game loads this checkout through the junction, so the branch that is checked
    out is the one being tested. Squash-merge once the owner has seen it in game and said yes;
    then delete the branch and go back to `main`.
  - The settings page of 2026-12-06 went to `main` directly, before this rule.
- What is not a feature (these notes, a release's version change) still goes straight to
  `main`. This line is Claude's reading: the owner named only features.
- Commits use the GitHub no-reply identity set in this repo's local config. Never put a
  personal email in a command, and never mix `git config` with a network command in one call.
