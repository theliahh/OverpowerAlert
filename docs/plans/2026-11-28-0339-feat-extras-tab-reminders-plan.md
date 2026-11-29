---
title: Extras Tab with Battle Shout and Weapon Enhancement Reminders - Plan
type: feat
date: 2026-11-28
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Extras Tab with Battle Shout and Weapon Enhancement Reminders - Plan

## Goal Capsule

- **Objective:** A warrior can tell at a glance when Battle Shout is missing or about to drop, and when a weapon has no sharpening stone or weightstone on it. They can fix the weapon with one click. Both reminders are set up on a new Extras tab and saved with their profile.
- **Means:** Two persistent reminder icons in a new `Extras.lua`, separate from the proc alert elements (KTD1), with their settings stored as new profile keys (KTD2).
- **Authority:** The Product Contract's Requirements win on behavior. Key Technical Decisions win on mechanism within them. A unit overrides neither.
- **Stop conditions:** Stop and report if neither `C_Item.GetWeaponEnchantInfo` nor the global `GetWeaponEnchantInfo` gives a readable answer out of combat on the live Forever client. A single secret or failed read follows KTD4. Stop if the click-to-apply button causes "action blocked" or taint errors, in combat or when the options page opens.
- **Execution profile:** One change set, left uncommitted in the working tree. The user commits by hand; the agent does not commit, push, branch or open PRs. Units are ordered by dependency.
- **Who finishes:** The implementer lands U1 to U5 and verifies them in the wowlua emulator. The user does the in-game checks in the Verification Contract and commits.

---

## Product Contract

### Summary

Add an Extras tab after the ability tabs, holding two reminders that have nothing to do with procs. The Battle Shout reminder is a movable Battle Shout icon. It is greyed out while the buff is missing, glows when 30 seconds or less are left, and can be set to hide while the buff is up. The Weapon Enhancement reminder appears out of combat when an equipped weapon has no temporary enchant and you carry a stone that fits it. Clicking it applies the stone. Both start turned off, and their settings live in profiles like every other setting.

### Problem Frame

Overpower Alert so far only reacts to procs: Overpower, Revenge, Victory Rush and Execute. Two other things cost a warrior damage and are easy to miss. Battle Shout lasts two minutes and quietly drops mid-pull. A sharpening stone or weightstone lasts 30 minutes and wears off between pulls. Players use Naowh Forever or EllesmereUI's buff reminders for both, but those are large suites. A warrior running only this addon has no cue.

The client makes Battle Shout harder than it looks. In combat the game hides the player's auras from addons outright: `GetPlayerAuraBySpellID` returns nothing with the buff up (`docs/forever-client-research.md`, Victory Rush notes), and Naowh's reminders freeze until combat ends for the same reason. The 30-second warning matters most in combat, so the reminder needs a signal other than reading the buff there.

### Requirements

**Extras tab and settings**

- R1. The options page gets an "Extras" tab after the ability tabs. It holds the Battle Shout and Weapon Enhancement settings.
- R2. Extras settings belong to the profile. Switching, copying, resetting, exporting and importing a profile carry them. A string exported before this change imports with the Extras defaults.
- R3. The Extras reminders ignore the General tab's "only show alerts in combat" setting.
- R4. Each reminder has an on/off switch, off by default, and an icon size. Its icon can be unlocked to move, reset to its default spot, and previewed.

**Battle Shout**

- R5. While the reminder is on and the player knows Battle Shout, a Battle Shout icon shows greyed out whenever the buff is not on the player.
- R6. While the buff has 30 seconds or less left, the icon shows in full colour and glows, in the glow style picked on the Extras tab.
- R7. With more than 30 seconds left, the icon shows in full colour with no glow. With "Hide while Battle Shout is active" ticked, it is hidden then instead.
- R8. Battle Shout of any rank, cast by anyone, counts as the buff.
- R9. In combat, where the buff can't be read, the icon follows the player's own Battle Shout casts. It corrects itself as soon as the buff can be read again.

**Weapon Enhancement**

- R10. While the reminder is on and the player is out of combat, it shows when an equipped main-hand or off-hand weapon has no temporary enchant and the player carries a stone that fits that weapon.
- R11. Sharpening stones fit axes, swords, daggers and polearms. Weightstones fit maces, staves and fist weapons. Elemental and Consecrated Sharpening Stones fit any of them. The stones are listed under KTD5.
- R12. The icon shows the stone it will use. Clicking it applies that stone to the hand missing one, main hand first. The stone used is the strongest fitting sharpening stone or weightstone carried, then Elemental, then Consecrated.
- R13. The reminder hides when combat starts and comes back when it ends.
- R14. Any temporary enchant on the weapon counts as covered, an oil included.

### Key Decisions

- **In combat, Battle Shout follows the player's own casts.** (session-settled: user-approved — chosen over freezing the last state until combat ends, as Naowh does: the 30-second warning matters most mid-fight.) Another warrior's shout mid-fight is not seen until combat ends. Governs R9.
- **Any temporary enchant counts as covered.** (session-settled: user-approved — chosen over reminding only when no stone is on: it never nags a player to swap an oil for a stone.) Governs R14.
- **Click to apply, out of combat only, and only while carrying a fitting stone.** (session-settled: user-approved — chosen over a look-only icon shown in and out of combat: the game locks clickable item buttons in combat, and a reminder with no stone to use is noise.) Governs R10, R12, R13.
- **Extras ignore "only show alerts in combat".** (session-settled: user-approved — chosen over obeying it: the Weapon Enhancement reminder could otherwise never show, and Battle Shout's missing icon would only appear once a fight started.) Governs R3.
- **The weapon reminder is called "Weapon Enhancement".** (session-settled: user-directed — chosen over "Weapon stone".) Governs R1, R10.
- **Both reminders start off.** New features in this addon start off (Execute did), so players who update don't see unfamiliar icons appear. Governs R4.

### Acceptance Examples

- AE1. Covers R6, R7. Given "Hide while Battle Shout is active" is ticked and the buff has 90 seconds left, the icon is hidden. When 30 seconds are left, it appears in full colour and glowing. When the buff drops, it turns grey and stops glowing.
- AE2. Covers R9. Given the buff was read at 100 seconds left before a pull, in combat the icon starts glowing when 30 are left, with no cast in between. When the player shouts in combat, the glow stops and the timer restarts from the full duration.
- AE3. Covers R10, R11, R12. Given a sword in the main hand with no enchant and a Solid and a Dense Sharpening Stone in the bags, out of combat the icon shows the Dense stone. Clicking it puts the Dense stone on the main hand, and the icon hides.
- AE4. Covers R10, R11. Given a mace with no enchant and only sharpening stones in the bags, no reminder shows.
- AE5. Covers R10, R12. Given dual-wielded swords with no enchants, the icon applies to the main hand first. After that, it applies to the off hand.

### Scope Boundaries

- Only Battle Shout and weapon stones. No food, flask, elixir, scroll or group buff reminders.
- Clicking the Battle Shout icon does not cast Battle Shout.
- No early warning before a stone wears off. The Weapon Enhancement reminder fires on a missing enchant only.
- No reminder for ranged weapons, fishing poles or shields.
- The Battle Shout icon is not hidden while dead, mounted or resting. Considered and not built: a missing buff while dead is still true, and nothing goes wrong by showing it. Reports of it being noise would change this call.
- The reminder does not remember which stone the player used last. Considered and not built: it would need a cast listener and an item-spell lookup for a preference that the strongest-fitting-stone default already covers, and a wrong pick shows on the icon. Players asking for a favourite would change this call (see the preferred-stone setting below).

#### Deferred to Follow-Up Work

- A setting to hide the Weapon Enhancement reminder in rest areas and cities.
- A "remind me N minutes before it wears off" setting for stones.
- A preferred-stone setting saved per character.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **The reminders live in a new `Extras.lua` with their own icon frames, not as `Display.lua` ability elements.** Display's elements are built around proc alerts: they hold and fade out, read `ns.Config(abilityKey)`, join the icon group and anchor to nameplates. A reminder is a steady state that stays up, so it doesn't fit that lifecycle. `Display.lua` exports its glow helpers (`StartGlow`/`StopGlow`, today local) on `ns` so both reminders glow like the ability icons. The movable-frame pattern (`SetDontSavePosition`, drag to save `{ point, relPoint, x, y }`, blue unlock backdrop and hint, right-click to lock) is copied from `CreateElement`, not shared, because the Weapon Enhancement icon is a secure button with its own combat rules (KTD6).
- KTD2. **Settings go in two new top-level profile keys, `battleShout` and `weaponEnhancement`, each with a defaults table.** They join `PROFILE_KEYS` and get a normalize function each in `NormalizeProfile`. They are rebuilt through `CopyKnown` in `RebuildProfile`, with `iconPos` as the copied position. The export format keeps `EXPORT_VERSION = 1`: an older string lacks the keys and gets defaults, and an older addon importing a newer string drops the unknown keys, because `CopyKnown` only copies keys it knows. Fields: `enabled`, `iconSize`, `iconPos`, plus `glow` and `hideActive` for Battle Shout.
- KTD3. **Battle Shout state is an expiry time with a "known" flag, fed by two sources.**
  1. A readable aura read wins. `C_UnitAuras.GetPlayerAuraBySpellID` is tried over every rank ID: 25289, 11551, 11550, 11549, 6192, 5242, 6673 (Naowh Forever's list). Found means the expiry is the aura's `expirationTime`, whoever cast it (R8). Its `duration` becomes the learned duration only when `aura.sourceUnit` is readable and is "player", as Naowh checks, so another warrior's longer shout never sets the timer for the player's own casts. Not found while auras are readable means missing.
  2. Auras count as restricted while `InCombatLockdown()` is true, while `PLAYER_REGEN_DISABLED` is being handled, or while `C_Secrets.ShouldAurasBeSecret()` is true. Naowh checks the same things. A nil or secret answer then means "unknown" and the last expiry stands, which is how `ReadVictorious` treats Victory Rush.
  3. The player's own cast, from `UNIT_SPELLCAST_SUCCEEDED` with a readable spell ID in the rank list, sets the expiry to now plus the learned duration (120 s until an aura has been read). Booming Voice lengthens the shout, which is why the duration is learned rather than fixed.
  4. `PLAYER_REGEN_ENABLED`, and `UNIT_AURA` for the player, read again.

  The reminder's knowledge is never cleared. It is only replaced by a better reading. Inherits the R9 Key Decision's label (session-settled: user-approved); governs R9.
- KTD4. **Weapon enchants are read with `C_Item.GetWeaponEnchantInfo`, the way Naowh Forever and EllesmereUI read them.** The slot is `Enum.WeaponSlot` main/off, falling back to 0/1 as Naowh passes. It returns a list of `{ hasEnchant, enchantType, timeLeft }`; a hand is covered if any entry has `enchantType == Enum.ItemEnchantType.Temporary` and time left (R14). The global `GetWeaponEnchantInfo()` is the fallback when the C_Item function is missing. Any secret or failed read counts as "can't tell", and the reminder doesn't show for that hand. A false reminder with a click on it is worse than a missed one.
- KTD5. **Stones and weapon kinds are fixed tables.**
  - **Sharpening stones, strongest first:** Dense 12404, Solid 7964, Heavy 2871, Coarse 2863, Rough 2862, then 287978. That last one is a Forever item from EllesmereUI's list, ranked last until its name is known, so it never displaces a known stronger stone.
  - **Weightstones, strongest first:** Dense 12643, Solid 7965, Heavy 3241, Coarse 3240, Rough 3239.
  - **Fit any weapon:** Elemental 18262 and Forever 287980 (listed with Elemental in EllesmereUI), then Consecrated 23122.
  - **Weapon kind:** read from `C_Item.GetItemInfoInstant`'s class and subclass. Blades are axes, swords, daggers and polearms (one- and two-handed). Blunt weapons are maces, staves and fist weapons, as in EllesmereUI's `GetWeaponCategory`. A fishing pole or a non-weapon counts as unarmed.
  - **Carried count:** `C_Item.GetItemCount`.
- KTD6. **The Weapon Enhancement icon is itself a secure action button.** It uses `SecureActionButtonTemplate` with the action on the left button only: `type1 = "macro"` and `macrotext1` set to `/use item:<id>` then `/use <slot>`. That is the pattern the author's Sharpener addon uses and Naowh's `ItemBar.SetWeapon` describes. Clicks follow the `ActionButtonUseKeyDown` CVar. While the icon is unlocked or previewing, `type1` is cleared, so dragging it or right-clicking to lock never uses a stone. Locking restores the action for the current stone and hand. Showing, hiding, moving and changing attributes happen out of combat only:
  - it hides on `PLAYER_REGEN_DISABLED`, the last moment before lockdown;
  - it refreshes on `PLAYER_REGEN_ENABLED`, which also applies any size or position change made in combat;
  - `ns.ApplyExtras`, the size slider and Reset Position size or move it only out of combat, and in combat mark the change pending;
  - every refresh returns early under `InCombatLockdown()`;
  - unlocking it in combat is refused with a chat line.

  The frame is parented to `UIParent` and anchored to `UIParent` only, so no other frame becomes protected.
- KTD7. **One shared ticker drives time-based changes.** Every 0.5 s while either reminder is on, it re-evaluates Battle Shout (the 30-second and expiry edges) and Weapon Enhancement out of combat (enchants wearing off). Events cover the rest: `UNIT_AURA`, `UNIT_SPELLCAST_SUCCEEDED`, `PLAYER_REGEN_*`, `UNIT_INVENTORY_CHANGED`, `PLAYER_EQUIPMENT_CHANGED`, `BAG_UPDATE_DELAYED`, `SPELLS_CHANGED`. Wiring goes in `Extras.lua`'s own event frame, set up from `ns.InitExtras` at `PLAYER_LOGIN` for warriors, right after `Refresh()` and before `ns.CheckSpec()`, which can switch profile. The options page exists for every class, so `ns.ApplyExtras` and the options helpers return early until `ns.InitExtras` has built the frames.

### High-Level Technical Design

Battle Shout icon states. "Expires" comes from KTD3's expiry, whichever source set it.

```mermaid
stateDiagram-v2
  [*] --> Off: reminder off or Battle Shout unknown
  Off --> Missing: reminder on, spell known
  Missing --> Active: buff read, or own cast
  Active --> Expiring: 30 s or less left
  Expiring --> Active: recast or longer buff read
  Expiring --> Missing: expiry passed, or read as missing
  Active --> Missing: read as missing
  Missing: grey icon, no glow
  Active: full colour, or hidden with hideActive
  Expiring: full colour, glowing
```

Weapon Enhancement decision on each out-of-combat refresh, per hand, main hand first:

```mermaid
flowchart TB
  A[Refresh out of combat] --> B{Reminder on?}
  B -->|no| H[Hide]
  B -->|yes| C{Hand holds a blade or blunt weapon?}
  C -->|no| N[Next hand]
  C -->|yes| D{Enchant read OK?}
  D -->|no, secret or failed| N
  D -->|yes| E{Temporary enchant with time left?}
  E -->|yes| N
  E -->|no| F{Carrying a fitting stone?}
  F -->|no| N
  F -->|yes| S[Show icon: pick stone, set macro for this hand]
  N --> G{Hands left?}
  G -->|yes| C
  G -->|no| H
```

### Risks

- **Six tabs may not fit across the settings window.** The tab row is General plus four abilities plus Extras. Check with an emulator screenshot. If it overflows, shorten the tab text (Strings only) before changing layout.
- **Secure button taint.** A protected frame that the options page shows (Preview) or moves (Unlock) can taint if touched in combat. KTD6's out-of-combat rule covers it, and an in-game combat check confirms it.
- **The Battle Shout duration before the first read** is 120 s. A player with Booming Voice who shouts in combat right after login sees the glow early until combat ends. Low impact.
- **The Forever-only stone IDs** (287978, 287980) come from EllesmereUI's source and haven't been checked here. A wrong ID just never matches a carried item.

---

## Implementation Units

### U1. Extras settings in profiles

- **Goal:** Battle Shout and Weapon Enhancement settings exist in every profile, with defaults, normalization, copy/reset and export/import (R2, R4).
- **Requirements:** R2, R4; KTD2.
- **Dependencies:** none.
- **Files:**
  - `OverpowerAlert.lua`
  - `tests/profiles.test.wowlua`
  - `tests/profileio.test.wowlua`
- **Approach:**
  1. Add the two defaults tables beside `GENERAL_DEFAULTS`: off, icon size 48, glow "proc", hideActive off, no position.
  2. Add `ns.BattleShoutConfig()` and `ns.WeaponEnhancementConfig()` accessors next to `ns.General()`.
  3. Add both keys to `PROFILE_KEYS`, a normalize step in `NormalizeProfile` (booleans coerced, icon size clamped to `ns.ICON_SIZE_MIN`..`MAX` and rounded, glow checked against `ns.GLOW_STYLES` values), and a `CopyKnown` line each in `RebuildProfile` with `{ "iconPos" }`.
  4. `ns.GLOW_STYLES` is defined in `Display.lua`, which loads later. Validate the glow against a local set of the same five values ("none", "proc", "button", "pixel", "autocast") rather than reading `ns.GLOW_STYLES` at load.
- **Patterns to follow:** `NormalizeGeneral`, the `CopyKnown` call for `general` with `{ "groupPos" }`, and `Clamp`.
- **Test scenarios:**
  - A fresh profile has both tables, both reminders off, icon size 48, glow "proc".
  - A profile saved before this change, without the keys, loads with the defaults and keeps every other setting.
  - Bad saved values (icon size 9999, glow "sparkle", enabled "yes") are corrected to clamped or default values.
  - Copy Profile carries a changed Battle Shout icon size and position, and Reset Profile puts them back to defaults.
  - Export then import round-trips both tables, positions included.
  - Importing a string made before this change (built in the test without the keys) gives Extras defaults and no error.
  - Importing a string whose Extras tables hold an unknown key or a wrong type drops it.
  - Seam: these tests drive `ns.*` profile functions in the emulator. They catch schema and round-trip mistakes but not what shows on screen.
- **Verification:** Profile tests pass, and existing profile tests still pass unchanged.

### U2. Battle Shout reminder

- **Goal:** The Battle Shout icon behaves per R5 to R9 and can be moved, reset and previewed (R4).
- **Requirements:** R3, R4, R5, R6, R7, R8, R9; KTD1, KTD3, KTD7.
- **Dependencies:** U1.
- **Files:**
  - `Extras.lua` (new)
  - `Display.lua`
  - `OverpowerAlert.lua`
  - `OverpowerAlert.toc`
  - `wowlua.json`
  - `Strings.lua`
  - `tests/battleshout.test.wowlua` (new)
- **Approach:**
  1. In `Display.lua`, expose the glow helpers on `ns` (KTD1). Have `ns.ApplySettings` call `ns.ApplyExtras` when it exists, so a profile switch re-applies Extras positions, sizes and on/off.
  2. Add `Extras.lua` to the TOC and to `wowlua.json`'s `load-order`, after `ActionBars.lua` and before `Options.lua`. Note: a TOC change needs a full client restart, not `/reload`.
  3. In `OverpowerAlert.lua`'s `PLAYER_LOGIN` handler, call `ns.InitExtras()` for warriors where KTD7 places it.
  4. In `Extras.lua`, build the icon frame: border and texture as in `BuildIconParts`, the Battle Shout spell texture, and a frame name for tests (`OverpowerAlertBattleShoutFrame`). Its default spot, used with no saved position and by Reset, is `CENTER` offset (-60, -150), clear of the ability icons (y 100) and texts (y 180 and up). Grey it with `SetDesaturated(true)`, as the cooldown look does in `Display.lua`.
  5. Keep the KTD3 state, evaluate it into the R5 to R7 look on every event and ticker pass, and stop the glow whenever the frame hides. "Known" comes from `IsPlayerSpell` over the rank IDs, re-checked on `SPELLS_CHANGED`.
  6. Add `ns.SetExtrasUnlocked(key, value)`, `ns.IsExtrasUnlocked(key)`, `ns.ResetExtrasPosition(key)` and `ns.PreviewExtras(key)` for the options page. Preview shows the icon in its glowing look for 3 s. Put new text in `Strings.lua`: the move hint and the Battle Shout name fallback.
- **Patterns to follow:** `ReadVictorious` and `CheckVictorious` for aura reads that may be hidden. `CreateElement` and `ns.SetUnlocked` for moving, the strata switch while unlocked, and the right-click lock. `tests/victoryrush.test.wowlua` for stubbing `C_UnitAuras.GetPlayerAuraBySpellID` with an in-combat nil.
- **Test scenarios:**
  - Reminder off: the icon never shows, buff or not.
  - Reminder on, no buff, out of combat: the icon is shown and desaturated, with no glow.
  - Buff with 90 s left: full colour, no glow. With hideActive on: hidden.
  - Covers AE1. Buff at 31 s, then time passes to 30 s: it glows, full colour, and is shown even with hideActive on. When the buff ends, it is grey with no glow.
  - A buff of a lower rank, or one applied by another unit, counts (R8).
  - Covers AE2. Buff read at 100 s, then combat starts and the aura stub returns nil: after 70 s it glows. Simulate an own cast (`UNIT_SPELLCAST_SUCCEEDED` with 6673) and the glow stops, with the expiry at now plus the learned duration.
  - In combat with no prior read, an own cast starts a 120 s timer.
  - When combat ends, a fresh read corrects a wrong in-combat timer, e.g. the buff was cancelled.
  - Learned duration: a read of the player's own shout showing a 156 s duration (Booming Voice) makes the next in-combat cast run 156 s.
  - A 180 s Battle Shout read with source "party1" sets the expiry, but the next in-combat own cast still runs 120 s.
  - Battle Shout not known (the `IsPlayerSpell` stub returns false): the icon stays hidden.
  - "Only show alerts in combat" on, out of combat, no buff: the icon still shows (R3).
  - Switching to a profile with the reminder off hides the icon. Switching back shows it at that profile's position and size.
  - Unlock shows the icon with the move backdrop and saves the dragged position. Reset puts it back to the default spot.
  - On a non-warrior profile (the class stub returns "MAGE"), switching profile and clicking the Extras tab's Reset and Preview raise no error.
  - Seam: emulator tests with stubbed aura reads. They catch the state logic and frame look but not whether the real client hides Battle Shout in combat. That is an in-game check.
- **Verification:** The new tests and every existing test pass. In an emulator session the icon greys, glows and hides as above.

### U3. Weapon Enhancement reminder

- **Goal:** The Weapon Enhancement icon shows and applies stones per R10 to R14.
- **Requirements:** R3, R4, R10, R11, R12, R13, R14; KTD4, KTD5, KTD6, KTD7.
- **Dependencies:** U2 (`Extras.lua`, its event frame, ticker and move helpers).
- **Files:**
  - `Extras.lua`
  - `Strings.lua`
  - `tests/weaponenhancement.test.wowlua` (new)
- **Approach:**
  1. Add the KTD5 tables.
  2. On each out-of-combat refresh, run the flowchart in the High-Level Technical Design. Enchant data can read as missing just after a loading screen, so the reminder stays hidden until 5 s after a login or reload `PLAYER_ENTERING_WORLD`, as Sharpener's `ready` guard does.
  3. When it shows, set the item icon, a small "MH"/"OH" label, the macrotext for that stone and hand (KTD6), and a tooltip naming the stone and hand.
  4. After any enchant or bag change, the next refresh hides the icon or moves it to the other hand.
  5. Unlock and Preview share U2's helpers. Both refuse in combat. Its default spot is `CENTER` offset (0, -150), beside the Battle Shout icon. Since there is usually nothing to apply while setting it up, both show a fixed placeholder whatever the show rules say: the Dense Sharpening Stone icon (12404) with an "MH" label and no click action (KTD6). Unlock keeps it up with the move backdrop until locked. Preview shows it for 3 s.
- **Patterns to follow:** Sharpener (the author's addon in the live `_forever_` AddOns folder): `PickStone`, `UpdateReapplyButtons`, the `ready` login guard, and the combat hide/restore. Naowh Forever's `SlotEnchanted`, `Armed` and `MissingSlot` in `NaowhForever_Combat/AuraBuffs/BuffReminders.lua`.
- **Test scenarios:**
  - Covers AE3. Sword in the main hand, no enchant, Solid and Dense Sharpening Stones carried: shown with the Dense icon, and macrotext uses item 12404 on slot 16.
  - Covers AE4. A mace and only sharpening stones: hidden.
  - A mace and a Heavy Weightstone: shown with 3241. A staff and a fist weapon behave like the mace.
  - Any weapon with only an Elemental Sharpening Stone: shown with 18262. With only Consecrated: shown with 23122.
  - Covers AE5. Dual swords, no enchants: targets slot 16. Once the main hand reads as enchanted, it targets slot 17.
  - A temporary enchant with time left on every armed hand hides the reminder, whether it is a stone or an oil (R14).
  - The enchant read returns a secret or errors: hidden, no error.
  - Shield in the off hand, two-hander with an empty off hand, or a fishing pole: those hands are skipped.
  - No fitting stone carried: hidden. Picking one up (`BAG_UPDATE_DELAYED`) shows it.
  - Within 5 s of a login `PLAYER_ENTERING_WORLD`, with an unenchanted sword and a stone carried, it stays hidden. After 5 s it shows.
  - Moving the size slider in combat leaves the button's size unchanged until combat ends, then applies it.
  - Entering combat hides it. Leaving combat shows it again if still needed. No attribute or show call happens while `InCombatLockdown()` is true.
  - "Only show alerts in combat" on, out of combat: still shown (R3).
  - Unlock while in combat is refused with a chat line, and the icon stays as it was.
  - Out of combat, with no weapon needing a stone, Unlock shows the placeholder with no `type1` attribute. Locking hides it. With a weapon needing a stone, locking restores the macrotext for that stone and hand.
  - Seam: emulator tests stub `C_Item.GetWeaponEnchantInfo`, `GetInventoryItemID`, `C_Item.GetItemInfoInstant`, and `C_Item.GetItemCount`, and assert the macrotext attribute. They catch the selection logic but not whether the macro applies the stone in game. That is an in-game check.
- **Verification:** The new tests pass. In the emulator the icon appears with the right stone and hand label, and hides on entering combat.

### U4. Extras tab

- **Goal:** The Extras tab exposes every Extras setting (R1, R4).
- **Requirements:** R1, R4, R6, R7; KTD1.
- **Dependencies:** U1, U2, U3.
- **Files:**
  - `Options.lua`
  - `Strings.lua`
  - `tests/optionslayout.test.wowlua`
- **Approach:**
  1. Add `BuildExtrasPage(content)` and an `AddTab("extras", L.EXTRAS, <height>)` call after the ability tabs, with a refresher like the others.
  2. Battle Shout section: heading, a short description, an enable checkbox, and a group that closes up while it is off. The group holds a "Hide while Battle Shout is active" checkbox, a glow style dropdown (`ns.GLOW_STYLES`), an icon size slider, and Unlock/Reset/Preview buttons.
  3. Weapon Enhancement section: the same shape without the hide and glow controls, plus a one-line note that it only shows out of combat with a fitting stone in the bags.
  4. Checkbox and slider changes apply immediately through `ns.ApplyExtras`.
  5. Unlock button text follows the unlock state, as `unlockButtons` does for abilities.
  6. Strings: tab name, section titles, descriptions, checkbox labels.
- **Patterns to follow:** `BuildAbilityPage`'s `Group`, `Below` and `Relayout` for sections that close up; `BuildDisplaySection` for the size, unlock, reset and preview row; `CreateNumberSlider`; `CreateRadioDropdown`.
- **Test scenarios:**
  - The Extras tab exists after the Execute tab and opens its page.
  - With Battle Shout off, its settings group is hidden and the Weapon Enhancement section moves up under it. Ticking it shows the group.
  - Ticking "Hide while Battle Shout is active" updates the profile setting and the on-screen icon at once.
  - Changing the glow dropdown restarts the glow in the new style on a glowing icon.
  - Switching profile reloads the tab's checkboxes and slider from the new profile.
  - The Unlock button text toggles between Unlock Icon and Lock Icon.
  - Seam: emulator UI tests. They catch wiring and layout but not how the page looks. Take a screenshot as well.
- **Verification:** Option tests pass. An emulator screenshot shows six tabs that fit, and the Extras page laid out without overlaps.

### U5. Documentation

- **Goal:** Players and future work can find what the Extras do and what was learned about the client.
- **Requirements:** R1 to R14 (documentation only).
- **Dependencies:** U2, U3, U4.
- **Files:**
  - `README.md`
  - `docs/forever-client-research.md`
- **Approach:**
  1. README: add an Extras part under "Options" and a line under "How it works" on how Battle Shout is tracked in combat.
  2. Research notes: add rows for `C_Item.GetWeaponEnchantInfo` (from source: Naowh and EllesmereUI), Battle Shout in combat, the stone item IDs, and the secure macro apply. Each is marked Unverified until the in-game checks report, then updated with the results.
- **Patterns to follow:** The research doc's Verified/From source/Unverified labels and its "What addons can see" table.
- **Test expectation:** none, documentation only.
- **Verification:** The README describes both reminders and their settings. The research doc has the new rows with honest status labels.

---

## Verification Contract

| Check | Command or step | Applies to |
|---|---|---|
| Unit and UI tests | `wowlua test`: all files pass, including the new `tests/battleshout.test.wowlua` and `tests/weaponenhancement.test.wowlua` | U1 to U4 |
| Static check | `wowlua check`: no new errors | U1 to U4 |
| Emulator UI | wowlua MCP session: `/opa`, open Extras, turn both on, screenshot the tab row and page. Unlock, drag and Preview each icon | U2 to U4 |
| In-game: Battle Shout in combat | Shout, pull, wait: the icon glows at 30 s with no read in combat. Recast in combat: the glow stops. After combat the icon agrees with the buff bar | U2 |
| In-game: aura secrecy | Out of combat the buff reads, with its duration (confirms the learned duration). In combat a read returns nil, as for Victorious | U2, U5 |
| In-game: enchant read | `C_Item.GetWeaponEnchantInfo` reads a stone's time left out of combat | U3, U5 |
| In-game: click to apply | With no stone on, click the icon: the stone goes on the named hand. With dual weapons, the second click goes on the off hand | U3 |
| In-game: combat safety | Pull with the reminder showing: it hides with no "action blocked" or taint error. Leaving combat brings it back | U3 |
| In-game: stone IDs and fists | 287978 and 287980 name real stones; a weightstone applies to a fist weapon | U3, U5 |
| Restart | A full client restart after the TOC change; `/reload` won't load `Extras.lua` | U2 |

---

## Definition of Done

- R1 to R14 hold, each covered by a test scenario in U1 to U4 or an in-game check above.
- `wowlua test` and `wowlua check` pass.
- `docs/forever-client-research.md` has a row for each in-game check, marked Unverified. The user updates each row after running the check. The implementer is done before those checks.
- With both reminders off, which is the default, nothing on screen changes for an existing player.
- No abandoned experiment code, debug prints or probe commands remain.
- Nothing was committed by the agent; the user commits.

---

## Open Questions

### Deferred to Implementation

- Whether Battle Shout's aura is readable in combat (`C_Secrets.ShouldSpellAuraBeSecret` returning false for its IDs). If it is, a later change can drop KTD3's in-combat gate for Battle Shout. Until then the cast timer alone drives the in-combat state.
- Whether the wowlua emulator implements `C_Item.GetWeaponEnchantInfo`, `Enum.WeaponSlot` and secure macro clicks. Tests stub the reads and assert the macrotext either way.
- The name of 287978. If it turns out stronger than Rough, move it up in KTD5's order.
- Exact helper names, frame names beyond the two tests use, and the Extras page height.
