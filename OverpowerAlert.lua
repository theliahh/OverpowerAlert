local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua

-- Reactive abilities we alert on. Each has its own settings table in
-- OverpowerAlertDB[key]. Spell IDs are listed highest rank first; the highest
-- known rank is watched.
ns.ABILITIES = {
    {
        key = "overpower", name = L.OVERPOWER,
        ids = { 11585, 11584, 7887, 7384 },
        text = L.OVERPOWER_ALERT_TEXT, color = { 1, 0.4, 0.1 },
        icon = "Interface\\Icons\\Ability_MeleeDamage",
        description = L.OVERPOWER_DESCRIPTION,
        defaults = {
            sound = "NONE",
            -- Berserker too: it's no use there, but the alert says to swap
            -- to Battle Stance while the opening lasts.
            stances = { battle = true, defensive = false, berserker = true },
            -- On the mob that dodged, since Overpower only works on that one.
            iconOnNameplate = true,
            textY = 180, iconX = 0, iconY = 100,
        },
    },
    {
        key = "revenge", name = L.REVENGE,
        ids = { 25288, 11601, 11600, 7379, 6574, 6572 },
        text = L.REVENGE_ALERT_TEXT, color = { 1, 0.82, 0 },
        icon = "Interface\\Icons\\Ability_Warrior_Revenge",
        description = L.REVENGE_DESCRIPTION,
        -- The only stance it can be cast in. There, it stopping being usable
        -- means the opening is over.
        castIn = { defensive = true },
        defaults = {
            -- None: its old default (Sword Shing) never played on Forever, so
            -- players are used to it being silent.
            sound = "NONE",
            stances = { battle = false, defensive = true, berserker = false },
            textY = 240, iconX = 80, iconY = 100,
        },
    },
    {
        key = "victoryrush", name = L.VICTORY_RUSH,
        ids = { 402927, 34428 }, -- Forever (rune version), then other game versions
        duration = 20, -- after a kill, rather than the usual 5
        text = L.VICTORY_RUSH_ALERT_TEXT, color = { 0.3, 1, 0.3 },
        icon = 132342, -- Ability_Warrior_Devastate
        description = L.VICTORY_RUSH_DESCRIPTION,
        defaults = {
            -- Just the icon: no sound or text unless the player turns them on.
            sound = "NONE",
            -- Castable in any stance (confirmed in game); the ticks are there so
            -- players can limit the alert to the stances they want.
            stances = { battle = true, defensive = true, berserker = true },
            textY = 300, iconX = 160, iconY = 100,
        },
    },
    {
        key = "execute", name = L.EXECUTE,
        ids = { 20662, 20661, 20660, 20658, 5308 },
        -- Up for as long as the target is below 20% health, not for a set
        -- time: no countdown, and casting it doesn't end it.
        untimed = true,
        castIn = { battle = true, berserker = true },
        text = L.EXECUTE_ALERT_TEXT, color = { 1, 0.15, 0.15 },
        icon = "Interface\\Icons\\INV_Sword_48",
        description = L.EXECUTE_DESCRIPTION,
        defaults = {
            -- Off until the player turns it on, and then just the icon.
            enabled = false,
            sound = "NONE",
            stances = { battle = true, defensive = false, berserker = true },
            textY = 360, iconX = 240, iconY = 100,
        },
    },
}
ns.ABILITY_BY_KEY = {}
for _, ability in ipairs(ns.ABILITIES) do ns.ABILITY_BY_KEY[ability.key] = ability end

-- Warrior stances, in stance bar order. Each ability alerts only in the
-- stances ticked in its settings (cfg.stances[key]).
ns.STANCES = {
    { key = "battle",    name = L.BATTLE_STANCE,    spellID = 2457 },
    { key = "defensive", name = L.DEFENSIVE_STANCE, spellID = 71 },
    { key = "berserker", name = L.BERSERKER_STANCE, spellID = 2458 },
}

-- The blue an icon turns while short on rage, as action buttons do. Also the
-- default colour for the rage threshold's tint. Read, never handed out:
-- each ability gets its own copy.
ns.NO_RAGE_TINT = { 0.5, 0.5, 1 }

local RAGE_LOOKS = { tint = true, fade = true }

local function Defaults(ability)
    local stances = {}
    for k, v in pairs(ability.defaults.stances) do stances[k] = v end
    return {
        enabled = ability.defaults.enabled ~= false,
        sound = ability.defaults.sound,
        customSound = "",
        channel = "Master",
        stances = stances,
        showText = false,          -- off until the player turns it on
        customText = "",           -- shown instead of the ability's text; empty = the default
        textSize = 36,
        textPos = nil, -- { point, relPoint, x, y }; nil = default spot
        showIcon = true,
        iconSize = 64,
        iconGlow = "proc",
        iconPos = nil,
        iconOnNameplate = ability.defaults.iconOnNameplate == true, -- anchor the icon to the target's nameplate
        nameplateSide = "TOP",     -- TOP, BOTTOM, LEFT or RIGHT of the nameplate
        nameplateX = 0,            -- offset from that side of the nameplate, in pixels
        nameplateY = 8,
        nameplateFallback = true,  -- no nameplate: show at iconPos instead of hiding
        nameplateBoth = false,     -- on the nameplate and at its normal position (or in the group) at once
        showCountdown = false,
        countdownSpot = "CENTER",  -- where the number is on the icon: one of ns.COUNTDOWN_SPOTS
        countdownAutoSize = true,  -- sized to the icon; off: countdownSize
        countdownSize = 25,
        barGlow = false,           -- glow the ability's action bar buttons
        barGlowStyle = "proc",
        showOnCooldown = false,    -- alert even while the ability is on cooldown
        -- Overpower only, read through ns.TargetOnly: whether to alert only
        -- while the mob that dodged is the target. Off by default with the
        -- icon on the nameplate, on without it; these are the player's choice
        -- against that default.
        targetOnly = false,        -- only the target, on the nameplate too
        anyMob = false,            -- any mob, off the nameplate too
        tintNoRage = false,        -- tint the icon blue while short on rage
        rageEnabled = false,       -- change the icon's look below rageThreshold
        rageThreshold = 30,        -- 1 to 100 rage
        rageLook = "tint",         -- "tint" (rageColor) or "fade" (see-through)
        rageColor = { r = ns.NO_RAGE_TINT[1], g = ns.NO_RAGE_TINT[2], b = ns.NO_RAGE_TINT[3] },
    }
end

-- The icon size slider's range, in pixels.
ns.ICON_SIZE_MIN, ns.ICON_SIZE_MAX = 10, 200

-- The countdown size slider's range.
ns.COUNTDOWN_SIZE_MIN, ns.COUNTDOWN_SIZE_MAX = 8, 100

ns.CUSTOM_TEXT_MAX = 40 -- letters

-- The on-screen text for an ability: the player's own, or its default
-- ("OVERPOWER!") when theirs is empty or only spaces.
function ns.AlertText(abilityKey)
    local custom = ns.Config(abilityKey).customText
    if type(custom) == "string" then
        custom = custom:match("^%s*(.-)%s*$")
        if custom ~= "" then return custom end
    end
    return ns.ABILITY_BY_KEY[abilityKey].text
end

local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
ns.LSM = LSM

-- Which way grouped icons grow from the group's spot: the step along x and y
-- for each next icon. Centered ones spread out both ways from the spot.
ns.GROUP_GROW = {
    RIGHT   = { 1, 0 },
    LEFT    = { -1, 0 },
    UP      = { 0, 1 },
    DOWN    = { 0, -1 },
    HCENTER = { 1, 0, centered = true },
    VCENTER = { 0, -1, centered = true },
}

-- The font for the alert text and the countdown numbers: the game's standard
-- font ("DEFAULT"), or one registered with LibSharedMedia, saved by name. A
-- font whose addon is gone falls back to the standard one.
local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

function ns.GetFontPath()
    local ok, general = pcall(ns.General) -- nil before the settings load
    local name = ok and general and general.font
    if LSM and type(name) == "string" and name ~= "DEFAULT" then
        local ok, path = pcall(LSM.Fetch, LSM, "font", name, true)
        if ok and type(path) == "string" then return path end
    end
    return DEFAULT_FONT
end

-- Sets the chosen font on a font string, or the standard one if it won't load.
function ns.SetFont(fontString, size, flags)
    local ok, set = pcall(fontString.SetFont, fontString, ns.GetFontPath(), size, flags)
    if not ok or set == false or not fontString:GetFont() then
        fontString:SetFont(DEFAULT_FONT, size, flags)
    end
end

-- Every font registered with LibSharedMedia, sorted by name.
function ns.GetSharedMediaFonts()
    local list = {}
    if not LSM then return list end
    for _, name in ipairs(LSM:List("font")) do list[#list + 1] = name end
    return list
end

-- The sound alert list from Blizzard's Cooldown Manager
-- (Blizzard_CooldownViewer/CooldownViewerSoundAlertData.lua), in the same
-- categories and order. Entries are { soundKitID, name }. Its "Short"
-- category is left out: none of those sounds play on Forever, not even in
-- Blizzard's own menu. A saved pick from it falls back to the default.
ns.CDM_SOUNDS = {
    { "Animals", {
        { 316401, "Cat" },
        { 316406, "Chicken" },
        { 316407, "Cow" },
        { 316409, "Gnoll" },
        { 316715, "Goat" },
        { 316411, "Lion" },
        { 316412, "Panther" },
        { 316413, "Rattlesnake" },
        { 316414, "Sheep" },
        { 316415, "Wolf" },
    } },
    { "Devices", {
        { 316442, "Boat Horn" },
        { 316436, "Air Horn" },
        { 316713, "Bike Horn" },
        { 316446, "Cash Register" },
        { 316717, "Jackpot Bell" },
        { 316718, "Jackpot Coins" },
        { 316719, "Jackpot Fail" },
        { 316433, "Rotary Phone Dial" },
        { 316492, "Rotary Phone Ring" },
        { 316425, "Stove Pipe" },
        { 316430, "Trashcan Lid" },
    } },
    { "Impacts", {
        { 316528, "Anvil Strike" },
        { 316419, "Bubble Smash" },
        { 316531, "Low Thud" },
        { 316532, "Metal Clanks" },
        { 316486, "Metal Rattle" },
        { 316484, "Metal Scrape" },
        { 316536, "Metal Warble" },
        { 316434, "Pop Click" },
        { 316453, "Strange Clang" },
        { 316535, "Sword Scrape" },
    } },
    { "Instruments", {
        { 316493, "Bell Ring" },
        { 316712, "Bell Trill" },
        { 316722, "Brass" },
        { 316447, "Chime Ascending" },
        { 316477, "Guitar Chug" },
        { 316482, "Guitar Pinch" },
        { 316509, "Pitch Pipe Distressed" },
        { 316501, "Pitch Pipe Note" },
        { 316540, "Synth Big" },
        { 316476, "Synth Buzz" },
        { 316460, "Synth High" },
        { 316723, "Warhorn" },
    } },
    { "Warcraft II", {
        { 316731, "Abstract Whoosh" },
        { 316733, "Choir" },
        { 316735, "Construction" },
        { 316736, "Magic Chimes" },
        { 316745, "Pig Squeal" },
        { 316738, "Saws" },
        { 316746, "Seal" },
        { 316748, "Slow" },
        { 316749, "Smith" },
        { 316739, "Synth Stinger" },
        { 316740, "Trumpet Rally" },
        { 316737, "Zippy Magic" },
    } },
    { "Warcraft III", {
        { 316773, "Bell" },
        { 316774, "Crunchy Bell" },
        { 316768, "Drum Splash" },
        { 316775, "Error" },
        { 316769, "Fanfare" },
        { 316776, "Gate Open" },
        { 316770, "Gold" },
        { 316778, "Magic Shimmer" },
        { 316771, "Ringout" },
        { 316765, "Rooster" },
        { 316779, "Shimmer Bell" },
        { 316766, "Wolf Howl" },
    } },
}

-- Sound keys:
--   "cdm:<soundKitID>"  Cooldown Manager sound
--   "sm:<name>"         LibSharedMedia sound (BigWigs, SharedMedia packs, etc.)
--   "CUSTOM"            user-entered path or FileDataID
--   "NONE"              no sound
local cdmLabels = {}
for _, category in ipairs(ns.CDM_SOUNDS) do
    for _, s in ipairs(category[2]) do
        cdmLabels["cdm:" .. s[1]] = s[2]
    end
end

function ns.IsValidSoundKey(key)
    return type(key) == "string"
        and (cdmLabels[key] ~= nil or key:find("^sm:") ~= nil or key == "CUSTOM" or key == "NONE")
end

-- Every sound registered with LibSharedMedia, sorted, excluding "None".
-- Rebuilt each time the menu opens, since other addons may register late.
function ns.GetSharedMediaSounds()
    local list = {}
    if not LSM then return list end
    for _, name in ipairs(LSM:List("sound")) do
        if name ~= "None" then
            list[#list + 1] = { key = "sm:" .. name, label = name }
        end
    end
    return list
end

function ns.GetSoundLabel(key)
    if key == "CUSTOM" then return L.SOUND_CUSTOM end
    if key == "NONE" then return L.SOUND_NONE end
    local smName = key and key:match("^sm:(.+)")
    if smName then return smName end
    return cdmLabels[key] or key or "?"
end

-- A sound plays to its end on its own, so a long one (a song picked as a
-- custom sound) would outlast its alert. Each ability keeps the handle of its
-- alert's sound and stops it once the alert ends, but never before it has
-- played SOUND_MIN_PLAY seconds: a quick cast still lets a short warning like
-- the Warhorn finish. Previews share one slot: each replaces the last and
-- plays out.
local SOUND_FADE_MS = 250
local SOUND_MIN_PLAY = 2
local alertSounds = {} -- [abilityKey] = { handle, startedAt } of its alert's sound
local endingSounds = {} -- [abilityKey] = a sound whose alert ended, stopping once it has played SOUND_MIN_PLAY
local previewSound -- handle of the last preview
local soundWatcher -- ticker running while any alert sound is held

local function StopHandle(handle)
    if handle and StopSound then StopSound(handle, SOUND_FADE_MS) end
end

-- Plays a sound setting. Returns the sound's handle, if the game gives one.
local function PlayKey(key, cfg, channel)
    local kitID = tonumber(key:match("^cdm:(%d+)$"))
    local smName = key:match("^sm:(.+)")
    if kitID then
        local _, handle = PlaySound(kitID, channel, true)
        return handle
    elseif smName then
        local value = LSM and LSM:Fetch("sound", smName, true)
        -- LSM sounds are a file path/FileDataID, or occasionally a SoundKit ID.
        if type(value) == "string" then
            local _, handle = PlaySoundFile(value, channel)
            return handle
        elseif type(value) == "number" and value > 1 then
            local willPlay, handle = PlaySoundFile(value, channel)
            if not willPlay then willPlay, handle = PlaySound(value, channel, true) end
            return handle
        end
    elseif key == "CUSTOM" then
        local custom = strtrim(cfg.customSound or "")
        if custom ~= "" then
            local _, handle = PlaySoundFile(tonumber(custom) or custom, channel)
            return handle
        end
    end
end

-- The ability's alert ended: stop its sound, if one is still held, once it
-- has played SOUND_MIN_PLAY seconds.
function ns.StopAlertSound(abilityKey)
    local sound = alertSounds[abilityKey]
    if not sound then return end
    alertSounds[abilityKey] = nil
    local wait = sound.startedAt + SOUND_MIN_PLAY - GetTime()
    if wait <= 0 then
        StopHandle(sound.handle)
        return
    end
    endingSounds[abilityKey] = sound
    C_Timer.After(wait, function()
        -- Unless a new alert already stopped it.
        if endingSounds[abilityKey] == sound then
            endingSounds[abilityKey] = nil
            StopHandle(sound.handle)
        end
    end)
end

-- A new alert for the ability: whatever its last one still plays stops now,
-- so two never play at once.
local function StopAlertSoundNow(abilityKey)
    for _, sounds in ipairs({ alertSounds, endingSounds }) do
        local sound = sounds[abilityKey]
        if sound then StopHandle(sound.handle) end
        sounds[abilityKey] = nil
    end
end

-- The alert ends when the ability's opening is no longer up (ns.IsActive,
-- which also keeps the text and icon up): it ran out, or "only in combat"
-- hid it. Checked on a timer that runs only while a sound is held.
local function WatchSounds()
    if soundWatcher then return end
    soundWatcher = C_Timer.NewTicker(0.1, function()
        for key in pairs(alertSounds) do
            if not ns.IsActive(key) then ns.StopAlertSound(key) end
        end
        if not next(alertSounds) then
            soundWatcher:Cancel()
            soundWatcher = nil
        end
    end)
end

-- Plays an ability's alert sound, or `key` instead when given (menu
-- previews). `isAlert` is set for a real alert, which stops when the alert
-- ends; anything else is a preview.
function ns.PlayAlertSound(abilityKey, key, isAlert)
    local cfg = ns.Config(abilityKey)
    key = key or cfg.sound
    -- Never two at once: stop what this one replaces first.
    if isAlert then
        StopAlertSoundNow(abilityKey)
    else
        StopHandle(previewSound)
        previewSound = nil
    end
    local handle = PlayKey(key, cfg, cfg.channel or "Master")
    if not handle then return end
    if isAlert then
        alertSounds[abilityKey] = { handle = handle, startedAt = GetTime() }
        WatchSounds()
    else
        previewSound = handle
    end
end

-- Sound, text and icon, as configured. Always plays (used by alerts and /opa
-- test). `isAlert` is set for a real alert (see ns.PlayAlertSound); anything
-- else is a preview, shown over the options window.
function ns.PreviewAlert(abilityKey, isAlert)
    local cfg = ns.Config(abilityKey)
    ns.PlayAlertSound(abilityKey, nil, isAlert)
    if cfg.showText and ns.ShowText then ns.ShowText(abilityKey, not isAlert) end
    if cfg.showIcon and ns.ShowIcon then ns.ShowIcon(abilityKey, not isAlert) end
end

--------------------------------------------------------------------------------
-- Saved variables and profiles
--
-- OverpowerAlertDB is account-wide:
--   profiles[name]          every setting: `general` plus one table per ability
--   chars["Name - Realm"]   { profile, perSpec, specProfile = { [1], [2] } }:
--                           the profile each character uses, or with perSpec
--                           on, the one each talent set uses. Keyed by the
--                           name alone where the game has no realm (Forever).
--                           `shout` holds its Battle Shout duration (Extras.lua)
--   legacyPerSpec           the old talent-set option's mapping, handed to each
--                           character on its first load after the upgrade
--   dbVersion               2 once upgraded
-- ns.Config and ns.General read the active profile. "Default" always exists.
--
-- Before profiles (dbVersion missing) the settings were at the top level:
-- one table per ability plus `general`, and with the old talent-set option
-- on (perSpec) the other set's copy in specProfiles[n]. The upgrade copies
-- them into profiles and leaves the old tables as they were, so going back
-- to an older version still finds them. Up to 1.1.x the top level held
-- Overpower's settings directly.
--------------------------------------------------------------------------------

local DB_VERSION = 2
local DEFAULT_PROFILE = "Default"
local PROFILE_NAME_MAX = 32

ns.DEFAULT_PROFILE = DEFAULT_PROFILE
ns.PROFILE_NAME_MAX = PROFILE_NAME_MAX

local LEGACY_KEYS = {
    "enabled", "sound", "customSound", "channel", "anyStance", "throttle",
    "showText", "textSize", "textPos", "showIcon", "iconSize", "iconGlow", "iconPos",
}

-- The General tab's settings and their defaults (positions aside).
local GENERAL_DEFAULTS = {
    font = "DEFAULT",
    iconLayout = "separate", -- or "group": side by side, growing from one spot
    groupGrow = "RIGHT",
    groupSpacing = 6,
    combatOnly = false, -- alerts only in combat; they hide when it ends
}

-- The reminders' own icon layout, kept apart from the proc icons' group
-- (position "groupPos" aside).
local EXTRAS_DEFAULTS = {
    iconLayout = "separate", -- or "group": side by side, growing from one spot
    groupGrow = "RIGHT",
    groupSpacing = 6,
    hideRested = false, -- every reminder hides in a rested area (inn, city)
    hideOutsideInstances = false, -- every reminder hides outside dungeons, raids, battlegrounds, arenas
}

-- The reminders and their defaults (positions aside). Both start
-- off, so players who update don't see new icons appear.
local BATTLE_SHOUT_DEFAULTS = {
    enabled = false,
    iconSize = 48,
    glow = "proc",       -- one of ns.GLOW_STYLES
    hideActive = false,  -- hidden while the buff has more than 30 seconds left
    countdownSpot = "CENTER", -- as for the abilities
    countdownAutoSize = true,
    countdownSize = 19,
}
local WEAPON_ENHANCEMENT_DEFAULTS = {
    enabled = false,
    iconSize = 48,
}

local CHANNELS = { Master = true, SFX = true, Dialog = true, Ambience = true, Music = true }

-- Every top-level key of a profile.
local PROFILE_KEYS = { "general", "extras", "battleShout", "weaponEnhancement" }
for _, ability in ipairs(ns.ABILITIES) do PROFILE_KEYS[#PROFILE_KEYS + 1] = ability.key end

local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local copy = {}
    for k, v in pairs(t) do copy[k] = DeepCopy(v) end
    return copy
end

-- A finite number within lo..hi, or `default`.
local function Clamp(v, lo, hi, default)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return default end
    return math.max(lo, math.min(hi, v))
end

local function NormalizeGeneral(general)
    if type(general) ~= "table" then general = {} end
    if type(general.font) ~= "string" then general.font = GENERAL_DEFAULTS.font end
    if general.iconLayout ~= "group" then general.iconLayout = "separate" end
    if not ns.GROUP_GROW[general.groupGrow] then general.groupGrow = GENERAL_DEFAULTS.groupGrow end
    general.groupSpacing = Clamp(general.groupSpacing, -500, 500, GENERAL_DEFAULTS.groupSpacing)
    general.combatOnly = general.combatOnly == true
    return general
end

local function NormalizeExtras(extras)
    if type(extras) ~= "table" then extras = {} end
    if extras.iconLayout ~= "group" then extras.iconLayout = "separate" end
    if not ns.GROUP_GROW[extras.groupGrow] then extras.groupGrow = EXTRAS_DEFAULTS.groupGrow end
    extras.groupSpacing = Clamp(extras.groupSpacing, -500, 500, EXTRAS_DEFAULTS.groupSpacing)
    extras.hideRested = extras.hideRested == true
    extras.hideOutsideInstances = extras.hideOutsideInstances == true
    return extras
end

-- Whether `value` is one of `list`'s ({ value, label } entries).
local function IsOption(list, value)
    for _, option in ipairs(list) do
        if option.value == value then return true end
    end
    return false
end

-- The countdown's spot and size, on an ability's icon or Battle Shout's.
-- Settings load after every file, so Display.lua's ns.COUNTDOWN_SPOTS is there.
local function NormalizeCountdown(cfg, defaults)
    if not IsOption(ns.COUNTDOWN_SPOTS, cfg.countdownSpot) then cfg.countdownSpot = defaults.countdownSpot end
    if type(cfg.countdownAutoSize) ~= "boolean" then cfg.countdownAutoSize = defaults.countdownAutoSize end
    cfg.countdownSize = math.floor(Clamp(cfg.countdownSize, ns.COUNTDOWN_SIZE_MIN, ns.COUNTDOWN_SIZE_MAX,
        defaults.countdownSize) + 0.5)
end

-- Shared by both Extras reminders: on/off and a whole-pixel icon size.
local function NormalizeReminder(cfg, defaults)
    if type(cfg) ~= "table" then cfg = {} end
    cfg.enabled = cfg.enabled == true
    cfg.iconSize = math.floor(Clamp(cfg.iconSize, ns.ICON_SIZE_MIN, ns.ICON_SIZE_MAX, defaults.iconSize) + 0.5)
    return cfg
end

local function NormalizeBattleShout(cfg)
    cfg = NormalizeReminder(cfg, BATTLE_SHOUT_DEFAULTS)
    cfg.hideActive = cfg.hideActive == true
    if not IsOption(ns.GLOW_STYLES, cfg.glow) then cfg.glow = BATTLE_SHOUT_DEFAULTS.glow end
    NormalizeCountdown(cfg, BATTLE_SHOUT_DEFAULTS)
    return cfg
end

local function NormalizeAbility(ability, cfg)
    if type(cfg) ~= "table" then cfg = {} end
    -- Before per-stance settings there was one "any stance" checkbox; ticked
    -- meant every stance.
    if cfg.stances == nil and cfg.anyStance then
        cfg.stances = { battle = true, defensive = true, berserker = true }
    end
    cfg.anyStance = nil
    -- The nameplate icon used to have a single gap away from its side.
    if cfg.nameplateGap ~= nil and cfg.nameplateX == nil then
        local gap = tonumber(cfg.nameplateGap) or 0
        local side = cfg.nameplateSide
        cfg.nameplateX = side == "LEFT" and -gap or side == "RIGHT" and gap or 0
        cfg.nameplateY = side == "BOTTOM" and -gap or (side == "LEFT" or side == "RIGHT") and 0 or gap
    end
    cfg.nameplateGap = nil
    -- The rage threshold used to be off at 0 and on at anything higher.
    if type(cfg.rageEnabled) ~= "boolean" then
        cfg.rageEnabled = (tonumber(cfg.rageThreshold) or 0) > 0
    end
    local defaults = Defaults(ability)
    for k, v in pairs(defaults) do
        if cfg[k] == nil then cfg[k] = v end
    end
    if type(cfg.stances) ~= "table" then cfg.stances = {} end
    for _, stance in ipairs(ns.STANCES) do
        if type(cfg.stances[stance.key]) ~= "boolean" then
            cfg.stances[stance.key] = defaults.stances[stance.key]
        end
    end
    -- Older versions offered a different built-in list (SOUNDKIT names); move
    -- those selections to the default.
    if not ns.IsValidSoundKey(cfg.sound) then cfg.sound = ability.defaults.sound end
    if not CHANNELS[cfg.channel] then cfg.channel = defaults.channel end
    -- A whole number of pixels within the slider's range.
    cfg.iconSize = math.floor(Clamp(cfg.iconSize, ns.ICON_SIZE_MIN, ns.ICON_SIZE_MAX, defaults.iconSize) + 0.5)
    cfg.textSize = Clamp(cfg.textSize, 8, 128, defaults.textSize)
    NormalizeCountdown(cfg, defaults)
    cfg.nameplateX = Clamp(cfg.nameplateX, -500, 500, defaults.nameplateX)
    cfg.nameplateY = Clamp(cfg.nameplateY, -500, 500, defaults.nameplateY)
    if type(cfg.customText) ~= "string" then cfg.customText = "" end
    cfg.customText = cfg.customText:sub(1, ns.CUSTOM_TEXT_MAX)
    -- Rage threshold: whole rage points from 1 up (below that, the default);
    -- a known look; a colour of three numbers from 0 to 1.
    local threshold = math.floor(Clamp(cfg.rageThreshold, -math.huge, 100, defaults.rageThreshold) + 0.5)
    cfg.rageThreshold = threshold >= 1 and threshold or defaults.rageThreshold
    if not RAGE_LOOKS[cfg.rageLook] then cfg.rageLook = defaults.rageLook end
    local color = cfg.rageColor
    if type(color) ~= "table" or type(color.r) ~= "number" or type(color.g) ~= "number"
        or type(color.b) ~= "number" then
        color = defaults.rageColor
    end
    cfg.rageColor = {
        r = Clamp(color.r, 0, 1, defaults.rageColor.r),
        g = Clamp(color.g, 0, 1, defaults.rageColor.g),
        b = Clamp(color.b, 0, 1, defaults.rageColor.b),
    }
    return cfg
end

-- Fills in and checks every setting of a profile, in place.
local function NormalizeProfile(profile)
    if type(profile) ~= "table" then profile = {} end
    profile.general = NormalizeGeneral(profile.general)
    profile.extras = NormalizeExtras(profile.extras)
    profile.battleShout = NormalizeBattleShout(profile.battleShout)
    profile.weaponEnhancement = NormalizeReminder(profile.weaponEnhancement, WEAPON_ENHANCEMENT_DEFAULTS)
    for _, ability in ipairs(ns.ABILITIES) do
        profile[ability.key] = NormalizeAbility(ability, profile[ability.key])
    end
    return profile
end

-- A profile made from a table holding the profile keys (a deep copy).
local function ProfileFrom(t)
    local profile = {}
    for _, k in ipairs(PROFILE_KEYS) do profile[k] = DeepCopy(t[k]) end
    return profile
end

-- One-time move from the old top-level layout into profiles.
local function Upgrade(db)
    if type(db.dbVersion) == "number" and db.dbVersion >= DB_VERSION then return end
    if not db.overpower and db.sound ~= nil then
        local old = {}
        for _, k in ipairs(LEGACY_KEYS) do
            old[k] = db[k]
            db[k] = nil
        end
        db.overpower = old
    end
    if type(db.profiles) ~= "table" then db.profiles = {} end
    -- The live top-level settings belong to the talent set in activeSpec. A
    -- stored other set only counts if the option was on: turning it off left
    -- the old copy behind.
    local live = ProfileFrom(db)
    local stored
    if db.perSpec == true and type(db.specProfiles) == "table" then
        local other = db.activeSpec == 2 and 1 or 2
        if type(db.specProfiles[other]) == "table" then
            stored = ProfileFrom(db.specProfiles[other])
            -- The font was shared by both sets, but the stored copy kept the
            -- font from its last swap; give it the one in use.
            local font = type(live.general) == "table" and live.general.font or nil
            if type(stored.general) ~= "table" then stored.general = {} end
            stored.general.font = font
        end
    end
    if stored then
        local secondary = L.PROFILE_SECONDARY_TALENTS
        if db.activeSpec == 2 then
            db.profiles[DEFAULT_PROFILE], db.profiles[secondary] = stored, live
        else
            db.profiles[DEFAULT_PROFILE], db.profiles[secondary] = live, stored
        end
        db.legacyPerSpec = { primary = DEFAULT_PROFILE, secondary = secondary }
    else
        db.profiles[DEFAULT_PROFILE] = live
        if db.perSpec == true then
            db.legacyPerSpec = { primary = DEFAULT_PROFILE, secondary = DEFAULT_PROFILE }
        end
    end
    db.dbVersion = DB_VERSION
end

local db                 -- OverpowerAlertDB as loaded
local active, activeName -- the profile in use, and its name
local charEntry          -- this character's entry in db.chars
local unsavedEntry       -- stands in until the character's name is known

-- "Name - Realm", just the name on a client without realms (WoW Forever,
-- where names are unique across the region), or nil while the game doesn't
-- know the character yet.
local function CharKey()
    local name = UnitName("player")
    local realm = GetRealmName and GetRealmName()
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
    if type(realm) ~= "string" or realm == "" then return name end
    return name .. " - " .. realm
end

local function ProfileExists(name)
    return type(name) == "string" and type(db.profiles[name]) == "table"
end

local function FixEntry(entry)
    if not ProfileExists(entry.profile) then entry.profile = DEFAULT_PROFILE end
    entry.perSpec = entry.perSpec == true
    if type(entry.specProfile) ~= "table" then entry.specProfile = {} end
    for group = 1, 2 do
        if not ProfileExists(entry.specProfile[group]) then entry.specProfile[group] = entry.profile end
    end
    return entry
end

local function NewEntry()
    local legacy = db.legacyPerSpec
    if type(legacy) == "table" then
        return { profile = legacy.primary, perSpec = true, specProfile = { legacy.primary, legacy.secondary } }
    end
    return { profile = DEFAULT_PROFILE, perSpec = false, specProfile = { DEFAULT_PROFILE, DEFAULT_PROFILE } }
end

local function Entry()
    if charEntry then return charEntry end
    local key = CharKey()
    if not key then
        unsavedEntry = unsavedEntry or FixEntry(NewEntry())
        return unsavedEntry
    end
    if type(db.chars[key]) ~= "table" then db.chars[key] = unsavedEntry or NewEntry() end
    unsavedEntry = nil
    charEntry = FixEntry(db.chars[key])
    return charEntry
end

-- This character's saved entry, for what belongs to no profile.
function ns.CharData()
    return Entry()
end

-- The profile this character should be using now.
local function ResolveName()
    local entry = FixEntry(Entry())
    if entry.perSpec then
        return entry.specProfile[ns.ActiveSpecGroup() or 1]
    end
    return entry.profile
end

local function LoadSettings()
    db = OverpowerAlertDB
    if type(db) ~= "table" then db = {} end
    OverpowerAlertDB = db
    Upgrade(db)
    for name, profile in pairs(db.profiles) do
        if type(name) ~= "string" or type(profile) ~= "table" then
            db.profiles[name] = nil
        else
            NormalizeProfile(profile)
        end
    end
    if type(db.profiles[DEFAULT_PROFILE]) ~= "table" then db.profiles[DEFAULT_PROFILE] = NormalizeProfile({}) end
    if type(db.chars) ~= "table" then db.chars = {} end
    activeName = ResolveName()
    active = db.profiles[activeName]
end

-- Settings for one ability, from the active profile.
function ns.Config(abilityKey)
    return active[abilityKey]
end

-- The settings that make up each part of an ability's look, by its card in
-- the options. What belongs to one ability isn't here: its stances and sound,
-- where its text and icon go, and the player's own text.
local LOOK_PARTS = {
    icon = { "iconSize", "iconGlow", "tintNoRage", "rageEnabled", "rageThreshold", "rageLook", "rageColor" },
    text = { "showText", "textSize" },
    bars = { "barGlow", "barGlowStyle" },
    countdown = { "showCountdown", "countdownSpot", "countdownAutoSize", "countdownSize" },
}

-- The abilities `part` of this one's look can be copied to: every other one,
-- apart from Execute for the countdown, which it doesn't have. Nil for a card
-- that isn't part of the look.
function ns.CopyLookTargets(abilityKey, part)
    if not LOOK_PARTS[part] then return nil end
    local targets = {}
    for _, ability in ipairs(ns.ABILITIES) do
        if ability.key ~= abilityKey and not (part == "countdown" and ability.untimed) then
            targets[#targets + 1] = ability
        end
    end
    return targets
end

-- Copies `part` of the ability's look to the others, over their own.
function ns.CopyLook(abilityKey, part)
    local from = active[abilityKey]
    for _, ability in ipairs(ns.CopyLookTargets(abilityKey, part) or {}) do
        local cfg = active[ability.key]
        for _, k in ipairs(LOOK_PARTS[part]) do
            cfg[k] = DeepCopy(from[k]) -- a colour of its own, not a shared one
        end
        ns.ApplyTextStyle(ability.key)
        ns.ApplyIconStyle(ability.key)
    end
end

-- Whether the ability's icon goes on a nameplate, marking the mob it's for.
local function OnNameplate(cfg)
    return cfg.iconOnNameplate and cfg.showIcon
end

-- Overpower's "only my target". Off the nameplate nothing shows which mob
-- dodged, so there it's on unless the player turned it off.
function ns.TargetOnly()
    local cfg = ns.Config("overpower")
    if cfg.targetOnly then return true end
    return not OnNameplate(cfg) and not cfg.anyMob
end

function ns.SetTargetOnly(on)
    local cfg = ns.Config("overpower")
    if OnNameplate(cfg) then
        cfg.targetOnly = on
        if on then cfg.anyMob = false end
    else
        cfg.anyMob = not on
        if not on then cfg.targetOnly = false end
    end
end

-- Settings shared by every ability (the General tab), from the active profile.
function ns.General()
    return active.general
end

-- The reminders' settings, from the active profile: their icon layout, then
-- each reminder's.
function ns.ExtrasConfig()
    return active.extras
end

function ns.BattleShoutConfig()
    return active.battleShout
end

function ns.WeaponEnhancementConfig()
    return active.weaponEnhancement
end

-- Re-reads which profile is in use and, if it changed, applies it on screen
-- and on the options page. `refresh` also reloads the options page when it
-- didn't (a rename or a delete changes the names shown). Returns whether it
-- changed.
local function Reapply(refresh)
    local name = ResolveName()
    local profile = db.profiles[name]
    -- While the old profile is still the one in use: what's unlocked, dragged
    -- or half-typed belongs to it.
    if profile ~= active and ns.BeforeProfileChange then ns.BeforeProfileChange() end
    activeName = name
    if profile == active then
        if refresh and ns.RefreshOptions then ns.RefreshOptions() end
        return false
    end
    active = profile
    if ns.ApplySettings then ns.ApplySettings() end
    if ns.RefreshOptions then ns.RefreshOptions() end
    return true
end

--------------------------------------------------------------------------------
-- Profile operations (General tab). Each returns true, or nil and the reason
-- to show the player.
--------------------------------------------------------------------------------

function ns.ActiveProfileName()
    return activeName
end

-- Every profile name, "Default" first, then alphabetically.
function ns.ProfileNames()
    local names = {}
    for name in pairs(db.profiles) do
        if name ~= DEFAULT_PROFILE then names[#names + 1] = name end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    table.insert(names, 1, DEFAULT_PROFILE)
    return names
end

local function Trim(s)
    return type(s) == "string" and s:match("^%s*(.-)%s*$") or ""
end

-- A usable new name: trimmed, 1 to 32 letters, not taken (case aside).
-- `except` is the profile being renamed, which may keep its own name.
local function CheckName(name, except)
    name = Trim(name)
    if name == "" then return nil, L.PROFILE_NAME_EMPTY end
    if #name > PROFILE_NAME_MAX then return nil, L.PROFILE_NAME_LONG:format(PROFILE_NAME_MAX) end
    for existing in pairs(db.profiles) do
        if existing ~= except and existing:lower() == name:lower() then
            return nil, L.PROFILE_NAME_TAKEN:format(existing)
        end
    end
    return name
end

-- `name`, or "name (2)", "name (3)", ... when taken.
local function UniqueName(name)
    name = Trim(name):sub(1, PROFILE_NAME_MAX)
    if name == "" then name = L.PROFILE_IMPORTED end
    if CheckName(name) then return name end
    for i = 2, 999 do
        local suffix = " (" .. i .. ")"
        local candidate = name:sub(1, PROFILE_NAME_MAX - #suffix) .. suffix
        if CheckName(candidate) then return candidate end
    end
end

-- Uses `name` from now on: for the current talent set when the talent-set
-- option is on.
function ns.SetProfile(name)
    if not ProfileExists(name) then return nil, L.PROFILE_MISSING end
    local entry = Entry()
    if entry.perSpec then
        entry.specProfile[ns.ActiveSpecGroup() or 1] = name
    else
        entry.profile = name
    end
    Reapply(true)
    return true
end

local function AddProfile(name, profile)
    local checked, reason = CheckName(name)
    if not checked then return nil, reason end
    db.profiles[checked] = profile
    ns.SetProfile(checked)
    return true
end

-- A new profile with default settings, switched to.
function ns.NewProfile(name)
    return AddProfile(name, NormalizeProfile({}))
end

-- A copy of the active profile under a new name, switched to.
function ns.CopyProfile(name)
    return AddProfile(name, DeepCopy(active))
end

-- Calls fn(holder, key) for every saved reference to a profile name.
local function EachReference(fn)
    for _, entry in pairs(db.chars) do
        if type(entry) == "table" then
            fn(entry, "profile")
            if type(entry.specProfile) == "table" then
                fn(entry.specProfile, 1)
                fn(entry.specProfile, 2)
            end
        end
    end
    if unsavedEntry then
        fn(unsavedEntry, "profile")
        fn(unsavedEntry.specProfile, 1)
        fn(unsavedEntry.specProfile, 2)
    end
    if type(db.legacyPerSpec) == "table" then
        fn(db.legacyPerSpec, "primary")
        fn(db.legacyPerSpec, "secondary")
    end
end

function ns.RenameProfile(old, new)
    if old == DEFAULT_PROFILE then return nil, L.PROFILE_DEFAULT_FIXED end
    if not ProfileExists(old) then return nil, L.PROFILE_MISSING end
    local checked, reason = CheckName(new, old)
    if not checked then return nil, reason end
    db.profiles[checked], db.profiles[old] = db.profiles[old], nil
    EachReference(function(holder, key)
        if holder[key] == old then holder[key] = checked end
    end)
    Reapply(true)
    return true
end

-- Deletes a profile; whoever used it uses "Default" instead.
function ns.DeleteProfile(name)
    if name == DEFAULT_PROFILE then return nil, L.PROFILE_DEFAULT_FIXED end
    if not ProfileExists(name) then return nil, L.PROFILE_MISSING end
    db.profiles[name] = nil
    EachReference(function(holder, key)
        if holder[key] == name then holder[key] = DEFAULT_PROFILE end
    end)
    Reapply(true)
    return true
end

-- Puts the active profile back to default settings.
function ns.ResetProfile()
    db.profiles[activeName] = NormalizeProfile({}) -- a new table, so Reapply applies it
    Reapply()
    return true
end

--------------------------------------------------------------------------------
-- Talent sets: with the option on, each talent set uses its own profile. The
-- game only tells addons which set is in use (1 or 2), not the talents in it.
--
-- Untested with real secondary talents: the set is checked on every event a
-- swap could send (SPELLS_CHANGED included, as the spellbook changes).
--------------------------------------------------------------------------------

-- The talent set in use (1 primary, 2 secondary), or nil if unknown.
-- Forever has C_SpecializationInfo's (confirmed in game: 1 on primary); older
-- clients the global.
local function SpecGroupFrom(fn)
    if type(fn) ~= "function" then return nil end
    local ok, group = pcall(fn)
    if ok and type(group) == "number" and group >= 1 then return group end
end

function ns.ActiveSpecGroup()
    return SpecGroupFrom(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup)
        or SpecGroupFrom(rawget(_G, "GetActiveTalentGroup"))
end

function ns.SpecName(group)
    return group == 2 and L.SPEC_SECONDARY or L.SPEC_PRIMARY
end

function ns.PerSpec()
    return Entry().perSpec
end

-- The profile a talent set uses (with the option on).
function ns.SpecProfile(group)
    return FixEntry(Entry()).specProfile[group]
end

function ns.SetSpecProfile(group, name)
    if not ProfileExists(name) then return nil, L.PROFILE_MISSING end
    Entry().specProfile[group] = name
    Reapply(true)
    return true
end

-- Turns the talent-set option on or off. Either way the profile in use stays
-- in use: turning it on gives it to both sets.
function ns.SetPerSpec(on)
    local entry = Entry()
    entry.perSpec = on and true or false
    if on then
        entry.specProfile[1], entry.specProfile[2] = activeName, activeName
    else
        entry.profile = activeName
    end
    Reapply(true)
end

-- Switches profile if the talent set in use now has a different one. Also
-- picks up the character's own entry once its name is known.
function ns.CheckSpec()
    if ns.RefreshCurrentSet then ns.RefreshCurrentSet() end -- the General tab shows it
    if Reapply() and Entry().perSpec then
        print("|cffff6619" .. L.ADDON_TITLE .. "|r "
            .. L.SPEC_SWITCHED:format(activeName, ns.SpecName(ns.ActiveSpecGroup() or 1)))
    end
end

--------------------------------------------------------------------------------
-- Export and import: a profile as a text string. "!OPA1!" (the addon and the
-- format version) then Base64 of the Deflate-compressed CBOR of
-- { v = 1, name = <profile name>, data = <profile> }, all with the game's own
-- C_EncodingUtil. An import is rebuilt from defaults, copying only known
-- settings of the right type, so a string can't carry anything else.
--------------------------------------------------------------------------------

local EXPORT_VERSION = 1
local EXPORT_PREFIX = "!OPA" .. EXPORT_VERSION .. "!"
local IMPORT_MAX = 64 * 1024 -- characters

local ANCHOR_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function Deflate()
    return Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate
end

-- A saved position { point, relPoint, x, y }, or nil if it isn't one.
local function CleanPosition(pos)
    if type(pos) ~= "table" then return nil end
    if not (ANCHOR_POINTS[pos[1]] and ANCHOR_POINTS[pos[2]]) then return nil end
    local x, y = Clamp(pos[3], -10000, 10000, nil), Clamp(pos[4], -10000, 10000, nil)
    if not (x and y) then return nil end
    return { pos[1], pos[2], x, y }
end

-- The settings in `src` that `defaults` knows, with the default's type.
-- Tables (stances) are checked one level down. `positions` are copied when
-- they are valid positions.
local function CopyKnown(defaults, src, positions)
    if type(src) ~= "table" then src = {} end
    local out = {}
    for k, default in pairs(defaults) do
        local v = src[k]
        if type(default) == "table" then
            out[k] = {}
            if type(v) == "table" then
                for sub, subDefault in pairs(default) do
                    if type(v[sub]) == type(subDefault) then out[k][sub] = v[sub] end
                end
            end
        elseif v ~= nil and type(v) == type(default) then
            out[k] = v
        end
    end
    for _, k in ipairs(positions) do out[k] = CleanPosition(src[k]) end
    return out
end

local function RebuildProfile(data)
    local profile = {
        general = CopyKnown(GENERAL_DEFAULTS, data.general, { "groupPos" }),
        extras = CopyKnown(EXTRAS_DEFAULTS, data.extras, { "groupPos" }),
        battleShout = CopyKnown(BATTLE_SHOUT_DEFAULTS, data.battleShout, { "iconPos" }),
        weaponEnhancement = CopyKnown(WEAPON_ENHANCEMENT_DEFAULTS, data.weaponEnhancement, { "iconPos" }),
    }
    for _, ability in ipairs(ns.ABILITIES) do
        profile[ability.key] = CopyKnown(Defaults(ability), data[ability.key], { "textPos", "iconPos" })
    end
    return NormalizeProfile(profile)
end

function ns.ExportProfile()
    local E = C_EncodingUtil
    local ok, text = pcall(function()
        local cbor = E.SerializeCBOR({ v = EXPORT_VERSION, name = activeName, data = active })
        return EXPORT_PREFIX .. E.EncodeBase64(E.CompressString(cbor, Deflate()))
    end)
    if not ok or type(text) ~= "string" then return nil, L.EXPORT_FAILED end
    return text
end

-- The payload in an export string, or nil and the reason it isn't one.
local function Decode(text)
    if type(text) ~= "string" then return nil, L.IMPORT_EMPTY end
    text = text:gsub("%s", "") -- pasting can wrap or pad it
    if text == "" then return nil, L.IMPORT_EMPTY end
    if #text > IMPORT_MAX then return nil, L.IMPORT_TOO_LONG end
    local version, body = text:match("^!OPA(%d+)!(.*)$")
    if not version then return nil, L.IMPORT_NOT_PROFILE end
    if tonumber(version) > EXPORT_VERSION then return nil, L.IMPORT_NEWER end
    if tonumber(version) ~= EXPORT_VERSION then return nil, L.IMPORT_NOT_PROFILE end
    local E = C_EncodingUtil
    local ok, payload = pcall(function()
        local compressed = E.DecodeBase64(body)
        if type(compressed) ~= "string" or compressed == "" then return nil end
        local cbor = E.DecompressString(compressed, Deflate())
        if type(cbor) ~= "string" or cbor == "" then return nil end
        return E.DeserializeCBOR(cbor)
    end)
    if not ok or type(payload) ~= "table" or payload.v ~= EXPORT_VERSION or type(payload.data) ~= "table" then
        return nil, L.IMPORT_DAMAGED
    end
    return payload
end

-- The profile name stored in an export string, if it is one.
function ns.ImportName(text)
    local payload = Decode(text)
    if payload and type(payload.name) == "string" then
        return Trim(payload.name):sub(1, PROFILE_NAME_MAX)
    end
end

-- Adds the profile in an export string under `name` (made unique), and
-- switches to it. Returns its name, or nil and the reason.
function ns.ImportProfile(text, name)
    local payload, reason = Decode(text)
    if not payload then return nil, reason end
    if Trim(name) == "" then name = type(payload.name) == "string" and payload.name or "" end
    local unique = UniqueName(name)
    if not unique then return nil, L.PROFILE_NAME_TAKEN:format(Trim(name)) end
    db.profiles[unique] = RebuildProfile(payload.data)
    ns.SetProfile(unique)
    return unique
end

--------------------------------------------------------------------------------
-- Detection
--
-- The combat log isn't available to addons on this client, so openings are
-- pieced together from other signals:
--   * Revenge: UNIT_COMBAT on the player reports the player's own blocks,
--     dodges and parries, in any stance.
--   * Overpower: the opening is the player's combo point (power type 4): 1 for
--     the 5 seconds after the target dodges the player's attack, in any stance.
--   * Victory Rush: the "Victorious" buff the player gets for 20 seconds after
--     a kill.
--   * All: C_Spell.IsSpellUsable turns true during an opening, but only in
--     the stances the ability can be cast in. Used as a backup signal.
-- An opening lasts the ability's duration (5 seconds, or 20 for Victory Rush)
-- from its last trigger, until the player casts the ability, or until the
-- Overpower combo point or Victorious buff goes away.
--
-- Each opening alerts at most once: the first moment it's up while the player
-- is in a stance ticked for that ability and the ability is off cooldown. So
-- switching into a ticked stance partway through an opening alerts then, and
-- switching stances again doesn't alert a second time.
--------------------------------------------------------------------------------

local OPENING = 5.0   -- how long an ability stays available after a trigger, unless it says otherwise
local EVENT_LAG = 0.2 -- a "usable" signal this soon after an opening ended belongs to it
local USABLE_LEAD = 0.5 -- a trigger this soon after usability opened the opening is the same one

local frame = CreateFrame("Frame")
-- [abilityKey] = { spellID, wasUsable, activeUntil, alerted, consumedUntil }
local state = {}
local ticker

for _, ability in ipairs(ns.ABILITIES) do
    state[ability.key] = { wasUsable = false, activeUntil = 0, alerted = false, consumedUntil = 0, usableOpenedAt = -math.huge }
end

local function IsKnown(id)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    return false
end

local function FindKnownRank(ability)
    for _, id in ipairs(ability.ids) do
        if IsKnown(id) then return id end
    end
end

local function Readable(v)
    return not (issecretvalue and issecretvalue(v))
end

-- Extras.lua uses these too.
ns.IsKnown, ns.Readable = IsKnown, Readable

function ns.GetSpellID(abilityKey)
    return state[abilityKey].spellID
end

function ns.IsUsable(abilityKey)
    local id = state[abilityKey].spellID
    if not id then return false end
    local usable, noPower
    if C_Spell and C_Spell.IsSpellUsable then
        usable, noPower = C_Spell.IsSpellUsable(id)
    elseif IsUsableSpell then
        usable, noPower = IsUsableSpell(id)
    end
    -- Treat "usable except for rage" as available too; you'll have the rage
    -- by the time you react.
    return usable == true or noPower == true
end

-- Whether the only thing stopping the ability is rage. The player's rage is a
-- secret value, but the game's own answer (IsSpellUsable's second return, as
-- action buttons use to turn blue) is readable. Only meaningful in a stance
-- the ability can be cast in; elsewhere it's unusable for the stance.
function ns.ShortOnRage(abilityKey)
    local id = state[abilityKey].spellID
    if not (id and C_Spell and C_Spell.IsSpellUsable) then return false end
    local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, id)
    if not ok or not (Readable(usable) and Readable(noPower)) then return false end
    return usable == false and noPower == true
end

-- Whether the ability is on its own cooldown (not just the global cooldown).
-- If the game won't say, assume it isn't.
local function OnCooldown(abilityKey)
    local id = state[abilityKey].spellID
    if not (id and C_Spell and C_Spell.GetSpellCooldown) then return false end
    local ok, info = pcall(C_Spell.GetSpellCooldown, id)
    if not ok or type(info) ~= "table" then return false end
    local active, onGCD = info.isActive, info.isOnGCD
    if active ~= nil and Readable(active) and Readable(onGCD) then
        return active == true and onGCD ~= true
    end
    local duration = info.duration
    return type(duration) == "number" and Readable(duration) and duration > 1.6
end
ns.OnCooldown = OnCooldown

-- The stance the player is in ("battle", "defensive", "berserker"), or nil.
local STANCE_BY_SPELL = {}
for _, stance in ipairs(ns.STANCES) do STANCE_BY_SPELL[stance.spellID] = stance.key end

function ns.CurrentStance()
    local index = GetShapeshiftForm and GetShapeshiftForm()
    if type(index) ~= "number" or not Readable(index) or index == 0 then return nil end
    if GetShapeshiftFormInfo then
        local _, _, _, spellID = GetShapeshiftFormInfo(index)
        if Readable(spellID) and STANCE_BY_SPELL[spellID] then return STANCE_BY_SPELL[spellID] end
    end
    -- Stance bar order; warriors learn the stances in this order.
    return ns.STANCES[index] and ns.STANCES[index].key
end

-- Seconds the ability stays available after a trigger.
function ns.Duration(abilityKey)
    return ns.ABILITY_BY_KEY[abilityKey].duration or OPENING
end

local function InOpening(abilityKey)
    return GetTime() < state[abilityKey].activeUntil
end

-- Keeps the end time (rather than clearing it) so a late "usable" signal
-- right after can still be recognised as belonging to this opening.
local function EndOpening(abilityKey)
    local st = state[abilityKey]
    st.activeUntil, st.alerted = math.min(st.activeUntil, GetTime()), false
end

-- Whether alerts may show now: always, or only in combat (General tab).
local inCombat = false
function ns.AlertsAllowed()
    return inCombat or not ns.General().combatOnly
end

local OverpowerOnTarget, OverpowerMobDead, CheckOverpowerMoved -- with the Overpower code below

-- Overpower's combo point can outlast the opening it came with: seen with
-- Bloodthrill procs, the point stayed up 5 s after Overpower stopped being
-- usable in Battle Stance, the target alive; and after a kill it stays for
-- the rest of its time. When the game is seen to close the opening (below),
-- the point still reading 1 no longer keeps it up. Cleared when it changes.
local comboPoints = 0 -- last readable value
local comboStale = false
-- Overpower stops being usable when the player targets another mob, and the
-- game can take a moment to say so: a drop this soon after a target change
-- isn't the opening closing.
local TARGET_SETTLE = 0.5
local targetChangedAt = -math.huge
-- Likewise after a stance switch (seen with Execute: a moment of "not
-- usable" on switching into Battle Stance). Kept here, not with Execute, so
-- it's tracked before Execute is learned.
local stanceChangedAt = -math.huge

-- The game closed the Overpower opening: hide it as a cast would.
local function CloseOverpower()
    comboStale = true
    EndOpening("overpower")
    if ns.HideAlert then ns.HideAlert("overpower") end
    ns.StopAlertSound("overpower")
end

-- Overpower with "only my target" on: the opening counts only while the mob
-- that dodged is the target.
local function OffTarget(abilityKey)
    return abilityKey == "overpower" and ns.TargetOnly() and OverpowerOnTarget() ~= true
end

-- Alert for the current opening if it hasn't been yet and everything allows
-- it. Called whenever something relevant changes, and on a timer in combat.
local function MaybeAlert(abilityKey)
    local st, cfg = state[abilityKey], ns.Config(abilityKey)
    if st.alerted or not st.spellID or not cfg.enabled or not InOpening(abilityKey) then return end
    local stance = ns.CurrentStance()
    if not (stance and cfg.stances[stance]) then return end
    -- Not the target's opening, or not known yet: wait. Targeting the mob
    -- that dodged alerts then.
    if OffTarget(abilityKey) then return end
    -- Its mob is dead: nothing to cast it on (its cooldown ending after a
    -- kill used to alert on the corpse).
    if abilityKey == "overpower" and OverpowerMobDead() then return end
    -- On cooldown: wait for it, unless the player wants the alert anyway (the
    -- icon then shows greyed out with the cooldown swipe).
    if not cfg.showOnCooldown and OnCooldown(abilityKey) then return end
    -- Out of combat with "only in combat" on: not yet. Entering combat while
    -- the opening is still up alerts then.
    if not ns.AlertsAllowed() then return end
    st.alerted = true
    ns.PreviewAlert(abilityKey, true)
end

-- A real trigger (block, dodge or parry for Revenge; a new combo point for
-- Overpower; the Victorious buff): starts a new opening or extends the
-- current one. `untilTime` is when it ends, if the game says.
local function OnTrigger(abilityKey, untilTime)
    local st = state[abilityKey]
    if not InOpening(abilityKey) then st.alerted = false end
    -- The game makes Revenge usable a fraction of a second before UNIT_COMBAT
    -- reports the block. If the opening was started then, this is the same
    -- block arriving late: keep the earlier, accurate end time.
    if not untilTime and InOpening(abilityKey) and GetTime() - st.usableOpenedAt <= USABLE_LEAD then
        st.usableOpenedAt = -math.huge
        MaybeAlert(abilityKey)
        return
    end
    st.activeUntil = untilTime or (GetTime() + ns.Duration(abilityKey))
    MaybeAlert(abilityKey)
end

local ReadComboPoints, ReadVictorious -- with the Overpower and Victory Rush code below

-- The ability just became usable. Normally that's an opening we already know
-- about (the player switched into its stance). It only starts one if we
-- missed the trigger, and never right after one ended or was used up: Revenge
-- stays "usable" after it's cast, since usability ignores the cooldown.
local function OnBecameUsable(abilityKey)
    local st, now = state[abilityKey], GetTime()
    if not InOpening(abilityKey) then
        if now < st.activeUntil + EVENT_LAG or now < st.consumedUntil then return end
        -- When Overpower's combo point can be read, it's the real signal:
        -- usable without one is a stale update (e.g. the target dying).
        if abilityKey == "overpower" and ReadComboPoints() == 0 then return end
        -- Overpower flickers usable as its mob dies (seen in game, with
        -- SPELL_ACTIVE combat text): not a new opening.
        if abilityKey == "overpower" and OverpowerMobDead() then return end
        -- Likewise the Victorious buff, when the aura can be read.
        if abilityKey == "victoryrush" and ReadVictorious() == false then return end
        st.alerted = false
        st.activeUntil = now + ns.Duration(abilityKey)
        st.usableOpenedAt = now
    end
    MaybeAlert(abilityKey)
end

local CheckVictorious, CheckExecute -- with the Victory Rush and Execute code below
local lastStance -- the stance at the previous Check

-- "Only my target": the player turned away from the mob that dodged, so its
-- alert goes. Targeting that mob again alerts again, while the opening lasts.
-- Not while it can't be told yet (a new dodge just came): the alert stays
-- until the dodge report says it's another mob's.
local function CheckOverpowerTarget()
    local st = state.overpower
    if st.alerted and ns.TargetOnly() and OverpowerOnTarget() == false then
        st.alerted = false
        if ns.HideAlert then ns.HideAlert("overpower") end
    end
end

local function Check()
    -- First, so "only my target" below sees a stance switch made just now.
    local stance = ns.CurrentStance()
    if stance ~= lastStance then stanceChangedAt = GetTime() end
    CheckVictorious()
    CheckOverpowerTarget()
    -- The mob the Overpower opening is for died.
    if (InOpening("overpower") or (comboPoints > 0 and not comboStale)) and OverpowerMobDead() then
        CloseOverpower()
    end
    CheckOverpowerMoved(stance)
    CheckExecute(stance)
    for _, ability in ipairs(ns.ABILITIES) do
        local key = ability.key
        local st = state[key]
        local usable = ns.IsUsable(key)
        if ability.untimed then
            -- Execute: CheckExecute keeps its opening.
        elseif usable and not st.wasUsable then
            OnBecameUsable(key)
        elseif not usable and st.wasUsable and ability.castIn
            and ability.castIn[stance] and ability.castIn[lastStance or ""]
            and InOpening(key) then
            -- It stopped being usable while the player stayed in the stance
            -- it's cast in: the game closed the opening, which can be up to
            -- a second before our timer (started from the late UNIT_COMBAT)
            -- runs out.
            EndOpening(key)
        elseif not usable and st.wasUsable and key == "overpower"
            and stance == "battle" and lastStance == "battle"
            and GetTime() - targetChangedAt > TARGET_SETTLE
            and (InOpening(key) or (comboPoints > 0 and not comboStale)) then
            -- Overpower stopped being usable in Battle Stance, on the same
            -- target: the game closed the opening, though the combo point
            -- can stay up for seconds more (Bloodthrill procs, a kill).
            CloseOverpower()
        end
        st.wasUsable = usable
        -- Stance changes, cooldowns ending, settings changes.
        MaybeAlert(key)
    end
    lastStance = stance
end
ns.Check = Check

-- Overpower: the opening is tracked as the player's combo points. It's
-- normally readable in combat. If it's ever a secret value, a combo point
-- change within PAIR_WINDOW of the target dodging counts as a new opening
-- instead (UNIT_COMBAT reports the dodge about half a second after the point).
local COMBO_POINTS = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
local PAIR_WINDOW = 1.0
local lastHiddenComboChange, lastTargetDodge = -math.huge, -math.huge

function ReadComboPoints()
    local ok, v = pcall(UnitPower, "player", COMBO_POINTS)
    if not ok or not Readable(v) or type(v) ~= "number" then return nil end
    return v
end

-- The mob the opening belongs to. The combo point stays up when the player
-- changes target, but Overpower only works on the mob that dodged ("Invalid
-- target" on any other; seen in game). The game doesn't say which mob that
-- is, so it's worked out from the dodges it reports:
--   * UNIT_COMBAT reports each dodge on the dodging mob's own nameplate unit,
--     within a moment of the combo point (seen 0-0.11 s before it, and
--     0.24-0.6 s after it). The mob needn't be the target: Rend on another
--     mob, dodged, gave the point with that mob's nameplate reporting it.
--   * Other players' dodged attacks are reported the same way, and the target
--     gets no preference: a report on the target is as likely to be someone
--     else's swing as the player's. The mob is the latest dodge reported just
--     before the point or, failing that, the first one just after it. Once a
--     report has named it, later ones don't change it.
--   * A white swing's own report is the late one (an ability's comes with the
--     point), so in a crowd someone else's would be taken first. But a swing
--     can only be dodged by the target, unless Sweeping Strikes is up: a point
--     with no cast of the player's just before it is the target's (if the
--     target didn't just change).
--   * Another mob's dodge while the point is up takes the opening over, with
--     its own 5 seconds, but the point stays at 1 and no event says so (the
--     same mob dodging again makes it 2). What there is to go by: a dodge
--     reported in the same frame as a cast of the player's; in Battle Stance,
--     Overpower turning usable on a target that isn't the mob; elsewhere, the
--     target dodging while the player is alone, so nobody else's swing. In a
--     group outside Battle Stance, a white swing doing it goes unseen.
--   * Until a dodge is matched, the target is the best guess.
-- Its nameplate is remembered so the icon can stay on it, and its GUID (when
-- readable) finds the nameplate again if it goes off screen and comes back.
-- `matched`: a dodge report, or it being a white swing, named the mob
-- (otherwise it's the target guess).
-- `wasTarget`, `targetEpoch`: it was the target then, and which target that
-- was (targetEpoch counts target changes), for when neither its GUID nor its
-- nameplate can be compared with the target's.
local dodger = { known = false, plate = nil, guid = nil, matched = false, wasTarget = false, targetEpoch = 0 }
-- How far a dodge report can be from its combo point. "Before" is kept tight:
-- in a crowd the target is dodging someone all the time, and a stray report
-- taken here keeps the real one, if it comes after, from being used. (Nearly
-- always the same frame; seen up to 0.11 s.)
local DODGE_BEFORE, DODGE_AFTER = 0.25, 1.0
-- How long after a combo point Overpower may still read "not usable" on the
-- mob that dodged, before the game catches up. Not measured yet (/opa
-- dodgeprobe, "OP usable after the point"); kept under DODGE_AFTER.
local POINT_SETTLE = 0.3
local comboGainedAt = -math.huge
-- A cast this close before a combo point may be what was dodged (nearly always
-- the same frame for Cleave).
local CAST_BEFORE = 0.25
local lastCastAt = -math.huge -- the player's last cast of anything but Overpower
local OVERPOWER_IDS = {}
for _, id in ipairs(ns.ABILITY_BY_KEY.overpower.ids) do OVERPOWER_IDS[id] = true end
-- Sweeping Strikes: its ID differs between Classic versions (the other one is
-- Death Wish, harmless here), so a new ID is matched by name. Longer than it
-- lasts in any of them.
local SWEEPING_IDS, SWEEPING_DURATION = { 12292, 12328 }, 20
local sweepingAt = -math.huge
local recentDodges = {} -- { time, plate, guid, isTarget }, the last DODGE_BEFORE seconds
local targetEpoch = 0

local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return nil end
    return plate
end

local function UnitGUIDIfReadable(unit)
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or not Readable(guid) or type(guid) ~= "string" then return nil end
    return guid
end

local function ForgetDodger()
    dodger.known, dodger.plate, dodger.guid = false, nil, nil
    dodger.matched, dodger.wasTarget = false, false
    comboGainedAt = -math.huge
end

local function UseDodge(dodge)
    dodge.used = true -- it goes with this point, not a later one
    dodger.known, dodger.plate, dodger.guid = true, dodge.plate, dodge.guid
    dodger.matched, dodger.wasTarget, dodger.targetEpoch = true, dodge.isTarget, targetEpoch
end

local function IsSweepingStrikes(spellID)
    local getName = C_Spell and C_Spell.GetSpellName
    local ok, name
    if getName then ok, name = pcall(getName, spellID) end
    for _, id in ipairs(SWEEPING_IDS) do
        if spellID == id then return true end
        if ok and Readable(name) and name then
            local okID, idName = pcall(getName, id)
            if okID and Readable(idName) and idName == name then return true end
        end
    end
    return false
end

-- Any cast by the player, for telling an ability's dodge from a white swing's.
-- Not Overpower, which can't be dodged (and leaves its point up for a moment).
local function NoteCast(spellID)
    if Readable(spellID) and OVERPOWER_IDS[spellID] then return end
    lastCastAt = GetTime()
    if Readable(spellID) and IsSweepingStrikes(spellID) then sweepingAt = lastCastAt end
end

-- A combo point was gained: the dodger is the target for a white swing, else
-- the mob whose dodge was just reported, or the target until a dodge says
-- otherwise.
local function RememberDodger()
    local now = GetTime()
    ForgetDodger()
    comboGainedAt = now
    local ok, exists = pcall(UnitExists, "target")
    if ok and Readable(exists) and exists then
        dodger.known = true
        dodger.plate = PlateFor("target")
        dodger.guid = UnitGUIDIfReadable("target")
        dodger.wasTarget, dodger.targetEpoch = true, targetEpoch
    end
    -- A white swing. Just after a target change it may have been at the last
    -- target, so the reports decide then.
    if dodger.known and now - lastCastAt > CAST_BEFORE and now - sweepingAt > SWEEPING_DURATION
        and now - targetChangedAt > TARGET_SETTLE then
        dodger.matched = true
        return
    end
    -- The latest dodge reported just before the point (the list is oldest
    -- first) that an earlier point hasn't already claimed.
    local match
    for _, dodge in ipairs(recentDodges) do
        if now - dodge.time <= DODGE_BEFORE and not dodge.used then match = dodge end
    end
    if match then UseDodge(match) end
    -- "Only my target" waits for the dodge report up to DODGE_AFTER; out of
    -- combat there's no ticker to look again once that's over.
    C_Timer.After(DODGE_AFTER + 0.05, function() MaybeAlert("overpower") end)
end

-- Whether the target is the mob that dodged, by its GUID, its nameplate, or
-- failing those, whether it was the target then and still is.
local function DodgerIsTarget()
    local guid = UnitGUIDIfReadable("target")
    if dodger.guid and guid then return dodger.guid == guid end
    local plate = PlateFor("target")
    if dodger.plate and plate then return dodger.plate == plate end
    return dodger.wasTarget and dodger.targetEpoch == targetEpoch
end

-- Whether the Overpower opening is on the target: true or false, or nil
-- while it can't be told yet (just after the combo point, before the dodge
-- report that names the mob).
function OverpowerOnTarget()
    -- In Battle Stance the game says outright: Overpower is only usable on
    -- the mob that dodged. Its answer lags a target change, a stance switch
    -- and a new combo point, so until then the dodge reports decide.
    local now = GetTime()
    local targetSettled = now - targetChangedAt > TARGET_SETTLE
    if ns.IsUsable("overpower") then
        if targetSettled then return true end
    elseif targetSettled and now - stanceChangedAt > TARGET_SETTLE and ns.CurrentStance() == "battle" then
        if now - comboGainedAt <= POINT_SETTLE then return nil end
        return false
    end
    if not dodger.matched and now - comboGainedAt <= DODGE_AFTER then return nil end
    if not dodger.known then return false end
    return DodgerIsTarget()
end

local function UnitDead(unit)
    local ok, dead = pcall(UnitIsDeadOrGhost, unit)
    return ok and Readable(dead) and dead == true
end

-- Whether the mob the Overpower opening is for is the target and dead.
-- Readable in combat (verified in game). Not known which mob: the target.
function OverpowerMobDead()
    if not UnitDead("target") then return false end
    return not dodger.known or DodgerIsTarget()
end

-- Whether a dodge was by the mob the opening is already on.
local function SameMob(dodge)
    if dodge.isTarget then return DodgerIsTarget() end
    if dodger.guid and dodge.guid then return dodger.guid == dodge.guid end
    if dodger.plate and dodge.plate then return dodger.plate == dodge.plate end
    return not DodgerIsTarget()
end

-- Another mob's dodge took the opening over: it's that mob's now, with its own
-- 5 seconds.
local function MoveOpening(dodge)
    UseDodge(dodge)
    comboGainedAt, comboStale = GetTime(), false
    CheckOverpowerTarget()
    OnTrigger("overpower")
end

-- In Battle Stance, Overpower usable on a target that isn't the mob we have
-- means the opening is the target's: its dodge took it over (a white swing's,
-- which nothing else shows), or we had the wrong mob. Not while the game's
-- answer may lag a target change or a stance switch.
function CheckOverpowerMoved(stance)
    if stance ~= "battle" or comboPoints == 0 or not dodger.known or DodgerIsTarget() then return end
    local now = GetTime()
    if now - targetChangedAt <= TARGET_SETTLE or now - stanceChangedAt <= TARGET_SETTLE then return end
    if not ns.IsUsable("overpower") or UnitDead("target") then return end
    local dodge = { time = now, plate = PlateFor("target"), guid = UnitGUIDIfReadable("target"), isTarget = true }
    if state.overpower.wasUsable then
        -- Usable since before we could trust it: right mob, but there's no
        -- telling when it dodged, so the time left stays as it was.
        UseDodge(dodge)
    else
        MoveOpening(dodge)
    end
end

-- Whether the target's dodge can only be the player's doing: not in a group,
-- so nobody else is expected to be hitting it. In Battle Stance usability
-- answers instead (above).
local function OnlyPlayerAttacks()
    if ns.CurrentStance() == "battle" or not IsInGroup then return false end
    local ok, grouped = pcall(IsInGroup)
    return ok and Readable(grouped) and not grouped
end

-- A mob dodged (any nameplate, or the target).
local function OnMobDodge(unit)
    local now = GetTime()
    local isTarget = unit == "target"
    if not isTarget then
        local ok, same = pcall(UnitIsUnit, unit, "target")
        isTarget = ok and Readable(same) and same == true
    end
    local dodge = { time = now, plate = PlateFor(unit), guid = UnitGUIDIfReadable(unit), isTarget = isTarget }
    while recentDodges[1] and now - recentDodges[1].time > DODGE_BEFORE do table.remove(recentDodges, 1) end
    recentDodges[#recentDodges + 1] = dodge
    -- The dodge that goes with a combo point just gained, unless a report
    -- already named the mob.
    if now - comboGainedAt <= DODGE_AFTER and not dodger.matched then
        UseDodge(dodge)
        MaybeAlert("overpower") -- "only my target" was waiting for it
    elseif comboPoints > 0 and now > comboGainedAt and now == lastCastAt and not SameMob(dodge) then
        -- The player's ability, dodged by another mob: the opening is its now.
        MoveOpening(dodge)
    elseif comboPoints > 0 and isTarget and dodger.known and now - comboGainedAt > DODGE_AFTER
        and not SameMob(dodge) and OnlyPlayerAttacks() then
        -- The player's white swing, dodged by another mob. Its report comes
        -- late, so one within DODGE_AFTER of the opening may be from before it.
        MoveOpening(dodge)
    end
end

-- Nameplates are reused for other mobs, so drop ours when its mob loses it,
-- and pick it up again if the mob gets a new one.
local function OnNameplateRemoved(unit)
    if dodger.plate and PlateFor(unit) == dodger.plate then
        dodger.plate = nil
        -- It died (a kill can clear the target, so the target check above
        -- can't see it): the opening went with it.
        if UnitDead(unit) and (InOpening("overpower") or (comboPoints > 0 and not comboStale)) then
            CloseOverpower()
        end
    end
end

local function OnNameplateAdded(unit)
    if dodger.known and dodger.guid and UnitGUIDIfReadable(unit) == dodger.guid then
        dodger.plate = PlateFor(unit)
    end
end

-- Where the Overpower icon belongs when it's on a nameplate: the dodging
-- mob's nameplate; false if that mob has none right now; nil if we don't know
-- which mob it was (then the target's nameplate is the best guess).
function ns.OverpowerNameplate()
    if not dodger.known then return nil end
    return dodger.plate or false
end

local function OnComboPointsChanged()
    local v = ReadComboPoints()
    comboStale = false -- a new point, or none: either way not the old one
    if v then
        -- Each dodge adds a point (seen going 1 -> 2) and restarts the
        -- 5 seconds, so any increase is a new trigger.
        local gained = v > comboPoints
        comboPoints = v
        if gained then
            RememberDodger()
            OnTrigger("overpower")
        elseif v == 0 then
            -- Used or expired: the opening is over. (Changing target doesn't
            -- end it.)
            ForgetDodger()
            EndOpening("overpower")
        end
        return
    end
    comboPoints = 0
    local now = GetTime()
    lastHiddenComboChange = now
    if now - lastTargetDodge <= PAIR_WINDOW then
        RememberDodger()
        OnTrigger("overpower")
    end
end

local function OnTargetDodge()
    local now = GetTime()
    lastTargetDodge = now
    if now - lastHiddenComboChange <= PAIR_WINDOW then
        RememberDodger()
        OnTrigger("overpower")
    end
end

-- Revenge: the player's own blocks, dodges and parries.
local function OnPlayerCombat(action, flagText)
    if not (Readable(action) and Readable(flagText)) then return end
    local avoided = action == "BLOCK" or action == "DODGE" or action == "PARRY"
        -- A hit that was partly blocked comes as WOUND with BLOCK_REDUCED (how
        -- Blizzard's CombatFeedback.lua reads it); BLOCK is a hit fully
        -- blocked. Shield Block makes these the usual case.
        or flagText == "BLOCK_REDUCED" or flagText == "BLOCK"
    if avoided then OnTrigger("revenge") end
end

-- Victory Rush: the "Victorious" buff, up for 20 seconds after a kill that
-- gives experience or honor. Read with C_UnitAuras; ReadVictorious returns
-- the buff's end time (or true if it's up but the time can't be read), false
-- if it's not up, or nil if the game won't say.
local VICTORIOUS = 402975 -- confirmed in game on Forever
local victorious = false -- last readable answer: buff up or not

function ReadVictorious()
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, VICTORIOUS)
    if not ok or not Readable(aura) then return nil end
    if aura == nil then
        -- In combat the game hides the buff (it only shows up once combat
        -- ends), so "not found" means "can't tell" there, and Victory Rush
        -- becoming usable is the signal instead.
        if InCombatLockdown() then return nil end
        return false
    end
    local expires = aura.expirationTime
    if type(expires) == "number" and Readable(expires) and expires > 0 then return expires end
    return true
end

function CheckVictorious()
    local v = ReadVictorious()
    if v == nil then return end
    local up = v ~= false
    -- ReadVictorious can't see the buff in combat, so there the opening ends
    -- when Victory Rush is cast (OnSpellCast) or the buff's time runs out.
    local st = state.victoryrush
    if up and (not victorious or (type(v) == "number" and v > st.activeUntil + 0.5)) then
        -- Gained, or refreshed by another kill.
        OnTrigger("victoryrush", type(v) == "number" and v or nil)
    elseif not up and victorious then
        -- Used or expired.
        EndOpening("victoryrush")
    end
    victorious = up
end

-- Execute: up while the target is below 20% health. The target's health is a
-- secret value on this client (UnitHealth and UnitHealthPercent are marked
-- SecretReturns), so the signal is the game's own usability: Execute is only
-- usable on a target in range of it, and only in Battle or Berserker Stance.
-- Health is used instead whenever it happens to be readable. In Defensive
-- Stance with health hidden there's no way to tell, so the last answer stands
-- until the target changes; if it isn't up, the icon can still follow the
-- target's health (ns.ExecuteWatch, below).
local executeUp = false
-- The stance at the last check, and when the player switched into it.
local executeStance, executeStanceAt = nil, -math.huge
local EXECUTE_SETTLE = 0.5 -- seconds the game may lag after a stance switch

local function SafeUnit(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or not Readable(v) then return nil end
    return v
end

local function ReadExecuteRange(stance)
    if not SafeUnit(UnitExists, "target") then return false end
    if SafeUnit(UnitIsDeadOrGhost, "target") then return false end
    if SafeUnit(UnitCanAttack, "player", "target") == false then return false end
    local hp, max = SafeUnit(UnitHealth, "target"), SafeUnit(UnitHealthMax, "target")
    if type(hp) == "number" and type(max) == "number" and max > 0 then
        return hp / max < 0.2
    end
    if stance and ns.ABILITY_BY_KEY.execute.castIn[stance] then
        local usable = ns.IsUsable("execute")
        -- Right after switching into Battle or Berserker Stance the game can
        -- still say "not usable" for a moment before it catches up (seen
        -- in-game): don't take that as the target healing, or every switch
        -- back would end Execute and alert again.
        if not usable and executeUp and GetTime() - executeStanceAt < EXECUTE_SETTLE then
            return true
        end
        return usable
    end
    return executeUp
end

function CheckExecute(stance)
    if not state.execute.spellID then return end
    if stance ~= executeStance then
        executeStance, executeStanceAt = stance, GetTime()
        -- Look again once it's settled, in case nothing else does.
        if stance and ns.ABILITY_BY_KEY.execute.castIn[stance] then
            C_Timer.After(EXECUTE_SETTLE + 0.05, function() CheckExecute(ns.CurrentStance()) end)
        end
    end
    local up = ReadExecuteRange(stance)
    if up and not executeUp then
        OnTrigger("execute", math.huge) -- lasts until it's seen to end
    elseif not up and executeUp then
        EndOpening("execute")
    end
    executeUp = up
    if ns.WatchIcon and ns.ExecuteWatch() then ns.WatchIcon("execute") end
end

-- Execute in a stance it can't be cast in (Defensive), ticked for it: the game
-- never says it's usable there and the target's health is secret, but the
-- secret health can still drive what's drawn (verified in-game). So the icon
-- is shown with its alpha set from the target's health through a "below 20%"
-- curve: it appears below 20% without the addon ever knowing. Only the icon:
-- no sound or text, since nothing tells the addon when it happens.
local executeCurve

-- A step curve made by `create` (C_CurveUtil.CreateCurve or CreateColorCurve):
-- `below` under `at`, `above` from `at` up. Nil if the game can't make one.
local function StepCurve(create, at, below, above)
    if not (create and Enum.LuaCurveType) then return nil end
    local ok, curve = pcall(create)
    if ok and curve and pcall(curve.SetType, curve, Enum.LuaCurveType.Step)
        and pcall(curve.AddPoint, curve, 0, below)
        and pcall(curve.AddPoint, curve, at, above) then
        return curve
    end
end

function ns.ExecuteCurve()
    if executeCurve == nil then
        -- Below 20%: shown; 20% and up: hidden.
        executeCurve = C_CurveUtil and StepCurve(C_CurveUtil.CreateCurve, 0.2, 1, 0) or false
    end
    return executeCurve or nil
end

-- Whether the Execute icon should follow the target's health now.
function ns.ExecuteWatch()
    if not ns.AlertsAllowed() then return false end
    if executeUp or not state.execute.spellID then return false end
    local cfg = ns.Config("execute")
    if not (cfg.enabled and cfg.showIcon) then return false end
    local stance = ns.CurrentStance()
    if not stance or ns.ABILITY_BY_KEY.execute.castIn[stance] or not cfg.stances[stance] then return false end
    if not SafeUnit(UnitExists, "target") or SafeUnit(UnitIsDeadOrGhost, "target") then return false end
    if SafeUnit(UnitCanAttack, "player", "target") == false then return false end
    return UnitHealthPercent ~= nil and ns.ExecuteCurve() ~= nil
end

-- The icon's alpha for the target's health: 1 below 20%, 0 otherwise. A
-- secret value on this client, for handing straight to SetAlpha.
function ns.ExecuteAlpha()
    local curve = ns.ExecuteCurve()
    if not (curve and UnitHealthPercent) then return nil end
    local ok, alpha = pcall(UnitHealthPercent, "target", false, curve)
    if ok then return alpha end
end

-- The rage threshold. Rage is a secret value on this client too, but like the
-- target's health it can drive what's drawn: the game puts the player's rage
-- through a step curve and the result goes straight to the icon, unread. A
-- warrior's rage tops out at 100, so its percent is the rage itself.
local rageCurves = {} -- [abilityKey] = the curve and the settings it was made for

local function BuildRageCurve(cfg)
    if not C_CurveUtil then return nil end
    local at = cfg.rageThreshold / 100
    if cfg.rageLook ~= "tint" then return StepCurve(C_CurveUtil.CreateCurve, at, 0, 1) end
    if not CreateColor then return nil end
    local c = cfg.rageColor
    return StepCurve(C_CurveUtil.CreateColorCurve, at, CreateColor(c.r, c.g, c.b, 1), CreateColor(1, 1, 1, 1))
end

local function RageCurve(abilityKey, cfg)
    local c, color = rageCurves[abilityKey], cfg.rageColor
    if not (c and c.threshold == cfg.rageThreshold and c.look == cfg.rageLook
        and c.r == color.r and c.g == color.g and c.b == color.b) then
        c = {
            threshold = cfg.rageThreshold, look = cfg.rageLook, r = color.r, g = color.g, b = color.b,
            curve = BuildRageCurve(cfg) or false,
        }
        rageCurves[abilityKey] = c
    end
    return c.curve or nil
end

-- How the ability's icon should look for the player's rage: "tint" and a
-- colour (white from the threshold up), or "fade" and an alpha (1 from the
-- threshold up). Both values are secret on this client, for handing straight
-- to the icon. Nil when the threshold is off or the game can't say.
function ns.RageLook(abilityKey)
    local cfg = ns.Config(abilityKey)
    if not cfg.rageEnabled or not UnitPowerPercent then return nil end
    local curve = RageCurve(abilityKey, cfg)
    if not curve then return nil end
    local ok, value = pcall(UnitPowerPercent, "player", Enum.PowerType.Rage, false, curve)
    if not ok or value == nil then return nil end
    return cfg.rageLook, value
end

-- A new target starts over: its health has nothing to do with the last one's.
local function OnTargetChanged()
    targetEpoch = targetEpoch + 1
    targetChangedAt = GetTime()
    if executeUp then
        executeUp = false
        EndOpening("execute")
    end
end

-- Casting the ability uses up its opening and hides its text and icon. The
-- next real trigger starts a new opening; until this one would have run out,
-- the ability turning usable again (stance switch) doesn't.
local spellOwner = {} -- [spellID] = abilityKey
for _, ability in ipairs(ns.ABILITIES) do
    for _, id in ipairs(ability.ids) do spellOwner[id] = ability.key end
end

local function OnSpellCast(spellID)
    if not Readable(spellID) then return end
    local key = spellOwner[spellID]
    -- Execute stays up while the target is low enough to cast it again.
    if not key or ns.ABILITY_BY_KEY[key].untimed then return end
    EndOpening(key)
    -- Victory Rush's usability follows the buff, so after a short grace period
    -- it turning usable again means another kill.
    state[key].consumedUntil = GetTime() + (key == "victoryrush" and 1 or ns.Duration(key))
    if ns.HideAlert then ns.HideAlert(key) end
    -- Its sound goes with the icon, once it has had its minimum play time.
    -- (Overpower stays "active" while its combo point still reads, so the
    -- watcher alone could lag behind the cast.)
    ns.StopAlertSound(key)
end

-- Whether the ability's opening is up, in any stance. Keeps the text and icon
-- up while this is true.
function ns.IsActive(abilityKey)
    if not ns.AlertsAllowed() then return false end
    if abilityKey == "overpower" and ns.TargetOnly() then
        -- Another mob's opening: nothing to show or glow. Not known yet:
        -- whatever is showing stays.
        local onTarget = OverpowerOnTarget()
        if onTarget == false or (onTarget == nil and not state.overpower.alerted) then return false end
    end
    if InOpening(abilityKey) then return true end
    -- Victory Rush's opening runs to the buff's own end time.
    if abilityKey == "victoryrush" then return false end
    return abilityKey == "overpower" and comboPoints > 0 and not comboStale
end

-- Seconds left in the current opening, or nil if there isn't one. Drives
-- the countdown.
function ns.GetRemaining(abilityKey)
    if not InOpening(abilityKey) then return nil end
    return state[abilityKey].activeUntil - GetTime()
end

local function StartTicker()
    if not ticker then ticker = C_Timer.NewTicker(0.1, Check) end
end

local function StopTicker()
    if ticker then ticker:Cancel(); ticker = nil end
end

-- Combat ended with "only in combat" on (or it was just turned on outside
-- combat): hide every alert. An opening still up alerts again next combat.
local function HideAllAlerts()
    for _, ability in ipairs(ns.ABILITIES) do
        state[ability.key].alerted = false
        if ns.HideAlert then ns.HideAlert(ability.key) end
    end
end

function ns.SetCombatOnly(value)
    ns.General().combatOnly = value and true or false
    if not ns.AlertsAllowed() then HideAllAlerts() end
    Check()
end

local function Refresh()
    for _, ability in ipairs(ns.ABILITIES) do
        local st = state[ability.key]
        st.spellID = FindKnownRank(ability)
        st.wasUsable = ns.IsUsable(ability.key)
    end
    -- Take the current values without alerting on an opening already up.
    comboPoints = ReadComboPoints() or 0
    victorious = (ReadVictorious() or false) ~= false
end

local SPEC_EVENTS = {
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
}
local SPEC_EVENT = {}
for _, e in ipairs(SPEC_EVENTS) do SPEC_EVENT[e] = true end

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON_NAME then return end
        LoadSettings()
        if ns.InitDisplay then ns.InitDisplay() end
        if ns.InitActionBars then ns.InitActionBars() end
        if ns.CreateOptions then ns.CreateOptions() end
        self:UnregisterEvent("ADDON_LOADED")
        return
    end

    if event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        if class ~= "WARRIOR" then return end
        Refresh()
        -- Before the talent-set check, which can switch profile and so
        -- re-apply the Extras reminders.
        if ns.InitExtras then ns.InitExtras() end
        -- Fonts from addons that loaded after this one are available now.
        if ns.ApplyFont then ns.ApplyFont() end
        -- Talents may have been swapped since the settings were saved.
        ns.CheckSpec()
        -- Any of these may come with a talent set swap.
        for _, e in ipairs(SPEC_EVENTS) do pcall(self.RegisterEvent, self, e) end
        self:RegisterEvent("SPELLS_CHANGED")
        self:RegisterEvent("SPELL_UPDATE_USABLE")
        self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        self:RegisterEvent("ACTIONBAR_UPDATE_USABLE")
        self:RegisterEvent("PLAYER_TARGET_CHANGED")
        self:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        -- Every unit: mobs' dodges are reported on their nameplate units.
        self:RegisterEvent("UNIT_COMBAT")
        pcall(self.RegisterUnitEvent, self, "UNIT_POWER_UPDATE", "player")
        pcall(self.RegisterUnitEvent, self, "UNIT_SPELLCAST_SUCCEEDED", "player")
        pcall(self.RegisterUnitEvent, self, "UNIT_AURA", "player")
        pcall(self.RegisterUnitEvent, self, "UNIT_HEALTH", "target")
        pcall(self.RegisterEvent, self, "NAME_PLATE_UNIT_ADDED")
        pcall(self.RegisterEvent, self, "NAME_PLATE_UNIT_REMOVED")
        inCombat = UnitAffectingCombat("player") and true or false
        if inCombat then StartTicker() end
        return
    end

    if event == "SPELLS_CHANGED" then
        ns.CheckSpec()
        Refresh()
    elseif SPEC_EVENT[event] then
        ns.CheckSpec()
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        -- Events can lag; check lightly while in combat as a backstop.
        StartTicker()
        Check() -- alerts held back out of combat show now
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
        StopTicker()
        if not ns.AlertsAllowed() then HideAllAlerts() end
        Check()
    elseif event == "UNIT_COMBAT" then
        local unit, action, flagText = ...
        if not (Readable(unit) and Readable(action)) then return end
        if unit == "player" then
            OnPlayerCombat(action, flagText)
        elseif action == "DODGE" and type(unit) == "string" then
            if unit == "target" or unit:find("^nameplate%d") then OnMobDodge(unit) end
            if unit == "target" then OnTargetDodge() end
        end
    elseif event == "UNIT_POWER_UPDATE" then
        local unit, powerType = ...
        if unit == "player" and powerType == "COMBO_POINTS" then OnComboPointsChanged() end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if unit == "player" then
            NoteCast(spellID)
            OnSpellCast(spellID)
        end
    elseif event == "UNIT_AURA" then
        if ... == "player" then CheckVictorious() end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        OnNameplateAdded(...)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        OnNameplateRemoved(...)
    elseif event == "PLAYER_TARGET_CHANGED" then
        OnTargetChanged()
        Check()
    else
        Check()
    end
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

--------------------------------------------------------------------------------
-- Slash command
--------------------------------------------------------------------------------

local ABILITY_ALIASES = {
    op = "overpower", overpower = "overpower",
    rev = "revenge", revenge = "revenge",
    vr = "victoryrush", victoryrush = "victoryrush", victory = "victoryrush",
    ex = "execute", exe = "execute", execute = "execute",
}

-- The reminders' names, only for opening their pages (/opa shout): test,
-- toggle, unlock and lock take abilities only.
local REMINDER_ALIASES = {
    shout = "battleShout", battleshout = "battleShout",
    weapon = "weaponEnhancement", weaponenhancement = "weaponEnhancement",
}

local function Print(text)
    print("|cffff6619" .. L.ADDON_TITLE .. "|r " .. text)
end
ns.Print = Print

SLASH_OVERPOWERALERT1 = "/opa"
SLASH_OVERPOWERALERT2 = "/overpoweralert"
SlashCmdList.OVERPOWERALERT = function(msg)
    local cmd, arg = strlower(strtrim(msg or "")):match("^(%S*)%s*(.-)$")
    if cmd == "shoutprobe" and ns.ToggleShoutProbe then -- TEMPORARY, see the probe in Extras.lua
        ns.ToggleShoutProbe(arg)
        return
    end
    if cmd == "dodgeprobe" and ns.ToggleDodgeProbe then -- TEMPORARY, see the probe in Extras.lua
        ns.ToggleDodgeProbe()
        return
    end
    local abilityKey = ABILITY_ALIASES[arg]
    if arg ~= "" and not abilityKey then
        Print(L.UNKNOWN_ABILITY:format(arg))
        return
    end

    if cmd == "test" then
        ns.PreviewAlert(abilityKey or "overpower")
        if ns.Config(abilityKey or "overpower").barGlow and ns.PreviewBarGlow then
            ns.PreviewBarGlow(abilityKey or "overpower")
        end
    elseif cmd == "toggle" then
        local keys = {}
        for _, ability in ipairs(ns.ABILITIES) do
            if not abilityKey or abilityKey == ability.key then keys[#keys + 1] = ability.key end
        end
        -- With several, turn them all off if any is on, otherwise all on.
        local anyOn = false
        for _, k in ipairs(keys) do anyOn = anyOn or ns.Config(k).enabled end
        for _, k in ipairs(keys) do
            ns.Config(k).enabled = not anyOn
            Print((anyOn and L.ALERT_DISABLED or L.ALERT_ENABLED):format(ns.ABILITY_BY_KEY[k].name))
        end
    elseif cmd == "unlock" or cmd == "move" then
        ns.SetUnlocked(abilityKey, nil, true)
    elseif cmd == "lock" then
        if not abilityKey and ns.StopArranging then ns.StopArranging() end
        ns.SetUnlocked(abilityKey, nil, false)
    elseif cmd == "probe" then -- TEMPORARY, see the probe below
        ns.ToggleProbe()
    elseif cmd == "glowprobe" then -- TEMPORARY, see the glow probe below
        ns.ToggleGlowProbe()
    elseif cmd == "btprobe" then -- TEMPORARY, see the Bloodthrill probe below
        ns.ToggleBloodthrillProbe()
    elseif ns.OpenOptions then
        -- An alert's name opens its page; anything else, the list.
        ns.OpenOptions(ABILITY_ALIASES[cmd] or REMINDER_ALIASES[cmd])
    end
end

--------------------------------------------------------------------------------
-- TEMPORARY probe (/opa probe): which enemy's dodge gives the Overpower combo
-- point, and what happens to the combo point when the target changes. Prints
-- to chat; secret values print as <secret>. Remove once answered.
--------------------------------------------------------------------------------

do
    local probe, t0, lastPrinted, lastUsable
    local OVERPOWER_IDS = {}
    for _, id in ipairs(ns.ABILITY_BY_KEY.overpower.ids) do OVERPOWER_IDS[id] = true end

    local function Show(v)
        if issecretvalue and issecretvalue(v) then return "<secret>" end
        return tostring(v)
    end

    local function Out(text)
        print(string.format("|cffff6619OPA|r %.2f %s", GetTime() - t0, text))
    end

    -- Whether `unit` is the current target: yes / no / <secret>.
    local function IsTarget(unit)
        local ok, same = pcall(UnitIsUnit, unit, "target")
        if not ok then return "?" end
        if issecretvalue and issecretvalue(same) then return "<secret>" end
        return same and "yes" or "no"
    end

    local function Name(unit)
        local ok, name = pcall(UnitName, unit)
        return ok and Show(name) or "?"
    end

    -- The nameplate token showing the target, if any.
    local function TargetPlate()
        for i = 1, 40 do
            local unit = "nameplate" .. i
            if UnitExists(unit) and IsTarget(unit) == "yes" then return unit end
        end
        return "none"
    end

    -- Combo points two ways: the player's power (what the addon reads) and
    -- the old per-target API, if this client has it.
    local function Combo()
        local ok1, power = pcall(UnitPower, "player", 4)
        local onTarget = "n/a"
        if GetComboPoints then
            local ok2, v = pcall(GetComboPoints, "player", "target")
            onTarget = ok2 and Show(v) or "err"
        end
        return "power=" .. (ok1 and Show(power) or "err") .. " onTarget=" .. onTarget
    end

    local function Usable()
        local id = ns.GetSpellID("overpower")
        if not id then return "unknown" end
        local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, id)
        if not ok then return "err" end
        return Show(usable) .. "/" .. Show(noPower)
    end

    local function Poll()
        local combo = Combo()
        if combo ~= lastPrinted then
            Out("COMBO " .. combo)
            lastPrinted = combo
        end
        local usable = Usable()
        if usable ~= lastUsable then
            Out("OP usable=" .. usable)
            lastUsable = usable
        end
    end

    local function OnEvent(_, event, ...)
        if event == "UNIT_COMBAT" then
            local unit, action, flagText = ...
            if unit == "player" then return end -- the enemy side is what we want
            local a = Show(action)
            if a ~= "DODGE" and a ~= "<secret>" then return end
            Out(string.format("DODGE unit=%s target=%s name=%s flag=%s",
                Show(unit), IsTarget(unit), Name(unit), Show(flagText)))
        elseif event == "PLAYER_TARGET_CHANGED" then
            Out(string.format("TARGET -> %s plate=%s %s", Name("target"), TargetPlate(), Combo()))
            C_Timer.After(0.1, function() if probe then Out("  +0.1s " .. Combo()) end end)
            C_Timer.After(0.5, function() if probe then Out("  +0.5s " .. Combo()) end end)
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local unit, _, spellID = ...
            if unit == "player" and not (issecretvalue and issecretvalue(spellID)) and OVERPOWER_IDS[spellID] then
                Out("CAST Overpower on " .. Name("target") .. " " .. Combo())
            end
        elseif event == "UI_ERROR_MESSAGE" then
            local _, message = ...
            Out("ERROR " .. Show(message))
        end
        Poll()
    end

    function ns.ToggleProbe()
        if probe then
            probe:UnregisterAllEvents()
            probe:SetScript("OnUpdate", nil)
            probe = nil
            print("|cffff6619OPA|r probe off")
            return
        end
        t0, lastPrinted, lastUsable = GetTime(), nil, nil
        probe = CreateFrame("Frame")
        probe:RegisterEvent("UNIT_COMBAT") -- every unit, nameplates included
        probe:RegisterEvent("PLAYER_TARGET_CHANGED")
        probe:RegisterEvent("UI_ERROR_MESSAGE")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_SPELLCAST_SUCCEEDED", "player")
        probe:SetScript("OnEvent", OnEvent)
        local elapsed = 0
        probe:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed < 0.1 then return end
            elapsed = 0
            Poll()
        end)
        print("|cffff6619OPA|r probe on (/opa probe again to stop). " .. Combo())
    end
end

--------------------------------------------------------------------------------
-- TEMPORARY probe (/opa glowprobe): whether the game raises Blizzard's proc
-- glow (spell activation overlay) for our abilities, which would mark every
-- new opening even while the spell stays usable. Logs, next to each other:
--   GLOW+ / GLOW-   SPELL_ACTIVATION_OVERLAY_GLOW_SHOW / _HIDE (any spell)
--   OVERLAY         IsSpellOverlayed for each ability, when it changes
--   HIT             your own blocks / dodges / parries / partial blocks
--   USABLE / CD     each ability's usability and cooldown, when they change
--   CAST / ALERT    casting one of them, and this addon alerting
-- Remove once answered.
--------------------------------------------------------------------------------

do
    local probe, t0
    local last = {}

    local function Show(v)
        if issecretvalue and issecretvalue(v) then return "<secret>" end
        return tostring(v)
    end

    local function Out(text)
        print(string.format("|cff33ccffOPA glow|r %.2f %s", GetTime() - t0, text))
    end

    local function SpellLabel(id)
        if issecretvalue and issecretvalue(id) then return "<secret>" end
        local owner
        for _, ability in ipairs(ns.ABILITIES) do
            for _, aid in ipairs(ability.ids) do
                if aid == id then owner = ability.name end
            end
        end
        local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
        return string.format("%s (%s)%s", tostring(id), Show(name), owner and (" = " .. owner) or "")
    end

    local function Changed(key, value, text)
        if last[key] ~= value then
            last[key] = value
            Out(text)
        end
    end

    local function Poll()
        local ISO = C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed
            or IsSpellOverlayed
        for _, ability in ipairs(ns.ABILITIES) do
            local id = ns.GetSpellID(ability.key)
            if id then
                local name = ability.name
                if ISO then
                    local ok, lit = pcall(ISO, id)
                    local v = ok and Show(lit) or "err"
                    Changed(name .. "overlay", v, string.format("OVERLAY %s = %s", name, v))
                end
                local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, id)
                local u = ok and (Show(usable) .. "/" .. Show(noPower)) or "err"
                Changed(name .. "usable", u, string.format("USABLE %s = %s", name, u))
                local cd = ns.OnCooldown(ability.key) and "on cooldown" or "ready"
                Changed(name .. "cd", cd, string.format("CD %s %s", name, cd))
            end
        end
    end

    local function OnEvent(_, event, ...)
        if event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
            local spellID = ...
            Out((event:sub(-4) == "SHOW" and "GLOW+ " or "GLOW- ") .. SpellLabel(spellID))
        elseif event == "UNIT_COMBAT" then
            local _, action, flagText = ...
            local a, f = Show(action), Show(flagText)
            if a == "BLOCK" or a == "DODGE" or a == "PARRY" or a == "<secret>"
                or f == "BLOCK" or f == "BLOCK_REDUCED" or f == "<secret>" then
                Out(string.format("HIT you %s flag=%s", a, f))
            end
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local _, _, spellID = ...
            local label = SpellLabel(spellID)
            if label:find(" = ") then Out("CAST " .. label) end
        end
        Poll()
    end

    -- Log the addon's own alerts too, to line them up with the glow.
    local realAlert
    local function LoggedAlert(abilityKey, ...)
        if probe then Out("ALERT " .. ns.ABILITY_BY_KEY[abilityKey].name) end
        return realAlert(abilityKey, ...)
    end

    function ns.ToggleGlowProbe()
        if probe then
            probe:UnregisterAllEvents()
            probe:SetScript("OnUpdate", nil)
            probe = nil
            if ns.PreviewAlert == LoggedAlert then ns.PreviewAlert = realAlert end
            print("|cff33ccffOPA glow|r probe off")
            return
        end
        t0 = GetTime()
        wipe(last)
        probe = CreateFrame("Frame")
        probe:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
        probe:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_COMBAT", "player")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_SPELLCAST_SUCCEEDED", "player")
        probe:SetScript("OnEvent", OnEvent)
        local elapsed = 0
        probe:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed < 0.1 then return end
            elapsed = 0
            Poll()
        end)
        realAlert = ns.PreviewAlert
        ns.PreviewAlert = LoggedAlert
        print("|cff33ccffOPA glow|r probe on (/opa glowprobe again to stop)")
        Poll()
    end
end

--------------------------------------------------------------------------------
-- TEMPORARY probe (/opa btprobe): what a Bloodthrill proc (talent 1289682,
-- "Proc Trigger Spell" -> Overpower 1282733) looks like to an addon. Its
-- tooltip: main hand hits on a target with your Rend have a 15% chance to
-- "allow an activation of Overpower". Does that window come as the same
-- combo point a dodge gives (then the addon already alerts in every stance),
-- only as Overpower turning usable (Battle Stance only), or as something
-- else (a cast, an aura, combat text)? Logs:
--   CAST      every spell the player casts (a proc'd Overpower may show here)
--   AURA+/-   buffs gained or lost (a hidden proc aura may still show)
--   COMBO     the Overpower combo point
--   POWEREVT  every combo point update, changed or not (a refresh?)
--   TARGET    whether the target exists and is dead, and if that's readable
--   USABLE    the player's Overpower and 1282733, when it changes
--   CD        the same two spells' cooldowns, when they change
--   OVERLAY   proc glow state of both; GLOW+/- the glow events
--   FCT       floating combat text events (Bloodthrill has "FCT on cast")
--   DODGE     the target or a nameplate dodging
--   ALERT     this addon alerting
-- Remove once answered.
--------------------------------------------------------------------------------

do
    local BLOODTHRILL, BT_OVERPOWER = 1289682, 1282733
    local probe, t0
    local last = {}

    local function Show(v)
        if issecretvalue and issecretvalue(v) then return "<secret>" end
        return tostring(v)
    end

    local function Out(text)
        print(string.format("|cffcc3333OPA bt|r %.2f %s", GetTime() - t0, text))
    end

    local function SpellLabel(id)
        if issecretvalue and issecretvalue(id) then return "<secret>" end
        local ok, name = pcall(C_Spell.GetSpellName, id)
        local tag = ""
        if id == BLOODTHRILL then
            tag = " = BLOODTHRILL"
        elseif id == BT_OVERPOWER then
            tag = " = BT OVERPOWER"
        else
            for _, aid in ipairs(ns.ABILITY_BY_KEY.overpower.ids) do
                if aid == id then tag = " = player Overpower" end
            end
        end
        return string.format("%s (%s)%s", tostring(id), ok and Show(name) or "?", tag)
    end

    local function Changed(key, value, text)
        if last[key] ~= value then
            last[key] = value
            Out(text)
        end
    end

    local function Usable(id)
        local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, id)
        return ok and (Show(usable) .. "/" .. Show(noPower)) or "err"
    end

    local function Cooldown(id)
        local ok, info = pcall(C_Spell.GetSpellCooldown, id)
        if not ok or not info then return "none" end
        return string.format("active=%s gcd=%s dur=%s",
            Show(info.isActive), Show(info.isOnGCD), Show(info.duration))
    end

    local function Overlayed(id)
        local ISO = C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed
        if not ISO then return "n/a" end
        local ok, lit = pcall(ISO, id)
        return ok and Show(lit) or "err"
    end

    local function HasAura(id)
        if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return "n/a" end
        local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        if not ok then return "err" end
        return aura and "yes" or "no"
    end

    local function Poll()
        local okc, combo = pcall(UnitPower, "player", 4)
        Changed("combo", okc and Show(combo) or "err", "COMBO " .. (okc and Show(combo) or "err"))
        local ids = { { "OP", ns.GetSpellID("overpower") }, { "BT-OP", BT_OVERPOWER } }
        for _, pair in ipairs(ids) do
            local label, id = pair[1], pair[2]
            if id then
                local u = Usable(id)
                Changed(label .. "u", u, string.format("USABLE %s %d = %s", label, id, u))
                local c = Cooldown(id)
                Changed(label .. "c", c, string.format("CD %s %s", label, c))
                local o = Overlayed(id)
                Changed(label .. "o", o, string.format("OVERLAY %s = %s", label, o))
            end
        end
        for _, id in ipairs({ BLOODTHRILL, BT_OVERPOWER }) do
            local a = HasAura(id)
            Changed("aura" .. id, a, string.format("HASAURA %s = %s", SpellLabel(id), a))
        end
        -- Whether the target's death can be read in combat.
        local oke, exists = pcall(UnitExists, "target")
        local okd, dead = pcall(UnitIsDeadOrGhost, "target")
        local t = string.format("exists=%s dead=%s", oke and Show(exists) or "err", okd and Show(dead) or "err")
        Changed("target", t, "TARGET " .. t)
        local active = ns.IsActive("overpower") and "yes" or "no"
        Changed("active", active, "OPENING (addon) " .. active)
    end

    local function AuraText(aura)
        local ok, id, name = pcall(function() return aura.spellId, aura.name end)
        if not ok then return "err" end
        return string.format("%s name=%s", SpellLabel(id), Show(name))
    end

    local function OnEvent(_, event, ...)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            local _, _, spellID = ...
            Out("CAST " .. SpellLabel(spellID))
        elseif event == "UNIT_AURA" then
            local _, info = ...
            -- In combat the payload's fields are secret: skip them.
            local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
            if info and Plain(info.isFullUpdate) and not info.isFullUpdate then
                if Plain(info.addedAuras) then
                    for _, aura in ipairs(info.addedAuras) do Out("AURA+ " .. AuraText(aura)) end
                end
                if Plain(info.removedAuraInstanceIDs) then
                    for _, inst in ipairs(info.removedAuraInstanceIDs) do Out("AURA- inst=" .. Show(inst)) end
                end
            end
        elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
            local spellID = ...
            Out((event:sub(-4) == "SHOW" and "GLOW+ " or "GLOW- ") .. SpellLabel(spellID))
        elseif event == "COMBAT_TEXT_UPDATE" then
            local kind = ...
            local detail = ""
            if C_CombatText and C_CombatText.GetCurrentEventInfo then
                local ok, a, b = pcall(C_CombatText.GetCurrentEventInfo)
                if ok then detail = " info=" .. Show(a) .. "," .. Show(b) end
            end
            Out("FCT " .. Show(kind) .. detail)
        elseif event == "UNIT_POWER_UPDATE" then
            -- Every combo point update, even one that doesn't change the
            -- value: a proc refreshing the window would show up here.
            local _, powerType = ...
            if powerType == "COMBO_POINTS" then
                local ok, v = pcall(UnitPower, "player", 4)
                Out("POWEREVT combo=" .. (ok and Show(v) or "err"))
            end
        elseif event == "UNIT_COMBAT" then
            local unit, action = ...
            if unit == "player" then return end
            local a = Show(action)
            if a == "DODGE" or a == "<secret>" then
                Out(string.format("DODGE unit=%s action=%s", Show(unit), a))
            end
        end
        Poll()
    end

    -- Log the addon's own alerts too.
    local realAlert
    local function LoggedAlert(abilityKey, ...)
        if probe then Out("ALERT " .. ns.ABILITY_BY_KEY[abilityKey].name) end
        return realAlert(abilityKey, ...)
    end

    local function Describe(id)
        local okKnown, known = pcall(IsPlayerSpell, id)
        local okDesc, desc = pcall(C_Spell.GetSpellDescription, id)
        Out(string.format("%s known=%s", SpellLabel(id), okKnown and Show(known) or "err"))
        Out("  desc: " .. (okDesc and Show(desc) or "err"))
    end

    function ns.ToggleBloodthrillProbe()
        if probe then
            probe:UnregisterAllEvents()
            probe:SetScript("OnUpdate", nil)
            probe = nil
            if ns.PreviewAlert == LoggedAlert then ns.PreviewAlert = realAlert end
            print("|cffcc3333OPA bt|r probe off")
            return
        end
        t0 = GetTime()
        wipe(last)
        probe = CreateFrame("Frame")
        probe:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
        probe:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
        probe:RegisterEvent("COMBAT_TEXT_UPDATE")
        probe:RegisterEvent("UNIT_COMBAT") -- every unit, nameplates included
        pcall(probe.RegisterUnitEvent, probe, "UNIT_SPELLCAST_SUCCEEDED", "player")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_AURA", "player")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_POWER_UPDATE", "player")
        probe:SetScript("OnEvent", OnEvent)
        local elapsed = 0
        probe:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed < 0.1 then return end
            elapsed = 0
            Poll()
        end)
        realAlert = ns.PreviewAlert
        ns.PreviewAlert = LoggedAlert
        print("|cffcc3333OPA bt|r probe on (/opa btprobe again to stop)")
        Describe(BLOODTHRILL)
        Describe(BT_OVERPOWER)
        -- Descriptions can be empty until the spell data loads.
        C_Timer.After(1.0, function()
            if not probe then return end
            Describe(BLOODTHRILL)
            Describe(BT_OVERPOWER)
        end)
        Poll()
    end
end
