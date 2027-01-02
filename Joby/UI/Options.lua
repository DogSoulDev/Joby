local _, ns = ...

local L, Widgets, Config = ns.L, ns.Widgets, ns.Config

local Options = {}
ns.Options = Options

local function percent(value)
    return L.PERCENT:format(math.floor(value * 100 + 0.5))
end

local function checkbox(parent, text, onClick)
    local button = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    button:SetSize(26, 26)
    button.Text:SetText(text)
    -- Long labels wrap inside the popup instead of running out of it.
    button.Text:SetWidth(204)
    button.Text:SetJustifyH("LEFT")
    button.Text:SetWordWrap(true)
    button:SetScript("OnClick", function(self)
        onClick(self:GetChecked() and true or false)
    end)
    return button
end

local function slider(parent, text, minimum, maximum, onCommit)
    local control = CreateFrame("Slider", nil, parent, "UISliderTemplate")
    control:SetSize(220, 16)
    control:SetMinMaxValues(minimum, maximum)
    control:SetValueStep(0.05)
    control:SetObeyStepOnDrag(true)

    local label = Widgets.text(control, "GameFontNormal")
    label:SetPoint("BOTTOM", control, "TOP", 0, 6)

    local function showValue(value)
        label:SetText(text .. ": " .. percent(value))
    end
    control:SetScript("OnValueChanged", function(_, value)
        showValue(value)
    end)
    -- Applied on release: rescaling mid-drag would move the slider under the cursor.
    control:SetScript("OnMouseUp", function(self)
        onCommit(self:GetValue())
    end)

    function control:Load(value)
        self:SetValue(value)
        showValue(value)
    end
    return control
end

-- Resetting reloads the interface, which the game does not allow in combat. Returns the function
-- that asks for it and the one that withdraws the question.
local function resetDialog(app)
    local popup
    local function ask()
        if ns.Game.inCombat() then
            print("|cffffd100" .. L.RESET_COMBAT .. "|r")
            return
        end
        popup = popup or Widgets.reloadConfirm(L.RESET_CONFIRM, function()
            app:resetInterface()
        end)
        popup:Show()
    end
    local function dismiss()
        if popup and popup:IsShown() and not ns.Game.inCombat() then
            popup:Hide()
        end
    end
    return ask, dismiss
end

-- Options popup shown inside the Joby window.
function Options.createPopup(app, window)
    -- Has to fit inside the compact window too.
    local popup = Widgets.popup(window, 276, 390, L.OPTIONS_TITLE)

    local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetScript("OnClick", function()
        app:showOptions(false)
    end)

    local function page()
        local frame = CreateFrame("Frame", nil, popup)
        frame:SetAllPoints()
        return frame
    end
    local general, map = page(), page()

    local scale = slider(general, L.OPTION_SCALE, Config.SCALE_MIN, Config.SCALE_MAX, function(value)
        app:setOption("scale", value)
    end)
    scale:SetPoint("TOP", 0, -56)

    local opacity = slider(general, L.OPTION_OPACITY, Config.OPACITY_MIN, Config.OPACITY_MAX, function(value)
        app:setOption("opacity", value)
    end)
    opacity:SetPoint("TOP", 0, -100)

    local textSize = slider(general, L.OPTION_TEXT, Config.TEXT_MIN, Config.TEXT_MAX, function(value)
        app:setOption("textScale", value)
    end)
    textSize:SetPoint("TOP", 0, -144)

    local function option(parent, text, key, y)
        local button = checkbox(parent, text, function(checked)
            app:setOption(key, checked)
        end)
        button:SetPoint("TOPLEFT", 30, y)
        return button
    end
    local contrast = option(general, L.OPTION_CONTRAST, "contrast", -164)
    local tooltips = option(general, L.OPTION_TOOLTIPS, "tooltips", -188)
    local lock = option(general, L.OPTION_LOCK, "locked", -212)
    local icon = option(general, L.OPTION_ICON, "iconShown", -236)

    local help = Widgets.text(general, "GameFontHighlightSmall", L.ICON_HIDDEN_HELP)
    help:SetPoint("TOP", 0, -268)
    help:SetWidth(250)

    local heading = Widgets.text(map, "GameFontNormalLarge", L.OPTIONS_MAP)
    heading:SetPoint("TOP", 0, -36)

    local showSpots = option(map, L.OPTION_SPOTS, "showSpots", -58)
    local hideGrey = option(map, L.OPTION_HIDE_GREY, "hideGrey", -82)
    local bigPins = option(map, L.OPTION_PINS, "bigPins", -106)

    local explanation = Widgets.text(map, "GameFontHighlightSmall", L.SPOTS_HELP)
    explanation:SetPoint("TOP", 0, -140)
    explanation:SetWidth(240)

    -- The colours of the map pins, explained where they are switched on.
    for index, level in ipairs(ns.Format.DIFFICULTIES) do
        local y = -184 - (index - 1) * 18
        local swatch = map:CreateTexture(nil, "ARTWORK")
        swatch:SetSize(12, 12)
        swatch:SetPoint("TOPLEFT", 48, y)
        swatch:SetColorTexture(unpack(ns.Format.DIFFICULTY_COLORS[level]))
        local name = Widgets.text(map, "GameFontHighlightSmall", ns.Format.difficulty(level))
        name:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    end

    local askReset, dismissReset = resetDialog(app)
    local forget = Widgets.confirm(window, L.SPOTS_CLEAR_CONFIRM, function()
        app:clearSpots()
    end)

    local reset = Widgets.button(general, L.OPTION_RESET, 190, askReset)
    reset:SetPoint("BOTTOM", 0, 20)

    local clear = Widgets.button(map, L.SPOTS_CLEAR, 190, function()
        forget:Show()
    end)
    clear:SetPoint("BOTTOM", 0, 48)

    local function showPage(shown)
        general:SetShown(shown == general)
        map:SetShown(shown == map)
    end
    local toMap = Widgets.button(general, L.OPTIONS_MAP, 190, function()
        showPage(map)
    end)
    toMap:SetPoint("BOTTOM", 0, 48)
    local back = Widgets.button(map, L.BACK, 190, function()
        showPage(general)
    end)
    back:SetPoint("BOTTOM", 0, 20)
    showPage(general)

    local function render()
        popup:SetShown(app.optionsShown)
        if not app.optionsShown then
            dismissReset()
            forget:Hide()
            showPage(general)
            return
        end
        scale:Load(app.settings.scale)
        opacity:Load(app.settings.opacity)
        textSize:Load(app.settings.textScale)
        contrast:SetChecked(app.settings.contrast)
        bigPins:SetChecked(app.settings.bigPins)
        showSpots:SetChecked(app.settings.showSpots)
        hideGrey:SetChecked(app.settings.hideGrey)
        tooltips:SetChecked(app.settings.tooltips)
        lock:SetChecked(app.settings.locked)
        icon:SetChecked(app.settings.iconShown)
    end

    return { render = render }
end

-- Entry in the game's Settings > AddOns, the way back after hiding the icon.
function Options.createGamePanel(app)
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = Widgets.text(panel, "GameFontNormalHuge", L.ADDON_NAME)
    title:SetPoint("TOPLEFT", 16, -16)

    local description = Widgets.text(panel, "GameFontHighlight", L.SETTINGS_DESCRIPTION)
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)

    local open = Widgets.button(panel, L.OPEN, 190, function()
        app:open()
    end)
    open:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -20)

    local icon = checkbox(panel, L.OPTION_ICON, function(checked)
        app:setOption("iconShown", checked)
    end)
    icon:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -12)

    local reset = Widgets.button(panel, L.OPTION_RESET, 190, (resetDialog(app)))
    reset:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -12)

    panel:SetScript("OnShow", function()
        icon:SetChecked(app.settings.iconShown)
    end)

    local category = Settings.RegisterCanvasLayoutCategory(panel, L.ADDON_NAME)
    Settings.RegisterAddOnCategory(category)
end
