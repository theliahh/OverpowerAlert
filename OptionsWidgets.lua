local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua

-- The options window's shared pieces: controls, views, stacked rows, the
-- card strip, tooltips and the menus used in more than one place. The other
-- options files (OptionsAlerts.lua, OptionsGeneral.lua, Options.lua) reach
-- them through ns.OptionsUI.
--
-- A view is one screen of the window (the list of alerts, one alert's page,
-- the General tab...). Controls find their view by walking up their parents:
-- each registers how to load itself from the settings (UI.OnLoad), and tells
-- the view after it saves a change (UI.Notify), so the view can re-lay its
-- rows and the card summaries.
local UI = {}
ns.OptionsUI = UI

UI.CHANNELS = {
    { value = "Master",   label = L.CHANNEL_MASTER },
    { value = "SFX",      label = L.CHANNEL_SFX },
    { value = "Dialog",   label = L.CHANNEL_DIALOG },
    { value = "Ambience", label = L.CHANNEL_AMBIENCE },
    { value = "Music",    label = L.CHANNEL_MUSIC },
}

local SIZE_NAMES = { L.SIZE_SMALL, L.SIZE_MEDIUM, L.SIZE_LARGE, L.SIZE_HUGE, L.SIZE_MASSIVE }

local function Sizes(values)
    local list = {}
    for i, v in ipairs(values) do
        list[i] = { value = v, label = L.SIZE_LABEL:format(SIZE_NAMES[i], v) }
    end
    return list
end

UI.TEXT_SIZES = Sizes({ 24, 30, 36, 48, 64 })

UI.NAMEPLATE_SIDES = {
    { value = "TOP",    label = L.SIDE_TOP },
    { value = "BOTTOM", label = L.SIDE_BOTTOM },
    { value = "LEFT",   label = L.SIDE_LEFT },
    { value = "RIGHT",  label = L.SIDE_RIGHT },
}

UI.ICON_LAYOUTS = {
    { value = "separate", label = L.ICON_LAYOUT_SEPARATE },
    { value = "group",    label = L.ICON_LAYOUT_GROUP },
}

UI.GROUP_GROWS = {
    { value = "RIGHT",   label = L.GROW_RIGHT },
    { value = "LEFT",    label = L.GROW_LEFT },
    { value = "UP",      label = L.GROW_UP },
    { value = "DOWN",    label = L.GROW_DOWN },
    { value = "HCENTER", label = L.GROW_HCENTER },
    { value = "VCENTER", label = L.GROW_VCENTER },
}

local MAX_OFFSET = 500
local MENU_MAX_HEIGHT = 400
UI.MENU_MAX_HEIGHT = MENU_MAX_HEIGHT

--------------------------------------------------------------------------------
-- Views
--------------------------------------------------------------------------------

-- A screen filling `parent`, hidden until shown. view.Load() reloads every
-- control on it from the settings; view.OnSettingChanged() re-lays it after
-- a change.
function UI.View(parent)
    local view = CreateFrame("Frame", nil, parent)
    view:SetAllPoints(parent)
    view:Hide()
    view.loaders, view.layouts = {}, {}
    function view.OnSettingChanged()
        for _, fn in ipairs(view.layouts) do fn() end
    end
    function view.Load()
        for _, fn in ipairs(view.loaders) do fn() end
        view.OnSettingChanged()
    end
    return view
end

-- The nearest of `frame` and its parents that has `field`.
local function Owner(frame, field)
    while frame do
        if frame[field] then return frame end
        frame = frame:GetParent()
    end
end

-- `fn` runs whenever the view holding `widget` loads.
function UI.OnLoad(widget, fn)
    local view = Owner(widget, "loaders")
    if view then view.loaders[#view.loaders + 1] = fn end
end

-- `fn` runs after any change on the view holding `widget`, and when it loads.
function UI.OnChange(widget, fn)
    local view = Owner(widget, "layouts")
    if view then view.layouts[#view.layouts + 1] = fn end
end

-- `widget` saved a change.
function UI.Notify(widget)
    local view = Owner(widget, "OnSettingChanged")
    if view then view.OnSettingChanged() end
end

--------------------------------------------------------------------------------
-- Controls
--------------------------------------------------------------------------------

function UI.Label(parent, text, template)
    local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontNormal")
    fs:SetText(text)
    return fs
end

function UI.Button(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetText(text)
    return b
end

-- Shows `text` (a string, or a function returning one, or nil for no tooltip)
-- on hovering `frame`; `title` likewise goes above it. A checkbox's label
-- counts as part of it.
function UI.Tooltip(frame, text, title)
    local function Fit(self)
        if self.label then self:SetHitRectInsets(0, -(self.label:GetStringWidth() + 4), 0, 0) end
    end
    Fit(frame)
    frame:HookScript("OnShow", Fit)
    if frame.SetMotionScriptsWhileDisabled then frame:SetMotionScriptsWhileDisabled(true) end
    frame:HookScript("OnEnter", function(self)
        local body = text
        if type(text) == "function" then body = text() end
        if not body then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if title then
            GameTooltip:SetText(title, 1, 1, 1)
            GameTooltip:AddLine(body, 1, 0.82, 0, true)
        else
            GameTooltip:SetText(body, 1, 0.82, 0, 1, true)
        end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A checkbox showing get() and calling set(checked) when clicked.
function UI.Checkbox(parent, label, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    local text = cb.Text or cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    text:SetText(label)
    cb.label = text
    local function Load() cb:SetChecked(get() and true or false) end
    cb:SetScript("OnShow", Load)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        UI.Notify(self)
    end)
    UI.OnLoad(cb, Load)
    return cb
end

-- A checkbox for `key` in the table `cfg()` returns; `after(value)` runs
-- once it's saved.
function UI.ConfigCheckbox(parent, label, cfg, key, after)
    return UI.Checkbox(parent, label,
        function() return cfg()[key] end,
        function(value)
            cfg()[key] = value
            if after then after(value) end
        end)
end

-- A dropdown of radio choices: options() returns { value, label } entries.
function UI.Dropdown(parent, width, options, get, set)
    local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dd:SetWidth(width)
    dd:SetupMenu(function(_, root)
        for _, opt in ipairs(options()) do
            root:CreateRadio(opt.label,
                function() return get() == opt.value end,
                function()
                    set(opt.value)
                    UI.Notify(dd)
                end)
        end
    end)
    UI.OnLoad(dd, function() dd:GenerateMenu() end)
    return dd
end

-- A box for a whole number of pixels (negative allowed), saved on Enter or
-- when it loses focus. Anything that isn't a number puts the saved value back.
function UI.NumberBox(parent, get, set)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(60, 22)
    box:SetAutoFocus(false)
    local function Load() box:SetText(tostring(get() or 0)) end
    box:SetScript("OnShow", Load)
    box:SetScript("OnEditFocusLost", function(self)
        local v = tonumber(self:GetText())
        if v then
            set(math.max(-MAX_OFFSET, math.min(MAX_OFFSET, math.floor(v + 0.5))))
            UI.Notify(self)
        end
        Load()
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) Load(); self:ClearFocus() end)
    UI.OnLoad(box, Load)
    return box
end

-- A slider for a whole number from minValue to maxValue, with steppers, and
-- a box on its right showing the value that a size can also be typed into
-- (saved on Enter or when it loses focus; out of range is clamped, anything
-- else puts the value back). `setValue` runs as it changes.
function UI.Slider(parent, width, minValue, maxValue, getValue, setValue)
    local slider = CreateFrame("Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
    slider:SetWidth(width)
    local loading = false

    local box = CreateFrame("EditBox", nil, slider, "InputBoxTemplate")
    box:SetSize(44, 22)
    box:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true) -- digits only; the range is checked below
    box:SetMaxLetters(3)
    box:SetJustifyH("CENTER")
    slider.input = box

    local function Show(value) box:SetText(tostring(math.floor(value + 0.5))) end

    slider:Init(getValue(), minValue, maxValue, maxValue - minValue, nil)
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
        if not box:HasFocus() then Show(value) end
        if not loading then
            setValue(math.floor(value + 0.5))
            UI.Notify(slider)
        end
    end, slider)

    local function Apply()
        local v = tonumber(box:GetText())
        if v then
            v = math.max(minValue, math.min(maxValue, math.floor(v + 0.5)))
            slider.Slider:SetValue(v) -- saves it, through OnValueChanged
        end
        Show(slider.Slider:GetValue())
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", Apply)
    box:SetScript("OnEscapePressed", function(self)
        Show(slider.Slider:GetValue())
        self:ClearFocus()
    end)

    local function Load()
        loading = true
        slider.Slider:SetValue(getValue())
        loading = false
        Show(getValue())
    end
    Show(getValue())
    UI.OnLoad(slider, Load)
    return slider
end

--------------------------------------------------------------------------------
-- Rows: controls stacked down a frame, each row shown only while its
-- condition holds, with the rows below closing up under it.
--------------------------------------------------------------------------------

-- Rows start `top` pixels down `parent`, `x` from its left edge.
function UI.Stack(parent, x, top)
    local stack = { rows = {} }
    -- A row `height` tall, `gap` below the one before; shown while shown()
    -- (always without it).
    function stack.Row(height, shown, gap)
        local row = CreateFrame("Frame", nil, parent)
        row:SetHeight(height)
        stack.rows[#stack.rows + 1] = { frame = row, shown = shown, gap = gap or 6 }
        return row
    end
    function stack.Layout()
        local y, first = top or 0, true
        for _, r in ipairs(stack.rows) do
            local on = not r.shown or r.shown() and true or false
            r.frame:SetShown(on)
            if on then
                if not first then y = y + r.gap end
                r.frame:ClearAllPoints()
                r.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
                r.frame:SetPoint("RIGHT", parent, "RIGHT", -x, 0)
                y = y + r.frame:GetHeight()
                first = false
            end
        end
        stack.height = y
        return y
    end
    UI.OnChange(parent, stack.Layout)
    return stack
end

-- A label row and, under it, a row for its control. Returns both.
function UI.LabelledRow(stack, text, height, shown, gap)
    local labelRow = stack.Row(14, shown, gap or 10)
    local label = UI.Label(labelRow, text)
    label:SetPoint("LEFT")
    return stack.Row(height, shown, 4), label, labelRow
end

--------------------------------------------------------------------------------
-- Card strip: a row of cards, each with its name and its current value
-- (summary()). Clicking a card shows its settings (the frame build(body)
-- filled) and hides the open one's. The summaries follow every change on
-- the view.
--------------------------------------------------------------------------------

local CARD_HEIGHT, CARD_GAP, CARD_MAX_WIDTH = 40, 4, 160

-- `cards`: { key, title, summary, build, full } each. summary() is the value
-- on the card; hovering it shows full(), for a summary that's shortened.
-- `top`: pixels down `parent`. Set strip.onSelect to a function to have it
-- called with the key of each card opened.
function UI.CardStrip(parent, cards, top)
    local strip = { cards = cards, buttons = {}, bodies = {} }

    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -top)
    holder:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
    holder:SetHeight(CARD_HEIGHT)
    strip.holder = holder

    local function Arrange()
        local width = holder:GetWidth()
        if not width or width <= 0 then return end
        local each = math.min(CARD_MAX_WIDTH, (width - CARD_GAP * (#cards - 1)) / #cards)
        for i, b in ipairs(strip.buttons) do
            b:SetWidth(each)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) * (each + CARD_GAP), 0)
        end
    end
    holder:SetScript("OnSizeChanged", Arrange)

    for _, card in ipairs(cards) do
        local b = CreateFrame("Button", nil, holder)
        b:SetHeight(CARD_HEIGHT)
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.07)
        local selected = b:CreateTexture(nil, "BORDER")
        selected:SetAllPoints()
        selected:SetColorTexture(1, 0.82, 0, 0.2)
        selected:Hide()
        local edge = b:CreateTexture(nil, "ARTWORK")
        edge:SetPoint("BOTTOMLEFT")
        edge:SetPoint("BOTTOMRIGHT")
        edge:SetHeight(2)
        edge:SetColorTexture(1, 0.82, 0, 0.9)
        edge:Hide()
        b.selectedLook = { selected, edge }
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)

        b.title = b:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        b.title:SetPoint("TOPLEFT", 4, -6)
        b.title:SetPoint("TOPRIGHT", -2, -6)
        b.title:SetJustifyH("LEFT")
        b.title:SetWordWrap(false)
        b.title:SetText(card.title)
        b.summary = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        b.summary:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -4)
        b.summary:SetPoint("RIGHT", -2, 0)
        b.summary:SetJustifyH("LEFT")
        b.summary:SetWordWrap(false) -- too long: cut off with "..."
        b.key = card.key
        b:SetScript("OnClick", function() strip.Select(card.key) end)
        if card.summary then UI.Tooltip(b, card.full or card.summary, card.title) end
        strip.buttons[#strip.buttons + 1] = b

        local body = CreateFrame("Frame", nil, parent)
        body:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(top + CARD_HEIGHT + 10))
        body:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
        body:Hide()
        strip.bodies[card.key] = body
        card.build(body)
    end

    -- Opens the card `key` (the first without one). Leaving a card ends its
    -- previews.
    function strip.Select(key)
        key = key and strip.bodies[key] and key or cards[1].key
        if strip.selected and key ~= strip.selected and ns.EndPreviews then ns.EndPreviews() end
        strip.selected = key
        Arrange()
        for _, b in ipairs(strip.buttons) do
            local on = b.key == key
            for _, t in ipairs(b.selectedLook) do t:SetShown(on) end
            strip.bodies[b.key]:SetShown(on)
        end
        if strip.onSelect then strip.onSelect(key) end
    end

    function strip.Title(key)
        for _, card in ipairs(cards) do
            if card.key == key then return card.title end
        end
    end

    function strip.Refresh()
        for i, card in ipairs(cards) do
            strip.buttons[i].summary:SetText(card.summary and card.summary() or "")
        end
    end
    UI.OnChange(holder, strip.Refresh)
    return strip
end

--------------------------------------------------------------------------------
-- Unlock buttons, kept saying Unlock or Lock as the alerts are moved
--------------------------------------------------------------------------------

local unlockButtons = {} -- ["<abilityKey>/<kind>"] = { button, unlockText, lockText }

function ns.OnUnlockChanged(abilityKey, kind, isUnlocked)
    local b = unlockButtons[abilityKey .. "/" .. kind]
    if b then b.button:SetText(isUnlocked and b.lockText or b.unlockText) end
end

-- An Unlock button for an ability's text or icon (kind), or for the icon
-- group (abilityKey "general", kind "icon").
function UI.UnlockButton(parent, abilityKey, kind, unlockText, lockText)
    local b = UI.Button(parent, unlockText, 120)
    local key = abilityKey ~= "general" and abilityKey or nil
    b:SetScript("OnClick", function()
        local unlock = not ns.IsUnlocked(key, kind)
        ns.SetUnlocked(key, kind, unlock)
        if unlock and not ns.IsUnlocked(key, kind) then ns.Print(L.GROUP_NOTHING) end
    end)
    unlockButtons[abilityKey .. "/" .. kind] = { button = b, unlockText = unlockText, lockText = lockText }
    UI.OnLoad(b, function() b:SetText(ns.IsUnlocked(key, kind) and lockText or unlockText) end)
    return b
end

local extrasUnlockButtons = {} -- [reminder key or "group"] = button

function ns.OnExtrasUnlockChanged(key, isUnlocked)
    local b = extrasUnlockButtons[key]
    if not b then return end
    if key == "group" then
        b:SetText(isUnlocked and L.LOCK_GROUP or L.UNLOCK_GROUP)
    else
        b:SetText(isUnlocked and L.LOCK_ICON or L.UNLOCK_ICON)
    end
end

-- An Unlock button for a reminder's icon (key), or the reminder group ("group").
function UI.ExtrasUnlockButton(parent, key)
    local b = UI.Button(parent, key == "group" and L.UNLOCK_GROUP or L.UNLOCK_ICON, 120)
    b:SetScript("OnClick", function()
        ns.SetExtrasUnlocked(key, not ns.IsExtrasUnlocked(key))
    end)
    extrasUnlockButtons[key] = b
    UI.OnLoad(b, function() ns.OnExtrasUnlockChanged(key, ns.IsExtrasUnlocked and ns.IsExtrasUnlocked(key)) end)
    return b
end

--------------------------------------------------------------------------------
-- Sound and "Where it shows" dropdowns (the list of alerts and the alert pages)
--------------------------------------------------------------------------------

-- The ability's sound. Picking one saves and plays it; picking Custom calls
-- onCustom() instead of playing, when given.
function UI.SoundDropdown(parent, width, abilityKey, onCustom)
    local function cfg() return ns.Config(abilityKey) end
    local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dd:SetWidth(width)

    local function ShowName()
        if dd.OverrideText then dd:OverrideText(ns.GetSoundLabel(cfg().sound)) end
    end
    local function IsSound(key) return cfg().sound == key end
    local function SetSound(key)
        cfg().sound = key
        ShowName()
        if key == "CUSTOM" and onCustom then
            onCustom()
        else
            ns.PlayAlertSound(abilityKey, key)
        end
        UI.Notify(dd)
    end

    local function AddGroup(root, groupName, list)
        local group = root:CreateButton(L.SOUND_GROUP:format(groupName, #list))
        if group.SetScrollMode then group:SetScrollMode(MENU_MAX_HEIGHT) end
        for _, s in ipairs(list) do
            group:CreateRadio(s.label, IsSound, SetSound, s.key)
        end
        return group
    end

    dd:SetupMenu(function(_, root)
        root:CreateRadio(L.SOUND_NONE, IsSound, SetSound, "NONE")
        root:CreateDivider()
        for _, group in ipairs(ns.CDM_SOUNDS) do
            local list = {}
            for _, s in ipairs(group[2]) do
                list[#list + 1] = { key = "cdm:" .. s[1], label = s[2] }
            end
            AddGroup(root, group[1], list)
        end
        root:CreateDivider()
        local shared = ns.GetSharedMediaSounds()
        if #shared > 0 then
            AddGroup(root, L.SHARED_MEDIA, shared)
        else
            local none = root:CreateButton(L.SHARED_MEDIA_NONE)
            none:SetEnabled(false)
        end
        root:CreateDivider()
        root:CreateRadio(L.SOUND_CUSTOM_MENU, IsSound, SetSound, "CUSTOM")
    end)
    UI.OnLoad(dd, function()
        dd:GenerateMenu()
        ShowName()
    end)
    return dd
end

-- A button playing the ability's sound. Greyed out while there's nothing to
-- play, and hovering it then says why.
function UI.PlayButton(parent, text, width, abilityKey)
    local b = UI.Button(parent, text, width)
    b:SetScript("OnClick", function() ns.PlayAlertSound(abilityKey) end)
    local function Missing()
        local cfg = ns.Config(abilityKey)
        if cfg.sound == "NONE" then return L.NO_SOUND_HINT end
        if cfg.sound == "CUSTOM" and strtrim(cfg.customSound or "") == "" then return L.NO_SOUND_FILE_HINT end
    end
    UI.Tooltip(b, Missing)
    UI.OnChange(b, function() b:SetEnabled(Missing() == nil) end)
    return b
end

local function Grouped() return ns.General().iconLayout == "group" end

local PLACE_LABELS = {
    spot     = { L.PLACE_SPOT, L.PLACE_SPOT_GROUP },
    plate    = { L.PLACE_PLATE, L.PLACE_PLATE },
    fallback = { L.PLACE_FALLBACK, L.PLACE_FALLBACK_GROUP },
    both     = { L.PLACE_BOTH, L.PLACE_BOTH_GROUP },
    none     = { L.PLACE_NONE, L.PLACE_NONE },
}
local PLACE_SHORT = {
    fallback = { L.PLACE_FALLBACK_SHORT, L.PLACE_FALLBACK_GROUP_SHORT },
    both     = { L.PLACE_BOTH_SHORT, L.PLACE_BOTH_GROUP_SHORT },
}
local PLACE_CARD = {
    spot     = { L.PLACE_SPOT, L.PLACE_SPOT_GROUP_CARD },
    plate    = { L.PLACE_PLATE_CARD, L.PLACE_PLATE_CARD },
    fallback = { L.PLACE_FALLBACK_CARD, L.PLACE_FALLBACK_GROUP_CARD },
    both     = { L.PLACE_BOTH_CARD, L.PLACE_BOTH_GROUP_CARD },
}

-- What a "Where it shows" choice is called; `short` for a closed dropdown,
-- "card" for the Where card. While icons are grouped, "Fixed Location" is the
-- icon group.
function UI.PlaceLabel(place, short)
    local i = Grouped() and 2 or 1
    local forms = short == "card" and PLACE_CARD or short and PLACE_SHORT or PLACE_LABELS
    local labels = forms[place] or PLACE_LABELS[place]
    return labels and labels[i] or place
end

-- "Where it shows" for an ability. `short`: the closed dropdown shows the
-- short form. onTargetOnly(now) runs when the choice changed whether
-- Overpower alerts only for the target.
function UI.PlaceDropdown(parent, width, abilityKey, short, onTargetOnly)
    local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dd:SetWidth(width)
    local function ShowName()
        if dd.OverrideText then dd:OverrideText(UI.PlaceLabel(ns.GetIconPlace(abilityKey), short)) end
    end
    local function IsPlace(place) return ns.GetIconPlace(abilityKey) == place end
    local function SetPlace(place)
        local before = ns.TargetOnly()
        ns.SetIconPlace(abilityKey, place)
        local after = ns.TargetOnly()
        ns.Check()
        ShowName()
        if before ~= after and onTargetOnly then onTargetOnly(after) end
        UI.Notify(dd)
    end
    dd:SetupMenu(function(_, root)
        for _, place in ipairs(ns.ICON_PLACES) do
            root:CreateRadio(UI.PlaceLabel(place), IsPlace, SetPlace, place)
        end
    end)
    UI.OnLoad(dd, function()
        dd:GenerateMenu()
        ShowName()
    end)
    return dd
end

-- The line saying a "Where it shows" change also changed Overpower's "only
-- my target" (R15): a row of `stack` holding it, and a function to call with
-- the new value. It goes when its view hides.
function UI.TargetOnlyLine(stack, view, gap)
    local shown = false
    local row = stack.Row(14, function() return shown end, gap or 2)
    local line = UI.Label(row, "", "GameFontNormalSmall")
    line:SetPoint("LEFT", 2, 0)
    line:SetTextColor(1, 0.67, 0.2)
    view:HookScript("OnHide", function() shown = false end)
    return row, function(now)
        shown = true
        line:SetText(now and L.TARGET_ONLY_NOW_ON or L.TARGET_ONLY_NOW_OFF)
    end, line
end

-- A countdown's position on its icon, automatic size and size, as rows of
-- `stack`, for the settings `cfg()` returns. `apply` puts a change on
-- screen; `preview` shows the icon. Rows show while shown() holds.
function UI.CountdownRows(stack, cfg, apply, preview, shown)
    local row = UI.LabelledRow(stack, L.COUNTDOWN_POSITION, 28, shown, 8)
    local spotDD = UI.Dropdown(row, 160,
        function() return ns.COUNTDOWN_SPOTS end,
        function() return cfg().countdownSpot end,
        function(value)
            cfg().countdownSpot = value
            apply()
            preview()
        end)
    spotDD:SetPoint("LEFT")

    row = stack.Row(26, shown, 8)
    local auto = UI.ConfigCheckbox(row, L.COUNTDOWN_AUTO_SIZE, cfg, "countdownAutoSize", apply)
    auto:SetPoint("LEFT", -4, 0)
    -- On the checkbox's row, so nothing below moves when it shows.
    local slider = UI.Slider(row, 200, ns.COUNTDOWN_SIZE_MIN, ns.COUNTDOWN_SIZE_MAX,
        function() return cfg().countdownSize end,
        function(value)
            cfg().countdownSize = value
            apply()
        end)
    slider:SetPoint("LEFT", auto.label, "RIGHT", 16, 0)
    UI.OnChange(row, function() slider:SetShown(not cfg().countdownAutoSize) end)
    return auto, slider
end
