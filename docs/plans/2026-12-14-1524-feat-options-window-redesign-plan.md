---
title: Options Window Redesign - Plan
type: feat
date: 2026-12-14
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-brainstorm
execution: code
---

# Options Window Redesign - Plan

## Goal Capsule

- **Objective:** A player who opens OverpowerAlert's options can see and change the common settings of every alert straight away, and can find any other setting without scrolling.
- **Means:** A front page that lists all six alerts, and a page per alert split into cards that open one at a time (KTD3, KTD4, KTD5).
- **Authority:** The Product Contract's Requirements win on behavior. Key Technical Decisions win on mechanism within them. A unit overrides neither. `docs/ideation/2026-12-14-options-layout-sketches.html`, option A, shows the intended layout, and a requirement wins where the two differ.
- **Stop conditions:**
  - Stop and report if a card cannot fit the page area at the window's normal size, even in two columns, without dropping a setting. R10 and R23 would then conflict.
  - Stop and report if any requirement turns out to need a new or changed saved setting, since R24 rules that out.
  - Stop and report if the Weapon Enhancement icon cannot be raised in front of the window out of combat without a blocked-action error.
- **Execution profile:** One change set, left uncommitted in the working tree. The user commits by hand. The agent does not commit, push, branch or open PRs. Units are ordered by dependency.
- **Who finishes:** The implementer lands U1 to U10 and verifies them in the wowlua emulator. The user does the in-game checks in the Verification Contract and commits.

---

## Product Contract

Product Contract preservation: changed. R25 to R30 were added to answer the Outstanding Questions, and the user confirmed them at plan time. The question about fitting the tallest card moved to Open Questions, so the Outstanding Questions section is gone.

### Summary

The options window opens on a list of all six alerts with their most-used settings. A Settings button on each row opens that alert's page, where the settings are split into cards and one card is open at a time. General settings and profiles get tabs of their own. One dropdown, "Where it shows", replaces the three nameplate checkboxes.

### Problem Frame

Players have complained that the settings are cluttered and hard to navigate. They wanted to turn off nameplate anchoring, couldn't find it, and said there was no such option. They found it on a second look. The setting exists as a checkbox about 740 px down the Overpower tab.

The pages are long because each one is a single column. At 1920×1080 the window shows 494 px of a page. These are the measured heights in the emulated client:

| Page | Height, default settings | Controls |
|---|---|---|
| Overpower | 1156 px (1605 px with everything on) | 26 |
| Revenge, Victory Rush | 937 px each | 20 each |
| Execute | 853 px | 18 |
| General | 820 px | 18 |
| Extras | 517 px (836 px with both reminders on) | 9 (21) |

The November 2026 cleanup closes a section only when its feature is off. Players who use the most features still get the longest pages.

Three smaller faults add to the confusion:

- The window opens on General, whose first controls are the profile dropdown and seven profile buttons. No alert setting is in view.
- Preview draws the icon behind the options window when the icon is at its default position, so the button appears to do nothing.
- The slash command help repeats on every ability page, and WoW reads part of it as a color code, so it displays `overpowerevenge`.

### Key Decisions

- **Rebuild the window around a front page and alert pages.** (session-settled: user-directed — chosen over a single smaller improvement: the front page and the short alert pages solve the problem together.) Governs R1, R5, R6.
- **Open on a list and go into one alert at a time.** (session-settled: user-approved — chosen over a tab per alert, and over an alert list beside the settings: every alert is visible at once, and the list-beside-settings layout ran past the bottom of the window.) Options B and C stay in the sketches file in case the layout is revisited. Governs R1, R5.
- **Ask where the icon shows in one dropdown.** (session-settled: user-approved — chosen over a two-choice dropdown and over keeping the three checkboxes: the checkboxes only ever give four results, and all four stay available.) Governs R11, R12.
- **"No icon" is a choice in that dropdown.** (session-settled: user-approved — chosen over greying the dropdown out when the icon is off, and over letting it change a hidden icon: the dropdown always states what the player will see.) Governs R13, R29.
- **Shared settings go in General, split into cards.** (session-settled: user-approved — chosen over putting them on each reminder's page or on the front page: they apply to more than one alert.) Governs R16.
- **Fix Preview and add `/opa <alert>` in this work.** (session-settled: user-approved — chosen over also adding arrange mode and a shared look for all abilities: these two are small and help players find settings.) Governs R21, R22, R27.
- **Cards open and close on click.** This reverses a boundary in `docs/plans/2026-11-27-2335-feat-collapsible-options-sections-plan.md`, which ruled out headings that toggle on click. That plan's approach left the pages in the table above too long. Governs R6, R7.
- **Plan-time answers to the brainstorm's open questions.** (session-settled: user-approved — chosen over remembering the last open card, giving the reminders the full ability card set, and leaving reminders without short names: each keeps the pages simple.) Governs R25, R26, R27, R28, R30.

### Requirements

**Front page**

- R1. The options window always opens on the Alerts tab, which lists Overpower, Revenge, Victory Rush and Execute, then Battle Shout and Weapon Enhancement under a Reminders heading.
- R2. Each ability row has on/off, the sound with a play button, "Where it shows", and a Settings button.
- R3. Each reminder row has on/off and a Settings button only.
- R4. A change made on a row and the same setting on the alert's page always agree.
- R30. Choosing "Custom" in a row's sound dropdown opens that alert's page on the Sound card, where the sound file is typed.

**Alert pages**

- R5. A row's Settings button opens that alert's page, and an "All alerts" button on the page returns to the list.
- R6. An alert's page is split into cards, and opening one closes the one that was open.
- R7. Each card shows whether its part is on, or its main value, without being opened. Examples are "Warhorn" for Sound and "64 px" for Icon.
- R8. An ability's cards are When, Sound, Icon, Where, Text, Action bars and Countdown.
- R9. A setting appears only on the pages of alerts it applies to. Execute has no Countdown card and no on-cooldown option, and "Only alert when your target dodged" appears only for Overpower.
- R10. Every setting available today can still be reached.
- R25. An alert's page opens with its first card open.
- R26. Battle Shout's cards are When (hide while active), Icon (size, glow, position) and Countdown. Weapon Enhancement's page has a single Icon card, open.

**Where it shows**

- R11. For each ability, one dropdown on the front page and on the alert's Where card replaces the "on the nameplate", "both" and "fallback" checkboxes. Its choices are "My spot", "On the nameplate", "On the nameplate, or my spot if there isn't one", "Both" and "No icon".
- R12. The dropdown reads and writes the settings the three checkboxes use today, so a player's icon stays where it was after updating.
- R13. "No icon" turns the ability's icon off, and choosing any other entry turns it on.
- R14. While icons are grouped, the choices that mean "my spot" say "in the icon group" instead.
- R15. When a change to "Where it shows" also changes whether Overpower alerts only for the player's target, a short line by the dropdown says so.
- R29. While "No icon" is chosen, the Icon card says the icon is off and shows none of its settings.

**General and Profiles**

- R16. The General tab has three cards: Alerts (combat only, icon grouping), Reminders (grouping, hide in rested areas, hide outside instances) and Font.
- R17. The Profiles tab holds profiles, import and export, and talent sets.
- R18. Alerts, General and Profiles are the only tabs. The ability tabs and the Extras tab are removed.

**Wording**

- R19. Labels are short, and longer explanations move into tooltips. "Experimental" warnings stay visible on the page.
- R20. The slash command help appears once in the window, and every command in it displays as it must be typed.
- R28. The slash command help sits at the bottom of the Alerts tab's list.

**Preview and slash commands**

- R21. Preview shows the alert in front of the options window, for abilities and reminders.
- R22. `/opa` followed by an alert's name opens the options window on that alert's page. The short names that work in other commands today, such as `rev`, work here too.
- R27. `/opa shout` and `/opa battleshout` open Battle Shout's page, and `/opa weapon` and `/opa weaponenhancement` open Weapon Enhancement's.

**Fit and compatibility**

- R23. No tab, alert page or open card needs scrolling at the options window's normal size, whatever is turned on. Long dropdown menus may still scroll.
- R24. Saved settings, profiles and import strings from the current version keep working without changes.

### Key Flows

```mermaid
flowchart TB
  O["/opa or the game's Options window"] --> A["Alerts tab: all six alerts"]
  S["/opa revenge"] --> P["Alert page: cards, one open"]
  A -->|Settings button| P
  A -->|Custom sound picked on a row| P
  P -->|All alerts button| A
  A <-->|tab| G["General tab: three cards"]
  A <-->|tab| R["Profiles tab"]
```

- F1. Change a common setting
  - **Trigger:** The player opens the options window.
  - **Steps:** The list shows. The player changes on/off, sound or "Where it shows" on a row.
  - **Outcome:** The change applies without opening another page.
  - **Covered by:** R1, R2, R11
- F2. Change a detailed setting
  - **Trigger:** The player clicks Settings on a row.
  - **Steps:** The alert's page opens on its first card. The player picks a card by its name and value, changes a setting, and clicks "All alerts".
  - **Outcome:** The player is back on the list without having scrolled.
  - **Covered by:** R5, R6, R7, R23, R25
- F3. Go straight to one alert
  - **Trigger:** The player types `/opa revenge`.
  - **Outcome:** The window opens on Revenge's page.
  - **Covered by:** R22, R27

### Acceptance Examples

- AE1. Turning off nameplate anchoring
  - **Covers:** R2, R11, R12
  - **Given:** Overpower's icon shows on the nameplate.
  - **When:** The player opens the options window and picks "My spot" on the Overpower row.
  - **Then:** The icon shows at its fixed position, and the player never left the first page.
- AE2. Updating with existing settings
  - **Covers:** R12, R24
  - **Given:** Before the update, "on the nameplate" and "fallback" were ticked and "both" was not.
  - **When:** The player opens the options window after the update.
  - **Then:** The dropdown says "On the nameplate, or my spot if there isn't one", and the icon behaves as before.
- AE3. Turning the icon off and on
  - **Covers:** R4, R13, R29
  - **Given:** Revenge is set to "Both".
  - **When:** The player picks "No icon", then "On the nameplate".
  - **Then:** The icon turns off and then back on, on the nameplate only. The front page and Revenge's page show the same choice each time, and the Icon card says the icon is off while "No icon" is chosen.
- AE4. Grouped icons
  - **Covers:** R14
  - **Given:** Icon grouping is on and Revenge is set to "My spot".
  - **When:** The player looks at the Revenge row.
  - **Then:** The dropdown says "In the icon group".
- AE5. Overpower's target-only default changes
  - **Covers:** R15
  - **Given:** Overpower's icon is on the nameplate, and the player has never changed "Only alert when your target dodged".
  - **When:** The player picks "My spot" or "No icon".
  - **Then:** Overpower now alerts only for the player's target, as it does today, and a line by the dropdown says so.
- AE6. Target-only already chosen
  - **Covers:** R15
  - **Given:** The player turned on "Only alert when your target dodged" while the icon was on the nameplate.
  - **When:** The player picks "My spot".
  - **Then:** The setting stays on and no line appears.
- AE7. Preview at the default position
  - **Covers:** R21
  - **Given:** Overpower's icon is at its default position, which the options window covers.
  - **When:** The player clicks Preview.
  - **Then:** The icon shows in front of the window.
- AE8. Reopening the window
  - **Covers:** R1
  - **Given:** The player closed the window on Execute's page.
  - **When:** The player opens it again with `/opa`.
  - **Then:** The list of alerts shows.
- AE9. A custom sound from the front page
  - **Covers:** R30
  - **Given:** The window shows the list of alerts.
  - **When:** The player picks "Custom" in Revenge's sound dropdown.
  - **Then:** Revenge's page opens on the Sound card with the sound file box showing.

### Success Criteria

- A player who wants to turn off nameplate anchoring finds it on the first page without being told where it is.
- With every feature turned on, every page fits in the 494 px visible at 1920×1080. An automated test measures this, so a later feature that breaks R23 fails the test.

### Scope Boundaries

**Deferred for later**

- Arrange mode: hiding the options window and moving every icon at once.
- One shared look for all four abilities.
- Dragging icons on a pretend nameplate. Nameplate offsets stay typed numbers.

**Not part of this work**

- Alert pages as entries in the game's own settings sidebar.
- A search box or ready-made presets.
- Merging the low-rage icon options. "Fade" and "blue" give a distinct result when used together, so both stay.
- Changes to when alerts fire. R15 only explains an existing behavior.
- Remembering which card was open, per alert or per session. R25 opens the first card every time.
- `/opa test`, `toggle`, `unlock` and `lock` for the reminders. R27 adds the reminder names only for opening their pages.

### Dependencies / Assumptions

- The sizes and the Preview and slash help faults were confirmed in the wowlua emulator. Nothing has been checked in the live Forever client.
- Some reminder icons can't be moved or previewed in combat. That game restriction stays, so R21 applies to them out of combat.

### Sources / Research

- `docs/ideation/2026-12-14-options-layout-sketches.html`: the chosen layout (A) and the two alternatives.
- `docs/ideation/2026-12-14-options-ui-usability-ideation.html`: the measurements, the deferred ideas and the rejected ones.
- `docs/plans/2026-11-27-2335-feat-collapsible-options-sections-plan.md`: the cleanup this work builds on.
- `docs/forever-client-research.md`, "Options page": how the window is registered and opened, and that the tab template is unverified in the live client.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **The options code is split into four files, loaded in this order.** (session-settled: user-approved — chosen over keeping one `Options.lua`: the rewrite would otherwise leave one file of well over 2000 lines, while the addon's other features already live one per file.)
  - `OptionsWidgets.lua`: the control builders that exist today (checkbox, radio dropdown, number box, number slider, button, label, countdown controls), plus the card strip, the tooltip helper and the sound menu builder.
  - `OptionsAlerts.lua`: the front page, the ability pages and the reminder pages.
  - `OptionsGeneral.lua`: the General and Profiles tabs and the profile dialog.
  - `Options.lua`: the window, its three tabs, view switching, `ns.CreateOptions`, `ns.OpenOptions` and `ns.RefreshOptions`.
  - The files share code through one table on `ns` (named `ns.OptionsUI` here; the implementer picks the name). `OverpowerAlert.toc` and the `load-order` in `wowlua.json` both list the four files in place of `Options.lua`.
- KTD2. **One pair of functions in `Display.lua` owns "Where it shows".** `Display.lua` already turns the three keys into a placement in `PlaceIcon`, so the mapping sits beside it. The front page and the Where card call it instead of writing keys. Names such as `ns.GetIconPlace(abilityKey)` and `ns.SetIconPlace(abilityKey, place)` are provisional. Writing leaves the keys a choice doesn't use unchanged, so nothing is lost when a player switches back. The mapping is in the High-Level Technical Design. Governs R11, R12, R13, R24.
- KTD3. **Pages are fixed frames, not scroll frames.** Each view fills the page area under the tab row. Fit comes from showing one card at a time (R6) and from keeping the November behavior inside each card: a feature's own settings show only while that feature is on. The Text card's size and position, the rage threshold's settings, the bar glow style and the countdown's position keep collapsing as they do now. Governs R6, R23.
- KTD4. **The card strip is one reusable control.** It is a row of equal buttons. Each card has a title, a summary function and a body frame. Clicking a card shows its body, hides the others' and marks it selected. The strip recomputes every summary after any change made on its page and when the page shows. That keeps R4 and R7 true without each control knowing about the strip. The ability pages, the reminder pages and the General tab all use it. Summary text wider than its card is cut off with an ellipsis. Governs R6, R7, R16, R25, R26.
- KTD5. **The Alerts tab shows either the list or one alert's page.** General and Profiles are single views. `ns.OpenOptions(alertKey)` gains an optional alert key, which opens that alert's page. The panel's `OnShow` shows the list unless an alert key is waiting, so every open except `/opa <alert>` (R22) lands on the list. When the panel is already showing, `ns.OpenOptions(alertKey)` selects the Alerts tab and switches straight to that alert's page with its first card open, and leaves no key waiting. `ns.RefreshOptions` reloads the view on screen without changing it, so a profile or talent-set switch leaves the player where they were. The panel frame gets a global name (`OverpowerAlertOptionsPanel` here) so tests can find it. Governs R1, R5, R18, R22.
- KTD6. **A preview raises its own frame in front of the window, and only while it shows.** The ability icon and text frames move to `FULLSCREEN_DIALOG`, the strata Unlock already uses (`SetUnlocked` in `Display.lua`). They go back to `HIGH` when the preview fades, when a real alert takes over the frame, and on unlock or lock. The reminder icons do the same from `LOW` in `Extras.lua`. A protected Weapon Enhancement frame never changes strata in combat. If its preview ends in combat, it returns to `LOW` on `PLAYER_REGEN_ENABLED`. The action bar glow preview needs no change, because it lights the player's own buttons. Governs R21.
- KTD7. **The options code detects the target-only change by comparing before and after.** The dropdown handler reads `ns.TargetOnly()`, sets the place, reads it again and calls `ns.Check()`. When the two reads differ, it shows the line for R15 under that dropdown. The line hides when the view changes. `ns.TargetOnly` and `ns.SetTargetOnly` stay as they are. Governs R15.
- KTD8. **Long help moves into tooltips through one helper.** The helper takes a control and a string key and shows the text on hover. Labels get new short `L.*` keys. The long texts stay in `Strings.lua` as tooltip strings. Keys with no remaining use are deleted: `ICON_ON_NAMEPLATE`, `NAMEPLATE_BOTH`, `NAMEPLATE_FALLBACK`, `NAMEPLATE_NEEDS_ICON` and `EXTRAS`. No locale files exist yet, so deleting keys breaks nothing. `PER_SPEC_HINT` and `OVERPOWER_NAMEPLATE_NOTE` stay as visible text (R19). Governs R19, R20.
- KTD9. **The front-page sound dropdown and the Sound card build their menu from one function.** It takes the ability and what to do when "Custom" is picked. On a row, picking Custom opens the alert's page on the Sound card. On the Sound card, it shows the path box as today. Governs R2, R30.
- KTD10. **A closed "Where it shows" dropdown shows a short label, and its menu shows the full choices.** The page area is about 620 px wide, and a front-page row has to hold on/off, the name, sound, play, place and Settings. A closed dropdown reading "On the nameplate, or my spot if there isn't one" would not fit. Short labels such as "Nameplate, else spot" are set with `OverrideText`, the way the sound dropdown shows its sound's name. Governs R11, R14.
- KTD11. **The slash command handler learns a page-opening form.** A single word that is an ability alias (`ABILITY_ALIASES`) or a reminder alias (`shout`, `battleshout`, `weapon`, `weaponenhancement`) opens that page. The reminder aliases live in their own table, so `test`, `toggle`, `unlock` and `lock` still accept abilities only. `L.UNKNOWN_ABILITY` is unchanged. Governs R22, R27.

### High-Level Technical Design

Where the options code sits after the split, and what each file calls.

```mermaid
flowchart TB
  W["Options.lua: window, tabs, view switching, OpenOptions, RefreshOptions"]
  A["OptionsAlerts.lua: front page, ability pages, reminder pages"]
  G["OptionsGeneral.lua: General tab, Profiles tab, profile dialog"]
  C["OptionsWidgets.lua: controls, card strip, tooltips, sound menu"]
  D["Display.lua: GetIconPlace / SetIconPlace, preview strata"]
  E["Extras.lua: reminder preview strata"]
  O["OverpowerAlert.lua: settings, TargetOnly, slash command"]
  W --> A
  W --> G
  A --> C
  G --> C
  A --> D
  A --> E
  A --> O
  O -->|"/opa alert"| W
```

The views on the Alerts tab.

```mermaid
stateDiagram-v2
  [*] --> List: window shown, no alert requested
  [*] --> Page: window shown by /opa alert
  List --> Page: Settings, or Custom sound on a row
  Page --> List: All alerts
  Page --> Page: card clicked, one open
  List --> List: profile switch reloads
  Page --> Page: profile switch reloads
```

"Where it shows" and the settings behind it. Reading takes the first row that matches, from the top. Writing sets the listed values and leaves the cells marked "kept" as they were.

| Choice | Read when | `showIcon` | `iconOnNameplate` | `nameplateBoth` | `nameplateFallback` |
|---|---|---|---|---|---|
| No icon | `showIcon` is false | false | kept | kept | kept |
| My spot | `iconOnNameplate` is false | true | false | kept | kept |
| Both | `nameplateBoth` is true | true | true | true | kept |
| On the nameplate, or my spot if there isn't one | `nameplateFallback` is true | true | true | false | true |
| On the nameplate | otherwise | true | true | false | false |

### Card contents

Where each setting on today's ability page goes. R10 holds when every row here has a home. Hints that become tooltips are marked (tooltip).

| Card | Settings |
|---|---|
| Page header | "All alerts", the alert's name, on/off, the one-line description |
| When | stance checkboxes, the stance hint (tooltip), on cooldown (not Execute), only my target (Overpower), Execute's stance explanation |
| Sound | sound dropdown and Test, Shared Media hint (tooltip), custom file box, channel |
| Icon | size, glow, blue while short on rage, rage threshold with its slider, look and colour, the threshold hint (tooltip), Preview |
| Where | "Where it shows", side and X/Y offsets (nameplate choices only), offset hint (tooltip), Overpower's experimental note, Unlock Icon and Reset Position (choices that use the spot), Preview, the target-only line |
| Text | show text, custom text, size, Unlock Text, Reset Position, Preview, the move hint (tooltip) |
| Action bars | glow on the bars, button glow, Preview, the bar hint (tooltip) |
| Countdown | show countdown, position, automatic size and size |

Execute's four-line description splits in two. The first sentence stays on the page header, and the stance explanation moves into its When card.

### Assumptions

- The page area is about 620 px wide and 494 px tall at 1920×1080 in the emulator, measured before this work. The fit test checks against the panel's own bounds rather than these numbers, so it holds at any size.
- The tallest card is Icon on Overpower with the rage threshold on, at roughly 300 px of controls. It is expected to fit under the card strip in one column.

### Risks

| Risk | Mitigation |
|---|---|
| The live client's settings window has a different size or scale from the emulator's, and a card runs off the bottom. | The fit test measures against the panel, not fixed numbers. The in-game check in the Verification Contract looks at the tallest card at the default UI scale. |
| Rewriting the options tests drops coverage of behavior that still exists. | U5 to U7 port each old test that still describes a behavior. U5's Approach lists what moves where. |
| A preview that ends during combat changes a protected frame's strata. | KTD6 waits for the end of combat. U2 tests it. |
| `PanelTopTabButtonTemplate` behaves differently in the live client. | The existing fallback to plain buttons is kept. The tab row only shrinks from six tabs to three. |

---

## Implementation Units

### U1. "Where it shows" model

**Goal:** Read and write the five choices over the existing settings, in one place.

**Requirements:** R11, R12, R13, R24 (KTD2)

**Dependencies:** None

**Files:**
- Modify: `Display.lua`
- Create: `tests/iconplace.test.wowlua`

**Approach:**
- Add the getter and setter beside `PlaceIcon`, following the table in the High-Level Technical Design.
- After a write, clear the element's `placedKey` so an icon that is up moves at once, as `ns.ResetPosition` does.
- The front page, the card summaries and the tests all read the getter.

**Patterns to follow:** `PlaceIcon` and `ns.ResetPosition` in `Display.lua`.

**Test scenarios:**
- Covers AE2. `iconOnNameplate` true, `nameplateFallback` true and `nameplateBoth` false read as nameplate-or-spot.
- Every combination of the three nameplate keys reads as the choice whose placement `PlaceIcon` produces. For example, anchor off with both and fallback on reads as My spot.
- `showIcon` false reads as No icon whatever the other keys are.
- Writing each choice, then reading, returns that choice.
- Writing No icon and then My spot keeps `nameplateBoth` and `nameplateFallback` as they were.
- Covers AE3. With an icon showing on a nameplate in the emulator, writing My spot moves it to its fixed position with no other event.
- A profile exported before the change and imported after it reads as the same choice. Covers R24.

**Verification:** The getter's answer matches where the emulator draws the icon for each choice.

### U2. Preview in front of the window

**Goal:** Every Preview shows its alert in front of the options window and leaves normal alerts where they were.

**Requirements:** R21 (KTD6)

**Dependencies:** None

**Files:**
- Modify: `Display.lua`, `Extras.lua`
- Create: `tests/preview.test.wowlua`

**Approach:**
- In `Display.lua`, mark a preview when it is shown and raise the frame. Put the strata back in the fade's `OnFinished`, in `ShowElement` for a real alert, and in `ns.SetUnlocked`.
- In `Extras.lua`, raise in `ns.PreviewExtras` and put the strata back where the preview time runs out. A protected frame waits for `PLAYER_REGEN_ENABLED` if combat has started.
- The options buttons and `/opa test` keep calling the same preview functions.

**Patterns to follow:** The strata switch in `ns.SetUnlocked` (`Display.lua`) and `SetIconUnlocked` (`Extras.lua`). The existing combat handling for the Weapon Enhancement button in `Extras.lua`.

**Test scenarios:**
- Covers AE7. Previewing Overpower's icon puts its frame at `FULLSCREEN_DIALOG`, and the frame is back at `HIGH` after the fade.
- Previewing the text raises and restores it the same way.
- A real alert arriving during a preview leaves the frame at `HIGH`.
- Unlocking during a preview and then locking leaves the frame at `HIGH`.
- Previewing Battle Shout raises its icon, and the icon is back at `LOW` when the preview ends.
- Weapon Enhancement's preview ends after combat has started. Its strata is unchanged until combat ends, then it is `LOW`, and no error is raised.
- With icons grouped, a preview raises the previewed icon.

**Verification:** In the emulator, with the window open, the previewed icon is drawn over it at its default position.

### U3. Window, tabs and shared controls

**Goal:** Replace the six scrolling tabs with three fixed tabs, and move the control builders into a file of their own.

**Requirements:** R1, R5, R18, R22 (KTD1, KTD3, KTD4, KTD5, KTD8)

**Dependencies:** None

**Files:**
- Create: `OptionsWidgets.lua`, `OptionsAlerts.lua`, `OptionsGeneral.lua`
- Modify: `Options.lua`, `OverpowerAlert.toc`, `wowlua.json`
- Create: `tests/optionswindow.test.wowlua`

**Approach:**
1. Move the control builders from the top of `Options.lua` into `OptionsWidgets.lua` unchanged, and add the card strip and the tooltip helper.
2. Rebuild `ns.CreateOptions` with the Alerts, General and Profiles tabs, a fixed page frame per tab, and the view switching in KTD5. `ns.OpenOptions` takes an optional alert key.
3. Create `OptionsAlerts.lua` and `OptionsGeneral.lua` with the builder entry points the shell calls. U4 to U7 fill them.
4. Update the load order in `OverpowerAlert.toc` and `wowlua.json`.
5. Keep `ns.OnUnlockChanged` and `ns.OnExtrasUnlockChanged`, which `Display.lua` and `Extras.lua` call. They move with the pages that own the buttons.

**Patterns to follow:** `CreateTab` and the panel registration in `Options.lua`. The group frames in `BuildAbilityPage`'s `Relayout`.

**Test scenarios:**
- The window has exactly three tabs, Alerts, General and Profiles, and no `ScrollFrame` under the panel.
- Covers AE8. Opening the window shows the list. Closing it on an alert's page and opening it again shows the list.
- `ns.OpenOptions("revenge")` opens Revenge's page with its first card open (R25).
- With the window already open on the General tab, and again on Execute's page, `ns.OpenOptions("revenge")` shows Revenge's page. Hiding and showing the panel afterwards shows the list.
- A profile switch while an alert's page is showing keeps that page showing, with its values reloaded.
- A card strip with three cards opens the clicked card and closes the open one.
- A summary wider than its card is cut off and does not overlap the next card.
- Hovering a control that has a tooltip shows its text.

**Verification:** The window opens on the Alerts tab in the emulator, and the tab row has three tabs.

### U4. Front page

**Goal:** The list of six alerts with their common settings.

**Requirements:** R1, R2, R3, R4, R11, R14, R15, R20, R28, R30 (KTD2, KTD7, KTD9, KTD10)

**Dependencies:** U1, U3

**Files:**
- Modify: `OptionsAlerts.lua`, `OptionsWidgets.lua`, `Strings.lua`
- Create: `tests/alertslist.test.wowlua`

**Approach:**
- Build one row per ability: on/off, name, the sound dropdown from the shared builder with a play button, the "Where it shows" dropdown, and Settings.
- Build one row per reminder: on/off, name and Settings. Turning one on calls `ns.ApplyExtras`, as the Extras tab's checkbox does.
- The "my spot" labels switch to the group wording while `ns.General().iconLayout` is `group`.
- On the front page, the R15 line appears directly under the Overpower row, and the rows below it move down to make room.
- The slash help goes at the bottom, with its pipe characters written as `||` so they display (R20). It also names the new `/opa <alert>` form.

**Patterns to follow:** The sound menu in `BuildAbilityPage`, and `CreateRadioDropdown` for the place dropdown.

**Test scenarios:**
- Covers AE1. With Overpower on the nameplate, choosing My spot on its row sets `iconOnNameplate` false, and the icon shows at its fixed position.
- Each row's on/off sets that alert's `enabled`. The reminder rows set `ns.BattleShoutConfig().enabled` and `ns.WeaponEnhancementConfig().enabled`.
- Picking a sound on a row saves it and plays it. The play button plays the saved sound.
- Covers AE9. Picking Custom on Revenge's row opens Revenge's page on the Sound card with the path box showing.
- Covers AE4. With icons grouped, Revenge's row reads "In the icon group" for My spot, and its menu uses the group wording.
- Covers AE5. With Overpower on the nameplate and `targetOnly` and `anyMob` both false, choosing My spot shows the line and `ns.TargetOnly()` is true. Choosing No icon from the nameplate does the same.
- Covers AE6. With Overpower on the nameplate and `targetOnly` true, choosing My spot shows no line.
- The reminder rows have no sound or place controls.
- The slash help on the page displays `overpower|revenge`.
- After a change on Revenge's page, returning to the list shows the same value on Revenge's row (R4).

**Verification:** In the emulator the list fits the page with all six rows and the slash help visible.

### U5. Ability pages

**Goal:** Each ability's settings on one page of cards.

**Requirements:** R4 to R10, R13, R15, R19, R25, R29 (KTD3, KTD4, KTD7, KTD8)

**Dependencies:** U1, U3, U4

**Files:**
- Modify: `OptionsAlerts.lua`, `Strings.lua`
- Modify: `tests/optionslayout.test.wowlua`, `tests/nameplateoption.test.wowlua`

**Approach:**
- Move each section of `BuildAbilityPage` into its card, following the Card contents table.
- Remove the "Show the icon" checkbox. The Icon card shows R29's note while the place is No icon.
- On the Where card, the nameplate settings show only for nameplate choices, and Unlock Icon and Reset Position only for choices that use the spot.
- Execute gets no Countdown card and no on-cooldown option. Only Overpower gets "only my target" and the experimental nameplate note.
- `optionslayout.test.wowlua` keeps its in-card collapse tests: text, rage, bar glow, countdown, the profile switch, and the saved text and size. It opens pages with `ns.OpenOptions(key)` and clicks the card first. Its bottom-of-page checks become fit checks against the page frame, because the slash help no longer sits on ability pages.
- `nameplateoption.test.wowlua` drops the greyed-checkbox and tooltip tests and keeps the target-only test, now driven through the Where card's dropdown.

**Execution note:** Port the existing options tests before moving the controls, so each in-card behavior has a failing test to land against.

**Patterns to follow:** `BuildAbilityPage` and its `Relayout` in today's `Options.lua`. The test helpers in `tests/optionslayout.test.wowlua` (`Each`, `TextOf`, `Find`), scoped to the open card.

**Test scenarios:**
- Covers F2. Clicking Settings on Overpower's row shows its page with When open and the other six cards closed. "All alerts" returns to the list.
- Clicking each card in turn shows only that card's settings.
- With Overpower's sound set to a named sound, its Sound card's summary shows that name. Icon shows the size in px. Text, Action bars and Countdown show on or off.
- Changing the icon size on the Icon card updates the card's summary at once.
- Covers AE3. Choosing No icon on the Where card shows R29's note on the Icon card, and the Icon summary reads off. Choosing On the nameplate brings the Icon card's settings back.
- Execute's page has six cards, no Countdown, and no on-cooldown checkbox. Revenge's When card has no "only my target".
- Turning the text off on the Text card hides its size, custom text and buttons. Turning it on brings them back with their saved values.
- Turning the rage threshold on shows its slider, look and colour inside the Icon card.
- Covers AE5 on the Where card. The line appears under its dropdown.
- A profile switch with Revenge's page open reloads every card's values and summaries.
- Every setting key in `Defaults` in `OverpowerAlert.lua` that the old page edited has a control on some card. Covers R10.

**Verification:** Each ability's page matches the Card contents table in the emulator.

### U6. Reminder pages

**Goal:** Battle Shout and Weapon Enhancement get pages of their own.

**Requirements:** R3, R5, R6, R26 (KTD4)

**Dependencies:** U3, U4

**Files:**
- Modify: `OptionsAlerts.lua`, `Strings.lua`
- Modify: `tests/extrastab.test.wowlua`, `tests/extrasalt.test.wowlua`

**Approach:**
- Move `BuildExtrasPage`'s two sections onto pages with the cards in R26, under the same header as the ability pages.
- Each reminder's description becomes its page's one-line description. The dismiss explanation from `EXTRAS_DESCRIPTION` becomes a tooltip on the header.
- The reminder grouping and hide options move to the General tab (U7).
- `extrastab.test.wowlua` opens the pages with `ns.OpenOptions("battleShout")` and `ns.OpenOptions("weaponEnhancement")` instead of looking for the Extras tab. `extrasalt.test.wowlua` keeps its no-errors check on a non-warrior, run through the new pages.

**Patterns to follow:** `BuildExtrasPage`'s `Section` and its Battle Shout `build` in today's `Options.lua`.

**Test scenarios:**
- Battle Shout's page has When, Icon and Countdown cards, and When is open first.
- Weapon Enhancement's page has one card, Icon, open, with size, Unlock Icon, Reset Position and Preview.
- "Hide while active" on Battle Shout's When card saves `hideActive`.
- On a mage profile, opening both reminder pages and clicking Preview, Reset Position and Unlock Icon raises no error.
- With reminder grouping on, Unlock Icon on a reminder page unlocks the reminder group, as before.

**Verification:** Both reminder pages fit the page area in the emulator with their reminder on.

### U7. General and Profiles tabs

**Goal:** Shared settings in three cards, and profiles on a tab of their own.

**Requirements:** R16, R17, R19 (KTD4, KTD8)

**Dependencies:** U3

**Files:**
- Modify: `OptionsGeneral.lua`, `Strings.lua`
- Create: `tests/optionsgeneral.test.wowlua`

**Approach:**
- The General tab's cards are Alerts (combat only and the proc icon grouping from `BuildGeneralPage`), Reminders (the reminder grouping, hide in rested areas and hide outside instances from `BuildExtrasPage`), and Font.
- The Profiles tab gets the profile controls and the talent sets from `BuildGeneralPage`. The profile dialog is unchanged, and `PER_SPEC_HINT` stays visible.
- `ns.RefreshCurrentSet` keeps working, because `OverpowerAlert.lua` calls it on a talent swap.

**Patterns to follow:** `BuildGeneralPage` and `BuildDialog` in today's `Options.lua`.

**Test scenarios:**
- The General tab shows three cards, and Alerts is open first.
- "Only show alerts in combat" on the Alerts card calls `ns.SetCombatOnly` and saves it.
- Choosing grouped on the Alerts card enables grow, spacing, Unlock Icons and Reset Position, as today.
- The Reminders card's hide options save to `ns.ExtrasConfig()` and call `ns.ApplyExtras`.
- Choosing a font on the Font card updates its sample.
- The Profiles tab's New, Copy, Rename, Delete, Reset, Export and Import open the same dialogs as before. Rename and Delete stay disabled on Default.
- Turning talent sets on enables both set dropdowns, and the experimental note is visible.

**Verification:** `tests/profiles.test.wowlua` and `tests/profileio.test.wowlua` still pass unchanged.

### U8. `/opa <alert>`

**Goal:** Typing an alert's name opens its page.

**Requirements:** R22, R27 (KTD11)

**Dependencies:** U3

**Files:**
- Modify: `OverpowerAlert.lua`
- Create: `tests/slash.test.wowlua`

**Approach:**
- In the slash handler, before the final `ns.OpenOptions()` call, check the first word against both alias tables and pass the matched key.
- An unrecognised single word still opens the window on the list.

**Patterns to follow:** `ABILITY_ALIASES` and the slash handler in `OverpowerAlert.lua`.

**Test scenarios:**
- Covers F3. `/opa revenge` and `/opa rev` open Revenge's page.
- `/opa op`, `/opa vr` and `/opa ex` open Overpower's, Victory Rush's and Execute's pages.
- `/opa shout` and `/opa battleshout` open Battle Shout's page. `/opa weapon` and `/opa weaponenhancement` open Weapon Enhancement's.
- `/opa test shout` prints the unknown ability message and opens nothing.
- `/opa` alone opens the list.
- `/opa test revenge`, `/opa toggle rev` and `/opa unlock op` behave as before.

**Verification:** The commands work in the emulator through `mcp__wowlua__slash`.

### U9. No-scroll fit test

**Goal:** One test that fails whenever any view or card runs past the page area.

**Requirements:** R23, Success Criteria

**Dependencies:** U4, U5, U6, U7

**Files:**
- Create: `tests/optionsfit.test.wowlua`

**Approach:**
- Turn on every feature for every alert: text, icon, nameplate Both, rage threshold, bar glow, countdown with a manual size, custom sound, both reminders and both groupings.
- Open each view and each card in turn. Check that every visible region under the panel lies inside the panel's bounds, in height and in width.
- If a card does not fit, lay it out in two columns. Which controls move is decided in implementation (see Open Questions).

**Patterns to follow:** `Each` in `tests/optionslayout.test.wowlua`.

**Test scenarios:**
- With everything on, each of Overpower's seven cards fits.
- With everything on, every card of every other alert, both reminder pages, the three General cards and the Profiles tab fit.
- The list fits with all six rows, the target-only line and the slash help showing.
- No region's right edge passes the panel's right edge, including the front page's dropdowns.

**Verification:** The test passes. As a temporary check, shrinking the page area by 100 px makes it fail, which shows it can catch an overflow. That change is removed before finishing.

### U10. Strings and README

**Goal:** Wording and documentation match the new window.

**Requirements:** R19, R20 (KTD8)

**Dependencies:** U4 to U8

**Files:**
- Modify: `Strings.lua`, `README.md`

**Approach:**
- In `Strings.lua`, regroup the options section headings to follow the new views. Delete the keys KTD8 lists and any others left unused. Check that every `L.*` key the options files use exists.
- In `README.md`, rewrite the Options section for the three tabs, the list, the cards and "Where it shows". Add `/opa <alert>` to the command table.

**Test expectation:** none -- text and documentation only. U4 to U8 test the strings they display.

**Verification:** A search of the Lua files finds no `L.` key that `Strings.lua` lacks, and `README.md` no longer mentions an Extras tab or per-ability tabs.

---

## Verification Contract

| Check | Command or step | Proves |
|---|---|---|
| Lint | `wowlua check` | The four options files load in order and no undefined globals were introduced |
| Tests | `wowlua test` | Every unit's scenarios, the ported options tests and the fit test (U9) |
| Emulator look-over | Start a session at 1920×1080 with `mcp__wowlua__start_session`. Take screenshots of the list, one ability page with each card open, both reminder pages, General and Profiles. | Layout, cut-off summaries and tooltips look right |
| In game, by the user | Open `/opa` in the Forever client. Check that the window opens on the list and the tabs work. Check that Overpower's Icon card fits with the rage threshold on, that Preview draws over the window, and that `/opa rev` opens Revenge. | The live client's tab template, window size and strata, which the emulator can't confirm |

---

## Definition of Done

- R1 to R30 hold, each covered by a test scenario in U1 to U9 or by the in-game check.
- `wowlua check` and `wowlua test` pass, including the fit test.
- No `ScrollFrame` remains in the options window. The ability tabs, the Extras tab and today's `BuildAbilityPage`, `BuildExtrasPage` and `BuildGeneralPage` are gone from the code.
- Saved variables and the profile export format are unchanged (R24).
- `README.md` describes the new window.
- No abandoned layouts, debug prints or leftover experiments remain, including U9's shrink check.
- Nothing was committed by the agent. The user commits.

---

## Open Questions

### Deferred to Implementation

- Does the tallest card, Icon on Overpower with the rage threshold on, fit under the card strip in one column? If not, which of its controls move to a second column? U9 shows whether it fits.
- The exact short labels for the closed "Where it shows" dropdown (KTD10) and the card summaries (KTD4). They depend on what fits in the emulator.
