---
title: Stop Long Alert Sounds When the Alert Ends - Plan
type: fix
date: 2026-12-07
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Stop Long Alert Sounds When the Alert Ends - Plan

## Goal Capsule

- **Objective:** A player who picks a long custom sound, such as a 20-second song, hears it only while its alert is up. It stops when they use the ability or the alert ends, and a song never plays over another copy of itself.
- **Means:** Keep the handle of each ability's alert sound and stop it once the ability's alert is no longer active (KTD1, KTD2). Previews get their own single slot (KTD3).
- **Authority:** The Product Contract's Requirements win on behavior. Key Technical Decisions win on mechanism within them. A unit overrides neither.
- **Stop conditions:** Stop and report if `PlaySoundFile` or `PlaySound` returns no sound handle on the live Forever client, or if `StopSound` is missing there. The fix depends on both.
- **Execution profile:** One change set, left uncommitted in the working tree. The user commits by hand. The agent does not commit, push, branch or open PRs. Units are ordered by dependency.
- **Who finishes:** The implementer lands U1 to U3 and verifies them in the wowlua emulator. The user does the in-game checks in the Verification Contract and commits.

---

## Product Contract

### Summary

Each ability keeps track of the sound its alert started. The sound stops when the ability's alert ends: the ability is cast, its opening runs out, or alerts are hidden at the end of combat. A new alert for an ability stops that ability's previous sound before playing. Sound previews in the options and `/opa test` replace each other instead of stacking, and they still play to the end.

### Problem Frame

A player reported that custom `.ogg` sounds work, but a long one keeps playing after they use the ability. With Victory Rush it never seems to stop. `ns.PlayAlertSound` (`OverpowerAlert.lua`) calls `PlaySoundFile` or `PlaySound` and throws away the handle, so nothing can stop a sound once it starts. Casting the ability hides the text and icon (`OnSpellCast` calls `ns.HideAlert`), but the sound keeps going.

Victory Rush makes this worst. Each kill opens a new opening and plays the alert again. When kills come close together, each 20-second song starts while the last is still playing.

Code reading rules out a second cause, Victory Rush re-alerting by itself. In combat, a kill while Victory Rush is already usable causes no new usable transition. Out of combat, `CheckVictorious` sees the refresh, but `st.alerted` stays set while the opening is up. After a cast, only a new kill starts a new alert. U3 holds this as a test.

### Requirements

**Real alerts**

- R1. An alert's sound stops when that ability's alert ends. That covers the ability being cast, the opening running out, and alerts being hidden when combat ends with "only show alerts in combat" on.
- R2. When a new alert for an ability starts while that ability's previous sound is still playing, the previous sound stops first.
- R3. R1 and R2 apply to every sound source: the built-in sound kits, SharedMedia sounds and custom files or FileDataIDs.
- R4. Sounds for different abilities are independent. Stopping or replacing one ability's sound leaves the others playing.

**Previews**

- R5. Picking a sound in the options, the Test button, pressing Enter in the custom sound box, and `/opa test` stop any preview still playing before they play.
- R6. A preview plays to its end unless another preview replaces it. Previews have no opening, so they don't follow R1.

### Key Decisions

- **The sound stops whenever the alert ends, not only on cast.** (session-settled: user-approved — chosen over stopping only on cast or replacement, and over a per-ability "stop sound when the alert ends" option: a sound never outlasts the alert it belongs to.) Governs R1, R2.
- **A sound plays at least about 2 s before it is stopped.** (session-settled: user-approved after code review — a quick cast otherwise cut off short default sounds such as the Warhorn. A new alert still replaces an ending sound at once.) Refines R1, R2.

### Acceptance Examples

- AE1. Covers R1. Given Victory Rush uses a 20-second custom sound, a kill plays it. Casting Victory Rush two seconds later stops it within a moment.
- AE2. Covers R1, R2. Given a kill, a cast, and another kill ten seconds later, the second kill plays the song once, and only one copy is heard.
- AE3. Covers R1. Given Overpower's opening runs out unused with a long sound playing, the sound stops when the icon starts fading.
- AE4. Covers R5, R6. Given the Test button is pressed twice in a row on a 20-second sound, only the second press is heard, and it plays the full 20 seconds.

### Scope Boundaries

- One sound per ability. Two abilities' long sounds can still play at once (R4).
- No new setting. Short sounds were already over before their alert ended, so for them nothing audible changes.
- The Extras reminders play no sounds and are untouched.
- Not built: stopping sounds when the ability is turned off or the profile changes mid-sound. The sound still stops when the alert ends, within the opening's duration at most. Reports of a sound outliving a disabled ability would change this.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **Sound handles live beside `ns.PlayAlertSound` in `OverpowerAlert.lua`, one per ability plus one preview slot.** Every branch keeps the handle its call returns: `PlaySoundFile` and `PlaySound` both return `willPlay, soundHandle` on this client. The LSM number branch keeps the handle of whichever call played. Playing for an ability first stops any handle it holds (R2). A call that returns no handle stores nothing.
- KTD2. **"The alert ends" means `ns.IsActive(abilityKey)` turning false.** That is the predicate that already holds the text and icon up (`holdWhile` in `Display.lua`). It turns false on expiry, on the combat-only hide (`ns.AlertsAllowed`), and for Overpower's "only my target" when the target changes. For Overpower it also stays true while `comboPoints > 0`, as the icon does. A cast is the exception: `OnSpellCast` hides the icon at once with `ns.HideAlert`, whatever `ns.IsActive` says, so it also stops that ability's sound directly. A small `C_Timer` ticker, 0.1 s like the combat `Check` ticker, runs only while at least one alert sound is held. It stops each held sound whose ability is no longer active and cancels itself when none are left. The existing `Check` ticker can't do this because it runs only in combat, and Victory Rush alerts out of combat. Display fades are not used as the trigger either: an ability with text and icon both off shows no element, and its sound would never stop. Governs R1.
- KTD3. **Previews share a single slot and are not watched.** A preview has no opening, so `ns.IsActive` would stop it at once. The preview slot is only replaced (R5, R6). `ns.PreviewAlert` serves both the real alert (`MaybeAlert`) and `/opa test`, so the call needs to say which kind it is. A real alert takes an ability slot. Everything else takes the preview slot.
- KTD4. **Stop with a short fade-out of about 250 ms.** `StopSound(handle, fadeoutMs)` avoids an audible click from a hard cut and still feels immediate. If the client ignores the fade argument, a hard cut is acceptable.
- KTD5. **Guard the API, not the behavior.** Skip a stop when `StopSound` is missing or no handle was kept, so a missing API can never raise an error mid-combat. The Goal Capsule's stop condition covers the case where the guard would make the fix do nothing.

### High-Level Technical Design

The life of one ability's alert sound:

```mermaid
stateDiagram-v2
  direction TB
  [*] --> Idle
  Idle --> Playing: alert fires, handle kept, watcher started
  Playing --> Playing: new alert, old handle stopped, new handle kept
  Playing --> Idle: watcher sees IsActive false, StopSound with fade
  Playing --> Idle: ability cast, StopSound with fade
  Idle --> [*]: no handles left, watcher cancels itself
```

---

## Implementation Units

### U1. Keep sound handles and stop them

**Goal:** `ns.PlayAlertSound` keeps the handle it gets, and real-alert sounds stop when their alert ends.

**Requirements:** R1, R2, R3, R4. KTD1, KTD2, KTD4, KTD5.

**Dependencies:** None.

**Files:**
- `OverpowerAlert.lua`
- `tests/alertsound.test.wowlua` (new)

**Approach:**
1. Add the per-ability handle table and the preview slot next to `ns.PlayAlertSound`.
2. Give `ns.PlayAlertSound` a way to say whether it is a real alert or a preview. Capture the handle in all three branches and store it in the matching slot, stopping the old one first.
3. Add the watcher ticker (KTD2). It must be defined after `ns.IsActive`, or reach it through `ns`, because `ns.IsActive` is defined further down the file.
4. Pass "real alert" from `MaybeAlert` through `ns.PreviewAlert`. `/opa test` keeps the preview path. The glow probe's `LoggedAlert` wrapper replaces `ns.PreviewAlert` while `/opa glowprobe` is on, so it must forward the extra argument too. Otherwise real alerts land in the preview slot and never stop.
5. In `OnSpellCast`, stop the cast ability's sound next to its `ns.HideAlert` call (KTD2).

**Patterns to follow:** `StartTicker`/`StopTicker` in `OverpowerAlert.lua` for a ticker that is created on demand and cancelled. `tests/victoryrush.test.wowlua` for the kill, cast and combat setup.

**Test scenarios:** Stub `PlaySoundFile`, `PlaySound` and `StopSound` with `mock.fake`. The fakes return increasing handles and record calls. Set the ability's sound to `CUSTOM` with a path.
- Covers AE1. Victory Rush kill in combat plays once. Cast 2 s later, then wait 0.3 s: `StopSound` was called with that handle.
- Covers AE3. Overpower opening triggered and left to expire, with combo points back at 0 by then: `StopSound` is called with its handle within 0.2 s after the opening's duration, and not before.
- Overpower cast while combo points still read 1: the sound stops at the cast, without waiting for combo points to drop.
- With `/opa glowprobe` on, an alert still stops at the cast.
- Alert in combat with combat-only on, then leave combat: the handle is stopped.
- Covers AE2. Kill, cast, kill again: the second alert plays one new handle, and the first was stopped at the cast.
- R2: a new opening that starts in the same frame the previous one ended (cast and kill together, before the watcher ticks): `StopSound` on the old handle comes before the new `PlaySoundFile`.
- R3: a `cdm:` sound kit takes the same path. The handle from `PlaySound` is the one stopped.
- R4: Victory Rush and Revenge alerts both playing. Casting Revenge stops only Revenge's handle.
- Edge: with sound `NONE`, or a fake returning `false, nil`, an alert and its end raise no error and call no `StopSound`.
- Edge: with `StopSound` stubbed to nil, an alert and a cast raise no error.

**Verification:** The new tests pass. The existing Victory Rush, Overpower, Revenge and combat-only tests still pass.

### U2. Previews replace each other

**Goal:** Option previews and `/opa test` stop the previous preview and play to their end.

**Requirements:** R5, R6. KTD3.

**Dependencies:** U1.

**Files:**
- `Options.lua`
- `OverpowerAlert.lua`
- `tests/alertsound.test.wowlua`

**Approach:** The three option call sites (sound dropdown `SetSound`, the Test button, the custom box's `OnEnterPressed`) and `/opa test` all take the preview slot. If U1 made "preview" the default kind, `Options.lua` may need no change. Confirm each site ends up on the preview path.

**Test scenarios:**
- Covers AE4. Two previews in a row through the Test button's entry: `StopSound` on the first handle comes before the second play. The second handle is not stopped after 21 s of waiting.
- `/opa test victoryrush` with no opening: its handle is not stopped when the icon fades after about 1.2 s.
- A preview playing while a real alert fires for the same ability: neither stops the other.

**Verification:** The new tests pass. In the emulator, the options page opens and the Test button works with no Lua error.

### U3. Pin the Victory Rush single-alert behavior

**Goal:** A test holds the Problem Frame's finding that Victory Rush doesn't re-alert by itself, so a later change can't bring back the endless loop that way.

**Requirements:** R1, R2.

**Dependencies:** U1.

**Files:**
- `tests/victoryrush.test.wowlua`

**Approach:** Count `PlaySoundFile` calls with the same fakes as U1.

**Test scenarios:**
- In combat, a kill, then a second kill 5 s later while Victory Rush is still usable: one play in total.
- Out of combat, a kill, then a refreshed buff 5 s later: one play in total.
- In combat, a kill, a cast, then 5 s with the spell staying unusable: one play in total and one stop.

**Verification:** The scenarios pass against the U1 code.

---

## Verification Contract

| Check | Command or step | Applies to |
|---|---|---|
| Unit and UI tests | `wowlua test`: all files pass, including the new `tests/alertsound.test.wowlua` | U1 to U3 |
| Static check | `wowlua check`: no new errors | U1, U2 |
| In-game: handles exist | With a custom `.ogg` on Victory Rush, `/dump PlaySoundFile("<path>", "Master")` shows `true` and a number. `StopSound` exists | U1 |
| In-game: player's case | A 20 s `.ogg` on Victory Rush. Kill, cast at once: the song fades out. Chain three kills with casts: only one copy is heard at a time | U1 |
| In-game: expiry | A long sound on Overpower, left unused: the sound stops as the icon fades | U1 |
| In-game: previews | Press Test twice on the long sound: one copy plays, to its end | U2 |

---

## Definition of Done

- R1 to R6 hold, each covered by a test scenario in U1 to U3 or an in-game check above.
- `wowlua test` and `wowlua check` pass.
- With a short built-in sound, an alert sounds the same as before.
- `docs/forever-client-research.md` has a row for the handle and `StopSound` check, marked Unverified. The user updates it after the in-game checks.
- No abandoned experiment code, debug prints or probe commands remain.
- Nothing was committed by the agent. The user commits.

---

## Open Questions

### Deferred to Implementation

- Whether the wowlua emulator implements `StopSound` and returns sound handles. The tests stub all three calls either way.
- Exact names for the handle table, the watcher and the real-or-preview argument.
