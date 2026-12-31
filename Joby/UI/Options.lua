local _, ns = ...

local L, Widgets, Config = ns.L, ns.Widgets, ns.Config

local Options = {}
ns.Options = Options

local function percent(value)
    return math.floor(value * 100 + 0.5) .. " %"
end

local function checkbox(parent, text, onClick)
    local button = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    button:SetSize(26, 26)
    button.Text:SetText(text)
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

-- Options popup shown inside the Joby window.
function Options.createPopup(app, window)
    -- Has to fit inside the compact window too.
    local popup = Widgets.popup(window, 276, 390, L.OPTIONS_TITLE)

    local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetScript("OnClick", function()
        app:showOptions(false)
    end)

    local scale = slider(popup, L.OPTION_SCALE, Config.SCALE_MIN, Config.SCALE_MAX, function(value)
        app:setOption("scale", value)
    end)
    scale:SetPoint("TOP", 0, -56)

    local opacity = slider(popup, L.OPTION_OPACITY, Config.OPACITY_MIN, Config.OPACITY_MAX, function(value)
        app:setOption("opacity", value)
    end)
    opacity:SetPoint("TOP", 0, -100)

    local textSize = slider(popup, L.OPTION_TEXT, Config.TEXT_MIN, Config.TEXT_MAX, function(value)
        app:setOption("textScale", value)
    end)
    textSize:SetPoint("TOP", 0, -144)

    local function option(text, key, y)
        local button = checkbox(popup, text, function(checked)
            app:setOption(key, checked)
        end)
        button:SetPoint("TOPLEFT", 30, y)
        return button
    end
    local contrast = option(L.OPTION_CONTRAST, "contrast", -164)
    local bigPins = option(L.OPTION_PINS, "bigPins", -188)
    local tooltips = option(L.OPTION_TOOLTIPS, "tooltips", -212)
    local lock = option(L.OPTION_LOCK, "locked", -236)
    local icon = option(L.OPTION_ICON, "iconShown", -260)

    local help = Widgets.text(popup, "GameFontHighlightSmall", L.ICON_HIDDEN_HELP)
    help:SetPoint("TOP", 0, -292)
    help:SetWidth(250)

    local confirm = Widgets.confirm(window, L.RESET_CONFIRM, function()
        app:resetLayout()
    end)

    local reset = Widgets.button(popup, L.OPTION_RESET, 190, function()
        confirm:Show()
    end)
    reset:SetPoint("BOTTOM", 0, 20)

    local function render()
        popup:SetShown(app.optionsShown)
        if not app.optionsShown then
            confirm:Hide()
            return
        end
        scale:Load(app.settings.scale)
        opacity:Load(app.settings.opacity)
        textSize:Load(app.settings.textScale)
        contrast:SetChecked(app.settings.contrast)
        bigPins:SetChecked(app.settings.bigPins)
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

    local confirm = Widgets.confirm(panel, L.RESET_CONFIRM, function()
        app:resetLayout()
    end)

    local reset = Widgets.button(panel, L.OPTION_RESET, 190, function()
        confirm:Show()
    end)
    reset:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -12)

    panel:SetScript("OnShow", function()
        icon:SetChecked(app.settings.iconShown)
    end)

    local category = Settings.RegisterCanvasLayoutCategory(panel, L.ADDON_NAME)
    Settings.RegisterAddOnCategory(category)
end
