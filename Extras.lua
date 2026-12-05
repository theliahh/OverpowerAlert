local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua

-- Extras tab: reminders that aren't procs. Each is an icon that stays up while
-- its condition holds, rather than an alert that fades out, so these icons are
-- separate from Display.lua's ability elements. Both can be unlocked to move,
-- reset and previewed from the Extras tab; positions and sizes live in the
-- profile (ns.BattleShoutConfig, ns.WeaponEnhancementConfig).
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
-- State shared by both reminders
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
-- In combat the game hides the player's auras from addons, so the state is an
-- expiry time fed by two sources: a readable aura wins; otherwise the
-- player's own cast (its spell ID is readable) restarts the timer from the
-- duration last read off the player's own shout (Booming Voice lengthens it).
-- Leaving combat reads the aura again and corrects any guess.
--------------------------------------------------------------------------------

local BATTLE_SHOUT_RANKS = { 25289, 11551, 11550, 11549, 6192, 5242, 6673 }
local IS_BATTLE_SHOUT = {}
for _, id in ipairs(BATTLE_SHOUT_RANKS) do IS_BATTLE_SHOUT[id] = true end
local BATTLE_SHOUT_ICON = 132333 -- Ability_Warrior_BattleShout
local EXPIRING = 30              -- seconds left at which it glows
local DEFAULT_DURATION = 120     -- until a shout of the player's own is read

local shoutExpires = 0           -- GetTime() the buff runs out; 0: not up
local shoutDuration = DEFAULT_DURATION
local shoutKnown = false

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
            if Readable(source) and source == "player" and type(duration) == "number"
                and Readable(duration) and duration > 0 then
                shoutDuration = duration
            end
            local expires = aura.expirationTime
            if type(expires) == "number" and Readable(expires) and expires > 0 then return expires end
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
    shoutExpires = GetTime() + shoutDuration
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
-- Updating
--------------------------------------------------------------------------------

local function UpdateAll()
    UpdateBattleShout()
    UpdateWeaponEnhancement()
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
        local show = value and icon.config().enabled or false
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
    elseif event == "PLAYER_ENTERING_WORLD" then
        local isLogin, isReload = ...
        if isLogin or isReload then trustEnchantsAt = GetTime() + SETTLE end
        UpdateAll()
    elseif event == "PLAYER_UPDATE_RESTING" then
        UpdateAll()
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if ... == "player" then UpdateWeaponEnhancement() end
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

    ready = true
    fighting = InCombatLockdown() and true or false
    trustEnchantsAt = GetTime() + SETTLE
    RefreshShoutKnown()
    CheckBattleShout()

    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_UPDATE_RESTING")
    pcall(events.RegisterUnitEvent, events, "UNIT_INVENTORY_CHANGED", "player")
    pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
    pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player")
    C_Timer.NewTicker(TICK, UpdateAll)
    ns.ApplyExtras()
end
