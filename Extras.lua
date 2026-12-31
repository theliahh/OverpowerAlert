local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua

-- Extras tab: reminders that aren't procs. Each is an icon that stays up while
-- its condition holds, rather than an alert that fades out, so these icons are
-- separate from Display.lua's ability elements. Both can be unlocked to move,
-- reset and previewed from the Extras tab; positions and sizes live in the
-- profile (ns.BattleShoutConfig, ns.WeaponEnhancementConfig, ns.SpearingStrikeConfig).
--
-- A middle-click dismisses a reminder: it stays hidden until a fight that
-- starts after the dismissal ends, the UI reloads, or its own buff is renewed.
-- With "hide in rested areas" on (ns.ExtrasConfig().hideRested), every
-- reminder also hides while the player is resting; with "hide outside
-- instances" on (hideOutsideInstances), while the player isn't in a dungeon,
-- raid, battleground or arena.

local TICK = 0.5         -- seconds between re-checks of time-based changes
local PREVIEW_TIME = 3   -- seconds a preview stays up
local TIMER_TICK = 0.1   -- seconds between redraws of a countdown
local SAMPLE_LEFT = 25   -- seconds a preview or unlocked icon's countdown shows
-- Reminders stay up for long stretches, so they sit under the game's windows
-- (quest log, bags, character: MEDIUM) rather than over them like the alerts.
local STRATA = "LOW"

--------------------------------------------------------------------------------
-- State shared by the reminders
--------------------------------------------------------------------------------

local icons = {}         -- [key] = icon (see CreateIcon)
local ready = false      -- frames built (ns.InitExtras ran: warriors, after login)
local fighting = false   -- between PLAYER_REGEN_DISABLED and PLAYER_REGEN_ENABLED

local Readable, IsKnown = ns.Readable, ns.IsKnown

-- In combat, or about to be: InCombatLockdown() is still false while
-- PLAYER_REGEN_DISABLED is being handled.
local function InCombat()
    return fighting or InCombatLockdown()
end

-- Hidden by where the player is: "hide in rested areas" is on and they're in
-- one (an inn, a city), or "hide outside instances" is on and they aren't in
-- one. Previews and unlocked icons still show.
local function HiddenByPlace()
    local cfg = ns.ExtrasConfig()
    if cfg.hideRested and IsResting and IsResting() then return true end
    if cfg.hideOutsideInstances and IsInInstance and not IsInInstance() then return true end
    return false
end

--------------------------------------------------------------------------------
-- A movable reminder icon. Positions are saved by hand (the client's layout
-- cache is kept out of it), as for the ability icons.
--------------------------------------------------------------------------------

local function SetGlow(icon, style)
    if icon.glowStyle == style then return end
    icon.glowStyle = style
    if style and style ~= "none" then
        if ns.StartGlow then ns.StartGlow(icon.frame, style) end
    elseif ns.StopGlow then
        ns.StopGlow(icon.frame)
    end
end

--------------------------------------------------------------------------------
-- Grouped (Extras tab, "iconLayout" = "group"): the reminder icons that are up
-- sit in one row or column from the group's spot, like the proc icons' group
-- but with a spot and settings of their own (ns.ExtrasConfig). They're in the
-- order they came up and close up when one goes. While unlocked, a
-- highlighted handle over the group drags it, and every enabled reminder shows.
--
-- The Weapon Enhancement button is anchored to the group's spot, which makes
-- the spot as locked in combat as the button: it only moves out of combat.
--------------------------------------------------------------------------------

local ORDER = {} -- every icon, in the order they were made
local group = { unlocked = false, joined = 0 } -- and anchor, handle
local GROUP_X, GROUP_Y = 0, -150 -- the group's default spot, from the screen centre

local function Grouped()
    return ns.ExtrasConfig().iconLayout == "group"
end

local function ApplyGroupPosition()
    local anchor = group.anchor
    if not anchor then return end
    if InCombatLockdown() then
        group.positionPending = true
        return
    end
    group.positionPending = false
    anchor:ClearAllPoints()
    local pos = ns.ExtrasConfig().groupPos
    if pos then
        anchor:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        anchor:SetPoint("CENTER", UIParent, "CENTER", GROUP_X, GROUP_Y)
    end
end

-- Puts every icon that's up where it belongs in the group. Runs whenever one
-- shows or hides, changes size, or the group's settings change.
local function LayoutGroup()
    local anchor = group.anchor
    if not anchor or not Grouped() then return end
    local extras = ns.ExtrasConfig()
    local grow = ns.GROUP_GROW[extras.groupGrow] or ns.GROUP_GROW.RIGHT
    local gap = tonumber(extras.groupSpacing) or 0

    -- The icons that are up, oldest first.
    local items, total = {}, 0
    for _, icon in ipairs(ORDER) do
        if icon.frame:IsShown() then
            if not icon.groupJoined then
                group.joined = group.joined + 1
                icon.groupJoined = group.joined
            end
            local size = icon.config().iconSize
            total = total + size + (#items > 0 and gap or 0)
            items[#items + 1] = { icon = icon, size = size }
        else
            icon.groupJoined = nil
        end
    end
    table.sort(items, function(a, b) return a.icon.groupJoined < b.icon.groupJoined end)

    -- Each icon's centre, as a distance along the growing direction. The
    -- first sits on the spot; a centered group has its middle there.
    local lo, hi, across = -32, 32, 64
    if #items > 0 then
        local edge = grow.centered and -total / 2 or -items[1].size / 2
        lo, hi, across = edge, edge, 0
        for _, item in ipairs(items) do
            local centre = edge + item.size / 2
            if item.icon.protected and InCombatLockdown() then
                item.icon.layoutPending = true
            else
                item.icon.frame:ClearAllPoints()
                item.icon.frame:SetPoint("CENTER", anchor, "CENTER", grow[1] * centre, grow[2] * centre)
            end
            edge = edge + item.size + gap
            hi = edge - gap
            across = math.max(across, item.size)
        end
    end

    -- The drag handle covers the whole group.
    local pad, half = 6, across / 2
    local x1, x2, y1, y2 = -half, half, -half, half
    if grow[1] ~= 0 then
        x1, x2 = math.min(grow[1] * lo, grow[1] * hi), math.max(grow[1] * lo, grow[1] * hi)
    else
        y1, y2 = math.min(grow[2] * lo, grow[2] * hi), math.max(grow[2] * lo, grow[2] * hi)
    end
    group.handle:ClearAllPoints()
    group.handle:SetPoint("BOTTOMLEFT", anchor, "CENTER", x1 - pad, y1 - pad)
    group.handle:SetPoint("TOPRIGHT", anchor, "CENTER", x2 + pad, y2 + pad)
end

local function ApplyPosition(icon)
    local f = icon.frame
    if icon.protected and InCombatLockdown() then
        icon.layoutPending = true
        return
    end
    icon.layoutPending = false
    local cfg = icon.config()
    f:SetSize(cfg.iconSize, cfg.iconSize)
    if icon.handLabel then
        ns.SetFont(icon.handLabel, math.max(10, math.floor(cfg.iconSize * 0.25)), "OUTLINE")
    end
    if Grouped() then
        LayoutGroup() -- places it if it's up; it's placed when it shows otherwise
    else
        f:ClearAllPoints()
        local pos = cfg.iconPos
        if pos then
            f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        else
            f:SetPoint("CENTER", UIParent, "CENTER", icon.defaultX, icon.defaultY)
        end
    end
    -- Glows are sized when they start: stop any that's up, and the next
    -- update starts it again at the new size if it's still wanted.
    SetGlow(icon, nil)
end

-- "1:45" above a minute, whole seconds below it.
local function FormatLeft(left)
    local s = math.ceil(left)
    if s > 60 then return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
    return tostring(s)
end

-- Draws the countdown to `icon.timerEnds` (a GetTime(); nil: none). Unlocked,
-- it shows a sample to place the icon by.
local function ShowTimeLeft(icon)
    local fs = icon.timer
    if not fs then return end
    local text
    if icon.unlocked then
        text = FormatLeft(SAMPLE_LEFT)
    elseif icon.timerEnds then
        local left = icon.timerEnds - GetTime()
        if left > 0 then text = FormatLeft(left) end
    end
    if text then fs:SetText(text) end
    fs:SetShown(text ~= nil)
end

local function Previewing(icon)
    return GetTime() < icon.previewUntil
end

-- Middle-click. A Weapon Enhancement button can't hide in combat, but it's
-- never up then.
local function Dismiss(icon)
    if icon.unlocked or Previewing(icon) then return end
    if icon.protected and InCombatLockdown() then return end
    icon.dismissed, icon.foughtSince = true, false
    if GameTooltip:IsOwned(icon.frame) then GameTooltip:Hide() end
    icon.update()
end

-- Click-through icons catch the middle button on a layer that lets the other
-- buttons through. That routing can't be set in combat, so an icon made in
-- combat (a reload mid-fight) can't be dismissed until the fight ends.
local function RouteCatcher(icon)
    local c = icon.catcher
    if not c or c.routed or InCombatLockdown() then return end
    c:SetPassThroughButtons("LeftButton", "RightButton")
    if c.SetMouseClickEnabled then
        c:SetMouseClickEnabled(true)
        c:SetMouseMotionEnabled(false) -- the world under it still gets mouseover
    else
        c:EnableMouse(true)
    end
    c.routed = true
end

-- `opts`: key, name (global frame name), label (for the move hint),
-- defaultX/Y (offset from the screen centre), config (returns its settings),
-- template (a secure template makes it a protected button), timer (true:
-- it can show a countdown).
local function CreateIcon(opts)
    local protected = opts.template ~= nil
    local f = CreateFrame(protected and "Button" or "Frame", opts.name, UIParent, opts.template)
    f:SetFrameStrata(STRATA)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f:RegisterForDrag("LeftButton")
    f:Hide()

    local icon = {
        key = opts.key, frame = f, config = opts.config, protected = protected,
        defaultX = opts.defaultX, defaultY = opts.defaultY,
        unlocked = false, previewUntil = 0,
        dismissed = false, foughtSince = false, -- see Dismiss
    }

    local border = f:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0, 0, 0, 1)
    icon.border = border
    local texture = f:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints()
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.texture = texture
    icon.texture = texture

    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetPoint("TOPLEFT", -6, 6)
    bg:SetPoint("BOTTOMRIGHT", 6, -6)
    bg:SetColorTexture(0, 0.5, 1, 0.35)
    bg:Hide()
    icon.bg = bg

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", f, "BOTTOM", 0, -8)
    hint:SetText(L.MOVE_ICON_HINT:format(opts.label))
    hint:Hide()
    icon.hint = hint

    if opts.timer then
        -- On a layer of its own so it sits above any glow.
        local layer = CreateFrame("Frame", nil, f)
        layer:SetAllPoints()
        layer:SetFrameLevel(f:GetFrameLevel() + 20)
        local timer = layer:CreateFontString(nil, "OVERLAY")
        timer:SetTextColor(1, 1, 1)
        ns.SetFont(timer, 20, "THICKOUTLINE") -- sized and placed by ns.ApplyExtras
        timer:Hide()
        f.timer = timer
        icon.timer = timer
        local since = 0
        f:SetScript("OnUpdate", function(_, elapsed)
            since = since + elapsed
            if since < TIMER_TICK then return end
            since = 0
            ShowTimeLeft(icon)
        end)
    end

    f:SetScript("OnDragStart", function(self)
        if icon.unlocked and not (icon.protected and InCombatLockdown()) then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if not icon.unlocked then return end
        local point, _, relPoint, x, y = self:GetPoint(1)
        icon.config().iconPos = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
    end)
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and icon.unlocked then ns.SetExtrasUnlocked(icon.key, false) end
        if button == "MiddleButton" then Dismiss(icon) end
    end)
    if not protected then
        local catcher = CreateFrame("Frame", nil, f)
        catcher:SetAllPoints()
        catcher:SetFrameLevel(f:GetFrameLevel() + 1)
        catcher:SetScript("OnMouseUp", function(_, button)
            if button == "MiddleButton" then Dismiss(icon) end
        end)
        icon.catcher = catcher
        RouteCatcher(icon)
    end
    f:HookScript("OnShow", function() LayoutGroup() end)
    f:HookScript("OnHide", function()
        SetGlow(icon, nil)
        LayoutGroup() -- the others close up
    end)
    -- Click-through until unlocked, unless it's a button to click.
    f:EnableMouse(protected)

    icons[opts.key] = icon
    ORDER[#ORDER + 1] = icon
    ApplyPosition(icon)
    return icon
end

--------------------------------------------------------------------------------
-- Battle Shout: grey while the buff is missing, full colour while it's up,
-- glowing with 30 seconds or less left. Any rank and any caster counts.
--
-- In combat, and for the whole of a PvP match, the game hides the player's
-- auras from addons, so the state is an expiry time fed by two sources: a
-- readable aura wins; otherwise the player's own cast (its spell ID is
-- readable) restarts the timer from ShoutDuration(). The next readable aura
-- corrects any guess.
--------------------------------------------------------------------------------

local BATTLE_SHOUT_RANKS = { 25289, 11551, 11550, 11549, 6192, 5242, 6673 }
local IS_BATTLE_SHOUT = {}
for _, id in ipairs(BATTLE_SHOUT_RANKS) do IS_BATTLE_SHOUT[id] = true end
local BATTLE_SHOUT_ICON = 132333 -- Ability_Warrior_BattleShout
local EXPIRING = 30              -- seconds left at which it glows
local BASE_DURATION = 180        -- without Permanence
-- The Permanence legacy talent: each of its 2 ranks adds half the duration.
local PERMANENCE_TREE, PERMANENCE_NODE, PERMANENCE_PER_RANK = 1189, 110316, 0.5

local shoutExpires = 0           -- GetTime() the buff runs out; 0: not up
local shoutKnown = false
local permanence                 -- rank last read; nil: never readable
local permanenceChanged = -math.huge -- GetTime() it was last seen to change

local function ReadPermanence()
    if not (C_Traits and C_Traits.GetConfigIDByTreeID and C_Traits.GetNodeInfo) then return nil end
    local ok, config = pcall(C_Traits.GetConfigIDByTreeID, PERMANENCE_TREE)
    if not ok or not Readable(config) or not config then return nil end
    local okNode, node = pcall(C_Traits.GetNodeInfo, config, PERMANENCE_NODE)
    if not okNode or not Readable(node) or type(node) ~= "table" then return nil end
    -- A node the game doesn't know comes back with ID 0.
    local id, rank = node.ID, node.activeRank
    if not Readable(id) or id ~= PERMANENCE_NODE then return nil end
    if not Readable(rank) or type(rank) ~= "number" then return nil end
    return rank
end

local function RefreshPermanence()
    local rank = ReadPermanence()
    if rank == nil or rank == permanence then return end
    if permanence ~= nil then permanenceChanged = GetTime() end
    permanence = rank
end

-- The duration last read off the player's own shout, saved per character with
-- the Permanence rank it was read at: { duration, permanence }.
local function SavedDuration()
    local saved = ns.CharData().shout
    if type(saved) == "table" and type(saved.duration) == "number" and saved.duration > 0 then return saved end
end

local function LearnDuration(duration, expires)
    RefreshPermanence()
    -- A shout from before a talent change still has the old duration.
    if expires - duration < permanenceChanged then return end
    ns.CharData().shout = { duration = duration, permanence = permanence }
end

-- How long a shout cast by the player now lasts: the duration read off an
-- earlier one, unless Permanence has changed since; then worked out from it.
local function ShoutDuration()
    RefreshPermanence()
    local saved = SavedDuration()
    if saved and (permanence == nil or saved.permanence == permanence) then return saved.duration end
    return BASE_DURATION * (1 + PERMANENCE_PER_RANK * (permanence or 0))
end

-- Auras can't be read in combat (GetPlayerAuraBySpellID returns nothing with
-- the buff up) or while the game says they're secret.
local function AurasRestricted()
    if InCombat() then return true end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
        if ok and (not Readable(secret) or secret) then return true end
    end
    return false
end

-- The buff's end time, false if it's not up, or nil if the game won't say.
local function ReadBattleShout()
    if AurasRestricted() then return nil end
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
    for _, id in ipairs(BATTLE_SHOUT_RANKS) do
        local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        if not ok or not Readable(aura) then return nil end
        if aura then
            local source, duration = aura.sourceUnit, aura.duration
            local expires = aura.expirationTime
            if type(expires) == "number" and Readable(expires) and expires > 0 then
                if Readable(source) and source == "player" and type(duration) == "number"
                    and Readable(duration) and duration > 0 then
                    LearnDuration(duration, expires)
                end
                return expires
            end
            return math.huge -- up, with no end time to read
        end
    end
    return false
end

local function CheckBattleShout()
    local v = ReadBattleShout()
    if v == nil then return end -- keep what we last knew
    v = v or 0
    -- Renewed (by anyone): a dismissed reminder comes back.
    if v > shoutExpires + 1 then icons.battleShout.dismissed = false end
    shoutExpires = v
end

local function UpdateBattleShout()
    local icon = icons.battleShout
    if not icon or icon.unlocked then return end
    local f, cfg = icon.frame, ns.BattleShoutConfig()
    if Previewing(icon) then
        icon.texture:SetDesaturated(false)
        icon.timerEnds = icon.previewUntil + SAMPLE_LEFT - PREVIEW_TIME
        f:Show()
        SetGlow(icon, cfg.glow)
        ShowTimeLeft(icon)
        return
    end
    local look -- nil: hidden
    if cfg.enabled and shoutKnown and not icon.dismissed and not HiddenByPlace() then
        local left = shoutExpires - GetTime()
        if left <= 0 then
            look = "missing"
        elseif left <= EXPIRING then
            look = "expiring"
        elseif not cfg.hideActive then
            look = "active"
        end
    end
    if not look then
        icon.timerEnds = nil
        f:Hide()
        return
    end
    -- Time left while it's up, if the buff has an end time.
    icon.timerEnds = nil
    if look ~= "missing" and shoutExpires ~= math.huge then icon.timerEnds = shoutExpires end
    icon.texture:SetDesaturated(look == "missing")
    f:Show()
    SetGlow(icon, look == "expiring" and cfg.glow or nil)
    ShowTimeLeft(icon)
end

local function RefreshShoutKnown()
    shoutKnown = false
    for _, id in ipairs(BATTLE_SHOUT_RANKS) do
        if IsKnown(id) then
            shoutKnown = true
            return
        end
    end
end

local function OnSpellCast(spellID)
    if not Readable(spellID) or not IS_BATTLE_SHOUT[spellID] then return end
    shoutExpires = GetTime() + ShoutDuration()
    icons.battleShout.dismissed = false
    CheckBattleShout() -- out of combat the real buff wins
    UpdateBattleShout()
end

--------------------------------------------------------------------------------
-- Weapon Enhancement: out of combat, an equipped melee weapon with no
-- temporary enchant, and a stone in the bags that fits it, shows that stone.
-- Clicking applies it ("/use" the stone, then "/use" the weapon's slot). Any
-- temporary enchant counts as covered, an oil included.
--
-- Using an item needs a secure button, which can't be shown, hidden, moved or
-- changed in combat, so the reminder hides when combat starts and comes back
-- when it ends. Only the left button applies the stone, and not while the
-- icon is unlocked or previewing, so moving it never uses one.
--------------------------------------------------------------------------------

local MAINHAND, OFFHAND = 16, 17
local SLOTS = { MAINHAND, OFFHAND }

-- Strongest first. 287978 (sharpening) and 287980 (fits any weapon) are
-- Forever items from EllesmereUI's list, not yet checked in game; 287978
-- stays last until its strength is known.
local SHARPENING_STONES = { 12404, 7964, 2871, 2863, 2862, 287978 }
local WEIGHTSTONES = { 12643, 7965, 3241, 3240, 3239 }
local ANY_WEAPON_STONES = { 18262, 287980, 23122 } -- Elemental, then Consecrated
local PLACEHOLDER_STONE = 12404 -- shown while moving or previewing
local STONE_ICON = 135250       -- inv_stone_sharpeningstone_01

local SETTLE = 5 -- seconds after a login or reload before trusting enchant reads

local WEAPON_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
local W = Enum and Enum.ItemWeaponSubclass or {}
local function SubclassSet(names, fallback)
    local set = {}
    for i, name in ipairs(names) do set[W[name] or fallback[i]] = true end
    return set
end
-- Sharpening stones fit blades; weightstones fit blunt weapons.
local BLADES = SubclassSet({ "Axe1H", "Axe2H", "Sword1H", "Sword2H", "Dagger", "Polearm", "Warglaive" },
    { 0, 1, 7, 8, 15, 6, 9 })
local BLUNT = SubclassSet({ "Mace1H", "Mace2H", "Staff", "Unarmed" }, { 4, 5, 10, 13 })

local TEMPORARY = Enum and Enum.ItemEnchantType and Enum.ItemEnchantType.Temporary or 2
local WEAPON_SLOT = {
    [MAINHAND] = Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand or 0,
    [OFFHAND] = Enum and Enum.WeaponSlot and Enum.WeaponSlot.OffHand or 1,
}

local trustEnchantsAt = 0

-- "blade", "blunt", or nil for no melee weapon (a shield, a fishing pole).
local function WeaponKind(slot)
    local id = GetInventoryItemID("player", slot)
    if not id or not Readable(id) then return nil end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
    if class ~= WEAPON_CLASS then return nil end
    if BLADES[subclass] then return "blade" end
    if BLUNT[subclass] then return "blunt" end
    return nil
end

-- Whether the hand has a temporary enchant with time left, or nil if the
-- game won't say: a false reminder with a click on it is worse than none.
local function HandCovered(slot)
    if C_Item and C_Item.GetWeaponEnchantInfo then
        local ok, list = pcall(C_Item.GetWeaponEnchantInfo, WEAPON_SLOT[slot])
        if not ok or not Readable(list) then return nil end
        if type(list) ~= "table" then return nil end
        for i = 1, #list do
            local e = list[i]
            if not Readable(e) then return nil end
            local has, kind, left = e.hasEnchant, e.enchantType, e.timeLeft
            if not (Readable(has) and Readable(kind) and Readable(left)) then return nil end
            if has and kind == TEMPORARY and (left or 0) > 0 then return true end
        end
        return false
    end
    if GetWeaponEnchantInfo then
        local ok, hasMain, _, _, _, hasOff = pcall(GetWeaponEnchantInfo)
        if not ok then return nil end
        local has = hasOff
        if slot == MAINHAND then has = hasMain end
        if not Readable(has) then return nil end
        return has and true or false
    end
    return nil
end

local function Carried(itemID)
    local n = C_Item.GetItemCount(itemID)
    return Readable(n) and (n or 0) > 0
end

local function PickStone(kind)
    for _, id in ipairs(kind == "blade" and SHARPENING_STONES or WEIGHTSTONES) do
        if Carried(id) then return id end
    end
    for _, id in ipairs(ANY_WEAPON_STONES) do
        if Carried(id) then return id end
    end
end

-- The first hand needing a stone, main hand first, and the stone to use.
local function FindNeed()
    for _, slot in ipairs(SLOTS) do
        local kind = WeaponKind(slot)
        if kind and HandCovered(slot) == false then
            local stone = PickStone(kind)
            if stone then return slot, stone end
        end
    end
end

-- Each hand's weapon and whether it was covered at the last look, so a stone
-- (or any temporary enchant) put on brings back a dismissed reminder.
local seenItem, seenCovered = {}, {}

local function NoteEnchants(icon)
    for _, slot in ipairs(SLOTS) do
        local id, covered = GetInventoryItemID("player", slot), HandCovered(slot)
        if covered ~= nil and Readable(id) then
            if covered and seenCovered[slot] == false and seenItem[slot] == id then
                icon.dismissed = false
            end
            seenItem[slot], seenCovered[slot] = id, covered
        end
    end
end

local function StoneIcon(itemID)
    return C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID) or STONE_ICON
end

local function ShowStone(icon, stone, slot)
    icon.texture:SetTexture(StoneIcon(stone))
    icon.handLabel:SetText(slot == OFFHAND and L.OFF_HAND_SHORT or L.MAIN_HAND_SHORT)
end

-- Moving or previewing: a stone to look at, nothing to click.
local function ShowPlaceholder(icon)
    icon.frame:SetAttribute("type1", nil)
    icon.stone, icon.slot = nil, nil
    ShowStone(icon, PLACEHOLDER_STONE, MAINHAND)
end

local function UpdateWeaponEnhancement()
    local icon = icons.weaponEnhancement
    if not icon or icon.unlocked or InCombatLockdown() then return end
    local f = icon.frame
    if Previewing(icon) then
        ShowPlaceholder(icon)
        f:Show()
        return
    end
    local slot, stone
    if ns.WeaponEnhancementConfig().enabled and not fighting and GetTime() >= trustEnchantsAt then
        NoteEnchants(icon)
        if not icon.dismissed and not HiddenByPlace() then slot, stone = FindNeed() end
    end
    if not slot then
        f:Hide()
        return
    end
    if icon.slot ~= slot or icon.stone ~= stone or f:GetAttribute("type1") ~= "macro" then
        f:SetAttribute("type1", "macro")
        f:SetAttribute("macrotext1", ("/use item:%d\n/use %d"):format(stone, slot))
        icon.slot, icon.stone = slot, stone
        ShowStone(icon, stone, slot)
        -- "Cast on key down" means a press uses it, so one click is one use.
        f:RegisterForClicks(GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp")
    end
    f:Show()
end

local function SetupWeaponEnhancement()
    local icon = CreateIcon({
        key = "weaponEnhancement", name = "OverpowerAlertWeaponEnhancementButton", label = L.WEAPON_ENHANCEMENT,
        defaultX = 0, defaultY = -150, config = ns.WeaponEnhancementConfig,
        template = "SecureActionButtonTemplate",
    })
    icon.update = UpdateWeaponEnhancement
    local f = icon.frame
    local label = f:CreateFontString(nil, "OVERLAY")
    label:SetPoint("BOTTOMRIGHT", -2, 2)
    label:SetTextColor(1, 1, 1)
    ns.SetFont(label, 12, "OUTLINE") -- sized to the icon by ApplyPosition
    f.handLabel = label
    icon.handLabel = label
    icon.onUnlock = function(on)
        if on then ShowPlaceholder(icon) end
    end
    f:SetScript("OnEnter", function(self)
        if not icon.stone then return end
        local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(icon.stone)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.WEAPON_ENHANCEMENT_TOOLTIP:format(name or L.WEAPON_ENHANCEMENT,
            icon.slot == OFFHAND and L.OFF_HAND or L.MAIN_HAND))
        GameTooltip:AddLine(L.DISMISS_TOOLTIP, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ShowStone(icon, PLACEHOLDER_STONE, MAINHAND)
end

--------------------------------------------------------------------------------
-- Spearing Strike: up while the target is one it hits harder, a Giant or a
-- Dragonkin. While the game hides the target's type, the frame is up for any
-- enemy with nothing drawn on it but a type gate (SpearingStrike.lua), which
-- shows the icon only on the right ones. In a group it then holds its place
-- either way, and it can't be dismissed, as it would catch clicks unseen.
--------------------------------------------------------------------------------

local SPEARING_STRIKE_ICON = 132154 -- Ability_Impale

local function SpearingTexture()
    local texture = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(ns.SPEARING_STRIKE)
    return texture or SPEARING_STRIKE_ICON
end

-- Draws the icon itself, or leaves it to the gate (`gated`).
local function SetGated(icon, gated)
    icon.border:SetShown(not gated)
    icon.texture:SetShown(not gated)
    icon.catcher:SetShown(not gated)
    if not gated and icon.gate then icon.gate:Hide() end
end

local function UpdateSpearingStrike()
    local icon = icons.spearingStrike
    if not icon or icon.unlocked then return end
    local f, cfg = icon.frame, ns.SpearingStrikeConfig()
    local match, hiddenType = false, nil
    if Previewing(icon) then
        match = true
    elseif cfg.enabled and cfg.showIcon and not icon.dismissed and not HiddenByPlace() then
        match, hiddenType = ns.SpearingStrikeTarget()
    end
    if not match then
        f:Hide()
        SetGated(icon, false)
        return
    end
    f:Show()
    if match == "hidden" then
        SetGlow(icon, nil)
        SetGated(icon, true)
        icon.gate = icon.gate or ns.CreateTypeGate(f, icon.decorate)
        icon.gate:Show(hiddenType, cfg.glow)
    else
        SetGated(icon, false)
        SetGlow(icon, cfg.glow)
    end
end

local function SetupSpearingStrike()
    local icon = CreateIcon({
        key = "spearingStrike", name = "OverpowerAlertSpearingStrikeFrame", label = L.SPEARING_STRIKE,
        defaultX = 60, defaultY = -150, config = ns.SpearingStrikeConfig,
    })
    icon.update = UpdateSpearingStrike
    icon.texture:SetTexture(SpearingTexture())
    icon.onUnlock = function(on)
        if on then SetGated(icon, false) end
    end
    -- The same look as the icon's own.
    icon.decorate = function(look)
        local border = look:CreateTexture(nil, "BACKGROUND")
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0, 0, 0, 1)
        local texture = look:CreateTexture(nil, "ARTWORK")
        texture:SetAllPoints()
        texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        texture:SetTexture(SpearingTexture())
    end
end

--------------------------------------------------------------------------------
-- Updating
--------------------------------------------------------------------------------

local function UpdateAll()
    UpdateBattleShout()
    UpdateWeaponEnhancement()
    UpdateSpearingStrike()
end

-- Settings changed (Extras tab, profile switch): sizes, positions, looks.
function ns.ApplyExtras()
    if not ready then return end
    ApplyGroupPosition()
    for _, icon in ipairs(ORDER) do
        -- A grouped icon can change size while the group is unlocked; one
        -- unlocked on its own is being dragged.
        if not icon.unlocked or group.unlocked then ApplyPosition(icon) end
        if icon.timer then ns.StyleCountdown(icon.timer, icon.config(), icon.hint) end
    end
    LayoutGroup()
    UpdateAll()
end

--------------------------------------------------------------------------------
-- Moving and previewing (Extras tab). Grouped, unlocking or resetting any
-- reminder (or "group") moves the whole group.
--------------------------------------------------------------------------------

local function Notify(key, value)
    if ns.OnExtrasUnlockChanged then ns.OnExtrasUnlockChanged(key, value) end
end

local function SetGroupUnlocked(value)
    value = value and true or false
    if group.unlocked == value then return end
    -- It can hold the Weapon Enhancement button, which can't change in combat.
    if value and InCombatLockdown() then
        ns.Print(L.EXTRAS_GROUP_COMBAT_LOCKED)
        return
    end
    group.unlocked = value
    group.handle:SetShown(value)
    for _, icon in ipairs(ORDER) do
        -- Show every reminder that's on, so the layout can be seen. They're
        -- click-through: the handle underneath takes the drag.
        local cfg = icon.config()
        local show = value and cfg.enabled and cfg.showIcon ~= false or false
        if show or icon.unlocked then
            icon.unlocked = show
            icon.previewUntil = 0
            local f = icon.frame
            f:EnableMouse(not show and icon.protected)
            f:SetFrameStrata(show and "FULLSCREEN_DIALOG" or STRATA)
            if icon.onUnlock then icon.onUnlock(show) end
            icon.texture:SetDesaturated(false)
            SetGlow(icon, nil)
            ShowTimeLeft(icon)
            f:SetShown(show)
        end
        Notify(icon.key, value)
    end
    Notify("group", value)
    LayoutGroup()
    if not value then UpdateAll() end
end

-- One icon on its own (separate positions).
local function SetIconUnlocked(icon, value)
    value = value and true or false
    if icon.unlocked == value then return end
    if icon.protected and InCombatLockdown() then
        ns.Print(L.EXTRAS_COMBAT_LOCKED)
        return
    end
    icon.unlocked = value
    icon.previewUntil = 0
    local f = icon.frame
    f:EnableMouse(value or icon.protected)
    -- The options window would sit over us and catch the drag. Sit above it
    -- while unlocked.
    f:SetFrameStrata(value and "FULLSCREEN_DIALOG" or STRATA)
    icon.bg:SetShown(value)
    icon.hint:SetShown(value)
    if icon.onUnlock then icon.onUnlock(value) end
    ShowTimeLeft(icon)
    if value then
        icon.texture:SetDesaturated(false)
        SetGlow(icon, nil)
        f:Show()
    else
        ApplyPosition(icon)
        f:Hide()
        UpdateAll()
    end
    Notify(icon.key, value)
end

function ns.IsExtrasUnlocked(key)
    if key == "group" or Grouped() then return group.unlocked end
    local icon = icons[key]
    return icon ~= nil and icon.unlocked
end

function ns.SetExtrasUnlocked(key, value)
    if not ready then return end
    if key == "group" or Grouped() or group.unlocked then
        SetGroupUnlocked(value)
    elseif icons[key] then
        SetIconUnlocked(icons[key], value)
    end
end

-- Every setting changed at once (a profile switch): lock them first.
function ns.LockAllExtras()
    if not ready then return end
    SetGroupUnlocked(false)
    for _, icon in ipairs(ORDER) do SetIconUnlocked(icon, false) end
end

function ns.ResetExtrasPosition(key)
    if not ready then return end
    if key == "group" or Grouped() then
        ns.ExtrasConfig().groupPos = nil
        ApplyGroupPosition()
        return
    end
    local icon = icons[key]
    if not icon then return end
    icon.config().iconPos = nil
    ApplyPosition(icon)
end

-- Switches between separate spots and the group ("separate" or "group").
function ns.SetExtrasLayout(layout)
    ns.LockAllExtras()
    ns.ExtrasConfig().iconLayout = layout == "group" and "group" or "separate"
    for _, icon in ipairs(ORDER) do icon.groupJoined = nil end
    ns.ApplyExtras()
end

local function CreateGroup()
    local anchor = CreateFrame("Frame", "OverpowerAlertExtrasGroupFrame", UIParent)
    anchor:SetSize(2, 2)
    anchor:SetClampedToScreen(true)
    anchor:SetMovable(true)
    if anchor.SetDontSavePosition then anchor:SetDontSavePosition(true) end
    group.anchor = anchor

    local handle = CreateFrame("Frame", nil, anchor)
    handle:SetFrameStrata("FULLSCREEN_DIALOG")
    handle:SetFrameLevel(1) -- under the icons, which are click-through
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:Hide()
    group.handle = handle

    local bg = handle:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0.5, 1, 0.35)
    local hint = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", handle, "BOTTOM", 0, -4)
    hint:SetText(L.MOVE_EXTRAS_GROUP_HINT)

    handle:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then SetGroupUnlocked(false) end
    end)
    handle:SetScript("OnDragStart", function()
        if not InCombatLockdown() then anchor:StartMoving() end
    end)
    handle:SetScript("OnDragStop", function()
        anchor:StopMovingOrSizing()
        local point, _, relPoint, x, y = anchor:GetPoint(1)
        ns.ExtrasConfig().groupPos = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
    end)
    ApplyGroupPosition()
end

function ns.PreviewExtras(key)
    local icon = icons[key]
    if not icon or icon.unlocked or group.unlocked then return end
    if icon.protected and InCombatLockdown() then
        ns.Print(L.EXTRAS_COMBAT_LOCKED)
        return
    end
    icon.previewUntil = GetTime() + PREVIEW_TIME
    UpdateAll()
end

--------------------------------------------------------------------------------
-- Setup and events
--------------------------------------------------------------------------------

local events = CreateFrame("Frame")

events:SetScript("OnEvent", function(_, event, ...)
    if event == "UNIT_AURA" then
        if ... ~= "player" then return end
        CheckBattleShout()
        UpdateBattleShout()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if unit == "player" then OnSpellCast(spellID) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        fighting = true
        -- The last moment a protected button can still be changed: end any
        -- preview and lock it (or the group holding it), so the update below
        -- can hide it.
        SetGroupUnlocked(false)
        for _, icon in ipairs(ORDER) do
            if icon.dismissed then icon.foughtSince = true end
            if icon.protected then
                icon.previewUntil = 0
                SetIconUnlocked(icon, false)
            end
        end
        UpdateAll()
    elseif event == "PLAYER_REGEN_ENABLED" then
        fighting = false
        CheckBattleShout()
        if group.positionPending then ApplyGroupPosition() end
        for _, icon in ipairs(ORDER) do
            if icon.layoutPending then ApplyPosition(icon) end
            -- A fight that started after the dismissal is over.
            if icon.foughtSince then icon.dismissed, icon.foughtSince = false, false end
            RouteCatcher(icon)
        end
        UpdateAll()
    elseif event == "SPELLS_CHANGED" then
        RefreshShoutKnown()
        UpdateAll()
    elseif event == "TRAIT_CONFIG_UPDATED" then
        RefreshPermanence()
    elseif event == "PLAYER_ENTERING_WORLD" then
        local isLogin, isReload = ...
        if isLogin or isReload then trustEnchantsAt = GetTime() + SETTLE end
        UpdateAll()
    elseif event == "PLAYER_UPDATE_RESTING" then
        UpdateAll()
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if ... == "player" then UpdateWeaponEnhancement() end
    elseif event == "PLAYER_TARGET_CHANGED" or event == "SPELL_UPDATE_COOLDOWN" then
        UpdateSpearingStrike()
    else -- equipment or bags changed
        UpdateWeaponEnhancement()
    end
end)

-- Called once at login, for warriors, before the talent-set check (which can
-- switch profile and so call ns.ApplyExtras).
function ns.InitExtras()
    if ready then return end
    CreateGroup()
    CreateIcon({
        key = "battleShout", name = "OverpowerAlertBattleShoutFrame", label = L.BATTLE_SHOUT,
        defaultX = -60, defaultY = -150, config = ns.BattleShoutConfig, timer = true,
    })
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(BATTLE_SHOUT_RANKS[#BATTLE_SHOUT_RANKS])
    icons.battleShout.texture:SetTexture(tex or BATTLE_SHOUT_ICON)
    icons.battleShout.update = UpdateBattleShout
    SetupWeaponEnhancement()
    SetupSpearingStrike()

    ready = true
    fighting = InCombatLockdown() and true or false
    trustEnchantsAt = GetTime() + SETTLE
    RefreshShoutKnown()
    RefreshPermanence()
    CheckBattleShout()

    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_UPDATE_RESTING")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    pcall(events.RegisterEvent, events, "TRAIT_CONFIG_UPDATED")
    pcall(events.RegisterUnitEvent, events, "UNIT_INVENTORY_CHANGED", "player")
    pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
    pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player")
    C_Timer.NewTicker(TICK, UpdateAll)
    ns.ApplyExtras()
end

--------------------------------------------------------------------------------
-- TEMPORARY probe (/opa shoutprobe): what the game still tells an addon about
-- Battle Shout in combat, to find something better than timing the player's
-- own casts. Each candidate is read every 0.25 s and printed when it changes;
-- secret values print as <secret>. "/opa shoutprobe dump" prints everything
-- once, tooltip text included. A second icon ("probe", above the character)
-- shows a countdown driven only by the game's duration object for the buff, to
-- check by eye whether it keeps time in combat. Remove once answered.
--------------------------------------------------------------------------------

do
    local PREFIX = "|cffffd100OPA shout|r"
    local POLL = 0.25
    local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

    local probe, probeIcon
    local last = {}          -- [reading] = text last printed
    local errors = {}        -- [what] = true once its error was printed
    local trackedID          -- the buff's auraInstanceID, learned while readable
    local secretCasts = {}   -- [unit] = GetTime() a secret cast was last printed
    local shoutName          -- localized, read once; false if unreadable

    local function Out(text)
        print(string.format("%s %.1f %s", PREFIX, GetTime(), text))
    end

    local function Show(v)
        if not Readable(v) then return "<secret>" end
        if type(v) == "number" and v ~= math.floor(v) then return string.format("%.1f", v) end
        return tostring(v)
    end

    -- pcall that prints each distinct failure once and returns its text.
    local function Try(what, f, ...)
        if not f then return false, "n/a" end
        local results = { pcall(f, ...) }
        if not results[1] then
            if not errors[what] then
                errors[what] = true
                Out("ERROR " .. what .. ": " .. tostring(results[2]))
            end
            return false, "err"
        end
        return unpack(results)
    end

    local function IsShoutID(v)
        return Readable(v) and v ~= nil and IS_BATTLE_SHOUT[v] or false
    end

    local function ShoutName()
        if shoutName == nil then
            local ok, n = Try("GetSpellName", C_Spell and C_Spell.GetSpellName, 6673)
            shoutName = ok and Readable(n) and n or false
        end
        return shoutName
    end

    local function KnownRank()
        for _, id in ipairs(BATTLE_SHOUT_RANKS) do
            if IsKnown(id) then return id end
        end
        return 6673
    end

    local function AuraText(aura)
        if not Readable(aura) then return "<secret>" end
        if aura == nil then return "nil" end
        if type(aura) ~= "table" then return type(aura) end
        local ok, text = pcall(function()
            return string.format("spell=%s inst=%s exp=%s dur=%s src=%s",
                Show(aura.spellId), Show(aura.auraInstanceID), Show(aura.expirationTime),
                Show(aura.duration), Show(aura.sourceUnit))
        end)
        return ok and text or "unreadable table"
    end

    -- Feed the probe icon's cooldown from the game's duration object for the
    -- tracked instance (no addon arithmetic involved).
    local function FeedIcon()
        if not probeIcon then return end
        if not trackedID then
            probeIcon.cooldown:Clear()
            probeIcon.texture:SetDesaturated(true)
            return
        end
        probeIcon.texture:SetDesaturated(false)
        local ok, duration = Try("GetAuraDuration", C_UnitAuras.GetAuraDuration, "player", trackedID)
        if not ok or duration == nil then return end
        local fed = Try("SetCooldownFromDurationObject", probeIcon.cooldown.SetCooldownFromDurationObject,
            probeIcon.cooldown, duration)
        if not fed then
            -- Fallback: the plain setter, with whatever the object gives.
            Try("SetCooldown(duration)", function()
                probeIcon.cooldown:SetCooldown(duration:GetStartTime(), duration:GetTotalDuration())
            end)
        end
    end

    local function Learn(aura, how)
        if type(aura) ~= "table" or not Readable(aura) then return end
        local ok, id, spell = pcall(function() return aura.auraInstanceID, aura.spellId end)
        if not ok or not Readable(id) or type(id) ~= "number" then return end
        if id ~= trackedID then
            trackedID = id
            Out(string.format("TRACK auraInstanceID=%d (spell %s, from %s)", id, Show(spell), how))
            FeedIcon()
        end
    end

    ----------------------------------------------------------------------------
    -- Readings: each returns one line; a change prints it.
    ----------------------------------------------------------------------------

    local READINGS = {}
    local function Reading(name, fn) READINGS[#READINGS + 1] = { name = name, fn = fn } end

    Reading("state", function()
        local S = C_Secrets or {}
        local _, aurasSecret = Try("ShouldAurasBeSecret", S.ShouldAurasBeSecret)
        local _, restricted = Try("HasSecretRestrictions", S.HasSecretRestrictions)
        return string.format("combat=%s aurasSecret=%s restricted=%s",
            Show(InCombatLockdown()), Show(aurasSecret), Show(restricted))
    end)

    -- SecrecyLevel: 0 never secret, 1 always, 2 depends (combat and so on).
    Reading("secrecy", function()
        local S, rank = C_Secrets or {}, KnownRank()
        local _, aura = Try("GetSpellAuraSecrecy", S.GetSpellAuraSecrecy, rank)
        local _, auraNow = Try("ShouldSpellAuraBeSecret", S.ShouldSpellAuraBeSecret, rank)
        local _, cast = Try("GetSpellCastSecrecy", S.GetSpellCastSecrecy, rank)
        return string.format("rank=%d auraSecrecy=%s auraSecretNow=%s castSecrecy=%s",
            rank, Show(aura), Show(auraNow), Show(cast))
    end)

    local function BySpellID(what, f, ...)
        local args = { ... }
        for _, id in ipairs(BATTLE_SHOUT_RANKS) do
            args[#args + 1] = id
            local ok, aura = Try(what, f, unpack(args))
            args[#args] = nil
            if not ok then return aura end
            if not Readable(aura) then return "<secret> at rank " .. id end
            if aura ~= nil then
                Learn(aura, what)
                return id .. ": " .. AuraText(aura)
            end
        end
        return "nil"
    end

    Reading("byPlayerID", function()
        return BySpellID("GetPlayerAuraBySpellID", C_UnitAuras.GetPlayerAuraBySpellID)
    end)

    Reading("byUnitID", function()
        return BySpellID("GetUnitAuraBySpellID", C_UnitAuras.GetUnitAuraBySpellID, "player")
    end)

    Reading("byName", function()
        local name = ShoutName()
        if not name then return "no name" end
        local ok, aura = Try("GetAuraDataBySpellName", C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
        if not ok then return aura end
        Learn(aura, "GetAuraDataBySpellName")
        return AuraText(aura)
    end)

    -- The player's buff instance IDs: is the tracked one still among them?
    Reading("instanceList", function()
        local ok, ids = Try("GetUnitAuraInstanceIDs", C_UnitAuras.GetUnitAuraInstanceIDs, "player", "HELPFUL")
        if not ok then return ids end
        if not Readable(ids) then return "<secret>" end
        if type(ids) ~= "table" then return Show(ids) end
        local secret, has = 0, false
        for _, id in ipairs(ids) do
            if not Readable(id) then
                secret = secret + 1
            elseif id == trackedID then
                has = true
            end
        end
        return string.format("n=%d secretIDs=%d hasTracked=%s", #ids, secret,
            trackedID and tostring(has) or "no id yet")
    end)

    -- Slot walk, as AuraUtil.ForEachAura does: is the spell ID readable?
    Reading("slots", function()
        local results = { Try("GetAuraSlots", C_UnitAuras.GetAuraSlots, "player", "HELPFUL") }
        if not results[1] then return results[2] end
        local n, secretSpell, found = 0, 0, "none"
        for i = 3, #results do
            local slot = results[i]
            n = n + 1
            if not Readable(slot) then
                secretSpell = secretSpell + 1
            else
                local ok, aura = Try("GetAuraDataBySlot", C_UnitAuras.GetAuraDataBySlot, "player", slot)
                if ok and Readable(aura) and type(aura) == "table" then
                    local spell = aura.spellId
                    if not Readable(spell) then
                        secretSpell = secretSpell + 1
                    elseif IS_BATTLE_SHOUT[spell] then
                        found = "slot " .. Show(slot) .. " " .. AuraText(aura)
                        Learn(aura, "GetAuraDataBySlot")
                    end
                elseif ok then
                    secretSpell = secretSpell + 1
                end
            end
        end
        return string.format("n=%d secretSpell=%d shout=%s", n, secretSpell, found)
    end)

    -- Lookups by the instance ID learned out of combat.
    Reading("instance", function()
        if not trackedID then return "no id yet" end
        local U, S = C_UnitAuras, C_Secrets or {}
        local okData, aura = Try("GetAuraDataByAuraInstanceID", U.GetAuraDataByAuraInstanceID, "player", trackedID)
        local _, secret = Try("ShouldUnitAuraInstanceBeSecret", S.ShouldUnitAuraInstanceBeSecret, "player", trackedID)
        local _, filtered = Try("IsAuraFilteredOutByInstanceID", U.IsAuraFilteredOutByInstanceID, "player", trackedID, "HELPFUL")
        local _, hasExp = Try("DoesAuraHaveExpirationTime", U.DoesAuraHaveExpirationTime, "player", trackedID)
        return string.format("id=%d data={%s} secret=%s filteredOut=%s hasExpiration=%s",
            trackedID, okData and AuraText(aura) or Show(aura), Show(secret), Show(filtered), Show(hasExp))
    end)

    Reading("durationObject", function()
        if not trackedID then return "no id yet" end
        local ok, d = Try("GetAuraDuration", C_UnitAuras.GetAuraDuration, "player", trackedID)
        if not ok then return d end
        if d == nil then return "nil" end
        local _, ends = Try("duration:GetEndTime", d.GetEndTime, d)
        local _, total = Try("duration:GetTotalDuration", d.GetTotalDuration, d)
        local _, expired = Try("duration:HasExpired", d.HasExpired, d)
        return string.format("end=%s total=%s expired=%s", Show(ends), Show(total), Show(expired))
    end)

    -- Blizzard's own buff buttons: what they hold for the shout.
    Reading("buffFrame", function()
        local frames = BuffFrame and BuffFrame.auraFrames
        if type(frames) ~= "table" then return "no BuffFrame.auraFrames" end
        local shown, match = 0, "none"
        for i, button in ipairs(frames) do
            if button:IsShown() then shown = shown + 1 end
            local info = button.buttonInfo
            if match == "none" and type(info) == "table" then
                local inst, tex = info.auraInstanceID, info.texture
                local byID = trackedID and Readable(inst) and inst == trackedID
                local byTex = Readable(tex) and tex == BATTLE_SHOUT_ICON
                if byID or byTex then
                    match = string.format("#%d by %s shown=%s tex=%s exp=%s", i, byID and "id" or "icon",
                        Show(button:IsShown()), Show(tex), Show(info.expirationTime))
                elseif not Readable(inst) or not Readable(tex) then
                    match = "unknown (button #" .. i .. " id/icon secret)"
                end
            end
        end
        return string.format("buttons=%d shown=%d shout=%s", #frames, shown, match)
    end)

    -- Cooldown Manager item frames set up for Battle Shout, if any.
    Reading("cooldownManager", function()
        local parts = {}
        for _, viewerName in ipairs(VIEWERS) do
            local viewer = _G[viewerName]
            if viewer and viewer.GetItemFrames then
                local ok, frames = Try(viewerName .. ":GetItemFrames", viewer.GetItemFrames, viewer)
                if ok and type(frames) == "table" then
                    for _, f in ipairs(frames) do
                        local okInfo, info = Try("item:GetCooldownInfo", f.GetCooldownInfo, f)
                        local isShout = false
                        if okInfo and type(info) == "table" then
                            isShout = IsShoutID(info.spellID) or IsShoutID(info.overrideSpellID)
                            for _, id in ipairs(info.linkedSpellIDs or {}) do
                                isShout = isShout or IsShoutID(id)
                            end
                        end
                        if isShout then
                            local _, inst = Try("item:GetAuraSpellInstanceID", f.GetAuraSpellInstanceID, f)
                            local _, active = Try("item:IsActive", f.IsActive, f)
                            parts[#parts + 1] = string.format("%s shown=%s active=%s fromAura=%s inst=%s",
                                viewerName, Show(f:IsShown()), Show(active), Show(f.wasSetFromAura), Show(inst))
                            if Readable(inst) and type(inst) == "number" and inst ~= trackedID then
                                trackedID = inst
                                Out("TRACK auraInstanceID=" .. inst .. " (from " .. viewerName .. ")")
                                FeedIcon()
                            end
                        end
                    end
                end
            end
        end
        return #parts > 0 and table.concat(parts, " | ") or "no Battle Shout item"
    end)

    -- What the reminder itself believes.
    Reading("reminder", function()
        local icon = icons.battleShout
        return string.format("exp=%s dur=%s shown=%s", shoutExpires == math.huge and "inf" or Show(shoutExpires),
            Show(ShoutDuration()), Show(icon and icon.frame:IsShown()))
    end)

    local function Poll(force)
        for _, r in ipairs(READINGS) do
            local ok, text = pcall(r.fn)
            if not ok then text = "error: " .. tostring(text) end
            if force or text ~= last[r.name] then
                last[r.name] = text
                Out(r.name .. " " .. text)
            end
        end
    end

    -- Once at start and in a dump: the lists Blizzard keeps Battle Shout in.
    local function Static()
        local S = C_Secrets or {}
        local secrecy = {}
        for _, id in ipairs(BATTLE_SHOUT_RANKS) do
            local _, level = Try("GetSpellAuraSecrecy", S.GetSpellAuraSecrecy, id)
            secrecy[#secrecy + 1] = id .. (IsKnown(id) and "*" or "") .. "=" .. Show(level)
        end
        Out("aura secrecy by rank (* known): " .. table.concat(secrecy, " "))

        local CV = C_CooldownViewer
        if not CV then
            Out("no C_CooldownViewer")
            return
        end
        local _, available, why = Try("IsCooldownViewerAvailable", CV.IsCooldownViewerAvailable)
        Out("cooldown manager available=" .. Show(available) .. " " .. Show(why))

        local ok, items = Try("GetGroupBuffItems", CV.GetGroupBuffItems)
        local found = false
        if ok and type(items) == "table" then
            for _, item in ipairs(items) do
                if IsShoutID(item.spellID) or IsShoutID(item.displaySpellID) or item.name == ShoutName() then
                    found = true
                    Out(string.format("group buff item: spellID=%s display=%s name=%s flags=%s known=%s",
                        Show(item.spellID), Show(item.displaySpellID), Show(item.name), Show(item.flags), Show(item.isKnown)))
                end
            end
            if not found then Out("group buff items: " .. #items .. ", none is Battle Shout") end
        end
        local okHidden, hidden = Try("GetHiddenGroupBuffs", C_UnitAuras.GetHiddenGroupBuffs)
        if okHidden and type(hidden) == "table" then
            local isHidden = false
            for _, id in ipairs(hidden) do isHidden = isHidden or IsShoutID(id) end
            Out("hidden group buffs: " .. #hidden .. ", Battle Shout hidden=" .. tostring(isHidden))
        end

        for category = 0, 8 do
            local okSet, ids = Try("GetCooldownViewerCategorySet", CV.GetCooldownViewerCategorySet, category, true)
            if okSet and type(ids) == "table" then
                for _, cooldownID in ipairs(ids) do
                    local okInfo, info = Try("GetCooldownViewerCooldownInfo", CV.GetCooldownViewerCooldownInfo, cooldownID)
                    if okInfo and type(info) == "table" then
                        local isShout = IsShoutID(info.spellID) or IsShoutID(info.overrideSpellID)
                        for _, id in ipairs(info.linkedSpellIDs or {}) do isShout = isShout or IsShoutID(id) end
                        if isShout then
                            Out(string.format("cooldown manager category %d: cooldownID=%s spell=%s selfAura=%s hasAura=%s known=%s",
                                category, Show(cooldownID), Show(info.spellID), Show(info.selfAura),
                                Show(info.hasAura), Show(info.isKnown)))
                        end
                    end
                end
            end
        end
    end

    -- Everything at once, plus the values that change by the second.
    local function Dump()
        Out("---- dump ----")
        Static()
        Poll(true)
        if not trackedID then return end
        local U = C_UnitAuras
        local ok, d = Try("GetAuraDuration", U.GetAuraDuration, "player", trackedID)
        if ok and d ~= nil then
            local _, left = Try("duration:GetRemainingDuration", d.GetRemainingDuration, d)
            Out("duration object remaining=" .. Show(left))
        end
        local rank = KnownRank()
        local _, extended = Try("GetRefreshExtendedDuration", U.GetRefreshExtendedDuration, "player", trackedID, rank)
        local _, base = Try("GetAuraBaseDuration", U.GetAuraBaseDuration, "player", trackedID, rank)
        Out("recast would give " .. Show(extended) .. " s; base duration " .. Show(base))
        local okTip, tip = Try("GetUnitBuffByAuraInstanceID", C_TooltipInfo and C_TooltipInfo.GetUnitBuffByAuraInstanceID,
            "player", trackedID, "HELPFUL")
        if okTip and Readable(tip) and type(tip) == "table" and type(tip.lines) == "table" then
            for i, line in ipairs(tip.lines) do
                Out(string.format("tooltip %d: %s", i, Show(line.leftText)))
            end
        elseif okTip then
            Out("tooltip: " .. Show(tip))
        end
    end

    ----------------------------------------------------------------------------
    -- Events
    ----------------------------------------------------------------------------

    local function OnAura(info)
        if not Readable(info) or type(info) ~= "table" then
            Out("UNIT_AURA info=" .. Show(info))
            return
        end
        if not Readable(info.isFullUpdate) then
            Out("UNIT_AURA isFullUpdate=<secret>")
        elseif info.isFullUpdate then
            Out("UNIT_AURA full update")
        end
        local notes, touched = {}, false
        local addedOther = 0
        -- Each list can itself be secret: say so rather than walk it.
        local added = info.addedAuras
        if not Readable(added) then
            notes[#notes + 1] = "addedAuras=<secret>"
            added = nil
        end
        for _, aura in ipairs(added or {}) do
            local spell, inst = aura.spellId, aura.auraInstanceID
            if IsShoutID(spell) then
                notes[#notes + 1] = "ADDED shout " .. AuraText(aura)
                Learn(aura, "UNIT_AURA added")
                touched = true
            elseif not Readable(spell) then
                notes[#notes + 1] = "added inst=" .. Show(inst) .. " spell=<secret>"
            else
                addedOther = addedOther + 1
            end
        end
        local function Scan(list, label)
            if not Readable(list) then
                notes[#notes + 1] = label .. "=<secret>"
                return
            end
            local secret = 0
            for _, id in ipairs(list or {}) do
                if not Readable(id) then
                    secret = secret + 1
                elseif trackedID and id == trackedID then
                    notes[#notes + 1] = label .. " TRACKED " .. id
                    touched = true
                end
            end
            if secret > 0 then notes[#notes + 1] = label .. " " .. secret .. " secret id(s)" end
        end
        Scan(info.updatedAuraInstanceIDs, "updated")
        Scan(info.removedAuraInstanceIDs, "removed")
        if #notes > 0 then
            if addedOther > 0 then notes[#notes + 1] = addedOther .. " other added" end
            Out("UNIT_AURA " .. table.concat(notes, "; "))
        end
        if touched then
            -- Read the instance again right away: does a lookup still work?
            Poll()
            FeedIcon()
        end
    end

    local function OnCast(unit, spellID)
        if not Readable(spellID) then
            local now = GetTime()
            if unit == "player" or now - (secretCasts[unit] or 0) > 10 then
                secretCasts[unit] = now
                Out("CAST by " .. Show(unit) .. " spellID=<secret>")
            end
            return
        end
        if not IS_BATTLE_SHOUT[spellID] then return end
        local ok, name = pcall(UnitName, unit)
        Out(string.format("CAST Battle Shout %d by %s (%s)", spellID, Show(unit), ok and Show(name) or "?"))
        C_Timer.After(0.3, function() if probe then Poll() end end)
    end

    local function OnEvent(_, event, ...)
        if event == "UNIT_AURA" then
            local unit, info = ...
            if unit ~= "player" then return end
            local ok, err = pcall(OnAura, info)
            if not ok then Out("UNIT_AURA handler error: " .. tostring(err)) end
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local unit, _, spellID = ...
            OnCast(unit, spellID)
        elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
            Out(event == "PLAYER_REGEN_DISABLED" and "==== COMBAT START ====" or "==== COMBAT END ====")
            -- InCombatLockdown() catches up a moment later.
            C_Timer.After(0.1, function() if probe then Poll(true) end end)
            C_Timer.After(1.0, function() if probe then Poll() end end)
        elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
            local addon, func = ...
            if addon == ADDON_NAME then Out(event .. " " .. Show(func)) end
        end
    end

    local function CreateProbeIcon()
        local f = CreateFrame("Frame", "OverpowerAlertShoutProbeIcon", UIParent)
        f:SetSize(40, 40)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
        f.texture = f:CreateTexture(nil, "ARTWORK")
        f.texture:SetAllPoints()
        f.texture:SetTexture(BATTLE_SHOUT_ICON)
        f.cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
        f.cooldown:SetAllPoints()
        f.cooldown:SetReverse(true)
        if f.cooldown.SetHideCountdownNumbers then f.cooldown:SetHideCountdownNumbers(false) end
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("BOTTOM", f, "TOP", 0, 2)
        label:SetText("probe")
        return f
    end

    function ns.ToggleShoutProbe(arg)
        if arg == "dump" then
            if not probe then Out("not running; /opa shoutprobe to start") return end
            local ok, err = pcall(Dump)
            if not ok then Out("dump error: " .. tostring(err)) end
            return
        end
        if probe then
            probe:UnregisterAllEvents()
            probe:SetScript("OnUpdate", nil)
            probe = nil
            if probeIcon then probeIcon:Hide() end
            Out("off")
            return
        end
        wipe(last)
        wipe(errors)
        wipe(secretCasts)
        probe = CreateFrame("Frame")
        probe:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED") -- every unit: other warriors' shouts too
        probe:RegisterEvent("PLAYER_REGEN_DISABLED")
        probe:RegisterEvent("PLAYER_REGEN_ENABLED")
        probe:RegisterEvent("ADDON_ACTION_BLOCKED")
        probe:RegisterEvent("ADDON_ACTION_FORBIDDEN")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_AURA", "player")
        probe:SetScript("OnEvent", OnEvent)
        local elapsed = 0
        probe:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed < POLL then return end
            elapsed = 0
            Poll()
        end)
        probeIcon = probeIcon or CreateProbeIcon()
        probeIcon:Show()
        Out("on (/opa shoutprobe again to stop, /opa shoutprobe dump for everything)")
        local ok, err = pcall(Static)
        if not ok then Out("static error: " .. tostring(err)) end
        Poll(true)
        FeedIcon()
    end
end

--------------------------------------------------------------------------------
-- TEMPORARY probe (/opa dodgeprobe): how far each mob's dodge report is from
-- the Overpower combo point it goes with, and how long Overpower takes to turn
-- usable after the point. Sizes DODGE_BEFORE, DODGE_AFTER and POINT_SETTLE in
-- OverpowerAlert.lua. Solo, every dodge reported is the player's own. Prints
-- each point with the reports within NEAR seconds of it; stopping prints a
-- summary. While a point is up it also prints every cast, dodge and combo
-- point event, to show whether the game says when another mob's dodge takes
-- the opening over. Remove once answered.
--------------------------------------------------------------------------------

do
    local PREFIX = "|cffff6619OPA dodge|r"
    local NEAR = 1.5
    local CAST_NEAR = 0.15 -- a cast this close to a point is taken as what was dodged
    local probe, lastPower, lastUsable
    local targetChangedAt = -math.huge
    local casts = {} -- { time, name }, the player's
    local dodges = {} -- the last NEAR seconds: { time, unit }
    local points = {} -- { time, offsets = { [n] = { offset, onTarget } }, usableAt }

    local function Out(text)
        print(string.format("%s %.2f %s", PREFIX, GetTime(), text))
    end

    local function Show(v)
        if not Readable(v) then return "<secret>" end
        return tostring(v)
    end

    local function PointUp()
        return lastPower ~= nil and lastPower > 0
    end

    local function IsTarget(unit)
        local ok, same = pcall(UnitIsUnit, unit, "target")
        return ok and Readable(same) and same == true
    end

    local function UnitText(unit)
        local isTarget = IsTarget(unit)
        local okName, name = pcall(UnitName, unit)
        return string.format("%s%s %s", unit, (isTarget and unit ~= "target") and " (target)" or "",
            okName and Show(name) or "?")
    end

    -- The player's casts close to a point, or "no cast" (a white swing or a proc).
    local function CastsNear(time)
        local names = {}
        for _, cast in ipairs(casts) do
            if math.abs(cast.time - time) <= CAST_NEAR then names[#names + 1] = cast.name end
        end
        return #names > 0 and table.concat(names, "+") or "no cast"
    end

    local function Plate(unit)
        local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
        return ok and plate or nil
    end

    -- Judged by the target at the point, not now: a white swing's report comes
    -- late, and the player may have changed target since.
    local function AddOffset(point, offset, unit)
        local plate, onTarget = Plate(unit), nil
        if plate and point.plate then onTarget = plate == point.plate else onTarget = IsTarget(unit) end
        point.offsets[#point.offsets + 1] = { offset = offset, onTarget = onTarget }
        Out(string.format("  %s %+.2f s %s", offset < 0 and "before" or "after", offset, UnitText(unit)))
    end

    local function Usable()
        local id = ns.GetSpellID("overpower")
        if not (id and C_Spell and C_Spell.IsSpellUsable) then return "unknown" end
        local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, id)
        if not ok then return "err" end
        return Show(usable) .. "/" .. Show(noPower)
    end

    local function Poll()
        local now = GetTime()
        local ok, power = pcall(UnitPower, "player", 4)
        if ok and Readable(power) and type(power) == "number" then
            if lastPower and power > lastPower then
                local point = { time = now, offsets = {}, plate = Plate("target") }
                if now - targetChangedAt <= 1 then
                    point.changed = string.format(" (target changed %.2f s before)", now - targetChangedAt)
                end
                points[#points + 1] = point
                local okT, hasTarget = pcall(UnitExists, "target")
                local target = (okT and Readable(hasTarget) and hasTarget) and UnitText("target") or "none"
                Out(string.format("POINT %d -> %d stance=%s target=%s cast=%s%s", lastPower, power,
                    tostring(ns.CurrentStance()), target, CastsNear(now), point.changed or ""))
                for _, dodge in ipairs(dodges) do
                    if now - dodge.time <= NEAR then AddOffset(point, dodge.time - now, dodge.unit) end
                end
            end
            lastPower = power
        end
        local usable = Usable()
        if usable ~= lastUsable then
            local point = points[#points]
            local since = point and string.format(" (%+.2f s after the point)", now - point.time) or ""
            Out("OP usable=" .. usable .. since)
            if point and not point.usableAt and usable:match("^true") and now - point.time <= NEAR then
                point.usableAt = now - point.time
            end
            lastUsable = usable
        end
    end

    local function OnEvent(_, event, ...)
        if event == "UNIT_COMBAT" then
            local unit, action = ...
            -- The units the addon matches; "targettarget" is the player's own dodges.
            if Readable(unit) and Readable(action) and action == "DODGE"
                and (unit == "target" or unit:find("^nameplate%d")) then
                local now = GetTime()
                while dodges[1] and now - dodges[1].time > NEAR do table.remove(dodges, 1) end
                dodges[#dodges + 1] = { time = now, unit = unit }
                Poll() -- a point gained this frame comes first
                local point = points[#points]
                if point and now - point.time <= NEAR and now > point.time then
                    AddOffset(point, now - point.time, unit)
                elseif not point or now - point.time > NEAR then
                    Out("DODGE " .. UnitText(unit) .. (PointUp()
                        and string.format(" (point already up, %+.2f s)", now - point.time) or " (no point yet)"))
                end
            end
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local _, _, spellID = ...
            local name = "<secret>"
            if Readable(spellID) and C_Spell and C_Spell.GetSpellName then
                local ok, n = pcall(C_Spell.GetSpellName, spellID)
                name = ok and Show(n) or tostring(spellID)
            end
            local now = GetTime()
            casts[#casts + 1] = { time = now, name = name }
            Poll() -- a point gained this frame comes first
            local point = points[#points]
            if point and (PointUp() or now - point.time <= CAST_NEAR) then
                Out(string.format("  cast %+.2f s %s", now - point.time, name))
            end
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
            local _, powerType = ...
            if Readable(powerType) and powerType == "COMBO_POINTS" then
                local ok, power = pcall(UnitPower, "player", 4)
                Out("  " .. event .. " combo points=" .. (ok and Show(power) or "err"))
            end
        elseif event == "PLAYER_TARGET_CHANGED" then
            targetChangedAt = GetTime()
            local ok, has = pcall(UnitExists, "target")
            -- Its nameplate too: mobs of the same name look alike here.
            local plate = "no nameplate"
            for i = 1, 40 do
                if IsTarget("nameplate" .. i) then plate = "nameplate" .. i break end
            end
            Out("TARGET -> " .. ((ok and Readable(has) and has) and UnitText("target") .. " " .. plate or "none"))
        end
        Poll()
    end

    local function Range(list)
        if #list == 0 then return "none" end
        table.sort(list)
        return string.format("%d, %+.2f to %+.2f s", #list, list[1], list[#list])
    end

    -- For each point, its nearest report: what the addon's matching needs.
    -- Split by what was cast (a white swing's report may come later than an
    -- ability's) and by whether the mob was the target.
    local function Summary()
        local groups, none, usable = {}, 0, {}
        for _, point in ipairs(points) do
            local nearest
            for _, o in ipairs(point.offsets) do
                if not nearest or math.abs(o.offset) < math.abs(nearest.offset) then nearest = o end
            end
            if nearest then
                local key = CastsNear(point.time) .. (nearest.onTarget and ", target" or ", other mob")
                    .. (point.changed and " (target just changed)" or "")
                local g = groups[key] or { before = {}, after = {} }
                groups[key] = g
                table.insert(nearest.offset < 0 and g.before or g.after, nearest.offset)
            else
                none = none + 1
            end
            if point.usableAt then usable[#usable + 1] = point.usableAt end
        end
        Out(string.format("SUMMARY %d points, %d with no dodge report within %.1f s", #points, none, NEAR))
        for key, g in pairs(groups) do
            Out(string.format("  %s: before %s; after %s", key, Range(g.before), Range(g.after)))
        end
        Out("  OP usable after the point: " .. Range(usable))
    end

    function ns.ToggleDodgeProbe()
        if probe then
            probe:UnregisterAllEvents()
            probe:SetScript("OnUpdate", nil)
            probe = nil
            Summary()
            Out("off")
            return
        end
        wipe(dodges)
        wipe(points)
        wipe(casts)
        lastPower, lastUsable = nil, nil
        probe = CreateFrame("Frame")
        probe:RegisterEvent("UNIT_COMBAT") -- every unit, nameplates included
        probe:RegisterEvent("PLAYER_TARGET_CHANGED")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_SPELLCAST_SUCCEEDED", "player")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_POWER_UPDATE", "player")
        pcall(probe.RegisterUnitEvent, probe, "UNIT_POWER_FREQUENT", "player")
        probe:SetScript("OnEvent", OnEvent)
        probe:SetScript("OnUpdate", Poll) -- every frame: the offsets are small
        Out("on (/opa dodgeprobe again to stop and see the summary)")
        Poll()
    end
end
