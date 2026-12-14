---
title: Overpower "Only My Target" Ignores Other Mobs' Openings - Plan
type: fix
date: 2026-12-12
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-brainstorm
execution: code
---

# Overpower "Only My Target" Ignores Other Mobs' Openings - Plan

## Goal Capsule

- **Objective:** With "only my target" on, an Overpower alert means Overpower can be cast on the mob the player is targeting, including when the player fights several mobs at once with Cleave, Whirlwind or Sweeping Strikes.
- **Means:** In Battle Stance, the game's usability answer decides in both directions once it has settled (KTD1-KTD3). In every stance, dodge reports are matched to the combo point by timing alone, and a named match holds (KTD4).
- **Authority:** The Product Contract's Requirements win on behavior. Key Technical Decisions win on mechanism within them. A unit overrides neither.
- **Stop conditions:** Stop and report if `/opa dodgeprobe` shows Overpower usable in Battle Stance on a mob that did not dodge, since R1 rests on usability being per-mob. Stop and report if Overpower turns usable more than 1 s after its combo point, since KTD3's wait could not cover it.
- **Execution profile:** One change set, left uncommitted in the working tree. The user commits by hand. The agent does not commit, push, branch or open PRs. Units are ordered by dependency.
- **Who finishes:** The implementer lands U1 to U3 and verifies them in the wowlua emulator. The user does the in-game checks in the Verification Contract and commits.

---

## Product Contract

Product Contract preservation: changed R2 to name the stance-change settle, which the user confirmed at plan time. The Outstanding Questions were resolved in place by KTD3, U2 and the Open Questions below.

### Summary

"Only my target" gets two detection fixes. In Battle Stance, once the game has settled, an opening whose combo point is up while Overpower isn't usable on the target counts as another mob's. In every stance, the combo point is paired with dodge reports by timing, not by preferring the target, and a match from a report is not replaced by later reports. The display is not changed.

### Problem Frame

A player reported that with "only my target" on, they still sometimes see the Overpower proc while cleaving, when it isn't active on their kill target.

The opening is a combo point on the player, and it doesn't say which mob it belongs to. A dodge by any mob the player hits gives the same point, and Overpower then only works on that mob (`docs/forever-client-research.md`, "Overpower opening = hidden combo point"). The addon works out the mob from `UNIT_COMBAT` dodge reports on nameplates. When no report names it, the addon assumes the target. That fallback exists for Bloodthrill procs, which come with no dodge report.

Three paths let another mob's opening alert:

- The mob that dodged has no nameplate unit (enemy nameplates off, culled, or out of range), so no report comes and the target is assumed.
- The matcher prefers the target. `UNIT_COMBAT target DODGE` also reports other players' attacks, so in a group a party member's dodged swing on the target outranks the real dodger. Once a target dodge is matched, it locks in. A non-target match is also replaced by any later report within the window.
- Right after the player switches away from the mob that dodged, Overpower can stay usable for up to about 0.5 s. The addon reads "usable" as "on the target", so the alert stays on the new target for that time.

In Battle Stance, the game gives a sure answer the addon doesn't fully use: Overpower is only usable on the mob that dodged. The addon trusts "usable" as yes, but never trusts "not usable" as no.

### Requirements

**Battle Stance usability (with "only my target" on)**

- R1. In Battle Stance, an opening whose combo point is up while Overpower is not usable counts as another mob's opening. It doesn't alert, and an alert that is showing hides. This overrides the target guess and any dodge match.
- R2. "Not usable" is not trusted while the game may not have caught up yet: within the existing settle window after a target change or a stance change, and for a short wait after a combo point arrives.
- R3. Within the settle window after a target change, "usable" doesn't count as on the target either. The dodge match decides until the window has passed.

**Dodge matching (all stances)**

- R4. A combo point is matched to the latest dodge report from just before it. With none, it is matched to the first report that follows within the existing window. The target's reports get no preference. *Amended 2026-12-13 after in-game measurement:* "just before" is 0.25 s, and this applies only to points with a cast of the player's just before them or with Sweeping Strikes up. Any other point is a white swing and belongs to the target, whatever the reports say.
- R5. Once a dodge report has named the mob for an opening, later reports don't change it. They only fill in an opening still on the target guess. *Amended 2026-12-13:* except another mob's dodge reported in the same frame as a cast of the player's, which takes the opening over.
- R6. With no report naming the mob, the target stays the guess. Outside Battle Stance, that guess still alerts once the wait for a report is over.

### Key Decisions

- **Battle Stance usability settles the question both ways once the game has caught up.** (session-settled: user-approved — chosen over a strict "never guess" mode and over a muted icon for unconfirmed openings: it is the only sure signal the game gives.) Governs R1, R2, R3.
- **Matching follows timing alone, like a friend's WeakAura that tracks the same thing.** (session-settled: user-approved — chosen over keeping the target preference, which lets other players' dodges on the target win.) Governs R4, R5.
- **Outside Battle Stance, the target guess stays.** (session-settled: user-approved — chosen over staying quiet when unsure, which would stop Bloodthrill procs alerting in Berserker and Defensive Stance.) Governs R6.
- **Detection only.** (session-settled: user-directed — chosen over pinning the icon to the target's nameplate.)

### Acceptance Examples

- AE1. Covers R1. Given Battle Stance, the target A, and enemy nameplates off, when mob B dodges the player's Cleave, no alert shows.
- AE2. Covers R4, R5. Given Berserker Stance and the target A, when B's nameplate reports a dodge 0.03 s before the combo point and a party member's swing at A is dodged 0.4 s after it, the opening stays B's and no alert shows.
- AE3. Covers R3. Given Battle Stance and an alert up for the target B, the mob that dodged, when the player targets A, the alert hides without waiting for Overpower to stop being usable.
- AE4. Covers R1, R2. Given Battle Stance, when a Bloodthrill proc or the target's dodge gives the point and Overpower is usable on the target, it alerts as it does today.
- AE5. Covers R6. Given Berserker Stance, when a Bloodthrill proc gives the point with no dodge report, it alerts once the wait for a report is over, as it does today.

### Scope Boundaries

- Known gap, accepted: outside Battle Stance, a dodge by a mob with no nameplate unit is still assumed to be on the target and alerts.
- When two mobs dodge in the same instant, R4's timing picks one. Nothing tries to learn which mob the game itself chose.
- With "only my target" off, the R4-R5 matching also decides which nameplate the icon sits on. That is expected, not a separate goal.
- Out: pinning the icon to the target's nameplate, a strict "never guess" mode, a muted icon for unconfirmed openings, and any new option.
- Considered and not built: a separate timer to re-check after the post-point wait. `Check` already runs on every usability event and every 0.1 s in combat, so the alert catches up on its own. Evidence that would change this: an alert seen in game arriving late out of combat.

### Sources

- `docs/forever-client-research.md`: combo point behavior, dodge report timing (0.02-0.06 s before the point, 0.35-0.6 s after), usability after a target change, the Execute stance-switch settle, and Bloodthrill.
- `tests/targetonly.test.wowlua`: the current "only my target" behavior.
- A friend's Overpower WeakAura (not in the repo): the timing-only matching that R4 and R5 follow.
- Not settled: the reporter's stance, nameplate setting, and solo or group play. Asking them would confirm which path they hit; it doesn't block this work.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **`OverpowerOnTarget` stays the single place that decides, and its answers keep their meaning: true, false, or nil for "can't tell yet".** `OffTarget` (alerting), `CheckOverpowerTarget` (hiding) and `ns.IsActive` (icon, text and action bar glow) already go through it, so R1 and R3 need no new call sites. The new order of checks is in the High-Level Technical Design. Governs R1, R3.
- KTD2. **"Settled" means in Battle Stance, with no target change and no stance change in the last `TARGET_SETTLE` (0.5 s).** The target half is the existing `targetChangedAt`. The stance half reuses the stance-change time that Execute already keeps (`executeStance`/`executeStanceAt`, with `EXECUTE_SETTLE` = 0.5 s; research doc, "Execute after a stance switch"). `Check` calls `CheckOverpowerTarget` before `CheckExecute`, so the stance time has to be updated before `CheckOverpowerTarget` reads it. Otherwise the first `Check` after a switch reads the old time. Without it, a switch into Battle Stance could read "not usable" for a moment, hide a showing alert, then alert again with its sound. Governs R2.
- KTD3. **For a short grace after a combo point is gained, "not usable" answers nil, not false.** Start with 0.3 s as a named constant beside `DODGE_BEFORE`/`DODGE_AFTER`, and set it from the `/opa dodgeprobe` measurement in the Verification Contract. The grace is capped at `DODGE_AFTER` (1.0 s), which is where the Goal Capsule's 1 s stop condition comes from. Nil makes `MaybeAlert` wait and leaves a showing alert alone. Usable answering true still alerts at once, as today. Governs R2.
- KTD4. **Matching keeps `RememberDodger` and `OnMobDodge` but changes their rules.** `RememberDodger` takes the newest entry in `recentDodges` within `DODGE_BEFORE`, ignoring `isTarget`. `OnMobDodge` fills the opening only while `dodger.matched` is false and within `DODGE_AFTER` of the point. `dodgerIsTarget` then has no reader and is removed. `isTarget` stays on each dodge, because `UseDodge` copies it into `dodger.wasTarget` for the fallback identity check. The hidden-combo pairing path (`OnTargetDodge`) is unchanged. Governs R4, R5.

### High-Level Technical Design

The order of checks `OverpowerOnTarget` follows after this change. It is directional, not a specification.

```mermaid
flowchart TD
  A[Overpower usable?] -->|yes| B{Target changed in last 0.5 s?}
  B -->|no| T[true: on target]
  B -->|yes| G
  A -->|no| C{Battle Stance and settled, per KTD2?}
  C -->|no| G
  C -->|yes| D{Within KTD3 grace after the point?}
  D -->|yes| N[nil: wait]
  D -->|no| F[false: another mob's]
  G{Report matched, or report wait over?} -->|no| N
  G -->|yes| H{Mob known?}
  H -->|no| F
  H -->|yes| I[compare with target: GUID, then nameplate, then target epoch]
```

The "Report matched, or report wait over?" and "compare with target" steps are today's code, unchanged.

---

## Implementation Units

### U1. Battle Stance usability decides both ways

**Goal:** With "only my target" on, Battle Stance usability rules an opening off the target once the game has settled, and a lagging "usable" doesn't hold an alert on a new target.

**Requirements:** R1, R2, R3. KTD1, KTD2, KTD3. AE1, AE3, AE4.

**Dependencies:** None.

**Files:**
- `OverpowerAlert.lua`
- `tests/targetonly.test.wowlua`

**Approach:**
1. Make the stance-change time Execute keeps readable here, and update it at the top of `Check`, before `CheckOverpowerTarget` (KTD2). It must update whether or not Execute is known. `CheckExecute` returns early when Execute's spell ID is nil, and warriors learn Overpower before Execute. Either lift the tracking out of `CheckExecute` into a shared step, or read the stance once at the top of `Check` and record the change there. Execute's behavior must not change.
2. Record when the last combo point was gained. `comboGainedAt` already holds this but `ForgetDodger` resets it, so make sure the grace check reads a value that survives until the next point.
3. Reorder `OverpowerOnTarget` as in the High-Level Technical Design.
4. Leave `Check`'s existing `CloseOverpower` branch alone. It covers the game closing an opening on the same target, with or without the option.

**Patterns to follow:** `targetChangedAt` and `TARGET_SETTLE` for the settle window. The Execute stance-switch ignore (`CheckExecute`) for the stance half. `tests/bloodthrill.test.wowlua` for a test-controlled `stance` and `setUsable`.

**Test scenarios:** `tests/targetonly.test.wowlua` gets a `stance` variable like `tests/bloodthrill.test.wowlua`. The existing tests keep Berserker Stance. Count real alerts by wrapping `ns.PreviewAlert`.
- Covers AE1. Battle Stance, target `first`, no dodge report, point gained with Overpower not usable: after 1.5 s the icon is not shown.
- R1 over a wrong match. Battle Stance, `first`'s nameplate reports a dodge just before the point, Overpower not usable: after 1.5 s the icon is not shown.
- Covers AE4. Battle Stance, point gained with Overpower usable: the icon shows at once. This is the existing usable test, moved to Battle Stance.
- R2 point grace. Battle Stance, point gained with Overpower not usable, then usable 0.15 s later: the icon shows, and one alert was fired.
- R2 stance settle. Berserker Stance, `first` reports a dodge, point, icon shows. Switch to Battle Stance with Overpower not usable for 0.2 s, then usable: the icon stays shown throughout, and the alert count stays 1.
- R2 stance settle without Execute. The same scenario with Execute unknown (its spell ID nil): the icon stays shown, and the alert count stays 1.
- Covers AE3. Battle Stance, target `second`, `second` reports a dodge, point, Overpower usable, icon shows. Target `first` with Overpower still usable: the icon is hidden within 3 frames.
- R3 back. Continuing from the last scenario, target `second` again while Overpower still reads not usable: the icon shows within 3 frames.
- After the settle window. Battle Stance, icon up for `first`, which dodged. Target `second`, Overpower not usable, and `second` never reported: the icon stays hidden after 1 s.

**Verification:** The new tests pass. `tests/bloodthrill.test.wowlua` and `tests/execute.test.wowlua` pass unchanged. With "only my target" off, a target change in Battle Stance still doesn't close the opening (its "changing target in Battle Stance doesn't close it" test).

### U2. Match dodges by timing, and keep a named match

**Goal:** A combo point goes to the dodge report nearest it in time, whichever mob reported it, and a report that named the mob is not overridden.

**Requirements:** R4, R5, R6. KTD4. AE2, AE5.

**Dependencies:** None. It can land before or after U1.

**Files:**
- `OverpowerAlert.lua`
- `tests/overpower.test.wowlua`
- `tests/targetonly.test.wowlua`

**Approach:**
1. In `RememberDodger`, pick the newest dodge in the window, ignoring `isTarget`.
2. In `OnMobDodge`, fill the opening only while it is still the target guess.
3. Remove `dodgerIsTarget` and its writes.
4. Rewrite the existing `tests/overpower.test.wowlua` test "another mob's dodge (someone else's attack) doesn't take it from the target that dodged" to the new rule. Keep its two-reports setup.

**Patterns to follow:** The existing `reportDodge`, `dodge` and `plateOf` helpers in both test files.

**Test scenarios:**
- R4, rewritten test. `first` then `second` report dodges just before the point: the icon is anchored on `second`'s nameplate.
- R5. Continuing from the last scenario, `first` reports again 0.3 s after the point: the anchor stays on `second`.
- Covers AE2. In `tests/targetonly.test.wowlua`, Berserker Stance: `second` reports 0.03 s before the point, `first` reports 0.4 s after it. After 1.5 s the icon is not shown.
- R4, first report after wins. No report before the point. `second` reports 0.3 s after it, then `first` 0.2 s later: the icon is not shown with the option on, and is on `second`'s nameplate with it off.
- R4 window edge. A report 0.7 s before the point is not matched: the opening stays the target guess and alerts once the wait is over.
- Covers AE5. "With no dodge reported, the target is assumed once the wait is over" still passes unchanged.
- The existing late-report tests ("nor when its dodge is reported after the combo point", "a late report of the target's dodge alerts once it comes", "the same when the dodge is reported after the combo point") pass unchanged.

**Verification:** The new and rewritten tests pass, and the rest of both files passes unchanged.

### U3. Update the research notes

**Goal:** `docs/forever-client-research.md` describes the new rules, so a later change doesn't bring back the target preference.

**Requirements:** R1, R4, R5.

**Dependencies:** U1, U2.

**Files:**
- `docs/forever-client-research.md`

**Approach:**
1. Rewrite the "the target's dodge wins when several mobs dodge in the window" sentence in "The dodging mob needn't be the target" to R4 and R5.
2. Add the R1 rule to "How Overpower Alert detects procs".
3. Add a line for the point-to-usable gap measured with `/opa dodgeprobe`, marked Unverified until the user measures it.

**Test expectation:** none. This is a documentation change.

**Verification:** The doc's description of matching and of Battle Stance usability agrees with KTD1-KTD4.

---

## Verification Contract

| Check | Command or step | Applies to |
|---|---|---|
| Unit and UI tests | `wowlua test`: all files pass | U1, U2 |
| Static check | `wowlua check`: no new errors | U1, U2 |
| In-game: point to usable gap | `/opa dodgeprobe` in Battle Stance on a single mob. Read the summary's "OP usable after the point" range across several dodges and set KTD3's constant to cover the longest with some margin | U1 |
| In-game: off-target usability | `/opa dodgeprobe` with two mobs, Battle Stance. When the non-target mob dodges, `OP usable` stays false on the target. This is the first stop condition | U1 |
| In-game: reporter's case | "Only my target" on, Battle Stance, enemy nameplates off, Cleave two mobs: no alert when the other mob dodges. With nameplates on, the same | U1, U2 |
| In-game: target switch | Battle Stance, alert up for the mob that dodged, tab to another mob: the alert goes at once | U1 |

---

## Definition of Done

- R1 to R6 hold, each covered by a test scenario in U1 or U2 or an in-game check above.
- `wowlua test` and `wowlua check` pass.
- With "only my target" off, alerts behave as before, apart from which nameplate the icon sits on when several mobs dodge together.
- `docs/forever-client-research.md` matches the new rules (U3).
- No abandoned experiment code, debug prints or new probe commands remain.
- Nothing was committed by the agent. The user commits.

---

## Open Questions

### Deferred to Implementation

- Exact name for the grace constant, and whether the shared stance-change time keeps Execute's names.
- *Resolved 2026-12-13:* another mob's dodge while a point is up moves the opening to it, and the game sends no combo point event. The addon follows it when the dodge is reported in the same frame as a cast of the player's.
