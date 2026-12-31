local ADDON_NAME, ns = ...

-- Every piece of text the addon shows, in one place: the options window (in
-- the order it shows them), the on-screen move hints and chat messages.
--
-- Editing: change the text on the right. %s and %d are filled in by the
-- code (an ability name, a number); keep each one, in the same order.
-- \n starts a new line.
--
-- Translating: add a file such as Locales\deDE.lua that replaces entries
-- for one game language, and list it in OverpowerAlert.toc after this file
-- and before OverpowerAlert.lua:
--
--     local _, ns = ...
--     if GetLocale() ~= "deDE" then return end
--     local L = ns.L
--     L.ENABLE_ALERT = "%s-Alarm aktivieren"
--
-- Anything it leaves out stays in English. Slash command words (/opa test,
-- overpower, rev, ...) aren't translated, so the hints that name them
-- should keep them as they are.
--
-- Not here: the Cooldown Manager sound names, which are copied from
-- Blizzard's list in OverpowerAlert.lua, and Shared Media sound names, which
-- come from the addons that register them.

local L = setmetatable({}, {
    -- A missing entry shows its own key, so a typo is easy to spot.
    __index = function(_, key) return key end,
})
ns.L = L

--------------------------------------------------------------------------------
-- Addon and abilities
--------------------------------------------------------------------------------

L.ADDON_TITLE = "Overpower Alert"
L.OPTIONS_SUBTITLE = "Plays an alert when Overpower, Revenge, Victory Rush or Execute becomes usable. Each has its own settings."

L.OVERPOWER = "Overpower"
L.OVERPOWER_ALERT_TEXT = "OVERPOWER!"
L.OVERPOWER_DESCRIPTION = "Available for 5 seconds after your target dodges your attack. Can only be cast in Battle Stance."

L.REVENGE = "Revenge"
L.REVENGE_ALERT_TEXT = "REVENGE!"
L.REVENGE_DESCRIPTION = "Available for 5 seconds after you block, dodge or parry. Can only be cast in Defensive Stance."

L.VICTORY_RUSH = "Victory Rush"
L.VICTORY_RUSH_ALERT_TEXT = "VICTORY RUSH!"
L.VICTORY_RUSH_DESCRIPTION = "Available for 20 seconds after you kill an enemy that gives experience or honor. Can be cast in any stance."

L.EXECUTE = "Execute"
L.EXECUTE_ALERT_TEXT = "EXECUTE!"
L.EXECUTE_DESCRIPTION = "Available while your target is below 20% health. Can be cast in Battle and Berserker Stance."
L.EXECUTE_STANCE_NOTE = "The game hides your target's health from addons, so it's read from Execute becoming usable,\n" ..
    "which only shows in those two stances. Tick Defensive Stance to still see the icon there: it\n" ..
    "appears below 20%, but with no sound or text, since the addon can't tell when that happens."

L.BATTLE_STANCE = "Battle Stance"
L.DEFENSIVE_STANCE = "Defensive Stance"
L.BERSERKER_STANCE = "Berserker Stance"

--------------------------------------------------------------------------------
-- Options: the window and the Alerts tab's list
--------------------------------------------------------------------------------

L.ALERTS = "Alerts"
L.PROFILES = "Profiles"
L.REMINDERS = "Reminders"
L.COLUMN_SOUND = "Sound"
L.COLUMN_WHERE = "Where it shows"
L.RESTART_FOR_OPTIONS = "was updated. Restart the game to open its options. Your alerts still work."
L.ARRANGE = "Arrange alerts"
L.ARRANGE_NOTE = "Hides this window so you can drag every alert into place at once."
L.ARRANGE_NONE = "Nothing to arrange: turn on an alert that shows at its own spot, not only on a nameplate."
L.ARRANGE_IN_COMBAT = "Not in combat."
L.ARRANGE_HELP = "Drag each alert to where you want it, then click Done. You can drag this box too."
-- %s: names of the abilities each is about
L.ARRANGE_FALLBACK = "|cffffab33Goes on the nameplate first:|r %s. The spot you set here is only used when there's no nameplate."
L.ARRANGE_BOTH = "|cffffab33Also on the nameplate:|r %s. This moves only the icon at its fixed location."
L.ARRANGE_PLATES = "|cffffab33Only on the nameplate, so not shown here:|r %s. Move it with the offsets on its Where card."
L.ARRANGE_DONE = "Done"
L.ARRANGE_STOPPED = "Stopped arranging because combat started. What you had moved is saved."
L.ARRANGE_SHOUT = "Shout"                      -- under the reminders' icons: short, as they sit side by side
L.ARRANGE_WEAPON = "Weapon"
L.ARRANGE_GROUP = "Alert icons"
L.PLAY = "Play"
L.NO_SOUND_HINT = "Choose a sound first."       -- on a greyed-out Play or Test button
L.NO_SOUND_FILE_HINT = "Enter a sound file path or FileDataID first."
L.SETTINGS = "Settings"
L.ALL_ALERTS = "<< All alerts"
L.ENABLED = "On"
L.ON = "On"
L.OFF = "Off"
L.PX = "%d px"                                  -- %d: pixels

-- Cards on an alert's page and on the General tab
L.CARD_WHEN = "When"
L.CARD_SOUND = "Sound"
L.CARD_ICON = "Icon"
L.CARD_WHERE = "Where"
L.CARD_TEXT = "Text"
L.CARD_BARS = "Action bars"
L.CARD_COUNTDOWN = "Countdown"
L.CARD_ALERTS = "Alerts"
L.CARD_REMINDERS = "Reminders"
L.CARD_FONT = "Font"
L.COPY_CARD = "Copy %s to others"              -- %s: the open card's name
L.COPY_CARD_OK = "Copy"
L.LIST_AND = "%s and %s"                       -- the end of a list: "Revenge, Victory Rush and Execute"
-- %s: ability name, card name, names of the abilities changed
L.COPY_CARD_CONFIRM = "Copy %s's %s settings to %s? This replaces their own and can't be undone."
L.COPY_ICON_HINT = "Where each icon shows doesn't change."
L.COPY_TEXT_HINT = "Your own text and where each text shows don't change."
L.NO_STANCE = "No stance"
L.ALL_STANCES = "All stances"
L.STANCE_COUNT = "%d stances"                   -- %d: 2 or more

-- "Where it shows": the menu's choices, and the short form the closed
-- dropdown shows. The _GROUP forms are used while icons are grouped. The _CARD
-- forms are for the Where card, which is narrower still: keep them this short.
L.WHERE_IT_SHOWS = "Where it shows"
L.PLACE_SPOT = "Fixed Location"
L.PLACE_SPOT_GROUP = "In the icon group"
L.PLACE_PLATE = "On the nameplate"
L.PLACE_FALLBACK = "On the nameplate, or Fixed Location if there isn't one"
L.PLACE_FALLBACK_GROUP = "On the nameplate, or in the icon group if there isn't one"
L.PLACE_FALLBACK_SHORT = "Nameplate or fixed"
L.PLACE_FALLBACK_GROUP_SHORT = "Nameplate or group"
L.PLACE_BOTH = "Both: on the nameplate and at Fixed Location"
L.PLACE_BOTH_GROUP = "Both: on the nameplate and in the icon group"
L.PLACE_BOTH_SHORT = "Nameplate + fixed"
L.PLACE_BOTH_GROUP_SHORT = "Nameplate + group"
L.PLACE_NONE = "No icon"
L.PLACE_SPOT_GROUP_CARD = "Icon group"
L.PLACE_PLATE_CARD = "Nameplate"
L.PLACE_FALLBACK_CARD = "Plate or fixed"
L.PLACE_FALLBACK_GROUP_CARD = "Plate or group"
L.PLACE_BOTH_CARD = "Plate + fixed"
L.PLACE_BOTH_GROUP_CARD = "Plate + group"
L.TARGET_ONLY_NOW_ON = "Overpower now alerts only when your target dodged (see When)."
L.TARGET_ONLY_NOW_OFF = "Overpower now alerts for any mob that dodged (see When)."
L.ICON_OFF_NOTE = "The icon is off. Choose where it shows on the Where card to turn it on."

--------------------------------------------------------------------------------
-- Options: an ability's page, When card
--------------------------------------------------------------------------------

L.ENABLE_ALERT = "Enable %s alert"             -- %s: ability name
L.ALERT_IN = "Alert in:"
L.STANCE_HINT = "Alerts once per opening, the first moment you're in a ticked stance while it's up."
L.SHOW_ON_COOLDOWN = "Alert even while %s is on cooldown" -- %s: ability name
L.SHOW_ON_COOLDOWN_HINT = "The icon shows greyed out with the cooldown."
L.TARGET_ONLY = "Only alert when your target dodged"
L.TARGET_ONLY_HINT = "Ignores dodges by other mobs. While the icon isn't on a nameplate, nothing shows which mob\n" ..
    "dodged, so this is on there unless you turn it off."

--------------------------------------------------------------------------------
-- Options: Sound card
--------------------------------------------------------------------------------

L.ALERT_SOUND = "Alert sound"
L.SOUND_GROUP = "%s (%d)"                      -- %s: group name, %d: number of sounds
L.SHARED_MEDIA = "Shared Media"
L.SHARED_MEDIA_NONE = "Shared Media (none installed)"
L.SOUND_NONE = "None"
L.SOUND_CUSTOM_MENU = "Custom (path or file ID)"
L.SOUND_CUSTOM = "Custom"                      -- shown on the dropdown once picked
L.TEST = "Test"
L.SHARED_MEDIA_HINT = "Shared Media lists every sound registered through LibSharedMedia by other addons\n" ..
    "(BigWigs, SharedMedia packs, WeakAuras, etc.). Install those to get more sounds."
L.CUSTOM_SOUND_LABEL = "Sound file path or FileDataID (e.g. Interface\\AddOns\\OverpowerAlert\\Sounds\\alert.ogg)"

L.SOUND_CHANNEL = "Sound channel"
L.CHANNEL_MASTER = "Master"
L.CHANNEL_SFX = "Sound Effects"
L.CHANNEL_DIALOG = "Dialog"
L.CHANNEL_AMBIENCE = "Ambience"
L.CHANNEL_MUSIC = "Music"

--------------------------------------------------------------------------------
-- Options: sizes (text and icon size dropdowns)
--------------------------------------------------------------------------------

L.SIZE_LABEL = "%s (%d)"                       -- %s: size name, %d: pixels
L.SIZE_SMALL = "Small"
L.SIZE_MEDIUM = "Medium"
L.SIZE_LARGE = "Large"
L.SIZE_HUGE = "Huge"
L.SIZE_MASSIVE = "Massive"

--------------------------------------------------------------------------------
-- Options: Icon and Text cards
--------------------------------------------------------------------------------

L.SHOW_TEXT = "Show \"%s\" on screen"          -- %s: the alert text, e.g. OVERPOWER!
L.CUSTOM_TEXT = "Text"
L.CUSTOM_TEXT_HINT = "Type your own, or leave it empty for %s" -- %s: the default text, e.g. OVERPOWER!
L.TEXT_SIZE = "Text size"
L.UNLOCK_TEXT = "Unlock Text"
L.LOCK_TEXT = "Lock Text"

L.ICON_SIZE = "Icon size"
L.UNLOCK_ICON = "Unlock Icon"
L.LOCK_ICON = "Lock Icon"
L.ICON_GLOW = "Icon glow"
L.TINT_NO_RAGE = "Tint the icon blue while you don't have enough rage for %s" -- %s: ability name
L.RAGE_ENABLE = "Change the icon's look while your rage is below a threshold"
L.RAGE_THRESHOLD = "Rage threshold"
L.RAGE_LOOK = "Below the threshold"
L.RAGE_LOOK_TINT = "Tint the icon"
L.RAGE_LOOK_FADE = "Fade the icon out"
L.RAGE_COLOR = "Tint colour"
L.RAGE_THRESHOLD_HINT = "While the icon is up, it changes look whenever your rage is below this, in any stance.\n" ..
    "Only the icon: the game hides your rage from addons, so sounds and text can't follow it."

L.RESET_POSITION = "Reset Position"
L.PREVIEW = "Preview"
L.MOVE_HINT = "Unlock, then drag the highlighted box anywhere. Right-click it (or /opa lock) to lock.\n" ..
    "With the icon on the nameplate, this sets its normal position, used as the fallback."

-- Glow styles (icon glow and action bar glow dropdowns)
L.GLOW_NONE = "None"
L.GLOW_PROC = "Proc Glow"
L.GLOW_BUTTON = "Action Button Glow"
L.GLOW_PIXEL = "Pixel Glow"
L.GLOW_AUTOCAST = "Autocast Shine"

--------------------------------------------------------------------------------
-- Options: Where card (the nameplate)
--------------------------------------------------------------------------------

L.OVERPOWER_NAMEPLATE_NOTE = "|cffffaa33Experimental:|r the icon goes on the mob that dodged, even if it isn't your target, and stays\n" ..
    "there if you change target (Overpower only works on that mob). It may pick the wrong mob at times."
L.SIDE = "Side"
L.SIDE_TOP = "Above"
L.SIDE_BOTTOM = "Below"
L.SIDE_LEFT = "Left"
L.SIDE_RIGHT = "Right"
L.X_OFFSET = "X offset"
L.Y_OFFSET = "Y offset"
L.OFFSET_HINT = "Pixels from the chosen side: X moves right (negative: left), Y moves up (negative: down).\n" ..
    "Give each ability different offsets so they don't overlap when more than one is up."

--------------------------------------------------------------------------------
-- Options: Action bars card
--------------------------------------------------------------------------------

L.BAR_GLOW = "Glow %s on your action bars while it's up (any stance)" -- %s: ability name
L.BUTTON_GLOW = "Button glow"
L.BAR_HINT = "Works with Blizzard's bars, EllesmereUI, and LibActionButton bars (Bartender4, ElvUI).\n" ..
    "Only buttons on bars you can see glow, so put it on a bar that shows in every stance."

--------------------------------------------------------------------------------
-- Options: Countdown card, and the slash help under the list
--------------------------------------------------------------------------------

L.SHOW_COUNTDOWN = "Show the seconds left in the opening"
L.SHOW_COUNTDOWN_HINT = "On the icon, or beside the text if the icon is off."
L.COUNTDOWN_POSITION = "Countdown position"
L.COUNTDOWN_AUTO_SIZE = "Automatic size (follows the icon)"
L.SPOT_CENTER = "Center"
L.SPOT_TOP = "Top"
L.SPOT_BOTTOM = "Bottom"
L.SPOT_LEFT = "Left"
L.SPOT_RIGHT = "Right"
L.SPOT_TOPLEFT = "Top left"
L.SPOT_TOPRIGHT = "Top right"
L.SPOT_BOTTOMLEFT = "Bottom left"
L.SPOT_BOTTOMRIGHT = "Bottom right"
L.SPOT_ABOVE = "Above the icon"
L.SPOT_BELOW = "Below the icon"
-- Shown on the options page, where a single | starts a colour code: || shows one.
L.SLASH_HINT = "Slash commands: /opa (options), /opa <alert> (that alert's settings, e.g. /opa rev or /opa shout),\n" ..
    "/opa test [overpower||revenge||victoryrush||execute], /opa toggle [ability], /opa unlock [ability],\n" ..
    "/opa lock [ability]. Without an ability, toggle/unlock/lock apply to all and test plays Overpower."

--------------------------------------------------------------------------------
-- Options: the reminders' pages
--------------------------------------------------------------------------------

L.BATTLE_SHOUT = "Battle Shout"
L.WEAPON_ENHANCEMENT = "Weapon Enhancement"
L.EXTRAS_DESCRIPTION = "Reminders that aren't procs.\n" ..
    "Middle-click a reminder to dismiss it until your next fight ends, a reload, or you renew that buff."
L.EXTRAS_GROUP_HINT = "Grouped: the reminder icons that are up sit next to each other, apart from the proc icons' group.\n" ..
    "Unlock, then drag the highlighted box to move them all. Right-click it to lock.\n" ..
    "Each reminder's Unlock Icon and Reset Position buttons then move the group too. Sizes are still set per reminder."
L.HIDE_IN_RESTED = "Hide reminders in rested areas (inns and cities)"
L.HIDE_OUTSIDE_INSTANCES = "Hide reminders outside instances (dungeons, raids, battlegrounds)"
L.MOVE_EXTRAS_GROUP_HINT ="Reminders: drag to move, right-click to lock"
L.BATTLE_SHOUT_DESCRIPTION = "Shows the Battle Shout icon greyed out while the buff is missing, and glowing when 30 seconds or " ..
    "less are left. In combat, where the game hides your buffs, it follows your own shouts."
L.HIDE_WHILE_ACTIVE = "Hide while Battle Shout is active"
L.HIDE_WHILE_ACTIVE_HINT = "It still shows with 30 seconds or less left."
L.HIDDEN_WHILE_ACTIVE = "Hidden while active"
L.ALWAYS_SHOWN = "Always"
L.WEAPON_ENHANCEMENT_DESCRIPTION = "Out of combat, shows a sharpening stone or weightstone when a weapon has nothing on it and " ..
    "you carry a stone that fits. Click it to apply the stone."
L.MAIN_HAND = "main hand"
L.OFF_HAND = "off hand"
L.MAIN_HAND_SHORT = "MH" -- on the Weapon Enhancement icon
L.OFF_HAND_SHORT = "OH"
L.WEAPON_ENHANCEMENT_TOOLTIP = "Click to use %s on your %s" -- %s: stone name, %s: main hand or off hand
L.DISMISS_TOOLTIP = "Middle-click to dismiss"

--------------------------------------------------------------------------------
-- Options: General tab
--------------------------------------------------------------------------------

L.GENERAL = "General"
L.COMBAT_ONLY = "Only show alerts in combat"
L.COMBAT_ONLY_HINT = "Alerts still up when combat ends are hidden."
L.FONT = "Font"
L.FONT_DEFAULT = "Default (game font)"
L.FONT_DEFAULT_SHORT = "Game font"      -- on the Font card while closed
L.FONT_HINT = "Used for the on-screen text and the countdown numbers of every ability.\n" ..
    "Lists every font registered through LibSharedMedia by other addons\n" ..
    "(SharedMedia packs, ElvUI, WeakAuras, etc.). Install those to get more fonts."
L.FONT_SAMPLE = "OVERPOWER!  4.2"
L.ICON_LAYOUT = "Icon positions"
L.ICON_LAYOUT_SEPARATE = "Separate: each icon at its own spot"
L.ICON_LAYOUT_GROUP = "Grouped: side by side from one spot"
L.SEPARATE = "Separate"
L.GROUPED = "Grouped"
L.GROUP_GROW = "Grow direction"
L.GROW_RIGHT = "Right"
L.GROW_LEFT = "Left"
L.GROW_UP = "Up"
L.GROW_DOWN = "Down"
L.GROW_HCENTER = "Centered (row)"
L.GROW_VCENTER = "Centered (column)"
L.GROUP_SPACING = "Spacing"
L.UNLOCK_GROUP = "Unlock Icons"
L.LOCK_GROUP = "Lock Icons"
L.GROUP_HINT = "Grouped: the icons that are up sit next to each other. A new one goes on the end; they close up when one goes.\n" ..
    "Unlock, then drag the highlighted box to move them all. Right-click it (or /opa lock) to lock.\n" ..
    "Each ability's Unlock Icon and Reset Position buttons then move the group too.\n" ..
    "Icons shown on a nameplate aren't part of the group. Sizes are still set per ability."

--------------------------------------------------------------------------------
-- Options: Profiles tab
--------------------------------------------------------------------------------

L.PROFILE = "Profile"
L.PROFILE_FOR_SET = "Profile (%s)"               -- %s: SPEC_PRIMARY or SPEC_SECONDARY
L.PROFILE_NEW = "New"
L.PROFILE_COPY = "Copy"
L.PROFILE_RENAME = "Rename"
L.PROFILE_DELETE = "Delete"
L.PROFILE_RESET = "Reset profile"
L.PROFILE_EXPORT = "Export"
L.PROFILE_IMPORT = "Import"
L.PROFILE_HINT = "A profile holds every setting on every tab. Profiles are shared by all your characters, and\n" ..
    "each character uses the one chosen here. The Default profile can't be renamed or deleted."
L.PROFILE_NAME = "Profile name"
L.PROFILE_NEW_TITLE = "New profile (default settings)"
L.PROFILE_COPY_TITLE = "Copy \"%s\" to a new profile" -- %s: profile name
L.PROFILE_COPY_NAME = "%s copy"                  -- %s: profile name
L.PROFILE_RENAME_TITLE = "Rename \"%s\""         -- %s: profile name
L.PROFILE_DELETE_TITLE = "Delete profile"
L.PROFILE_DELETE_CONFIRM = "Delete the profile \"%s\"? Every character using it will use Default instead." -- %s: profile name
L.PROFILE_RESET_TITLE = "Reset profile"
L.PROFILE_RESET_CONFIRM = "Put every setting in \"%s\" back to its default? Every character using it is affected." -- %s: profile name
L.PROFILE_EXPORT_TITLE = "Export \"%s\""         -- %s: profile name
L.PROFILE_EXPORT_HINT = "Copy this text (Ctrl+C) and share it. Importing it recreates this profile, positions included."
L.PROFILE_IMPORT_TITLE = "Import a profile"
L.PROFILE_IMPORT_HINT = "Paste a profile string (Ctrl+V). It's added as a new profile and used straight away."

L.TALENT_SETS = "Talent sets"
L.CURRENT_SET = "Current set: %s"              -- %s: SET_PRIMARY or SET_SECONDARY
L.SET_PRIMARY = "Primary"
L.SET_SECONDARY = "Secondary"
L.PER_SPEC = "Use different profiles for primary and secondary talents"
L.SPEC_PRIMARY = "primary talents"
L.SPEC_SECONDARY = "secondary talents"
L.PER_SPEC_HINT = "|cffffaa33Experimental:|r swapping talents switches to that set's profile. With this on, the profile\n" ..
    "chosen at the top is the one for the talent set you're on."
L.SPEC_SWITCHED = "now using the \"%s\" profile for your %s" -- %s: profile name, then SPEC_PRIMARY or SPEC_SECONDARY

-- Profiles: names and the reasons an action is refused
L.PROFILE_SECONDARY_TALENTS = "Secondary talents" -- the profile made from old secondary-talent settings
L.PROFILE_IMPORTED = "Imported"                   -- name for an import with no name
L.PROFILE_NAME_EMPTY = "Enter a name."
L.PROFILE_NAME_LONG = "Names can be at most %d letters." -- %d: the limit
L.PROFILE_NAME_TAKEN = "There's already a profile called \"%s\"." -- %s: the existing name
L.PROFILE_MISSING = "That profile doesn't exist any more."
L.PROFILE_DEFAULT_FIXED = "The Default profile can't be renamed or deleted."
L.EXPORT_FAILED = "This profile couldn't be exported."
L.IMPORT_EMPTY = "Paste an Overpower Alert profile string first."
L.IMPORT_TOO_LONG = "That text is too long to be an Overpower Alert profile."
L.IMPORT_NOT_PROFILE = "That isn't an Overpower Alert profile string."
L.IMPORT_NEWER = "That profile was exported by a newer version of Overpower Alert. Update the addon to import it."
L.IMPORT_DAMAGED = "That profile string is damaged or incomplete. Copy it again in full."

--------------------------------------------------------------------------------
-- On screen while unlocked
--------------------------------------------------------------------------------

L.MOVE_TEXT_HINT = "%s text: drag to move, right-click to lock" -- %s: ability name
-- A second line under an icon being moved that also uses the nameplate: short
-- while arranging, when icons sit side by side.
L.MOVE_FALLBACK_NOTE = "Goes on the nameplate first. This spot is for when there isn't one."
L.MOVE_FALLBACK_NOTE_SHORT = "if no plate"
L.MOVE_BOTH_NOTE = "Also shows on the nameplate. This moves only the icon here."
L.MOVE_BOTH_NOTE_SHORT = "+ nameplate"
L.MOVE_PLATE_NOTE = "Set to show only on the nameplate, so this spot isn't used."
L.MOVE_GROUP_NOTE = "Icons that use a nameplate can show there instead of, or as well as, in this group."
L.GROUP_NOTHING = "The icon group is empty: no alert that's on shows its icon there."
-- Under a previewed icon that only shows on a nameplate, when there isn't one.
L.PREVIEW_NO_PLATE = "Only for the preview: no enemy nameplate to show it on"
L.MOVE_GROUP_HINT = "Icons: drag to move, right-click to lock"
L.MOVE_ICON_HINT = "%s icon: drag to move, right-click to lock" -- %s: ability name

--------------------------------------------------------------------------------
-- Chat messages
--------------------------------------------------------------------------------

L.UNKNOWN_ABILITY = "unknown ability \"%s\" (use overpower, revenge, victoryrush or execute)" -- %s: what was typed
L.EXTRAS_COMBAT_LOCKED = "the Weapon Enhancement icon can't be moved or previewed in combat"
L.EXTRAS_GROUP_COMBAT_LOCKED = "the grouped reminder icons can't be moved in combat"
L.ALERT_ENABLED = "%s alert enabled"           -- %s: ability name
L.ALERT_DISABLED = "%s alert disabled"         -- %s: ability name
