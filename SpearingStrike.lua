local ADDON_NAME, ns = ...

-- Spearing Strike hits Giants and Dragonkin much harder. This says when the
-- target is one, for the icon (Extras.lua) and the action bar glow
-- (ActionBars.lua).
--
-- The game can hide a mob's creature type from addons, in dungeons and raids
-- above all. A hidden (secret) type can't be compared, but it can be given to a
-- status bar, which fills by that much. So a "type gate" draws the look twice,
-- each inside a window that clips it, and hangs the windows off the end of the
-- fill: only for a Giant or a Dragonkin does one of them land on the look. The
-- addon never learns whether it did.

local SPEARING_STRIKE = 1310222
local DRAGONKIN, GIANT = 2, 5 -- UnitCreatureType's second return
local STRONG_AGAINST = { DRAGONKIN, GIANT }
local MAX_TYPE = 8   -- the ruler's length, in types; IDs past it stop there
local PAD = 0.4      -- room round the look for its glow, as a part of its size

ns.SPEARING_STRIKE = SPEARING_STRIKE

local Readable = ns.Readable

-- A unit function's answer, or nil if it fails or is hidden.
local function Ask(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok and Readable(v) then return v end
end

-- Whether Spearing Strike's bonus applies to the target: true, false, or
-- "hidden" and the secret creature type. False too while the player can't use
-- it: not learned, or on cooldown.
function ns.SpearingStrikeTarget()
    if not ns.IsKnown(SPEARING_STRIKE) then return false end
    if Ask(UnitExists, "target") == false then return false end
    if Ask(UnitIsDeadOrGhost, "target") then return false end
    if Ask(UnitCanAttack, "player", "target") == false then return false end
    if ns.SpellOnCooldown(SPEARING_STRIKE) then return false end
    local ok, _, id = pcall(UnitCreatureType, "target")
    if not ok then return false end
    if not Readable(id) then return "hidden", id end
    return id == DRAGONKIN or id == GIANT
end

--------------------------------------------------------------------------------
-- The type gate
--------------------------------------------------------------------------------

local Gate = {}
Gate.__index = Gate

-- A gate over `owner`. `decorate(look)`, if given, draws on each look, which
-- is a frame the size of the owner and in its place.
function ns.CreateTypeGate(owner, decorate)
    local gate = setmetatable({ owner = owner, windows = {} }, Gate)
    local root = CreateFrame("Frame", nil, owner)
    root:SetAllPoints()
    root:Hide()
    gate.root = root

    local ruler = CreateFrame("StatusBar", nil, root)
    ruler:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    ruler:SetMinMaxValues(0, MAX_TYPE)
    ruler:SetAlpha(0)
    gate.ruler = ruler

    for i, typeID in ipairs(STRONG_AGAINST) do
        local clip = CreateFrame("Frame", nil, root)
        clip:SetClipsChildren(true)
        -- Placed by the owner, not the window: only the window's place is
        -- hidden, so glows can still measure what they're on.
        local look = CreateFrame("Frame", nil, clip)
        look:SetPoint("CENTER", owner, "CENTER")
        if decorate then decorate(look) end
        gate.windows[i] = { typeID = typeID, clip = clip, look = look }
    end
    return gate
end

function Gate:Resize(width, height)
    if self.width == width and self.height == height then return end
    self.width, self.height = width, height
    self:Glow(nil) -- glows are sized when they start
    local across, tall = width * (1 + 2 * PAD), height * (1 + 2 * PAD)
    -- How far one type moves the windows: enough that a glow's opening burst,
    -- up to three times the look's size, doesn't reach the next type's window.
    local step = width * 4
    self.ruler:ClearAllPoints()
    self.ruler:SetSize(MAX_TYPE * step, tall)
    self.ruler:SetPoint("LEFT", self.owner, "CENTER", -across / 2, 0)
    local fill = self.ruler:GetStatusBarTexture()
    for _, w in ipairs(self.windows) do
        w.look:SetSize(width, height)
        w.clip:ClearAllPoints()
        w.clip:SetSize(across, tall)
        w.clip:SetPoint("LEFT", fill, "RIGHT", -w.typeID * step, 0)
    end
end

function Gate:Glow(style)
    if style == "none" then style = nil end
    if self.style == style then return end
    self.style = style
    for _, w in ipairs(self.windows) do
        if style then
            ns.StartGlow(w.look, style, true)
        else
            ns.StopGlow(w.look)
        end
    end
end

-- Shows the look, glowing in `style`, if the secret `typeID` is one of ours.
function Gate:Show(typeID, style)
    self:Resize(self.owner:GetSize())
    self.ruler:SetValue(typeID)
    self:Glow(style)
    self.root:Show()
end

function Gate:Hide()
    self:Glow(nil)
    self.root:Hide()
end
