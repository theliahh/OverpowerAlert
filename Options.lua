local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua
local UI = ns.OptionsUI

-- The options window: one entry in the game's settings, with three tabs.
-- Alerts (OptionsAlerts.lua) lists every alert and opens each one's page;
-- General and Profiles are in OptionsGeneral.lua. Nothing scrolls: each tab
-- and page fits the window.

-- Updated while the game was running, and it only reloaded: the client may not
-- see files that are new in the update, and the window is built from them. The
-- alerts don't need them, so just say how to get the options back.
if not (UI and UI.BuildAlerts and UI.BuildGeneral) then
    local function AskToRestart() ns.Print(L.RESTART_FOR_OPTIONS) end
    ns.CreateOptions, ns.OpenOptions = AskToRestart, AskToRestart
    return
end

local category, panel
local pendingAlert -- an alert whose page opens when the window next shows
-- While OpenOptions opens the window: the game's settings window can show
-- the panel more than once as it opens, and each time is the same open.
local opening, shownWhileOpening = false, false

-- Ends every preview the window's Preview buttons hold up: when the window
-- closes, or another tab, page or card opens.
function ns.EndPreviews()
    if ns.EndAlertPreviews then ns.EndAlertPreviews() end
    if ns.EndExtrasPreviews then ns.EndExtrasPreviews() end
    if ns.EndBarGlowPreviews then ns.EndBarGlowPreviews() end
end

local function CreateTab(parent, text)
    -- Top-style tabs where the client has them, plain buttons otherwise.
    local ok, tab = pcall(CreateFrame, "Button", nil, parent, "PanelTopTabButtonTemplate")
    local isTab = ok and tab ~= nil
    if not isTab then tab = UI.Button(parent, text, 120) end
    tab:SetText(text)
    if isTab and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 15) end

    function tab:SetSelected(selected)
        if isTab and PanelTemplates_SelectTab then
            if selected then PanelTemplates_SelectTab(self) else PanelTemplates_DeselectTab(self) end
            -- The Alerts tab stays clickable: from an alert's page it goes
            -- back to the list.
            self:Enable()
        elseif selected then
            self:LockHighlight()
        else
            self:UnlockHighlight()
        end
    end
    return tab
end

-- Easter egg: clicking the window's title five times brings out doncer,
-- on the line under the tabs. Five more, or closing the window, sends it away.
-- For a character whose name starts with CAT_NAME it's out from the start.
-- Media\cat.tga holds its 125 frames, 16 to a row in 64x64 cells.
local CAT_CLICKS, CAT_PAUSE = 5, 1 -- clicks further apart (seconds) start over
local CAT_NAME = "Ahl"

local function AddCat(title, floor)
    local cat, dance
    local clicks, last = 0, 0

    local function Toggle()
        if cat and cat:IsShown() then
            cat:Hide()
            dance:Stop()
            return
        end
        if not cat then -- made on first use, so the picture isn't loaded before
            cat = panel:CreateTexture(nil, "OVERLAY")
            cat:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\cat.tga")
            cat:SetSize(88, 88)
            -- The cat fills the middle half of its cell: this stands it on the line,
            -- just short of the subtitle.
            cat:SetPoint("BOTTOMRIGHT", floor, "TOPRIGHT", 0, -22)
            dance = cat:CreateAnimationGroup()
            dance:SetLooping("REPEAT")
            local flip = dance:CreateAnimation("FlipBook")
            flip:SetDuration(5)
            flip:SetFlipBookRows(8)
            flip:SetFlipBookColumns(16)
            flip:SetFlipBookFrames(125)
        end
        cat:Show()
        dance:Play()
    end

    local button = CreateFrame("Button", nil, panel)
    button:SetAllPoints(title)
    button:SetScript("OnClick", function()
        local now = GetTime()
        clicks = now - last <= CAT_PAUSE and clicks + 1 or 1
        last = now
        if clicks == CAT_CLICKS then
            clicks = 0
            Toggle()
        end
    end)
    button:SetScript("OnShow", function()
        local name = UnitName("player")
        if name and name:sub(1, #CAT_NAME) == CAT_NAME and not (cat and cat:IsShown()) then Toggle() end
    end)
    button:SetScript("OnHide", function()
        clicks = 0
        if cat and cat:IsShown() then Toggle() end
    end)
end

function ns.CreateOptions()
    panel = CreateFrame("Frame", "OverpowerAlertOptionsPanel")
    panel.name = L.ADDON_TITLE

    local title = UI.Label(panel, L.ADDON_TITLE, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)

    local sub = UI.Label(panel, L.OPTIONS_SUBTITLE, "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)

    -- Tab heights differ between templates, so the divider and pages hang
    -- off the tabs rather than a fixed offset.
    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.15)
    divider:SetHeight(1)

    AddCat(title, divider)

    -- Where the tabs show their views.
    local area = CreateFrame("Frame", nil, panel)
    area:SetPoint("TOP", divider, "BOTTOM", 0, -4)
    area:SetPoint("LEFT", panel, "LEFT", 0, 0)
    area:SetPoint("BOTTOMRIGHT", -12, 4)

    local alerts = UI.BuildAlerts(area)
    local views = { general = UI.BuildGeneral(area), profiles = UI.BuildProfiles(area) }
    local tabs, selected = {}, "alerts"

    local function HideViews()
        alerts.Hide()
        for _, view in pairs(views) do view:Hide() end
    end

    local function SelectTab(key)
        UI.CloseDialog()
        if key ~= selected then ns.EndPreviews() end
        selected = key
        for k, tab in pairs(tabs) do tab:SetSelected(k == key) end
        HideViews()
        if key == "alerts" then alerts.ShowList() else views[key].Open() end
    end

    local prevTab
    for _, t in ipairs({ { "alerts", L.ALERTS }, { "general", L.GENERAL }, { "profiles", L.PROFILES } }) do
        local key = t[1]
        local tab = CreateTab(panel, t[2])
        if prevTab then
            tab:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        else
            tab:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)
            divider:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", -4, 0)
            divider:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
        end
        tab:SetScript("OnClick", function() SelectTab(key) end)
        tabs[key] = tab
        prevTab = tab
    end

    -- The window always opens on the list, or on the page /opa <alert> asked for.
    panel:SetScript("OnShow", function()
        local key = pendingAlert
        if opening then shownWhileOpening = true else pendingAlert = nil end
        SelectTab("alerts")
        if key then alerts.ShowPage(key) end
    end)

    panel:SetScript("OnHide", function()
        ns.EndPreviews()
        UI.CloseDialog()
    end)

    -- Whether the window is on screen. Until the game's settings window first
    -- shows it, the panel has no parent and counts as visible.
    local function Open() return panel:GetParent() ~= nil and panel:IsVisible() end

    -- Opens the window on an alert's page, if it's showing already.
    function ns.ShowAlertPage(key)
        if not Open() then return false end
        SelectTab("alerts")
        if key then alerts.ShowPage(key) end
        return true
    end

    -- Another profile is about to be used (picked, or a talent set swap), but
    -- isn't yet. Lock everything under the layout it was unlocked in, and hide
    -- the view, which saves a half-typed number where it belongs
    -- (ns.RefreshOptions shows it again). An open dialog was about the old one.
    function ns.BeforeProfileChange()
        ns.StopArranging()
        ns.SetUnlocked(nil, nil, false)
        ns.LockAllExtras()
        UI.CloseDialog()
        HideViews()
    end

    -- Every setting changed at once (a profile or talent set swap): reload
    -- what's showing, without changing it.
    function ns.RefreshOptions()
        if not Open() then return end
        if selected == "alerts" then alerts.Reload() else views[selected].Reload() end
    end

    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        category = panel
    end
end

--------------------------------------------------------------------------------
-- Arranging: the window hides, and every alert that's on shows at once to be
-- dragged into place. Done (or Escape) locks them; so does combat. ns.arranging
-- is set meanwhile: the alerts show short names, and right-click doesn't lock.
--------------------------------------------------------------------------------

local arrangeBar

-- What there is to drag: { key, kind } for each ability's text and icon, and
-- the reminders' keys. Also the names of the abilities whose icon uses the
-- nameplate, by how: onPlate.fallback, .both, and .plate (only there, so left out).
local function Arrangeable()
    local alerts, reminders, onPlate = {}, {}, { fallback = {}, both = {}, plate = {} }
    for _, ability in ipairs(ns.ABILITIES) do
        local cfg = ns.Config(ability.key)
        if cfg.enabled then
            local place = ns.GetIconPlace(ability.key)
            if onPlate[place] then table.insert(onPlate[place], ability.name) end
            if place ~= "plate" and place ~= "none" then
                alerts[#alerts + 1] = { ability.key, "icon" }
            end
            if cfg.showText then alerts[#alerts + 1] = { ability.key, "text" } end
        end
    end
    if ns.BattleShoutConfig().enabled then reminders[#reminders + 1] = "battleShout" end
    if ns.WeaponEnhancementConfig().enabled then reminders[#reminders + 1] = "weaponEnhancement" end
    return alerts, reminders, onPlate
end

-- Why there's nothing to arrange now, or nil.
function ns.CannotArrange()
    if InCombatLockdown() then return L.ARRANGE_IN_COMBAT end
    local alerts, reminders = Arrangeable()
    if #alerts + #reminders == 0 then return L.ARRANGE_NONE end
end

local function BuildArrangeBar()
    -- Named, so Escape closes it.
    local bar = CreateFrame("Frame", "OverpowerAlertArrangeFrame", UIParent)
    bar:SetWidth(380)
    bar:SetPoint("CENTER", -420, 40) -- beside the alerts' default spots, not over them
    bar:SetFrameStrata("FULLSCREEN_DIALOG")
    bar:SetToplevel(true)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    if bar.SetDontSavePosition then bar:SetDontSavePosition(true) end
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", bar.StopMovingOrSizing)
    bar:Hide()
    tinsert(UISpecialFrames, "OverpowerAlertArrangeFrame")

    local border = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -2, 2)
    border:SetPoint("BOTTOMRIGHT", 2, -2)
    border:SetColorTexture(0.6, 0.5, 0.2, 1)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.97)

    local title = UI.Label(bar, L.ARRANGE, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    bar.text = UI.Label(bar, "", "GameFontHighlight")
    bar.text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    bar.text:SetWidth(352)
    bar.text:SetJustifyH("LEFT")
    bar.done = UI.Button(bar, L.ARRANGE_DONE, 100)
    bar.done:SetPoint("BOTTOMRIGHT", -14, 12)
    bar.done:SetScript("OnClick", function()
        bar:Hide()
        ns.OpenOptions()
    end)

    -- However it closes, everything locks.
    bar:SetScript("OnHide", function()
        bar:StopMovingOrSizing()
        ns.arranging = false
        ns.SetUnlocked(nil, nil, false)
        ns.LockAllExtras()
    end)
    bar:SetScript("OnEvent", function()
        if not bar:IsShown() then return end
        bar:Hide()
        ns.Print(L.ARRANGE_STOPPED)
    end)
    bar:RegisterEvent("PLAYER_REGEN_DISABLED")

    function bar:Fit(onPlate)
        local parts = { L.ARRANGE_HELP }
        for _, note in ipairs({ { "fallback", L.ARRANGE_FALLBACK }, { "both", L.ARRANGE_BOTH }, { "plate", L.ARRANGE_PLATES } }) do
            local names = onPlate[note[1]]
            if #names > 0 then parts[#parts + 1] = note[2]:format(table.concat(names, ", ")) end
        end
        self.text:SetText(table.concat(parts, "\n\n"))
        self:SetHeight(12 + title:GetStringHeight() + 8 + self.text:GetStringHeight() + 12 + 24 + 12)
    end
    return bar
end

function ns.StopArranging()
    if arrangeBar then arrangeBar:Hide() end
end

function ns.StartArranging()
    if ns.arranging or ns.CannotArrange() then return end
    local window = SettingsPanel or InterfaceOptionsFrame
    if window and window:IsShown() then
        -- Game settings waiting to be applied: the game asks about those first.
        if window.HasUnappliedSettings and window:HasUnappliedSettings() then
            window:Close(true)
            return
        end
        HideUIPanel(window)
    end
    ns.EndPreviews()
    ns.SetUnlocked(nil, nil, false)
    ns.LockAllExtras()

    local alerts, reminders, onPlate = Arrangeable()
    arrangeBar = arrangeBar or BuildArrangeBar()
    ns.arranging = true
    for _, alert in ipairs(alerts) do ns.SetUnlocked(alert[1], alert[2], true) end
    for _, key in ipairs(reminders) do ns.SetExtrasUnlocked(key, true) end
    arrangeBar:Fit(onPlate)
    arrangeBar:Show()
end

-- Opens the options window: on the list of alerts, or on `alertKey`'s page
-- (an ability's key, "battleShout" or "weaponEnhancement").
function ns.OpenOptions(alertKey)
    if ns.ShowAlertPage and ns.ShowAlertPage(alertKey) then return end
    pendingAlert = alertKey
    opening, shownWhileOpening = true, false
    if Settings and Settings.OpenToCategory and category and category.GetID then
        Settings.OpenToCategory(category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory and category then
        InterfaceOptionsFrame_OpenToCategory(category)
        InterfaceOptionsFrame_OpenToCategory(category)
    end
    opening = false
    -- Shown now: done. Otherwise the page opens when the window next shows.
    if shownWhileOpening then pendingAlert = nil end
end
