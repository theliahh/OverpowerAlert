# WoW Forever client: research notes

What we've learned about the WoW Forever client while building Overpower Alert: what addons can and can't see, how we detect Overpower and Revenge, and how releases are packaged. Read this before changing detection logic or the release workflow.

Each finding is marked:

- **Verified in-game:** seen on the live client, in the chat output of a debug or probe command, or reported working by the author.
- **From source:** read from Blizzard's UI code or another addon, not tested in-game.
- **Unverified:** our assumption.

## The client

- WoW Forever runs the modern 12.1 game engine with original-game content. Its TOC interface number is `16001`, and Blizzard calls the game type "camelot". (From source: EllesmereUI's `EllesmereUI_ClientGate.lua` and `EllesmereUI_Lite.lua`.)
- `WOW_PROJECT_ID` reports *mainline* on purpose, so don't use it to detect Forever. (From source: EllesmereUI comments.)
- **Launch (2026-11-04):** the live client installs to `World of Warcraft\_forever_` (Battle.net product `wowf`), version **1.60.1.70790**, still TOC interface `16001`. The addon was developed in the beta install, `_classic_beta_`, which has its own `Interface\AddOns` and `WTF`, so settings don't carry over between the two on their own.
- **Changes from beta build 70450 to launch build 70790** that matter to us: `UNIT_COMBAT`'s `amount` became secret, but we only read `event` and `flagText`, which are still plain. Nothing else we use changed: spell usability and cooldowns, `UnitPower`, nameplates, the Menu dropdown API, and the Cooldown Manager sound list. (From source: diff of the `forever` branch.)
- Blizzard's UI source for this client is in the **`forever` branch** of [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source/tree/forever). The generated API docs are in `Interface/AddOns/Blizzard_APIDocumentationGenerated/`. Use this branch, not `live` or `classic_era`, when checking what an API does here.
- **No realm name:** `GetRealmName()` is empty. Character names are unique across the region, so per-character data is keyed by the name alone; the addon used to need a realm and so never saved any character's profile choice (player report).
- Addon Lua is 5.1. Use LuaJIT (installed with winget as `DEVCOM.LuaJIT`) for syntax checks: `luajit -e "assert(loadfile('File.lua'))"`. Lua 5.4 would accept syntax WoW rejects.

## Secret values

The 12.x engine hides some values from addons, especially in combat. A hidden ("secret") value:

- can't be compared, branched on, concatenated, or used as a table key;
- can be detected with `issecretvalue(v)`;
- **can** be passed straight into certain display functions, such as `frame:SetAlpha(secret)`, and the game draws the result. Another Overpower addon uses this to show or hide a glow by setting its transparency to the hidden 0/1 value. It never learns the value, so it can't play a sound from it. (From source: that addon's code.)

Rule of thumb: anything that needs an `if` (playing a sound, starting a timer, choosing what to show) needs a readable value.

## What addons can see

| Signal | Result | Status |
| --- | --- | --- |
| Combat log (`COMBAT_LOG_EVENT_UNFILTERED`) | `C_CombatLog.IsCombatLogRestricted()` returned **true** in open-world combat. No installed addon registers this event. | Verified in-game |
| `C_Spell.IsSpellUsable(id)` | Readable. Overpower and Revenge only report usable in their own stance (Battle and Defensive). Outside that stance they report `usable=false, noPower=false` even right after a dodge or parry. | Verified in-game |
| `UNIT_COMBAT` (unit, action, flagText) | Readable (the 4th argument, `amount`, is secret since the launch build). `player` + `DODGE`/`PARRY`/`BLOCK`/`MISS` are your own avoidances. `target` + `DODGE` is any attacker's attack on your target, not just yours. | Verified in-game |
| `UNIT_COMBAT` partial block | A partly blocked hit is `WOUND` with `flagText == "BLOCK_REDUCED"`; a hit fully blocked can also be `WOUND` with `"BLOCK"`. Both count for Revenge. Missing `BLOCK_REDUCED` caused missed Revenge alerts, mostly under Shield Block (user reports). | Verified in-game (`WOUND` + `BLOCK_REDUCED` seen under Shield Block) |
| Proc glow (`SPELL_ACTIVATION_OVERLAY_GLOW_SHOW`/`_HIDE`, `C_SpellActivationOverlay.IsSpellOverlayed`) | Never fires for Overpower, Revenge or Victory Rush; `IsSpellOverlayed` stays `false`. Not usable as a signal (it is what EllesmereUI's action bar proc glow uses). | Verified in-game |
| Revenge usable vs. `UNIT_COMBAT` | `IsSpellUsable` turns true ~0.2-0.3 s before the block/dodge/parry arrives in `UNIT_COMBAT` (same lead as Overpower's combo point over the dodge). | Verified in-game |
| Revenge window end | Timing 5 s from `UNIT_COMBAT` left the alert up ~0.6-1 s after the action bar button went unusable (clip). The addon now keeps the end time from the usable edge when `UNIT_COMBAT` follows within 0.5 s, and ends the opening when `IsSpellUsable` falls while the player stays in Defensive Stance. | Seen in-game (video); fix covered by tests |
| Target health (Execute) | `UnitHealth`, `UnitHealthMax`, `UnitHealthPercent` (with or without a curve) and the player's own `UnitHealth` are all `<secret>`, in and out of combat. The target frame's health bar is readable but always reads 1/1. `UnitPower("player", 1)` (rage) was secret too. | Verified in-game (`/opa execprobe`) |
| Execute usability | `IsSpellUsable(Execute)` is `false/false` above 20% and turns `true/false` the moment the target crosses it, together with `SPELL_UPDATE_USABLE`/`ACTIONBAR_UPDATE_USABLE` and a `COMBAT_TEXT_UPDATE`. Short of rage (after a cast or a stance swap) it's `false/true`. It's `true` straight away when targeting a mob already below 20%. It stays `false` in Defensive Stance with the target below 20%, and turns `true` on switching to Battle. A kill clears the target (`false/false`). The action bar's `IsUsableAction` agrees. | Verified in-game (`/opa execprobe`) |
| Execute after a stance switch | Switching back into Battle Stance with the target below 20%, `IsSpellUsable` read `false/false` for a moment before `false/true`/`true/false`. Taken at face value that ended Execute and started a new opening, so it alerted again on every switch back. The addon now ignores "not usable" for 0.5 s after switching into Battle or Berserker Stance, then checks again. | Seen in-game (`/opa execprobe`, second version); fix covered by tests |
| Secret health on frames | `UnitHealthPercent("target", false, curve)` with a step curve, passed to `Texture:SetAlpha`, and `UnitHealth`/`UnitHealthMax` passed to a `StatusBar`, all went through with no error in Defensive Stance. Reading any of them back (`GetAlpha`, `GetValue`, the fill's size) gives `<secret>`, so it can only drive what's drawn, not an alert. The boxes did work (recording, Defensive Stance): the 0-1 curve box stayed clear until the health bar crossed 20%, then turned solid; the 0-100 one was solid throughout, so `UnitHealthPercent` is on a 0-1 scale; the health bar drained with the mob. The addon now shows the Execute icon in Defensive Stance (when ticked) this way, icon only. Combat text `SPELL_ACTIVE` came with a secret spell name, also on switching into Defensive Stance (likely Revenge), so it can't say which spell. | Verified in-game (`/opa execprobe`, second version, with recording) |
| Secret rage on frames (rage threshold) | `UnitPowerPercent("player", Enum.PowerType.Rage, false, curve)` with a step curve (`C_CurveUtil.CreateCurve` for the fade, `CreateColorCurve` for the tint), handed straight to `SetAlpha` or `Texture:SetVertexColor(color:GetRGBA())`, like the secret health above. The same functions with energy and mana are used on this client by EllesmereUI. In the wowlua emulator `UnitPowerPercent` returns `<secret>` and step curves evaluate as expected (below the point: the first value; at it and above: the second). Not yet tried with rage in game; the third argument (`false`) is taken from EllesmereUI's mana use. | Unverified in game |
| Execute in Defensive Stance | No signal. `COMBAT_TEXT_UPDATE` `SPELL_ACTIVE` fires the instant Execute turns usable in Battle Stance, but a full 14 s Defensive Stance fight down to the kill gave none (another short fight gave one, 2 s in, most likely Revenge). Like Overpower's, it follows the stance the spell can be cast in. So the addon can't tell when the target goes below 20% in Defensive Stance; the full alert comes on switching to Battle or Berserker. (It can still show the icon there from the hidden health: see "Secret health on frames".) | Verified in-game (`/opa execprobe`, since removed) |
| Overpower and Revenge cooldowns | Casting Revenge also puts Overpower on cooldown for the same ~5 s (`GetSpellCooldown` `isActive`). Possibly a shared cooldown on Forever; not yet checked by casting Overpower right after Revenge. | Seen in-game |
| `COMBAT_TEXT_UPDATE` `"SPELL_ACTIVE"` | Fired when **Revenge** activated. Its spell name from `C_CombatText.GetCurrentEventInfo()` was `<secret>`. It did **not** fire when the target dodged in Defensive Stance, so it gives no Overpower signal outside Battle Stance. The API docs mark `GetCurrentEventInfo` as `SecretReturns = true`. | Verified in-game |
| Proc glow (`SPELL_ACTIVATION_OVERLAY_GLOW_SHOW`) / `C_SpellActivationOverlay.IsSpellOverlayed` | No events, always `false`, for both abilities. | Verified in-game |
| **Combo points, `UnitPower("player", 4)`** | **The Overpower opening.** See below. | Verified in-game |
| Battle Shout aura (Extras reminder) | `C_UnitAuras.GetPlayerAuraBySpellID` over the ranks `25289, 11551, 11550, 11549, 6192, 5242, 6673` (Naowh Forever's list). Out of combat it should give `expirationTime`, `duration` and `sourceUnit`; in combat it is expected to return nothing, as it does for Victorious, so the reminder times the player's own casts there. The same goes for a whole PvP match, in or out of combat (from source: `SecretWhenUnitAuraRestricted` covers combat, encounter, challenge mode and PvP match). To check: whether `sourceUnit` reads `"player"`, and whether `C_Secrets.ShouldSpellAuraBeSecret` reports Battle Shout as readable in combat. | Unverified |
| Battle Shout duration (Extras reminder) | 180 s for every rank, not the original 120 s (client data: `SpellDuration` 25, build 1.60.1.71091). Booming Voice (`12321`) no longer lengthens it: it gives area and rage cost. The **Permanence** legacy talent (`1225502`, trait tree `1189`, node `110316`, 2 ranks) adds 50% a rank, so up to 360 s (the 6 minutes confirmed by the author). Its tooltip doesn't name Battle Shout. The addon reads the rank with `C_Traits.GetConfigIDByTreeID` and `C_Traits.GetNodeInfo(...).activeRank`, and saves the duration last read per character. To check: that the rank is readable in game, also in a battleground. | From source |
| Weapon enchants (Extras reminder) | `C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.MainHand / OffHand)` returns a list of `{ hasEnchant, enchantType, timeLeft }` (ms); a stone or oil is `Enum.ItemEnchantType.Temporary`. Naowh Forever and EllesmereUI both read it this way on Forever. The global `GetWeaponEnchantInfo()` is the fallback. To check: readable out of combat, and how soon after a login it reports an enchant that's already on. | From source |
| Stones and fist weapons (Extras reminder) | Sharpening stones `12404, 7964, 2871, 2863, 2862`, weightstones `12643, 7965, 3241, 3240, 3239`, Elemental `18262`, Consecrated `23122`. EllesmereUI also lists `287978` (with the sharpening stones) and `287980` (with Elemental) as Forever items; their names and strength are unknown, so `287978` ranks last. EllesmereUI treats fist weapons as blunt (weightstones). To check: the two Forever IDs' names, and that a weightstone applies to a fist weapon. | From source |
| Applying a stone from a button | A secure button with `type1 = "macro"` and `/use item:<id>` then `/use <slot>` puts the stone on that weapon (the pattern of the author's Sharpener addon, and of Naowh Forever's `ItemBar.SetWeapon`). Clicks follow `ActionButtonUseKeyDown`. To check: the stone lands on the named hand, and hiding the button on `PLAYER_REGEN_DISABLED` gives no "action blocked" error. | Unverified |
| Stopping an alert sound (`StopSound`) | `PlaySoundFile` and `PlaySound` return `willPlay, soundHandle`, and `StopSound(handle, fadeoutMs)` stops that sound, as on retail. The addon keeps each alert's handle and stops it when the alert ends, with a 250 ms fade and at least 2 s of play, so a long custom sound (a song) can't outlast it. In game, a 20 s custom `.ogg` on Victory Rush faded out about 2 s after the alert once Victory Rush was cast, and chained kills played one copy at a time. | Verified in-game |

### Overpower opening = hidden combo point

As in the original game, an Overpower opening is stored as a combo point on the warrior (power type 4, `Enum.PowerType.ComboPoints`).

From a probe in **Defensive Stance**, during combat (verified in-game):

- The value went 0 → 1 when the target dodged the player's attack, and back to 0 almost exactly 5.0 s later (36.74 → 41.76 and 54.01 → 59.00).
- It was **readable** (plain `1`, not secret) in open-world combat.
- `UNIT_POWER_UPDATE` fired **once** per change with payload `("player", "COMBO_POINTS")`. `UNIT_POWER_FREQUENT` fired twice per change.
- The matching `UNIT_COMBAT target DODGE` arrived about **0.6 s after** the combo point changed, not before.
- Other players' dodges don't affect it, so it only reflects the player's own dodged attacks.
- Each further dodge by the same mob adds a point (1 → 2) and restarts the 5 s. Another mob's doesn't (see "takes the opening over" below).
- **Changing target keeps the point, but Overpower only works on the mob that dodged** (verified in-game, `/opa probe`). With the point at 1 after `nameplate2`'s dodge, switching to another mob left `power=1` but `IsSpellUsable` went false and pressing Overpower gave "Invalid target"; switching back made it usable at once and the cast went through. The per-target reading (`GetComboPoints("player", "target")`) is always 0, so the game doesn't say which mob it is: so the addon works it out from the dodge reports (next point) and keeps the nameplate icon on that mob's plate (`ns.OverpowerNameplate`).
- **The dodging mob needn't be the target** (verified in-game, `/opa probe`). Rend on a mob that wasn't the target was dodged: `UNIT_COMBAT nameplate1 DODGE` (target was `nameplate3`), the point 0.02 s later, "Invalid target" on the target, and Overpower usable after switching to the `nameplate1` mob. So the addon pairs each combo point with the nameplate unit that reported a dodge, from 0.25 s before the point (seen 0-0.11 s before) to 1.0 s after (seen 0.24-0.6 s after). Other players' dodged attacks are reported the same way, including dodges by the target, so the target gets no preference. The mob is the latest dodge reported up to 0.25 s before the point that an earlier point hasn't already claimed, or failing that the first one up to 1.0 s after it, and once a report has named it later ones don't change it. Until a dodge is matched, the target is the guess. (Earlier versions preferred the target's dodge; in group play a party member's dodged swing on the target then took the opening from the mob that really dodged.)

- **An ability's dodge is reported with the point; a white swing's comes late** (verified in-game for Cleave, `/opa dodgeprobe`, Defensive Stance). Of 18 Cleave points, 17 had the report in the same frame, most of them from a mob that wasn't the target; one (with Thunder Clap just before) had it 0.11 s before. An earlier Rend was 0.02 s before. So did one each from Revenge and Sunder Armor. Points with no cast nearby (15) had theirs 0.21-0.54 s after. So the addon takes a point with no cast of the player's (Overpower aside) in the 0.25 s before it as a white swing, which only the target can dodge, and ignores the reports. Not within 0.5 s of a target change, when the swing may have been at the last target. Not for 20 s after Sweeping Strikes, whose extra hit can be dodged by another mob. Two of those points were logged as another mob's. The probe then compared with the target when the report came, not at the point, and the player was most likely changing target around then (from memory; the lines are gone). If a white swing is ever seen dodged by another mob with no target change, this rule is wrong. **Unverified:** when Whirlwind's and Sweeping Strikes' reports come, and Sweeping Strikes' spell ID here (12292 and 12328 are tried, then the name).
- **Overpower's usability follows the target in the same frame** (same probe, after switching to Battle Stance within the 5 s): going to and from the mob that dodged turned it true and false at once, each time.
- **Another mob's dodge takes the opening over, and no event says so** (verified in-game, `/opa dodgeprobe`, seen twice). With a point up from one mob, another dodged a Cleave: the point stayed at 1, with no `UNIT_POWER_UPDATE` or `UNIT_POWER_FREQUENT`, but the 5 s restarted (the point ended 5.1 s after the second dodge, 9.8 s after the first). In the other case Overpower turned usable on the second mob in the same frame. The same mob dodging again goes 1 → 2 and does fire both. So with a point up, the addon moves the opening when another mob's dodge is reported in the same frame as a cast of the player's (Overpower aside). A white swing's report comes late, like anyone else's, so that case goes by two other signs: in Battle Stance, Overpower usable on a target that isn't the tracked mob (both a target change and a stance switch at least 0.5 s ago); in other stances, the target dodging while the player isn't in a group, more than 1.0 s after the opening last started or moved. In a group outside Battle Stance it still goes unseen. Covered by `tests/takeover.test.wowlua`; not yet seen in game.
- **Bloodthrill procs give the same combo point** (verified in-game, `/opa btprobe`, since removed). Bloodthrill (talent `1289682`; tooltip: main hand hits on a target with your Rend have a 15% chance to "allow an activation of Overpower") opens the same opening a dodge does. In one session, 7 combo points went 0 → 1 with no dodge reported by the target or a nameplate. Each came with `COMBAT_TEXT_UPDATE` `SPELL_ACTIVE` (secret spell name), lasted 5 s, made the player's own Overpower (`7887`) usable in Battle Stance and was used up by casting it. It gave no cast of its own and no proc glow. No aura was seen either, but that's weak evidence: in combat `UNIT_AURA`'s payload (`isFullUpdate`, `removedAuraInstanceIDs`) is secret and `GetPlayerAuraBySpellID` returns nothing. The Overpower it links to (`1282733`) never turned usable or went on cooldown. Overpower's own hit can proc it again, so a new point can come ~1 s after a cast while Overpower is still on its 5 s cooldown; the addon correctly doesn't alert then. With no dodge to match, the mob is taken to be the target, which fits because only main hand hits on the target proc it.
- **The combo point can outlast the opening** (verified in-game, `/opa btprobe`, three sessions with Bloodthrill). Combo points lasted anywhere from 4.3 s to 10.7 s, not a steady 5 s. In one, Overpower stopped being usable 5.7 s after the proc (Battle Stance, same live target) but the point stayed until 10.7 s. Usability itself sometimes ran 6.8-7.9 s, and twice Overpower turned usable again (with `SPELL_ACTIVE`) while the point stayed at 1. `UNIT_POWER_UPDATE` fired only on 0 → 1 and 1 → 0, never in between, so a re-proc refreshing the window isn't visible. In Battle Stance, Overpower being usable is the trustworthy signal; elsewhere the point is all there is.
- **After a kill** the point can stay up for the rest of its time, and Overpower flickers usable for a moment as the mob dies (with `SPELL_ACTIVE`). That flicker alerted on a corpse, and so did Overpower's cooldown ending after a kill. `UnitIsDeadOrGhost("target")` is readable in combat (verified in-game).
- **So the addon now closes the Overpower opening**, hiding it as a cast does, when Overpower stops being usable while the player stays in Battle Stance with the same target (not within 0.5 s of a target change, since switching target also makes it unusable), or when its mob dies: the target is dead and is the mob that dodged, or the dodger's nameplate goes away dead. Until the point changes again it no longer keeps the opening up. Overpower turning usable on a dead target, or its cooldown ending then, doesn't alert. Covered by `tests/bloodthrill.test.wowlua`; not yet seen in game. (`UNIT_COMBAT` with unit `targettarget` + `DODGE` was the player's own dodge, the target's target being the player.)

A friend's WeakAura ([iUZQu7j7J](https://wago.io/iUZQu7j7J), version 1.0.0) reads the same combo point and restarts its 5 s on every `UNIT_COMBAT target DODGE` while the point is up. That catches a white swing taking the opening over, which is where the rule above comes from. It also restarts on other players' dodged attacks and on the late report of the swing that gave the point (0.2-0.6 s too long), which is why the addon only trusts it alone and for a different mob. (From source: the aura's code.)

The other Overpower addon says this value can be secret in combat in some situations, maybe instances or encounters. We haven't seen that (unverified). Our fallback: if the value is secret, a combo-point change within 1.0 s of a target dodge, in either order, counts as a new opening.

### Talent sets (dual spec)

- `C_SpecializationInfo.GetActiveSpecGroup()` exists and returns `1` on a character with only primary talents (verified in-game). The classic global `GetActiveTalentGroup` is `nil`.
- A player with primary and secondary talents reported each set switching to its own profile within a session, so a swap is seen; the exact value and event are still unchecked.
- **Unverified:** what it returns on secondary talents (presumably `2`) and which event a swap sends. The per-talent-set settings check the set on `ACTIVE_TALENT_GROUP_CHANGED`, `PLAYER_SPECIALIZATION_CHANGED`, `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_UPDATED` and `SPELLS_CHANGED` (the spellbook changes on a swap), and at login. Once someone has secondary talents, check with: `/run print(C_SpecializationInfo.GetActiveSpecGroup())` on each set, and watch those events while swapping.

### Profile export strings (`C_EncodingUtil`)

- Export strings are `!OPA1!` followed by Base64 of a Deflate-compressed CBOR payload, made with `C_EncodingUtil.SerializeCBOR`, `CompressString(s, Enum.CompressionMethod.Deflate)` and `EncodeBase64`. Import uses the reverses.
- In the wowlua emulator all of these exist for Forever and round-trip tables, including mixed keys, floats and booleans. A 1-profile export is about 500 characters. Bad Base64 and bad compressed data return nothing rather than raising an error, and bad CBOR raises one, so import checks both.
- **Verified in game:** the live Forever client has the same functions. `/run local E=C_EncodingUtil print(E and E.DeserializeCBOR(E.DecompressString(E.DecodeBase64(E.EncodeBase64(E.CompressString(E.SerializeCBOR({a=1}),Enum.CompressionMethod.Deflate))),Enum.CompressionMethod.Deflate)).a)` prints `1`. Exporting and importing a profile works in game, and an existing pre-profile `OverpowerAlertDB` upgraded with the settings intact after a full restart.
- Testing the profile upgrade: `mock.reloadUI()` in a wowlua test reloads the addon with the saved variables kept and runs the test again from the top, so a test can put old-format settings in place, reload, and check the upgrade.

## How Overpower Alert detects procs

The addon tracks each ability's **opening** in every stance, and decides separately whether to alert.

- **What starts or extends an opening (a "trigger"):**
  - Revenge: `UNIT_COMBAT player BLOCK/DODGE/PARRY`.
  - Overpower: combo points going from 0 to 1, with the secret-value fallback above.
  - Backup: `C_Spell.IsSpellUsable` changing from false to true. It only starts an opening if none is running, not within 0.5 s of one ending, and not while one the player has just used up would still be running. Otherwise it's a stance switch into an opening we already know about.
  - "Usable except for rage" (`noPower == true`) counts as usable.
- **What ends an opening:**
  - 5 s after the last trigger.
  - Casting the ability (`UNIT_SPELLCAST_SUCCEEDED`; spell IDs are readable, verified in-game). This also fades the text and icon right away.
  - For Overpower, the combo point dropping to 0; Overpower stopping being usable while the player stays in Battle Stance on the same target; or its mob dying (see "The combo point can outlast the opening").
- **When it alerts:** each opening alerts at most once, the first moment all of these hold:
  - the player is in a stance ticked in the ability's settings (`cfg.stances.battle/defensive/berserker`);
  - the ability is known and enabled;
  - the ability isn't on its own cooldown.

  This is re-checked on every trigger, stance change (`UPDATE_SHAPESHIFT_FORM`), cooldown update (`SPELL_UPDATE_COOLDOWN`), and every 0.1 s in combat. So switching into a ticked stance partway through an opening alerts then, and switching again doesn't.
- **Current stance:** `GetShapeshiftForm()` gives the stance bar index, and `GetShapeshiftFormInfo(index)` gives its spell ID (Battle `2457`, Defensive `71`, Berserker `2458`). The fallback is bar order 1/2/3 = Battle/Defensive/Berserker. Stance index 2 = Defensive is verified in-game; the spell-ID lookup is from the API (unverified on Forever).
- **Cooldowns:** read with `C_Spell.GetSpellCooldown(id)`'s `isActive` and `isOnGCD`, falling back to `duration > 1.6`. If the game won't say, it counts as off cooldown.
  - Without this check, a block right after casting Revenge would alert while Revenge can't be used.
  - The field names come from EllesmereUI's code (from source; unverified on Forever).
- **Phantom alerts at the end of combat (fixed):** an old opening would flash back with a fresh timer. Ending an opening used to clear its end time, which switched off the "just ended" guard, so a late usable update (the game re-sends them when the target dies) started a new opening. Now the end time is kept, and when Overpower's combo point is readable and 0 the usable backup is ignored. Reproduced and checked off-game; the end-of-combat usable flicker itself is inferred, not seen in a probe.
- **Why "usable" can't just be trusted:** `C_Spell.IsSpellUsable` ignores cooldowns, so Revenge keeps reporting usable after it's cast (verified in-game). That's why a cast also blocks the backup signal for the rest of the opening it used up.
- The text and icon stay up while the opening lasts (`ns.IsActive`: the opening is running, or the Overpower combo point is up), in any stance.
- **"Only my target" (Overpower):** the opening counts only while its mob is the target. In Battle Stance the game's usability decides both ways: usable means the target, and not usable with the point up means another mob's opening, overriding the dodge match and the target guess. It isn't trusted within 0.5 s of a target change or a stance switch (the dodge match decides then), and "not usable" isn't trusted within 0.3 s of a new point. Outside Battle Stance the dodge match decides, and with no report the target is assumed, so a dodge by a mob with no nameplate still alerts there. Covered by `tests/targetonly.test.wowlua`; not yet seen in game.
  - **Unverified:** how long after the combo point Overpower turns usable on the mob that dodged. The 0.3 s is a guess (the one sample, a dodge with a point already up, was usable in the same frame); measure it with `/opa dodgeprobe` (its summary's "OP usable after the point") and adjust `POINT_SETTLE`, keeping it under 1.0 s.
- **Settings history:** before per-stance settings there was a single "any stance" checkbox. Ticked became all three stances; unticked became the ability's own stance.

- **Victory Rush (unverified in-game):** spell **`402927`** on Forever, the Season of Discovery rune version (from Wowhead's Forever database and Warcraft Wiki: 20 s after a kill that gives experience or honor). `34428` (other game versions) is kept as a fallback. It can be cast in any stance (confirmed in game),. The buff ID `402975` was confirmed in game. The opening is the "Victorious" buff (`402975`), read with `C_UnitAuras.GetPlayerAuraBySpellID`, re-checked on `UNIT_AURA` and every 0.1 s in combat. Its `expirationTime` sets the end when readable, otherwise 20 s. Stances default to all three; the ticks are a preference. In combat `GetPlayerAuraBySpellID` doesn't return the buff at all (it appeared ~5 s late, when combat ended), so in combat a missing buff counts as unknown and Victory Rush turning usable starts the opening; it ends on the cast or after 20 s, and the real end time is picked up once combat ends.

Spell IDs (highest rank first): Overpower `11585, 11584, 7887, 7384`; Revenge `25288, 11601, 11600, 7379, 6574, 6572`. The highest rank the player knows is chosen with `IsPlayerSpell`.

### Approaches that didn't work

- **"Any target dodge" via `UNIT_COMBAT target DODGE` alone:** it can't tell the player's attacks from anyone else's, so the author rejected it.
- **`SPELL_ACTIVE` combat text for Overpower:** it doesn't fire outside Battle Stance, and the spell name is secret.
- **Combat log:** restricted.
- **Proc-glow events:** never fire for these abilities.

### How we found this

Debug and probe slash commands that print every candidate signal to chat with timestamps while the author fights in each stance. The useful pattern: register the candidate events, poll the values every 0.1 s and print only changes, and print secret values as `<secret>` rather than touching them. These commands were removed after use; rebuild one this way if a new question comes up.

## UI building blocks that work on this client

All verified in-game unless marked.

- Options page: `Settings.RegisterCanvasLayoutCategory(panel, name)` + `Settings.RegisterAddOnCategory`; open it with `Settings.OpenToCategory(category:GetID())`.
- Dropdowns: `CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")` with `:SetupMenu`. Use `:CreateRadio`, `:CreateButton` for submenus, `:SetScrollMode(maxHeight)` for long lists, and `:OverrideText` for the label shown.
- Scrolling pages: `UIPanelScrollFrameTemplate`.
- Tabs: `PanelTopTabButtonTemplate` is used if creating it succeeds (in a `pcall`), with plain buttons as the fallback. Which one this client uses hasn't been checked (unverified).
- Glows: LibCustomGlow-1.0 (bundled, copied from BigWigs_Plugins) works for Proc, Action Button, Pixel and Autocast glows.
- Sounds: `PlaySound(soundKitID, channel, true)` plays the Cooldown Manager's sound kit IDs. The list is copied from `Blizzard_CooldownViewer/CooldownViewerSoundAlertData.lua` (93 sounds in 7 categories), minus its "Short" category (26 sounds, IDs 353387-353428): none of them play on Forever, in this addon or in Blizzard's own Cooldown Manager menu (seen in game). That leaves 67. LibSharedMedia-3.0 gives the BigWigs/SharedMedia sound list.
- Moving frames: call `frame:SetDontSavePosition(true)` and save the position yourself, so the client's layout cache doesn't fight it.
- Nameplates: `C_NamePlate.GetNamePlateForUnit("target")` and a plain `SetPoint` onto the plate, as BigWigs' Nameplates plugin does. Verified in-game: the icon attaches to the target's nameplate and follows it.
  - The icon re-checks every frame while shown, so it follows target changes and plates being recycled.
  - It skips plates where `plate:IsForbidden()` is true.
  - The icon's visible parts live on an inner `body` frame. With no nameplate and the fallback off, only `body` is hidden, so the outer frame's `OnUpdate` keeps the hold/fade timing running.
- Nameplate offsets: the icon's facing edge is anchored to the chosen side of the plate, plus the saved `nameplateX`/`nameplateY`. These replaced the single `nameplateGap`, which `LoadSettings` converts.
- Action bar glow (`ActionBars.lua`; unverified in-game): every 0.1 s while a glow is wanted, it scans `ActionBarButtonEventsFrame.frames`, the Blizzard bar buttons by name, LibActionButton's `buttonRegistry`, and EllesmereUI's `EABButton<slot>` buttons (which EllesmereUI removes from Blizzard's registry). Each visible button's spell comes from `GetActionInfo` on its `"action"` attribute, falling back to `button.action` (secret in combat on 12.x, per EllesmereUI's comments) (macros through `GetMacroSpell`) or LAB's `button:GetSpellId()`. LibCustomGlow glows use their own key, so they don't clash with other addons' glows on the same button.
- Text: every string the addon shows is in `Strings.lua` as `ns.L.KEY`, loaded before `OverpowerAlert.lua` (ability names and descriptions are built from it at load). A missing key shows the key itself. Translations go in a per-locale file loaded right after it.
- Adding or removing files in the TOC needs a full client restart; `/reload` isn't enough.

## Releases and packaging

- [.github/workflows/release.yml](../.github/workflows/release.yml) tags every push to `main` as `<VERSION_PREFIX>.<run number>` and runs BigWigs' `release.sh`.
- **Gotcha:** on a branch push, the packager skips any commit that already has a tag ("Found future tag … not packaging"). A tag pushed with `GITHUB_TOKEN` doesn't start another workflow run. So the workflow runs `release.sh` itself with `GITHUB_REF=refs/tags/<tag>` instead of using the `BigWigsMods/packager@v2` action.
- The packager recognises TOC `16xxx` as game type `forever`. Wago files the upload under game version **1.60.1**. CurseForge uses game version type ID `88568`. WoWInterface doesn't support Forever and is skipped.
- The upload IDs come from the TOC: `## X-Wago-ID: EGPaeEN1` and `## X-Curse-Project-ID: 1715423`. The packager matches these **case-sensitively**; `X-WAgo-ID` was silently ignored.
- Repo secrets: `WAGO_API_TOKEN` and `CF_API_KEY`. GitHub uses the built-in `GITHUB_TOKEN`.
- Pushing workflow files from the GitHub CLI needs the `workflow` permission: `gh auth refresh -h github.com -s workflow`.
- `.pkgmeta` keeps `README.md` and `docs/` out of the release zip.
