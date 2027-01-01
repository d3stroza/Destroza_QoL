# Patch notes – Destroza QoL

## v1.49.1
- Removed: "Glimmer in combat (open world)" from v1.49.0. It did not light anything up during a fight in the game. Naowh's Glimmer works as before.

## v1.49.0
- New (General > Glimmer (Naowh)): "Glimmer in combat (open world)", off by default. Naowh's Glimmer always stops in combat; with this it keeps lighting up herbs, ore, chests, quest objects and so on while you fight, with the effects, colors and categories set in Naowh. Not in dungeons, raids and battlegrounds.
- In combat, NPCs and objects you could interact with can show a nameplate even if Glimmer does not light them: the game locks that setting during a fight. After combat everything is as Naowh sets it.
- Lightweight: nothing runs out of combat. Nothing in Naowh's files or settings changes.

## v1.48.1
- Fixed (Baganator): item icons could stay grey long after a gear swap (e.g. dismounting with Mount Gear) or a bag sort. Baganator kept greying them from an outdated "locked" state on every refresh; the slot's real lock is checked now. Junk stays grey as set in Baganator.

## v1.48.0
- New (General > GearScore): "Show GearScore beside the item level", on by default. EllesmereUI's average item level on the character sheet and in the inspect window now reads e.g. "61.63  ·  GS 812", the GearScore in its quality color.
- Same formula as GearScoreLite, TacoTip and GearScore Forever (item level, quality and slot; enchants and gems don't count; hunter weapons weighted like there), so your number matches what other players see on you.
- Hover the line on the character sheet for the score of every slot.
- Lightweight: nothing runs on its own. The score is only worked out when EllesmereUI updates its item level text (sheet open, gear changed, inspect data arrived). Needs EllesmereUI's Show Average Item Level.

## v1.47.1
- Fixed: the "Mount set" and "Desert set" dropdowns (Auto > Mount Gear) were not inside the options window but loose on the screen behind it.

## v1.47.0
- New (Auto > Mount Gear (ItemRack)): "Swap ItemRack sets while mounted", off by default. While you ride, ItemRack puts on your mount set; in a Desert zone your desert set instead. Dismounting puts your earlier gear back. Not in dungeons, raids, battlegrounds or on a flight path.
- Desert zones are the game's own Desert area group (the one the biome item effects use, same list as EllesmereUI's "Show Current Biome"): Tanaris, Silithus, Desolace, Badlands, The Barrens, Durotar, Thousand Needles, Blasted Lands, Orgrimmar and Ahn'Qiraj. No zone list to keep up to date, works in every client language.
- Pick the two sets from your ItemRack sets ("Mount set", "Desert set"; defaults "Mounted" and "Desert"). Desert set can be "Same as mount set" or "None".
- Runs through ItemRack's own event stack as the event "Destroza Mount Gear", so it layers with your other ItemRack events. It is no Script event: ItemRack deletes Script events for the whole account when a character that did not approve them logs out. Turn off ItemRack's own Mounted event, or both swap.

## v1.46.1
- Fixed: the "Mark items with" dropdown (Bags & Loot > Junk) did not open.

## v1.46.0
- Junk Bridge: marking is one or the other now - "Mark items with: Alt- / Ctrl-click" or "Hotkeys over the item" (Bags & Loot > Junk). With hotkeys, Alt-/Ctrl-click (also Naowh's own marking cycle) and middle-click no longer mark anything; with clicks, the hotkeys do nothing.
- The two hotkeys are set right there: click the button, press the key (Shift/Ctrl/Alt combinations work), right-click removes it. The Key Bindings menu entries still work too.

## v1.45.0
- Junk Bridge: marking by key. Two new entries in Key Bindings > AddOns: "Mark hovered item: Junk / Trash" (what Alt-click does) and "Mark hovered item: Bank" (what Ctrl-click does); pressed again they unmark. They work on the item under the mouse in your bags or bank; with the mouse elsewhere the key does nothing. Alt-/Ctrl-click stay as they are.

## v1.44.0
- New (General > Deadly Boss Mods): "Zoom timer bar icons", on by default. The spell icons on DBM's timer bars are zoomed in like every other icon of the UI (TexCoord 0.08), so the Blizzard border is cut off. DBM has no option for this; nothing in DBM's settings changes.

## v1.43.0
- New (General > Campfire (Naowh)): "Hide at max level", on by default. Naowh's Campfire reminder (camp icon or bar) and its Camp Nearby alert are hidden on characters at max level, where rested XP is no use. Lower characters keep them; nothing in Naowh's settings changes. While Naowh's HUD Editor is unlocked they stay visible so you can move them.

## v1.42.1
- Fix: Lua error "Wrong object type for function" in Bag Worth (BagWorth.lua:312) with Baganator. Looking for Baganator's bag windows by name also caught their named children (e.g. a texture called "...BackpackViewFrameellesmereuiIconQuestTexture") and tried to put the card on it. Only the windows themselves count now - same for the bank window next to Naowh's panel.

## v1.42.0
- Smart search in the options window and in Item Notes: every word you type must be there, in any order, as the start of a word or (from 3 letters) anywhere in it. Case and punctuation don't matter. The options search also looks at the tooltips and page names; hits in an option's name come first.

## v1.41.0
- Craft costs: new "List the materials" (on by default) - one line per reagent under "Materials" with the count a craft needs, what that costs (Naowh's buy price, Auction House or vendor) and how many are in your bags. Handy for buying them on a character without the profession.

## v1.40.0
- Gold Icons: "Holding Shift" is a choice now - "Shows stack and per item" (new default: both values while Shift is held), "Swaps stack / per item" (like before) or "Does nothing".
- Craft costs: new "Show craft costs" - Always, or only while Shift / Ctrl / Alt is held. Then recipes and crafted items just say "Hold Shift for craft costs".

## v1.39.0
- Gold Icons: new option "No Auction House for green BoE gear" (off by default). Green (uncommon) gear that binds when equipped then never gets the Auction House - the icon and tooltip show the best of Vendor and Disenchant instead. Other items are not affected.

## v1.38.4
- Removed Destroza QoL's own click hook on Baganator bag slots (v1.36.2, v1.38.3): it didn't catch the clicks. Alt/Ctrl-click marking in Baganator works through Naowh's own hook - keep Naowh's "Naowh Forever Junk" icon in one of Baganator's icon corners.

## v1.38.3
- Fix: Alt-click marks / unmarks Trash on items Naowh won't call junk (no sell price, quest items ...) also while Naowh's Bank Marker is off - before, Naowh only said "can't be junk".
- For troubleshooting: `/run Destroza_QoLDB.junk.debug = true` prints every Alt/Ctrl-click on a Baganator bag slot.

## v1.38.2
- Every module starts on its own at login: one that fails can no longer stop the rest (the minimap button, Junk/Trash marking ...). Its error is printed to the chat.

## v1.38.1
- Scrolling pages: the content always takes the full width of the page, also on the first show.

## v1.38.0
- Options window: sub-options are hidden while the option they belong to is off (instead of greyed out), and everything below closes up. Options that can't work for another reason (an addon missing ...) stay greyed out with the reason in their tooltip.
- The search still finds hidden sub-options: clicking one shows it (greyed) and flashes the option to switch on first.
- Bags & Loot is one scrolling page now (Loot & Junk, then Gold Icons) instead of two sub-tabs; a small bar on top jumps to each part. General and Auto scroll too when they get long.
- Bars & Binds: the Clear before import choices hide while it is off; the search opens a folded group to show what it found.
- Gold Icons preview: hovering a tooltip option shows a sample tooltip beside the window (an item from your bags, or a recipe for Craft costs) with the line it changes blinking; hovering a bag slot option shows three sample slots with the icons as they would look.

## v1.37.0
- New: **Craft costs** on tooltips (Bags & Loot > Gold Icons > Tooltip extras, on by default). On a recipe item it shows what it crafts and what that sells for (best of Auction, Vendor, Disenchant), the materials and the profit or loss per craft - for any recipe, also on characters without the profession. On a crafted item it shows "Made by" with the profession and the same lines. Prices come from Naowh's scan; it works without Gold Icons and without Naowh's own tooltip lines.
- New: **Shift swaps stack and per-item value** on the Gold Icons value line (on by default), like Naowh's "Shift Swaps Stack Prices".

## v1.36.2
- Fix: Alt-click (Junk/Trash) and Ctrl-click (Bank) marking in Baganator works again even when Naowh's "Naowh Forever Junk" icon is not in any Baganator icon corner. Naowh only hooks the click through that corner icon; Destroza QoL now hooks Baganator's bag slots itself, and a click never toggles twice when both hooks are there.

## v1.36.1
- Gold Icons: new Disenchant icon - a solid purple crystal with a dark outline instead of the glowing wand, so it is as easy to spot on bag slots as the Vendor and Auction icons.

## v1.36.0
- New: Auction House favorites are shared by all characters of the account. Stars you set or remove are remembered and applied when the Auction House opens; stars a character already had are picked up from search results. Toggle under General → Auction House.

## v1.35.1
- Baganator: Naowh's Bank Marker question ("Deposit marked items?") shows beside Baganator's bank window again - Baganator hides Blizzard's bank, so the panel had nothing to sit beside.

## v1.35.0
- Bags & Loot and Gold Icons are one tab now: **Bags & Loot** with the sub-tabs **Loot & Junk** and **Gold Icons**. The search finds options under their sub-tab; the window is 30 px taller so nothing gets tighter.

## v1.34.0
- Junk marking keys (Bags & Loot > Junk): **Alt-click = Junk** (or Trash when Naowh won't call it junk), **Ctrl-click = Bank**; clicking again with the same key removes the mark. Switch it off for Naowh's own cycle (unmarked > Junk > Bank > unmarked).

## v1.33.0
- New **Profiles** tab: the account-wide settings profiles of Destroza QoL right in the window (use, Default, new, copy, rename, delete, export, import).
- Shared Destroza Profiles (v2): the profile panel can sit inside a tab; the stand-alone window with every Destroza addon stays (QoL > Character Setup > Destroza Profiles).

## v1.32.1
- Baganator look: the quality border fades with items that don't match the bag search, like Baganator's own border.

## v1.32.0
- New **Baganator look** (Bags & Loot page): font and outline of the texts on Baganator's bag slots (stack count, item level, BoE ...) - EllesmereUI font, Friz Quadrata, Arial Narrow, Morpheus or Skurri - and the thickness of the item quality border (1-4 screen pixels). Works with every Baganator skin; "Skin default" / 0 leaves Baganator as it is.

## v1.31.1
- Baganator junk plugin: grey (poor quality) items count as junk too, as with Baganator's default.

## v1.31.0
- Baganator support:
  - **Gold Icons**: the Vendor / AH / Disenchant icon is a Baganator corner widget ("Destroza Gold Icons", top right by default; the corner is picked in Baganator's settings > Icons).
  - **Junk Bridge**: Naowh junk and Trash marks become a Baganator junk plugin ("Destroza QoL"); Baganator picks it by itself when no other junk plugin is set.
  - **Bag Worth**: the card sits on top of Baganator's bag window; the rank numbers are a corner widget ("Destroza Bag Worth rank").
- Move search matches and Auto sort stay EllesmereUI Bags only (Baganator has its own Transfer button and auto sort).

## v1.30.1
- Move search matches: the button now also appears when you switch from Inbox to Send Mail (checked every second while bank or mail is open).
- New `/dqol move` prints why the button shows or not.

## v1.30.0
- New: Move search matches (General page > Bags, on by default), like Baganator's transfer button. At the bank or the mailbox's Send tab, type into the EllesmereUI bag search: a button above the bags moves every matching bag item into the bank, or attaches it to the mail (unbound items only, up to the 12 attachment slots). It uses the game's own search result, so it moves exactly what the bags show; off in combat. New file: restart WoW once.

## v1.29.5
- Uniform style across the Destroza addons: buttons are 22 px (normal), 18 px (small) or 28 px (large) high - the 16, 20, 24 and 26 px ones moved to these sizes.

## v1.27.0
- Notes: note windows. Drag a list's name (Account or a character) out of the Notes page - or click its "Pop out" button - and it becomes a small window of its own that stays open without the big window. Several at once, one per list.
  - Plain look: dark see-through background (EllesmereUI's default, black at 75%), adjustable with - / + in the bar.
  - Hover a note window for its bar: Lock switch (with a lock symbol), opacity, close. Locked: it can't be moved or resized and clicks go through it, so you can't type into it by accident.
  - Unlocked: drag it anywhere, resize it at the bottom right corner.
  - Open note windows come back after /reload and login. Shift+right-click on the minimap button shows / hides all of them; also a key under Key Bindings > AddOns > Destroza QoL.
  - Typing in a note window or on the Notes page updates the other.

## v1.26.10
- Performance (Gold Icons): the bag icons are no longer rebuilt on every skill-up - weapon skills fire that event all the time while you level them. Only a change of your Enchanting skill repaints them now.
- Performance (Gold Icons): an item whose data arrives only repaints the bags if Gold Icons was waiting for it, not for every item that loads anywhere in the game while your bags are open.

## v1.26.9
- Gold Icons: two new bag slot options - "Only Disenchant icons" and "Only on characters with Enchanting". The tooltip is not affected by either.

## v1.26.8
- Gold Icons: new option "Show scan age" (Tooltip, on by default) - a short right-aligned line under the Gold line, e.g. "Last scan 11m ago", when an Auction House price is known.

## v1.26.7
- Gold Icons: the tooltip shows the Auction House price before the 5% cut, the same as Naowh's Market Price. Which way is best is still decided with the price after the cut.

## v1.26.6
- Gold Icons: "Only items worth at least" and "Auction must beat vendor by" have an on/off switch on the right, with the gold / silver / copper boxes on the line below.
- Gold Icons: options without effect are greyed out and their tooltip says why (e.g. everything while Gold Icons are off, Position and Size while the bag slot icon is off, Margin counts while the margin is off).

## v1.26.5
- Gold Icons: "Only items worth at least" and "Auction must beat vendor by" are now gold / silver / copper input boxes instead of sliders (Enter or Tab applies, Escape undoes).

## v1.26.4
- Gold Icons: new setting "Auction must beat vendor by" (after the AH cut), counted per item or per full stack. Gold Icons no longer use Naowh's hidden Auction Margin, which also applied while Naowh's "Best Way to Sell" was off.

## v1.26.3
- Addon icon without the round frame (only the symbol).

## v1.26.2
- Fixed: the Bars & Binds page stopped building halfway (no text box, no Export/Import buttons, switches did nothing).
- Bars & Binds: the +/- to fold out the single parts is now an arrow next to the switch; Advanced uses the same arrow.

## v1.26.1
- New green addon icon (minimap button and AddOn list).

## v1.26.0
- The Myslot tab is now called **Bars & Binds** (strings stay compatible with Myslot both ways).
- Clearer options: one switch each for Action bars, Key bindings and Macros; click +/- to fold out the single bars and parts. Only one group is open at a time.
- Import options and "Remove everything now" are folded away under **Advanced**, so everything fits in the window again.

## v1.25.2
- XP per Pull: while locked, hovering the texts shows a padlock - click it to unlock (like EllesmereUI's damage meter). Clicks still go through the texts.

## v1.25.1
- XP per Pull: the padlock and the optional Mobs to level line from v1.20.0 are back (they were lost in v1.23.0).

## v1.25.0
- XP per Pull: shows only for the classes you tick (General > XP per Pull) - Mage and Paladin by default. On other classes it registers no events at all.

## v1.24.3
- Duo Loot is now called **Duo FFA**.

## v1.24.2
- Duo Loot: sets the loot method only once when the group forms (it asked several times before the server had answered).

## v1.24.1
- Duo Loot: characters are matched by name only (names with spaces work); the author's duo pair is set up on first login of those characters.

## v1.24.0
- Auto: **Duo Loot** - loot is set to Free for All while the group is exactly your duo pair and you lead it; when a third player joins, the previous loot method comes back. "Use current group as duo" saves the pair (off by default).

## v1.23.3
- Notes are now free text pads like Notepad: click into a pad and type, no extra input box and no Enter to confirm. Saved as you type.
- Small toolbar at the top: colours, Clear (removes colours), [x] (box in front of the lines; click again to tick and grey out) and - (dash). It works on the selected text, or on the current line when nothing is selected.
- Existing to-do entries are kept as lines with boxes.

## v1.23.2
- Minimap button: right-click opens the Notes tab (was: Accept Group Invites on/off).

## v1.23.1
- The window grows wide enough for all tabs and the search box.

## v1.23.0
- New **Notes** tab: an Account list plus one to-do list per character, side by side and editable on every character. Click ticks a note, right-click edits it, x deletes it; "Clear done" per list; lists of other characters can be hidden.
- New **Item notes**: hover an item and press the hotkey (Key Bindings > AddOns > Destroza QoL, Alt+N by default when free). A small popup at the item shows the note to edit, colour or delete. Notes show in the item tooltip and are account-wide.
- Item Notes overview with search on the Notes tab.
- Auto: accept **summons** automatically (optionally only from friends, guild and group; waits for combat to end).
- Auto: **release your spirit** automatically in battlegrounds (not with a Soulstone).
- Auto: **decline duels, group invites and guild invites from strangers** (friends, Battle.net friends, guild and group stay allowed).

## v1.22.0
- New **search box** in the window header: finds options, buttons and sliders on every page by name or tooltip text; a click opens the page and highlights the option.
- Switches now use the same pill look as Destroza Crafts.
- Options that depend on another one are greyed out while it is off, and their tooltip says why.
- Tooltips added for options that had none.
- Tabs are as wide as their label, making room for the search box.

## v1.21.0
- Battlegrounds: accept resurrections and the spirit healer automatically (off by default), class colours on enemy nameplates, no EllesmereUI death sound.
- New **Auto** category with all automations.

## v1.20.0
- New: **Padlock** on the XP per Pull texts while they are unlocked – click it to lock the position. Unlock again in General → XP per Pull.
- New: optional **Mobs to level** line – average XP of your last 20 killed mobs and how many mobs are left until level-up (quest XP does not count). On by default, can be turned off in General → XP per Pull.
- "Reset pulls" now also forgets the recorded mobs.

## v1.19.0
- New: **XP per Pull** for AoE grinding – average XP of your last 5 pulls and how many pulls are left until level-up. Movable, no background (General → XP per Pull).
- First version on GitHub (install and update via WowUp).

## v1.18.0
- New: **Profession Cooldowns (Naowh)** – tick characters whose profession cooldowns should never be shown (e.g. bank alts).

## v1.17.0
- New: EllesmereUI's death sound for group members is muted in Battlegrounds (can be turned off).
