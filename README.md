# Overpower Alert

Updated for Forever launch! Happy playing!

A World of Warcraft Forever addon for Warriors that alerts you the moment **Overpower**, **Revenge**, **Victory Rush** or **Execute** becomes usable. Each alert can play a sound, show text on screen and pop up the spell icon.

## Install

- **Wago:** install [Overpower Alert on Wago Addons](https://addons.wago.io/addons/overpoweralert) with the Wago app.
- **Curseforge:** install [Overpower Alert on Curseforge Addons](https://www.curseforge.com/wow/addons/overpoweralert) with the Curseforge or [WowUp with Curseforge](https://wowup.io/) app.
- **Manually:** download `OverpowerAlert-<version>-forever.zip` from the [latest release](https://github.com/theliahh/OverpowerAlert/releases/latest) and extract it into `World of Warcraft\<game folder>\Interface\AddOns\`. You should end up with an `AddOns\OverpowerAlert\OverpowerAlert.toc` file.

## Usage

The addon works on its own once installed. The Overpower, Revenge and Victory Rush alerts are on by default; Execute is off until you turn it on. Each fires once per opening:

- **Overpower:** available for 5 seconds after your target dodges *your* attack (other players' dodged attacks don't count). It can only be cast in Battle Stance.
- **Revenge:** available for 5 seconds after you block, dodge or parry. It can only be cast in Defensive Stance.
- **Victory Rush:** available for 20 seconds after you kill an enemy that gives experience or honor. By default it only shows the icon, with no sound or text.
- **Execute** (off by default): available while your target is below 20% health, in Battle or Berserker Stance. When turned on it only shows the icon by default, with no sound or text. It has no set length: the icon stays up until the target is out of Execute range, dies or you change target, and using Execute doesn't hide it. There's no countdown or cooldown option for it. Tick **Defensive Stance** to see it there too: the icon appears once the target is below 20%, but with no sound or text (see How it works).

You choose which stances each ability alerts in: Battle, Defensive and Berserker Stance each have a checkbox. By default Overpower alerts in Battle and Berserker Stance (cast in Battle; the alert in Berserker tells you to swap), Revenge in Defensive Stance, the one it can be cast in, Victory Rush in all three, and Execute in Battle and Berserker Stance. Tick other stances to hear about an opening there too, so you can switch.

- The alert plays the first moment an opening is up while you're in a ticked stance. If it happens in an unticked stance and you switch into a ticked one before it runs out, it alerts then.
- Each opening only alerts once, however much you switch stances.
- If the ability is on cooldown, the alert waits until it's ready, as long as the opening is still up. Tick **Alert even while on cooldown** to be alerted straight away instead: the icon then shows greyed out with a cooldown swipe until the ability is ready.

## Options

Open the options with `/opa`, or from **Game Menu → Options → AddOns → Overpower Alert**. Type `/opa` and an alert's name, such as `/opa rev` or `/opa shout`, to go straight to that alert's settings. The window has three tabs: **Alerts**, **General** and **Profiles**. Nothing in it scrolls.

### Alerts tab

The window always opens on a list of every alert: Overpower, Revenge, Victory Rush and Execute, then Battle Shout and Weapon Enhancement under **Reminders**. Each ability's row has:

- a checkbox to turn the alert on or off;
- its sound, with **Play** to hear it (greyed out while there's no sound to play). Choosing a sound saves and plays it. Choosing **Custom** opens the alert's Sound settings, where you type the file;
- **Where it shows**, for its icon (see below);
- **Settings**, which opens the alert's own page.

A reminder's row has its on/off checkbox and **Settings**. The row of an alert that's turned off is dimmed, but you can still change its settings. The commands you can type are listed under the list.

#### Where it shows

One dropdown, on the list and on each ability's page, says where the spell icon goes:

- **Fixed Location:** at the icon's own position, moved with **Unlock Icon**. While icons are grouped (General tab), this reads **In the icon group**.
- **On the nameplate:** on your target's nameplate, so it moves with the target. With no nameplate to use, no icon shows.
- **On the nameplate, or Fixed Location if there isn't one:** on the nameplate, or at its own position when your target has none (nameplates off, out of range, off-screen, or a friendly target). This is the default for Overpower.
- **Both:** on the nameplate and at its own position (or in the icon group) at the same time. With no nameplate, just the usual one shows.
- **No icon:** no spell icon for that ability.

The closed dropdown shows a short name, such as "Nameplate or fixed". Updating keeps each icon where it was.

Overpower's **Only alert when your target dodged** depends on where its icon is (see When below). If a change here also changes it, a line under the dropdown says so.

#### An alert's page

**<< All alerts** at the top goes back to the list, beside the alert's name, its on/off checkbox and what it does. Below are its settings, split into cards. Click a card to see its settings; the one that was open closes. Each card shows its main value, such as "Warhorn" or "2 stances"; hover it to see the value in full. A page opens on its first card. Every setting is set separately for each ability.

Inside a card, a feature's own settings show only while it's turned on (the on-screen text, the rage threshold, the action bar glow and the countdown). Turning one off keeps its settings for next time. Hover a setting to see more about it.

**Copy ... to others**, at the top right while the Icon, Text, Action bars or Countdown card is open, gives the other abilities the same settings as that card. It doesn't change where their icons and text show, or your own text. It asks first, naming the abilities it will change, because their own settings are replaced and there's no undo. Execute has no countdown, so that one skips it.

- **When:**
  - **Alert in:** the stances to alert in (see above).
  - **Alert even while on cooldown** (off by default, not Execute): alerts as soon as the opening is up, even if the ability is on cooldown. Until it's ready, the icon is greyed out with a cooldown swipe and no glow.
  - **Only alert when your target dodged** (Overpower only): off by default while the icon is on the nameplate, which shows the mob that dodged. On by default otherwise (Fixed Location or No icon), since nothing then shows which mob it was. You can change it either way. It ignores openings from dodges by mobs other than your target, such as Rend, Cleave or Sweeping Strikes hitting another mob. Overpower only works on the mob that dodged, so the alert follows your target:
    - Targeting the mob that dodged while the opening is still up alerts then. Targeting away from it hides the alert, and targeting it again alerts again.
    - The game sometimes reports which mob dodged up to about half a second late. In Battle Stance the alert still comes at once, because the game says whether Overpower is usable on your target. In other stances it waits for that report, up to a second, before alerting. With no report at all, your target is assumed.
  - Execute's page explains how its stances work (see How it works below).
- **Icon** (says it's off while Where it shows is No icon):
  - **Icon size:** set it with the slider, or type it into the box beside it (10 to 200 pixels; 64 by default). **Preview** shows the icon in front of the options window.
  - **Icon glow:** Proc Glow, Action Button Glow, Pixel Glow, Autocast Shine or None.
  - **Tint the icon blue while you don't have enough rage** (off by default): the icon turns blue, like an action button, while you don't have enough rage to cast the ability. The game only reports this in a stance the ability can be cast in (Battle Stance for Overpower, Defensive for Revenge), so in other stances the icon stays its normal colour.
  - **Rage threshold** (off by default): tick **Change the icon's look while your rage is below a threshold**, then set the threshold (1 to 100 rage; 30 to start). While the icon is up and your rage is below it, the icon changes look, in any stance. Once your rage reaches it, the icon looks normal again. For example, set Execute to 30 to see when you have rage for a big Execute. A threshold set in an earlier version comes in ticked, with its number kept.
    - **Below the threshold**, choose **Tint the icon**, in a colour you pick (blue by default), or **Fade the icon out**, so the icon only appears once you have the rage.
    - Only the icon changes. The game hides your rage from addons, so the sound and text can't wait for it, and the alert still comes when the opening does.
    - Previews and an unlocked icon show the normal look.
    - In the icon group, a faded icon keeps its place, leaving a gap.
    - With Tint chosen, its colour replaces the blue tint above.
- **Where:** **Where it shows** (see above), and:
  - For the nameplate choices, the **side** (above, below, left or right; above by default) and an **X/Y offset** in pixels from that side.
    - If more than one icon is on the nameplate, give them different offsets (for example X -36 and X 36 for Overpower and Revenge) so they don't overlap when both are up.
    - It follows target changes, and nameplates appearing or disappearing. Enemy nameplates need to be turned on in the game.
    - Overpower's icon goes on the mob that dodged, even if that isn't your target (for example Rend on another mob), and stays there if you change target, because Overpower only works on that mob. If that mob has no nameplate, the icon shows at its own position (or hides, with On the nameplate).
    - For Revenge it's your *target's* nameplate, which may not be the enemy you blocked; the game doesn't tell addons who attacked you.
  - For the choices that use the icon's own position, **Unlock Icon** and **Reset Position** (see Moving below). **Preview** shows the icon. For an icon that only shows on a nameplate, with no enemy nameplate to put it on, the preview shows it on the screen instead and says so.
- **Text** (off by default): show or hide "OVERPOWER!" or "REVENGE!", and set its size. Type your own text in the **Text** box to show instead (up to 40 letters; press Enter to preview it). Leave it empty for the default. **Unlock Text**, **Reset Position** and **Preview** are beside the size.
- **Action bars** (off by default): glows the ability's buttons on your action bars while its opening is up, in any stance, with a glow style of your choice. It stops when you use the ability, or while it's on cooldown.
  - Works with Blizzard's bars, EllesmereUI Action Bars, and bar addons built on LibActionButton, such as Bartender4 and ElvUI. Buttons that cast the spell through a macro glow too.
  - Only buttons on bars you can see glow. Your main bar changes with your stance, so put the ability on a bar that shows in every stance to see it everywhere.
- **Countdown** (off by default; not Execute, which has no set length): the seconds left in the opening, to one decimal place (5.0 down to 0.0). It's shown on the icon, or beside the text if the icon is off. A new block, dodge or parry that extends Revenge's opening resets it.
  - **Countdown position:** where the number sits on the icon: the center (the default), an edge or a corner, or above or below the icon. Numbers above or below can overlap the next icon in a vertical group, or the nameplate; move the icon with its nameplate offset if so.
  - **Automatic size** (on by default) sizes the number to the icon. Untick it to set a size of your own with the slider (8 to 100).
  - Both apply to the icon, including its copy on the nameplate. Beside the text, the number follows the text's size.
- **Sound:**
  - **Alert sound:** pick from:
    - **None:** no sound.
    - **Cooldown Manager sounds:** the 67 sounds Blizzard's Cooldown Manager offers for its alerts, in the same categories (Animals, Devices, Impacts, Instruments, Warcraft II, Warcraft III). Its "Short" category is left out because none of its sounds play on Forever. No ability has a sound by default.
    - **Shared Media:** every sound other addons share through LibSharedMedia, such as BigWigs, WeakAuras or SharedMedia sound packs. It's empty until you install one of those.
    - **Custom:** a sound file path or FileDataID of your choice, typed in the box that appears.

    Choosing a sound plays it, so you can try several in a row. **Test** plays it again.
  - **Sound channel:** Master, Sound Effects, Dialog, Ambience or Music.

**How long they stay up:** the text and icon stay up while the ability's opening lasts, in any stance: 5 seconds after your target's dodge for Overpower, or after your last block, dodge or parry for Revenge. They fade as soon as you use the ability.

**Moving the text or icon:** click **Unlock Text** or **Unlock Icon**, drag the highlighted box where you want it, then right-click it to lock. For an icon that falls back from the nameplate, this sets the position it falls back to. **Reset Position** puts it back in the default spot, and **Preview** shows it as it will appear, in front of the options window. A preview stays up until you close the window or open another tab, alert page or card.

**Moving everything at once:** **Arrange alerts**, under the list, hides the options window and shows every icon, text and reminder that's turned on. Drag each one into place and click **Done** to go back to the list; Escape also finishes, without opening it. Positions save as you drag. Grouped icons move as a group. An icon that also uses the nameplate is marked, and the box says what its spot is for: for Overpower by default, only for when there's no nameplate. Icons set to show only on a nameplate aren't included; move those with their offsets on the Where card. It isn't available in combat, and stops if combat starts.

#### Reminders

Battle Shout and Weapon Enhancement are reminders that aren't procs. Both are off by default, ignore "only show alerts in combat", and are saved in your profile. Each page has its icon size, **Unlock Icon** (drag, then right-click to lock), **Reset Position** and **Preview**. The icons sit under the game's windows, such as the quest log and bags.

Middle-click a reminder (press the scroll wheel) to dismiss it. It stays hidden until a fight that starts after you dismissed it ends, you reload the UI, or you renew that buff: Battle Shout is cast again (by you or another warrior), or a stone or other temporary enchant goes on a weapon. Left and right clicks on the Battle Shout icon go through to whatever is behind it.

- **Battle Shout** (cards When, Icon and Countdown): shows the Battle Shout icon greyed out while the buff is missing. With 30 seconds or less left it shows in full colour and glows, in the glow style you pick. Otherwise it shows in full colour, or is hidden if you tick **Hide while Battle Shout is active**. Any rank counts, cast by you or another warrior. It only shows once you know Battle Shout. While the buff is up, the icon counts down the time left, with its own **Countdown position** and size (as for the abilities' countdown above).
- **Weapon Enhancement** (one card, Icon): out of combat, when a main-hand or off-hand weapon has no temporary enchant and you carry a stone that fits it, shows that stone. Click it to put the stone on that weapon, main hand first.
  - Sharpening stones fit axes, swords, daggers and polearms, weightstones fit maces, staves and fist weapons, and Elemental and Consecrated Sharpening Stones fit any of them. It uses the strongest one that fits (Dense, Solid, Heavy, Coarse, Rough), then Elemental, then Consecrated.
  - Any temporary enchant counts as covered, so an oil won't be nagged about.
  - It hides when combat starts, because the game locks clickable item buttons in combat, and comes back when combat ends. It also waits a few seconds after logging in, while your weapon's enchant loads. Its preview can't show in combat.

### General tab

Settings shared by more than one alert, in three cards:

- **Alerts:**
  - **Only show alerts in combat** (off by default): alerts wait until you're in combat. Alerts still up when combat ends are hidden.
  - **Icon positions:** where the spell icons go.
    - **Separate** (the default): each ability's icon has its own spot, moved with that ability's **Unlock Icon** button.
    - **Grouped:** the icons that are up sit side by side and grow from one spot, in the order they came up: a new icon goes on the end, and the ones already up stay where they are. When one goes, the others close up. Choose the **grow direction** (right, left, up, down, or centered as a row or column) and the **spacing** between icons in pixels.
    - To move the group, click **Unlock Icons**: every enabled ability's icon shows in place, and you drag the highlighted box. Right-click it to lock. Each ability's **Unlock Icon** and **Reset Position** buttons move the group too while grouped.
    - Icons shown on a nameplate aren't part of the group; they join it when they fall back to their own position. Icon sizes are still set per ability. Your separate positions are kept if you switch back.
- **Reminders:**
  - **Icon positions** works like the Alerts card's, with a group of its own, apart from the proc icons. **Separate** keeps each reminder at its own spot. **Grouped** puts the reminders that are up side by side from one spot, in the grow direction and spacing you pick; **Unlock Icons** (or any reminder's **Unlock Icon**) moves the whole group. The group can't be moved in combat, because it holds the Weapon Enhancement button.
  - Tick **Hide reminders in rested areas** to hide every reminder while you're resting, such as in an inn or a city. They come back when you leave. Tick **Hide reminders outside instances** to show them only inside a dungeon, raid, battleground or arena. Previews and unlocked icons still show either way.
- **Font:** the font for the on-screen text and the countdown numbers. Pick the game's default font or any font shared through LibSharedMedia (a few come built in; SharedMedia packs, ElvUI and similar addons add more). A sample shows the choice. If the addon that provided a font is removed, the text goes back to the default font.

### Profiles tab

- **Profiles:** a profile holds every setting, including positions and the font. Pick one from the dropdown, and it applies at once.
  - **New** makes a profile with default settings, and **Copy** copies the one you're using. **Rename**, **Delete** and **Reset profile** work on the one you're using. Delete and reset ask first.
  - Profiles are shared by every character on your account, and each character remembers which one it uses. A new character starts on **Default**. Default always exists and can't be renamed or deleted. Characters using a deleted profile go back to Default.
  - **Export** shows the profile as a text string to copy and share. **Import** takes a pasted string and adds it as a new profile, named from the string unless you type a name, then switches to it. A damaged string, or one from another addon, is refused with a message, and nothing changes.
  - Updating from a version without profiles keeps all your settings as the Default profile.
- **Use different profiles for primary and secondary talents** (off by default, experimental): each talent set uses its own profile, chosen in the Primary and Secondary dropdowns, and swapping talents switches to it, with a chat message saying which. While it's on, the profile dropdown at the top changes the profile for the talent set you're on. The tab shows which set you're on. The game only tells addons which set is in use, not the talents in it. If you used the older "separate settings" option, your two setups become the Default and "Secondary talents" profiles, already assigned.

## Slash commands

Commands that take an ability accept `overpower` (or `op`), `revenge` (or `rev`) `victoryrush` (or `vr`) or `execute` (or `ex`).

| Command | What it does |
| --- | --- |
| `/opa` | Open the options |
| `/opa <alert>` | Open the options on that alert's page. Takes the ability names above, and `shout` (or `battleshout`) and `weapon` (or `weaponenhancement`) for the reminders. |
| `/opa test [ability]` | Preview the full alert: plays the sound, and shows the text, icon and action bar glow if they're turned on. Without an ability, previews Overpower. |
| `/opa toggle [ability]` | Turn an alert on or off. Without an ability, turns them all off if any is on, otherwise turns them all on. |
| `/opa unlock [ability]` / `/opa lock [ability]` | Unlock the text and icon to move them, or lock them again. Without an ability, applies to all of them. |

## How it works

On WoW Forever's client, addons can't read the combat log, so the addon pieces each opening together from other signals:

- **Revenge:** the game reports your own blocks, dodges and parries to addons, in any stance.
- **Victory Rush:** the "Victorious" buff you get after a kill, which also says when the 20 seconds run out.
- **Execute:** the game hides your target's health from addons, so the addon watches for Execute becoming usable, which the game allows only below 20% health. That only shows in Battle and Berserker Stance; in Defensive Stance an Execute already up stays up until your target changes. Otherwise, with Defensive Stance ticked, the icon is shown see-through and the game itself makes it visible below 20%: the addon hands the hidden health to the icon without reading it. Because the addon never learns when the target crosses 20%, it can't play a sound or show text there. Switching to Battle or Berserker Stance below 20% gives the full alert. If the target's health ever is readable, it's used instead.
- **Overpower:** a quirk carried over from the original game. An Overpower opening is tracked as a hidden combo point on your character, which appears when your target dodges your attack and lasts 5 seconds, whatever stance you're in.
- **Rage threshold:** your rage is hidden from addons too, so it works like Execute in Defensive Stance: the game puts your rage through a curve and the result colours or fades the icon directly, without the addon ever reading it.
- **All:** the ability turning usable in its own stance is used as a backup signal.
- **Battle Shout reminder:** in combat, and for the whole of a battleground match, the game hides your buffs from addons, so there the reminder times Battle Shout from your own casts. It uses the duration it last read from a shout of yours, or works it out from your Permanence legacy talent (3 minutes, up to 6 with both points). Another warrior's shout isn't seen until the fight or match ends, when it reads the buff again and corrects itself.

It picks up whichever rank you've learned.

## Credits

The addon bundles [LibStub](https://www.wowace.com/projects/libstub), [CallbackHandler-1.0](https://www.wowace.com/projects/callbackhandler), [LibSharedMedia-3.0](https://www.curseforge.com/wow/addons/libsharedmedia-3-0) and [LibCustomGlow-1.0](https://github.com/Stanzilla/LibCustomGlow), which keep their own licenses.

## Tests

The tests in [tests/](tests/) run the addon in [wowlua](https://wowlua.dev/)'s emulated WoW Forever client, with Blizzard's UI loaded, so no game client is needed:

```
wowlua test
```

- `wowlua.json` describes the addon for wowlua without moving any files. Its `load-order` must match `OverpowerAlert.toc`.
- `tests/profiles/warrior.json` is the character the tests start as.
- Stances, cooldowns, usability and the Victorious buff are stubbed in each test file, as the game behaves on Forever (see [docs/forever-client-research.md](docs/forever-client-research.md)).
- None of this ships: `.pkgmeta` leaves out `tests`, `wowlua.json`, `wowlua.lock` and `dist`.
