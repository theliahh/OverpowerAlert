local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua
local UI = ns.OptionsUI

-- The options window: one entry in the game's settings, with three tabs.
-- Alerts (OptionsAlerts.lua) lists every alert and opens each one's page;
-- General and Profiles are in OptionsGeneral.lua. Nothing scrolls: each tab
-- and page fits the window.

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

    -- Where the tabs show their views.
    local area = CreateFrame("Frame", nil, panel)
    area:SetPoint("TOP", divider, "BOTTOM", 0, -4)
    area:SetPoint("LEFT", panel, "LEFT", 0, 0)
    area:SetPoint("BOTTOMRIGHT", -12, 4)

    local alerts = UI.BuildAlerts(area)
    local views = { general = UI.BuildGeneral(area), profiles = UI.BuildProfiles(area) }
    local tabs, selected = {}, "alerts"

    local function SelectTab(key)
        if key ~= selected then ns.EndPreviews() end
        selected = key
        for k, tab in pairs(tabs) do tab:SetSelected(k == key) end
        alerts.Hide()
        for _, view in pairs(views) do view:Hide() end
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

    panel:SetScript("OnHide", ns.EndPreviews)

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
