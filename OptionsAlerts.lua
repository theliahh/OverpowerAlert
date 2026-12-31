local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua
local UI = ns.OptionsUI

-- The Alerts tab: a list of every alert with its most-used settings, and a
-- page per alert whose settings are split into cards, one open at a time.

-- The reminders, listed under the abilities.
local REMINDERS = {
    { key = "battleShout", name = L.BATTLE_SHOUT, description = L.BATTLE_SHOUT_DESCRIPTION,
      config = function() return ns.BattleShoutConfig() end },
    { key = "weaponEnhancement", name = L.WEAPON_ENHANCEMENT, description = L.WEAPON_ENHANCEMENT_DESCRIPTION,
      config = function() return ns.WeaponEnhancementConfig() end },
}

-- Where the card strip starts on an alert's page, under its header.
local STRIP_TOP = 74

-- Columns of the list, from each row's left edge.
local COL_NAME, COL_SOUND, COL_PLAY, COL_PLACE, COL_SETTINGS = 30, 128, 284, 342, 516

-- How see-through a turned-off alert's row is on the list.
local OFF_ALPHA = 0.45

local function OnOff(on) return on and L.ON or L.OFF end

-- Shows an alert or its preview over the options window, unless it's
-- unlocked (it's up already). It stays up until the window closes or another
-- tab, page or card opens (ns.EndPreviews).
local function PreviewIcon(abilityKey)
    if not ns.IsUnlocked(abilityKey, "icon") then ns.ShowIcon(abilityKey, true, true) end
end

local function PreviewText(abilityKey)
    if not ns.IsUnlocked(abilityKey, "text") then ns.ShowText(abilityKey, true, true) end
end

--------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------

-- `open(key, card)` opens an alert's page.
local function BuildList(area, open)
    local view = UI.View(area)
    local stack = UI.Stack(view, 12, 8)

    local head = stack.Row(12)
    local soundHead = UI.Label(head, L.COLUMN_SOUND, "GameFontDisableSmall")
    soundHead:SetPoint("LEFT", COL_SOUND + 2, 0)
    local whereHead = UI.Label(head, L.COLUMN_WHERE, "GameFontDisableSmall")
    whereHead:SetPoint("LEFT", COL_PLACE + 2, 0)

    -- On/off, name and Settings: the start and end of every row. `...` are
    -- the controls between them.
    local function RowEnds(row, key, name, cfg, after, ...)
        local on = UI.ConfigCheckbox(row, "", cfg, "enabled", after)
        on:SetPoint("LEFT", -4, 0)
        local label = UI.Label(row, name)
        label:SetPoint("LEFT", COL_NAME, 0)
        local settings = UI.Button(row, L.SETTINGS, 90)
        settings:SetPoint("LEFT", COL_SETTINGS, 0)
        settings:SetScript("OnClick", function() open(key) end)
        -- A turned-off alert's row is dimmed, apart from its two ends. What's
        -- in it still works, so an alert can be set up before it's turned on.
        local dimmed = { label, ... }
        UI.OnChange(row, function()
            local alpha = cfg().enabled and 1 or OFF_ALPHA
            for _, part in ipairs(dimmed) do part:SetAlpha(alpha) end
        end)
        return on
    end

    for _, ability in ipairs(ns.ABILITIES) do
        local key = ability.key
        local row = stack.Row(28, nil, 4)
        local sound = UI.SoundDropdown(row, 150, key, function() open(key, "sound") end)
        sound:SetPoint("LEFT", COL_SOUND, 0)
        local play = UI.PlayButton(row, L.PLAY, 52, key)
        play:SetPoint("LEFT", COL_PLAY, 0)

        local onTargetOnly
        if key == "overpower" then
            -- The line goes straight under Overpower's row (R15).
            local _, show = UI.TargetOnlyLine(stack, view, 0)
            onTargetOnly = show
        end
        local place = UI.PlaceDropdown(row, 168, key, true, onTargetOnly)
        place:SetPoint("LEFT", COL_PLACE, 0)

        local on = RowEnds(row, key, ability.name, function() return ns.Config(key) end, nil, sound, play, place)
        UI.Tooltip(on, L.ENABLE_ALERT:format(ability.name))
    end

    local remindersRow = stack.Row(16, nil, 14)
    UI.Label(remindersRow, L.REMINDERS):SetPoint("LEFT")
    for _, r in ipairs(REMINDERS) do
        local row = stack.Row(28, nil, 4)
        local on = RowEnds(row, r.key, r.name, r.config, function() ns.ApplyExtras() end)
        UI.Tooltip(on, r.description)
    end

    local arrangeRow = stack.Row(26, nil, 16)
    local arrange = UI.Button(arrangeRow, L.ARRANGE, 140)
    arrange:SetPoint("LEFT")
    arrange:SetScript("OnClick", function() ns.StartArranging() end)
    local arrangeNote = UI.Label(arrangeRow, L.ARRANGE_NOTE, "GameFontHighlightSmall")
    arrangeNote:SetPoint("LEFT", arrange, "RIGHT", 10, 0)
    -- Greyed out while there's nothing to arrange, or in combat; hovering says why.
    UI.Tooltip(arrange, function() return ns.CannotArrange() end)
    local function ShowArrange() arrange:SetEnabled(ns.CannotArrange() == nil) end
    UI.OnChange(arrange, ShowArrange)
    arrange:RegisterEvent("PLAYER_REGEN_ENABLED")
    arrange:RegisterEvent("PLAYER_REGEN_DISABLED")
    arrange:SetScript("OnEvent", function(_, event)
        -- Combat counts from the next frame, so it isn't asked about here.
        if event == "PLAYER_REGEN_DISABLED" then arrange:SetEnabled(false) else ShowArrange() end
    end)

    local slashRow = stack.Row(42, nil, 18)
    local slash = UI.Label(slashRow, L.SLASH_HINT, "GameFontDisableSmall")
    slash:SetPoint("TOPLEFT")
    slash:SetJustifyH("LEFT")
    stack.Layout()
    return view
end

--------------------------------------------------------------------------------
-- An alert's page: its header, then its cards
--------------------------------------------------------------------------------

-- "All alerts", the alert's name and on/off, and its description.
local function BuildHeader(view, name, description, cfg, back, after)
    local all = UI.Button(view, L.ALL_ALERTS, 116)
    all:SetPoint("TOPLEFT", 12, -6)
    all:SetScript("OnClick", back)
    local title = UI.Label(view, name, "GameFontNormalLarge")
    title:SetPoint("LEFT", all, "RIGHT", 14, 0)
    local on = UI.ConfigCheckbox(view, L.ENABLED, cfg, "enabled", after)
    on:SetPoint("LEFT", title, "RIGHT", 14, 0)
    local desc = UI.Label(view, description, "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", all, "BOTTOMLEFT", 2, -8)
    desc:SetPoint("RIGHT", view, "RIGHT", -16, 0)
    desc:SetJustifyH("LEFT")
    return on
end

-- At the top right of an ability's page: copies the open card's settings to
-- the other abilities, for the cards about looks (ns.CopyLook), once confirmed.
local COPY_NOTES = { icon = L.COPY_ICON_HINT, text = L.COPY_TEXT_HINT }
local function BuildCopyButton(view, ability, iconOn)
    local strip = view.strip
    local b = UI.Button(view, "", 200)
    b:SetPoint("TOPRIGHT", -12, -6)

    local function Update()
        local part = strip.selected
        local targets = part and ns.CopyLookTargets(ability.key, part)
        -- With no icon, its card has no settings to copy.
        b:SetShown(targets ~= nil and (part ~= "icon" or iconOn()))
        if not targets then return end
        b:SetText(L.COPY_CARD:format(strip.Title(part)))
    end

    b:SetScript("OnClick", function()
        local part, names = strip.selected, {}
        for _, target in ipairs(ns.CopyLookTargets(ability.key, part)) do names[#names + 1] = target.name end
        local last = table.remove(names) -- there are always at least two
        local list = L.LIST_AND:format(table.concat(names, ", "), last)
        local note = COPY_NOTES[part]
        UI.OpenDialog({
            title = L.COPY_CARD:format(strip.Title(part)),
            message = L.COPY_CARD_CONFIRM:format(ability.name, strip.Title(part), list)
                .. (note and " " .. note or ""),
            okText = L.COPY_CARD_OK,
            onOK = function()
                ns.CopyLook(ability.key, part)
                return true
            end,
        })
    end)
    -- Leaving the page, or a profile switch reloading it, cancels.
    view:HookScript("OnHide", function() UI.CloseDialog() end)
    strip.onSelect = Update
    UI.OnChange(b, Update)
end

-- An ability's page: When, Icon, Where, Text, Action bars, Countdown (not
-- Execute) and Sound. `back` returns to the list.
local function BuildAbilityPage(area, ability, back)
    local key = ability.key
    local function cfg() return ns.Config(key) end
    local function place() return ns.GetIconPlace(key) end
    local view = UI.View(area)
    BuildHeader(view, ability.name, ability.description, cfg, back)
    local cards = {}

    ---------------------------------------------------------------------------
    -- When: stances, cooldown, Overpower's target
    ---------------------------------------------------------------------------
    -- The ticked stances' names, each cut to its first word with `short`.
    local function StanceNames(short)
        local names = {}
        for _, stance in ipairs(ns.STANCES) do
            if cfg().stances[stance.key] then
                names[#names + 1] = short and stance.name:match("^(%S+)") or stance.name
            end
        end
        return names
    end
    cards[#cards + 1] = {
        key = "when", title = L.CARD_WHEN,
        summary = function()
            local names = StanceNames(true)
            if #names == 0 then return L.NO_STANCE end
            if #names == 1 then return names[1] end
            return #names == #ns.STANCES and L.ALL_STANCES or L.STANCE_COUNT:format(#names)
        end,
        full = function()
            local names = StanceNames()
            return #names > 0 and table.concat(names, ", ") or L.NO_STANCE
        end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            local row = stack.Row(26)
            local label = UI.Label(row, L.ALERT_IN, "GameFontHighlight")
            label:SetPoint("LEFT")
            local prev
            for _, stance in ipairs(ns.STANCES) do
                local cb = UI.Checkbox(row, stance.name,
                    function() return cfg().stances[stance.key] end,
                    function(value) cfg().stances[stance.key] = value end)
                if prev then
                    cb:SetPoint("LEFT", prev.label, "RIGHT", 14, -1)
                else
                    cb:SetPoint("LEFT", label, "RIGHT", 8, -1)
                end
                UI.Tooltip(cb, L.STANCE_HINT)
                prev = cb
            end
            -- Execute has no cooldown, so no "even while on cooldown" option.
            if not ability.untimed then
                row = stack.Row(26, nil, 8)
                local cb = UI.ConfigCheckbox(row, L.SHOW_ON_COOLDOWN:format(ability.name), cfg, "showOnCooldown")
                cb:SetPoint("LEFT", -4, 0)
                UI.Tooltip(cb, L.SHOW_ON_COOLDOWN_HINT)
            end
            -- Overpower only: other abilities don't know which mob they're for.
            if key == "overpower" then
                row = stack.Row(26, nil, 0)
                local cb = UI.Checkbox(row, L.TARGET_ONLY, ns.TargetOnly, function(value)
                    ns.SetTargetOnly(value)
                    ns.Check()
                end)
                cb:SetPoint("LEFT", -4, 0)
                UI.Tooltip(cb, L.TARGET_ONLY_HINT)
            end
            if ability.untimed then
                row = stack.Row(42, nil, 12)
                local note = UI.Label(row, L.EXECUTE_STANCE_NOTE, "GameFontHighlightSmall")
                note:SetPoint("TOPLEFT")
                note:SetJustifyH("LEFT")
            end
            stack.Layout()
        end,
    }

    ---------------------------------------------------------------------------
    -- Icon: its look. Off ("No icon"), it says so and shows nothing else.
    ---------------------------------------------------------------------------
    local function iconOn() return place() ~= "none" end
    cards[#cards + 1] = {
        key = "icon", title = L.CARD_ICON,
        summary = function() return iconOn() and L.PX:format(cfg().iconSize or 64) or L.OFF end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            local off = stack.Row(28, function() return not iconOn() end)
            local note = UI.Label(off, L.ICON_OFF_NOTE, "GameFontHighlight")
            note:SetPoint("LEFT")

            local row = UI.LabelledRow(stack, L.ICON_SIZE, 26, iconOn, 0)
            local size = UI.Slider(row, 200, ns.ICON_SIZE_MIN, ns.ICON_SIZE_MAX,
                function() return cfg().iconSize end,
                function(value)
                    cfg().iconSize = value
                    ns.ApplyIconStyle(key)
                end)
            size:SetPoint("LEFT", -4, 0)
            local preview = UI.Button(row, L.PREVIEW, 80)
            preview:SetPoint("LEFT", size, "RIGHT", 64, 0)
            preview:SetScript("OnClick", function() PreviewIcon(key) end)

            row = UI.LabelledRow(stack, L.ICON_GLOW, 28, iconOn, 10)
            local glow = UI.Dropdown(row, 160,
                function() return ns.GLOW_STYLES end,
                function() return cfg().iconGlow end,
                function(value)
                    cfg().iconGlow = value
                    ns.ApplyIconStyle(key)
                    PreviewIcon(key)
                end)
            glow:SetPoint("LEFT")

            row = stack.Row(26, iconOn, 8)
            UI.ConfigCheckbox(row, L.TINT_NO_RAGE:format(ability.name), cfg, "tintNoRage"):SetPoint("LEFT", -4, 0)

            -- Rage threshold: below it the icon is tinted or faded out. A
            -- shown icon re-reads these settings several times a second, so
            -- nothing needs applying.
            row = stack.Row(26, iconOn, 0)
            local rage = UI.ConfigCheckbox(row, L.RAGE_ENABLE, cfg, "rageEnabled")
            rage:SetPoint("LEFT", -4, 0)
            UI.Tooltip(rage, L.RAGE_THRESHOLD_HINT)
            local function rageOn() return iconOn() and cfg().rageEnabled end

            row = UI.LabelledRow(stack, L.RAGE_THRESHOLD, 26, rageOn, 6)
            UI.Slider(row, 200, 1, 100,
                function() return cfg().rageThreshold end,
                function(value) cfg().rageThreshold = value end):SetPoint("LEFT", -4, 0)

            row = UI.LabelledRow(stack, L.RAGE_LOOK, 28, rageOn, 10)
            local swatch = CreateFrame("Button", nil, row, "ColorSwatchTemplate")
            local swatchLabel = UI.Label(row, L.RAGE_COLOR, "GameFontHighlight")
            local function ShowColour()
                local c = cfg().rageColor
                swatch:SetColorRGB(c.r, c.g, c.b)
                local tint = cfg().rageLook == "tint"
                swatch:SetShown(tint)
                swatchLabel:SetShown(tint)
            end
            local function SetColour(c, r, g, b)
                -- A new table each time, never the saved one changed in place.
                c.rageColor = { r = r, g = g, b = b }
                swatch:SetColorRGB(r, g, b)
            end
            swatch:SetScript("OnClick", function()
                local c = cfg() -- the profile it was opened in, if that changes
                local old = c.rageColor
                ColorPickerFrame:SetupColorPickerAndShow({
                    r = old.r, g = old.g, b = old.b, hasOpacity = false,
                    swatchFunc = function() SetColour(c, ColorPickerFrame:GetColorRGB()) end,
                    cancelFunc = function() SetColour(c, old.r, old.g, old.b) end,
                })
            end)
            local look = UI.Dropdown(row, 160,
                function()
                    return { { value = "tint", label = L.RAGE_LOOK_TINT }, { value = "fade", label = L.RAGE_LOOK_FADE } }
                end,
                function() return cfg().rageLook end,
                function(value) cfg().rageLook = value end)
            look:SetPoint("LEFT")
            swatch:SetSize(24, 24)
            swatch:SetPoint("LEFT", look, "RIGHT", 12, 0)
            swatchLabel:SetPoint("LEFT", swatch, "RIGHT", 4, 0)
            UI.OnChange(row, ShowColour)
            stack.Layout()
        end,
    }

    ---------------------------------------------------------------------------
    -- Where: "Where it shows", the nameplate's side and offsets, and moving
    -- the icon's own spot.
    ---------------------------------------------------------------------------
    local function onPlate()
        local p = place()
        return p == "plate" or p == "fallback" or p == "both"
    end
    local function usesSpot()
        local p = place()
        return p == "spot" or p == "fallback" or p == "both"
    end
    cards[#cards + 1] = {
        key = "where", title = L.CARD_WHERE,
        summary = function() return UI.PlaceLabel(place(), "card") end,
        full = function() return UI.PlaceLabel(place()) end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            local row = UI.LabelledRow(stack, L.WHERE_IT_SHOWS, 28, nil, 0)
            local onTargetOnly
            if key == "overpower" then
                local _, show = UI.TargetOnlyLine(stack, view, 4)
                onTargetOnly = show
            end
            UI.PlaceDropdown(row, 430, key, false, onTargetOnly):SetPoint("LEFT")

            if key == "overpower" then
                -- Which mob the opening belongs to is worked out from dodges.
                row = stack.Row(26, onPlate, 10)
                local note = UI.Label(row, L.OVERPOWER_NAMEPLATE_NOTE, "GameFontDisableSmall")
                note:SetPoint("TOPLEFT")
                note:SetJustifyH("LEFT")
            end

            row = stack.Row(14, onPlate, 12)
            UI.Label(row, L.SIDE):SetPoint("LEFT")
            UI.Label(row, L.X_OFFSET):SetPoint("LEFT", 180, 0)
            UI.Label(row, L.Y_OFFSET):SetPoint("LEFT", 270, 0)
            row = stack.Row(28, onPlate, 4)
            UI.Dropdown(row, 160,
                function() return UI.NAMEPLATE_SIDES end,
                function() return cfg().nameplateSide end,
                function(value) cfg().nameplateSide = value end):SetPoint("LEFT")
            for i, field in ipairs({ "nameplateX", "nameplateY" }) do
                local box = UI.NumberBox(row,
                    function() return cfg()[field] end,
                    function(value) cfg()[field] = value end)
                box:SetPoint("LEFT", 186 + (i - 1) * 90, 0)
                UI.Tooltip(box, L.OFFSET_HINT)
            end

            -- Unlock and Reset move the icon's own spot (or the icon group).
            row = stack.Row(26, function() return iconOn() end, 14)
            local unlock = UI.UnlockButton(row, key, "icon", L.UNLOCK_ICON, L.LOCK_ICON)
            UI.Tooltip(unlock, L.MOVE_HINT)
            local reset = UI.Button(row, L.RESET_POSITION, 120)
            reset:SetPoint("LEFT", unlock, "RIGHT", 6, 0)
            reset:SetScript("OnClick", function() ns.ResetPosition(key, "icon") end)
            local preview = UI.Button(row, L.PREVIEW, 80)
            preview:SetScript("OnClick", function() PreviewIcon(key) end)
            UI.OnChange(row, function()
                local spot = usesSpot()
                unlock:SetShown(spot)
                reset:SetShown(spot)
                preview:ClearAllPoints()
                if spot then preview:SetPoint("LEFT", reset, "RIGHT", 6, 0) else preview:SetPoint("LEFT") end
            end)
            unlock:SetPoint("LEFT")
            stack.Layout()
        end,
    }

    ---------------------------------------------------------------------------
    -- Text
    ---------------------------------------------------------------------------
    local function textOn() return cfg().showText end
    cards[#cards + 1] = {
        key = "text", title = L.CARD_TEXT,
        summary = function() return OnOff(textOn()) end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            local row = stack.Row(26)
            local show = UI.ConfigCheckbox(row, "", cfg, "showText")
            show:SetPoint("LEFT", -4, 0)
            -- Names the profile's own text, if it has one.
            local function ShowLabel() show.label:SetText(L.SHOW_TEXT:format(ns.AlertText(key))) end
            ShowLabel()
            UI.OnChange(row, ShowLabel)

            row = UI.LabelledRow(stack, L.CUSTOM_TEXT, 24, textOn, 8)
            local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
            box:SetSize(240, 22)
            box:SetPoint("LEFT", 6, 0)
            box:SetAutoFocus(false)
            box:SetMaxLetters(ns.CUSTOM_TEXT_MAX)
            local hint = UI.Label(row, L.CUSTOM_TEXT_HINT:format(ability.text), "GameFontDisableSmall")
            hint:SetPoint("LEFT", box, "RIGHT", 10, 0)
            local function Load() box:SetText(cfg().customText or "") end
            box:SetScript("OnShow", Load)
            UI.OnLoad(box, Load)
            box:SetScript("OnTextChanged", function(self, userInput)
                if not userInput then return end
                cfg().customText = self:GetText()
                ns.ApplyTextStyle(key) -- updates it on screen if it's up
                ShowLabel()
            end)
            box:SetScript("OnEnterPressed", function(self)
                self:ClearFocus()
                PreviewText(key)
            end)
            box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

            row = UI.LabelledRow(stack, L.TEXT_SIZE, 28, textOn, 10)
            local size = UI.Dropdown(row, 160,
                function() return UI.TEXT_SIZES end,
                function() return cfg().textSize end,
                function(value)
                    cfg().textSize = value
                    ns.ApplyTextStyle(key)
                end)
            size:SetPoint("LEFT")
            local unlock = UI.UnlockButton(row, key, "text", L.UNLOCK_TEXT, L.LOCK_TEXT)
            unlock:SetPoint("LEFT", size, "RIGHT", 10, 0)
            UI.Tooltip(unlock, L.MOVE_HINT)
            local reset = UI.Button(row, L.RESET_POSITION, 120)
            reset:SetPoint("LEFT", unlock, "RIGHT", 6, 0)
            reset:SetScript("OnClick", function() ns.ResetPosition(key, "text") end)
            local preview = UI.Button(row, L.PREVIEW, 80)
            preview:SetPoint("LEFT", reset, "RIGHT", 6, 0)
            preview:SetScript("OnClick", function() PreviewText(key) end)
            stack.Layout()
        end,
    }

    ---------------------------------------------------------------------------
    -- Action bars
    ---------------------------------------------------------------------------
    local function barOn() return cfg().barGlow end
    cards[#cards + 1] = {
        key = "bars", title = L.CARD_BARS,
        summary = function() return OnOff(barOn()) end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            local row = stack.Row(26)
            local glow = UI.ConfigCheckbox(row, L.BAR_GLOW:format(ability.name), cfg, "barGlow")
            glow:SetPoint("LEFT", -4, 0)
            UI.Tooltip(glow, L.BAR_HINT)
            row = UI.LabelledRow(stack, L.BUTTON_GLOW, 28, barOn, 10)
            UI.Dropdown(row, 160,
                function() return ns.GLOW_STYLES end,
                function() return cfg().barGlowStyle end,
                function(value) cfg().barGlowStyle = value end):SetPoint("LEFT")
            local preview = UI.Button(row, L.PREVIEW, 80)
            preview:SetPoint("LEFT", 170, 0)
            preview:SetScript("OnClick", function() ns.PreviewBarGlow(key, true) end)
            stack.Layout()
        end,
    }

    ---------------------------------------------------------------------------
    -- Countdown. Execute has no set length, so nothing to count down.
    ---------------------------------------------------------------------------
    if not ability.untimed then
        cards[#cards + 1] = {
            key = "countdown", title = L.CARD_COUNTDOWN,
            summary = function() return OnOff(cfg().showCountdown) end,
            build = function(body)
                local stack = UI.Stack(body, 16, 0)
                local row = stack.Row(26)
                local show = UI.ConfigCheckbox(row, L.SHOW_COUNTDOWN, cfg, "showCountdown")
                show:SetPoint("LEFT", -4, 0)
                UI.Tooltip(show, L.SHOW_COUNTDOWN_HINT)
                -- For the number on the icon; the one beside the text follows the text.
                UI.CountdownRows(stack, cfg,
                    function() ns.ApplyIconStyle(key) end,
                    function() PreviewIcon(key) end,
                    function() return cfg().showCountdown and iconOn() end)
                stack.Layout()
            end,
        }
    end

    ---------------------------------------------------------------------------
    -- Sound
    ---------------------------------------------------------------------------
    cards[#cards + 1] = {
        key = "sound", title = L.CARD_SOUND,
        summary = function() return ns.GetSoundLabel(cfg().sound) end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            local row = UI.LabelledRow(stack, L.ALERT_SOUND, 28, nil, 0)
            local dd = UI.SoundDropdown(row, 240, key)
            dd:SetPoint("LEFT")
            UI.Tooltip(dd, L.SHARED_MEDIA_HINT)
            local test = UI.PlayButton(row, L.TEST, 80, key)
            test:SetPoint("LEFT", dd, "RIGHT", 10, 0)

            local function custom() return cfg().sound == "CUSTOM" end
            local boxLabel = stack.Row(14, custom, 12)
            UI.Label(boxLabel, L.CUSTOM_SOUND_LABEL, "GameFontHighlightSmall"):SetPoint("LEFT")
            row = stack.Row(24, custom, 4)
            local edit = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
            edit:SetSize(360, 22)
            edit:SetPoint("LEFT", 6, 0)
            edit:SetAutoFocus(false)
            edit:SetScript("OnShow", function(self) self:SetText(cfg().customSound or "") end)
            edit:SetScript("OnTextChanged", function(self, userInput)
                if not userInput then return end
                cfg().customSound = self:GetText()
                UI.Notify(self) -- Test works once there's something to play
            end)
            edit:SetScript("OnEnterPressed", function(self) self:ClearFocus(); ns.PlayAlertSound(key) end)
            edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
            UI.OnLoad(edit, function() edit:SetText(cfg().customSound or "") end)

            row = UI.LabelledRow(stack, L.SOUND_CHANNEL, 28, nil, 14)
            local channel = UI.Dropdown(row, 240,
                function() return UI.CHANNELS end,
                function() return cfg().channel end,
                function(value) cfg().channel = value end)
            channel:SetPoint("LEFT")
            stack.Layout()
        end,
    }

    view.strip = UI.CardStrip(view, cards, STRIP_TOP)
    BuildCopyButton(view, ability, iconOn)
    return view
end

--------------------------------------------------------------------------------
-- A reminder's page
--------------------------------------------------------------------------------

local function BuildReminderPage(area, r, back)
    local key, cfg = r.key, r.config
    local view = UI.View(area)
    local on = BuildHeader(view, r.name, r.description, cfg, back, function() ns.ApplyExtras() end)
    UI.Tooltip(on, L.EXTRAS_DESCRIPTION)
    local cards = {}

    local function IconRows(stack, extra)
        local row = UI.LabelledRow(stack, L.ICON_SIZE, 26, nil, 0)
        UI.Slider(row, 200, ns.ICON_SIZE_MIN, ns.ICON_SIZE_MAX,
            function() return cfg().iconSize end,
            function(value)
                cfg().iconSize = value
                ns.ApplyExtras()
            end):SetPoint("LEFT", -4, 0)
        if extra then extra() end
        row = stack.Row(26, nil, 14)
        local unlock = UI.ExtrasUnlockButton(row, key)
        unlock:SetPoint("LEFT")
        local reset = UI.Button(row, L.RESET_POSITION, 120)
        reset:SetPoint("LEFT", unlock, "RIGHT", 6, 0)
        reset:SetScript("OnClick", function() ns.ResetExtrasPosition(key) end)
        local preview = UI.Button(row, L.PREVIEW, 80)
        preview:SetPoint("LEFT", reset, "RIGHT", 6, 0)
        preview:SetScript("OnClick", function() ns.PreviewExtras(key, true) end)
    end

    if key == "battleShout" then
        cards[#cards + 1] = {
            key = "when", title = L.CARD_WHEN,
            summary = function() return cfg().hideActive and L.HIDDEN_WHILE_ACTIVE or L.ALWAYS_SHOWN end,
            build = function(body)
                local stack = UI.Stack(body, 16, 0)
                local row = stack.Row(26)
                local hide = UI.ConfigCheckbox(row, L.HIDE_WHILE_ACTIVE, cfg, "hideActive", function() ns.ApplyExtras() end)
                hide:SetPoint("LEFT", -4, 0)
                UI.Tooltip(hide, L.HIDE_WHILE_ACTIVE_HINT)
                stack.Layout()
            end,
        }
    end
    cards[#cards + 1] = {
        key = "icon", title = L.CARD_ICON,
        summary = function() return L.PX:format(cfg().iconSize or 48) end,
        build = function(body)
            local stack = UI.Stack(body, 16, 0)
            IconRows(stack, key == "battleShout" and function()
                local row = UI.LabelledRow(stack, L.ICON_GLOW, 28, nil, 10)
                UI.Dropdown(row, 160,
                    function() return ns.GLOW_STYLES end,
                    function() return cfg().glow end,
                    function(value)
                        cfg().glow = value
                        ns.ApplyExtras()
                    end):SetPoint("LEFT")
            end)
            stack.Layout()
        end,
    }
    if key == "battleShout" then
        cards[#cards + 1] = {
            key = "countdown", title = L.CARD_COUNTDOWN,
            summary = function()
                for _, spot in ipairs(ns.COUNTDOWN_SPOTS) do
                    if spot.value == cfg().countdownSpot then return spot.label end
                end
                return ""
            end,
            build = function(body)
                local stack = UI.Stack(body, 16, 0)
                UI.CountdownRows(stack, cfg, function() ns.ApplyExtras() end,
                    function() ns.PreviewExtras(key, true) end)
                stack.Layout()
            end,
        }
    end

    view.strip = UI.CardStrip(view, cards, STRIP_TOP)
    return view
end

--------------------------------------------------------------------------------
-- The tab: the list, or one alert's page
--------------------------------------------------------------------------------

function UI.BuildAlerts(area)
    local alerts = {}
    local pages, current = {}, nil
    local list

    local function Show(view)
        list:Hide()
        for _, page in pairs(pages) do page:Hide() end
        view:Show()
        view.Load()
    end

    -- The list of every alert. Leaving a page ends its previews.
    function alerts.ShowList()
        ns.EndPreviews()
        current = nil
        Show(list)
    end

    -- An alert's page, on its card `card` (the first without one).
    function alerts.ShowPage(key, card)
        local page = pages[key]
        if not page then return alerts.ShowList() end
        if key ~= current then ns.EndPreviews() end
        current = key
        page.strip.Select(card)
        Show(page)
    end

    -- Reloads what's showing from the settings, without changing it.
    function alerts.Reload()
        local view = current and pages[current] or list
        view:Hide()
        Show(view)
    end

    function alerts.Hide()
        list:Hide()
        for _, page in pairs(pages) do page:Hide() end
    end

    function alerts.Current() return current end

    list = BuildList(area, alerts.ShowPage)
    local back = alerts.ShowList
    for _, ability in ipairs(ns.ABILITIES) do
        pages[ability.key] = BuildAbilityPage(area, ability, back)
    end
    for _, r in ipairs(REMINDERS) do
        pages[r.key] = BuildReminderPage(area, r, back)
    end
    return alerts
end
