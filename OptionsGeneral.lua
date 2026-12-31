local ADDON_NAME, ns = ...
local L = ns.L -- all text lives in Strings.lua
local UI = ns.OptionsUI

-- The General tab (settings shared by several alerts, in three cards) and
-- the Profiles tab, with its dialog.

--------------------------------------------------------------------------------
-- The General tab
--------------------------------------------------------------------------------

function UI.BuildGeneral(area)
    local view = UI.View(area)
    local general, extras = ns.General, ns.ExtrasConfig
    local function LayoutLabel(cfg) return cfg().iconLayout == "group" and L.GROUPED or L.SEPARATE end

    -- Icon positions: separate, or grouped and growing from one spot. `cfg`
    -- holds iconLayout, groupGrow and groupSpacing; `setLayout`, `apply`,
    -- the Unlock button and `reset` act on that group. `hint` is the tooltip.
    local function GroupRows(stack, cfg, setLayout, apply, unlockButton, reset, hint, gap)
        local row = UI.LabelledRow(stack, L.ICON_LAYOUT, 28, nil, gap)
        local layout = UI.Dropdown(row, 320,
            function() return UI.ICON_LAYOUTS end,
            function() return cfg().iconLayout end,
            setLayout)
        layout:SetPoint("LEFT")
        UI.Tooltip(layout, hint)

        row = stack.Row(14, nil, 10)
        UI.Label(row, L.GROUP_GROW):SetPoint("LEFT")
        UI.Label(row, L.GROUP_SPACING):SetPoint("LEFT", 180, 0)
        row = stack.Row(28, nil, 4)
        local grow = UI.Dropdown(row, 160,
            function() return UI.GROUP_GROWS end,
            function() return cfg().groupGrow end,
            function(value)
                cfg().groupGrow = value
                apply()
            end)
        grow:SetPoint("LEFT")
        local spacing = UI.NumberBox(row,
            function() return cfg().groupSpacing end,
            function(value)
                cfg().groupSpacing = value
                apply()
            end)
        spacing:SetPoint("LEFT", 186, 0)

        row = stack.Row(26, nil, 10)
        local unlock = unlockButton(row)
        unlock:SetPoint("LEFT")
        local resetB = UI.Button(row, L.RESET_POSITION, 120)
        resetB:SetPoint("LEFT", unlock, "RIGHT", 6, 0)
        resetB:SetScript("OnClick", reset)

        -- Usable while grouped.
        UI.OnChange(row, function()
            local grouped = cfg().iconLayout == "group"
            grow:SetEnabled(grouped)
            spacing:SetEnabled(grouped)
            unlock:SetEnabled(grouped)
            resetB:SetEnabled(grouped)
        end)
    end

    local cards = {
        {
            key = "alerts", title = L.CARD_ALERTS,
            summary = function() return LayoutLabel(general) end,
            build = function(body)
                local stack = UI.Stack(body, 16, 0)
                local row = stack.Row(26)
                local combatOnly = UI.Checkbox(row, L.COMBAT_ONLY,
                    function() return general().combatOnly end,
                    function(value) ns.SetCombatOnly(value) end)
                combatOnly:SetPoint("LEFT", -4, 0)
                UI.Tooltip(combatOnly, L.COMBAT_ONLY_HINT)
                GroupRows(stack, general, function(value) ns.SetIconLayout(value) end, ns.LayoutGroup,
                    function(parent) return UI.UnlockButton(parent, "general", "icon", L.UNLOCK_GROUP, L.LOCK_GROUP) end,
                    function() ns.ResetPosition(nil, "icon") end, L.GROUP_HINT, 14)
                stack.Layout()
            end,
        },
        {
            key = "reminders", title = L.CARD_REMINDERS,
            summary = function() return LayoutLabel(extras) end,
            build = function(body)
                local stack = UI.Stack(body, 16, 0)
                GroupRows(stack, extras, function(value) ns.SetExtrasLayout(value) end, ns.ApplyExtras,
                    function(parent) return UI.ExtrasUnlockButton(parent, "group") end,
                    function() ns.ResetExtrasPosition("group") end, L.EXTRAS_GROUP_HINT, 0)
                -- Apply to every reminder.
                local function apply() ns.ApplyExtras() end
                local row = stack.Row(26, nil, 14)
                UI.ConfigCheckbox(row, L.HIDE_IN_RESTED, extras, "hideRested", apply):SetPoint("LEFT", -4, 0)
                row = stack.Row(26, nil, 0)
                UI.ConfigCheckbox(row, L.HIDE_OUTSIDE_INSTANCES, extras, "hideOutsideInstances", apply)
                    :SetPoint("LEFT", -4, 0)
                stack.Layout()
            end,
        },
        {
            key = "font", title = L.CARD_FONT,
            summary = function()
                local font = general().font
                return (font == nil or font == "DEFAULT") and L.FONT_DEFAULT_SHORT or font
            end,
            build = function(body)
                local stack = UI.Stack(body, 16, 0)
                local row = UI.LabelledRow(stack, L.FONT, 28, nil, 0)
                local fontDD = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
                fontDD:SetWidth(240)
                fontDD:SetPoint("LEFT")
                UI.Tooltip(fontDD, L.FONT_HINT)

                -- A sample in the chosen font, as it shows on screen.
                row = stack.Row(40, nil, 16)
                local sample = row:CreateFontString(nil, "OVERLAY")
                sample:SetPoint("LEFT")
                sample:SetTextColor(1, 0.4, 0.1)
                sample:SetWordWrap(false) -- one line, whatever the font's width
                local function ShowSample()
                    ns.SetFont(sample, 28, "THICKOUTLINE")
                    sample:SetText(L.FONT_SAMPLE)
                end

                local function IsFont(name) return general().font == name end
                local function SetFontChoice(name)
                    general().font = name
                    ns.ApplyFont()
                    ShowSample()
                    UI.Notify(fontDD)
                end
                fontDD:SetupMenu(function(_, root)
                    -- The list can be long with font packs installed.
                    if root.SetScrollMode then root:SetScrollMode(UI.MENU_MAX_HEIGHT) end
                    root:CreateRadio(L.FONT_DEFAULT, IsFont, SetFontChoice, "DEFAULT")
                    root:CreateDivider()
                    for _, name in ipairs(ns.GetSharedMediaFonts()) do
                        root:CreateRadio(name, IsFont, SetFontChoice, name)
                    end
                end)
                UI.OnLoad(fontDD, function()
                    fontDD:GenerateMenu()
                    ShowSample()
                end)
                ShowSample()
                stack.Layout()
            end,
        },
    }
    view.strip = UI.CardStrip(view, cards, 8)

    -- Opens the tab on its first card; Reload keeps the open one.
    function view.Open()
        view.strip.Select()
        view:Show()
        view.Load()
    end
    function view.Reload()
        view:Hide()
        view:Show()
        view.Load()
    end
    return view
end

--------------------------------------------------------------------------------
-- The dialog: one small window for naming a profile, confirming a delete,
-- reset or copy, and showing or pasting an export string.
--------------------------------------------------------------------------------

local dialog

local function BuildDialog()
    local Label, CreateButton = UI.Label, UI.Button
    local d = CreateFrame("Frame", "OverpowerAlertProfileDialog", UIParent)
    d:SetSize(420, 200)
    d:SetPoint("CENTER", 0, 80)
    d:SetFrameStrata("FULLSCREEN_DIALOG")
    d:SetToplevel(true)
    d:EnableMouse(true) -- clicks don't fall through to the options window
    d:Hide()

    local border = d:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -2, 2)
    border:SetPoint("BOTTOMRIGHT", 2, -2)
    border:SetColorTexture(0.6, 0.5, 0.2, 1)
    local bg = d:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.97)

    d.title = Label(d, "", "GameFontNormalLarge")
    d.title:SetPoint("TOPLEFT", 16, -14)
    d.title:SetPoint("RIGHT", -16, 0)
    d.title:SetJustifyH("LEFT")

    d.message = Label(d, "", "GameFontHighlight")
    d.message:SetJustifyH("LEFT")
    d.message:SetWidth(388)

    d.nameLabel = Label(d, L.PROFILE_NAME)
    d.name = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
    d.name:SetSize(260, 22)
    d.name:SetAutoFocus(false)
    d.name:SetMaxLetters(ns.PROFILE_NAME_MAX)

    -- The export string, or where an import is pasted.
    d.scroll = CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate")
    d.scroll:SetSize(362, 120)
    d.body = CreateFrame("EditBox", nil, d.scroll)
    d.body:SetMultiLine(true)
    d.body:SetAutoFocus(false)
    d.body:SetFontObject(ChatFontNormal)
    d.body:SetWidth(362)
    d.scroll:SetScrollChild(d.body)
    local bodyBg = d:CreateTexture(nil, "ARTWORK")
    bodyBg:SetPoint("TOPLEFT", d.scroll, -4, 4)
    bodyBg:SetPoint("BOTTOMRIGHT", d.scroll, 4, -4)
    bodyBg:SetColorTexture(0, 0, 0, 0.6)
    d.bodyBg = bodyBg

    d.error = Label(d, "", "GameFontNormal")
    d.error:SetTextColor(1, 0.25, 0.25)
    d.error:SetJustifyH("LEFT")
    d.error:SetWidth(388)

    d.ok = CreateButton(d, OKAY or "OK", 100)
    d.ok:SetPoint("BOTTOMRIGHT", -124, 14)
    d.cancel = CreateButton(d, CANCEL or "Cancel", 100)
    d.cancel:SetPoint("BOTTOMRIGHT", -16, 14)
    d.cancel:SetScript("OnClick", function() d:Hide() end)

    local function Confirm()
        if not d.onOK then d:Hide(); return end
        local ok, reason = d.onOK(d.name:GetText(), d.body:GetText())
        if ok then
            d:Hide()
        else
            d.error:SetText(reason or "")
            d.error:Show()
            d:Layout()
        end
    end
    d.ok:SetScript("OnClick", Confirm)
    d.name:SetScript("OnEnterPressed", Confirm)
    for _, box in ipairs({ d.name, d.body }) do
        box:SetScript("OnEscapePressed", function() d:Hide() end)
    end
    d.name:SetScript("OnTextChanged", function(_, userInput)
        if userInput then d.nameTyped = true end
    end)
    d.body:SetScript("OnTextChanged", function(self, userInput)
        if userInput and d.onBodyChanged then d.onBodyChanged(self:GetText()) end
    end)

    -- Stacks the parts in use and sizes the window to fit them.
    function d:Layout()
        local anchor, height = self.title, 14 + self.title:GetStringHeight()
        local function Place(region, gap, x)
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x or 0, -gap)
            anchor = region
        end
        if self.message:GetText() ~= "" then
            Place(self.message, 10)
            height = height + 10 + self.message:GetStringHeight()
        end
        if self.scroll:IsShown() then
            Place(self.scroll, 14, 4)
            height = height + 14 + 120
        end
        if self.name:IsShown() then
            Place(self.nameLabel, 14, self.scroll:IsShown() and -4 or 0)
            Place(self.name, 4, 6)
            height = height + 14 + self.nameLabel:GetStringHeight() + 4 + 22
        end
        if self.error:IsShown() then
            Place(self.error, 10, self.name:IsShown() and -6 or 0)
            height = height + 10 + self.error:GetStringHeight()
        end
        self:SetHeight(height + 14 + 24 + 14)
    end
    return d
end

-- Opens the dialog. `opts`: title, message, name (pre-filled; nil hides the
-- box), body (shows the text box; a string pre-fills it), okText, onOK(name,
-- body) returning true or nil and a reason, onBodyChanged(body), noCancel.
local function OpenDialog(opts)
    dialog = dialog or BuildDialog()
    local d = dialog
    d.title:SetText(opts.title or "")
    d.message:SetText(opts.message or "")
    d.error:SetText("")
    d.error:Hide()
    d.nameTyped = false
    d.name:SetShown(opts.name ~= nil)
    d.nameLabel:SetShown(opts.name ~= nil)
    d.name:SetText(opts.name or "")
    d.scroll:SetShown(opts.body ~= nil)
    d.bodyBg:SetShown(opts.body ~= nil)
    d.body:SetText(type(opts.body) == "string" and opts.body or "")
    d.ok:SetText(opts.okText or OKAY or "OK")
    d.cancel:SetShown(not opts.noCancel)
    d.ok:ClearAllPoints()
    d.ok:SetPoint("BOTTOMRIGHT", opts.noCancel and -16 or -124, 14)
    d.onOK = opts.onOK
    d.onBodyChanged = opts.onBodyChanged
    d:Layout()
    d:Show()
    if opts.body ~= nil then
        d.body:SetFocus()
        d.body:HighlightText()
    elseif opts.name ~= nil then
        d.name:SetFocus()
        d.name:HighlightText()
    end
end
UI.OpenDialog = OpenDialog -- for the alert pages' copy button

function UI.CloseDialog()
    if dialog then dialog:Hide() end
end

--------------------------------------------------------------------------------
-- The Profiles tab: every setting, saved under a name. Shared by all the
-- account's characters; each character uses the one chosen here.
--------------------------------------------------------------------------------

function UI.BuildProfiles(area)
    local Label, CreateButton = UI.Label, UI.Button
    local view = UI.View(area)
    local stack = UI.Stack(view, 16, 8)

    local function ProfileOptions()
        local list = {}
        for _, name in ipairs(ns.ProfileNames()) do list[#list + 1] = { value = name, label = name } end
        return list
    end

    local row, profileLabel = UI.LabelledRow(stack, L.PROFILE, 28, nil, 0)
    local profileDD = UI.Dropdown(row, 220, ProfileOptions,
        function() return ns.ActiveProfileName() end,
        function(name) ns.SetProfile(name) end)
    profileDD:SetPoint("LEFT")

    local newB = CreateButton(row, L.PROFILE_NEW, 78)
    newB:SetPoint("LEFT", profileDD, "RIGHT", 10, 0)
    local copyB = CreateButton(row, L.PROFILE_COPY, 78)
    copyB:SetPoint("LEFT", newB, "RIGHT", 4, 0)
    local renameB = CreateButton(row, L.PROFILE_RENAME, 78)
    renameB:SetPoint("LEFT", copyB, "RIGHT", 4, 0)
    local deleteB = CreateButton(row, L.PROFILE_DELETE, 78)
    deleteB:SetPoint("LEFT", renameB, "RIGHT", 4, 0)

    row = stack.Row(24, nil, 8)
    local resetB = CreateButton(row, L.PROFILE_RESET, 120)
    resetB:SetPoint("LEFT")
    local exportB = CreateButton(row, L.PROFILE_EXPORT, 90)
    exportB:SetPoint("LEFT", resetB, "RIGHT", 4, 0)
    local importB = CreateButton(row, L.PROFILE_IMPORT, 90)
    importB:SetPoint("LEFT", exportB, "RIGHT", 4, 0)

    row = stack.Row(26, nil, 8)
    local profileHint = Label(row, L.PROFILE_HINT, "GameFontDisableSmall")
    profileHint:SetJustifyH("LEFT")
    profileHint:SetPoint("TOPLEFT")

    newB:SetScript("OnClick", function()
        OpenDialog({ title = L.PROFILE_NEW_TITLE, name = "", onOK = function(name) return ns.NewProfile(name) end })
    end)
    copyB:SetScript("OnClick", function()
        local current = ns.ActiveProfileName()
        OpenDialog({
            title = L.PROFILE_COPY_TITLE:format(current),
            name = L.PROFILE_COPY_NAME:format(current):sub(1, ns.PROFILE_NAME_MAX),
            onOK = function(name) return ns.CopyProfile(name) end,
        })
    end)
    renameB:SetScript("OnClick", function()
        local current = ns.ActiveProfileName()
        OpenDialog({
            title = L.PROFILE_RENAME_TITLE:format(current), name = current,
            onOK = function(name) return ns.RenameProfile(current, name) end,
        })
    end)
    deleteB:SetScript("OnClick", function()
        local current = ns.ActiveProfileName()
        OpenDialog({
            title = L.PROFILE_DELETE_TITLE, message = L.PROFILE_DELETE_CONFIRM:format(current),
            okText = L.PROFILE_DELETE, onOK = function() return ns.DeleteProfile(current) end,
        })
    end)
    resetB:SetScript("OnClick", function()
        local current = ns.ActiveProfileName()
        OpenDialog({
            title = L.PROFILE_RESET_TITLE, message = L.PROFILE_RESET_CONFIRM:format(current),
            okText = L.PROFILE_RESET, onOK = function() return ns.ResetProfile() end,
        })
    end)
    exportB:SetScript("OnClick", function()
        local text, reason = ns.ExportProfile()
        OpenDialog({
            title = L.PROFILE_EXPORT_TITLE:format(ns.ActiveProfileName()),
            message = text and L.PROFILE_EXPORT_HINT or reason,
            body = text or "", okText = CLOSE or "Close", noCancel = true,
        })
    end)
    importB:SetScript("OnClick", function()
        OpenDialog({
            title = L.PROFILE_IMPORT_TITLE, message = L.PROFILE_IMPORT_HINT, body = true, name = "",
            okText = L.PROFILE_IMPORT,
            -- Offer the name in the string, unless the player typed their own.
            onBodyChanged = function(body)
                if not dialog.nameTyped then dialog.name:SetText(ns.ImportName(body) or "") end
            end,
            onOK = function(name, body) return ns.ImportProfile(body, name) end,
        })
    end)

    ---------------------------------------------------------------------------
    -- Talent sets: a profile for primary and one for secondary talents
    ---------------------------------------------------------------------------
    row = stack.Row(1, nil, 14)
    local line = row:CreateTexture(nil, "ARTWORK")
    line:SetAllPoints()
    line:SetColorTexture(1, 1, 1, 0.15)

    row = stack.Row(14, nil, 14)
    local specLabel = Label(row, L.TALENT_SETS)
    specLabel:SetPoint("LEFT")
    -- The talent set the player is on now, whether or not it's turned on.
    local currentSet = Label(row, "", "GameFontHighlight")
    currentSet:SetPoint("LEFT", specLabel, "RIGHT", 12, 0)
    function ns.RefreshCurrentSet()
        local group = ns.ActiveSpecGroup()
        currentSet:SetText(group and L.CURRENT_SET:format(group == 2 and L.SET_SECONDARY or L.SET_PRIMARY) or "")
    end

    row = stack.Row(26, nil, 4)
    local perSpec = UI.Checkbox(row, L.PER_SPEC, ns.PerSpec, function(value) ns.SetPerSpec(value) end)
    perSpec:SetPoint("LEFT", -4, 0)

    -- Each set's profile, usable while the option is on.
    row = stack.Row(28, nil, 4)
    local setDDs, prev = {}, nil
    for group = 1, 2 do
        local label = Label(row, group == 1 and L.SET_PRIMARY or L.SET_SECONDARY, "GameFontHighlightSmall")
        if prev then
            label:SetPoint("LEFT", prev, "RIGHT", 20, 0)
        else
            label:SetPoint("LEFT")
        end
        local dd = UI.Dropdown(row, 200, ProfileOptions,
            function() return ns.SpecProfile(group) end,
            function(name) ns.SetSpecProfile(group, name) end)
        dd:SetPoint("LEFT", label, "RIGHT", 8, 0)
        setDDs[group] = dd
        prev = dd
    end

    row = stack.Row(26, nil, 8)
    local specHint = Label(row, L.PER_SPEC_HINT, "GameFontDisableSmall")
    specHint:SetJustifyH("LEFT")
    specHint:SetPoint("TOPLEFT")

    UI.OnChange(view, function()
        local isDefault = ns.ActiveProfileName() == ns.DEFAULT_PROFILE
        renameB:SetEnabled(not isDefault)
        deleteB:SetEnabled(not isDefault)
        local canShare = C_EncodingUtil ~= nil
        exportB:SetEnabled(canShare)
        importB:SetEnabled(canShare)
        -- With the talent-set option on, the profile chosen at the top is the
        -- current talent set's.
        local on = ns.PerSpec()
        profileLabel:SetText(on and L.PROFILE_FOR_SET:format(ns.SpecName(ns.ActiveSpecGroup() or 1)) or L.PROFILE)
        for _, dd in ipairs(setDDs) do dd:SetEnabled(on) end
        ns.RefreshCurrentSet()
    end)
    stack.Layout()

    function view.Open()
        view:Show()
        view.Load()
    end
    function view.Reload()
        view:Hide()
        view:Show()
        view.Load()
    end
    return view
end
