local _, ns = ...

local Widgets = {}
ns.Widgets = Widgets

Widgets.ICON = "Interface\\AddOns\\Joby\\Art\\Icon.tga"
-- Relative to the game folder, so it works wherever the player installed World of Warcraft.
Widgets.COVER = "Interface\\AddOns\\Joby\\Art\\Cover.tga"
Widgets.STANDARD = "Interface\\AddOns\\Joby\\Art\\Standard.tga"

function Widgets.tooltip(owner, title, ...)
    local lines = { ... }
    owner:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(type(title) == "function" and title() or title, 1, 0.82, 0)
        for _, line in ipairs(lines) do
            local text = type(line) == "function" and line() or line
            if text then
                GameTooltip:AddLine(text, 1, 1, 1, true)
            end
        end
        GameTooltip:Show()
    end)
    owner:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Joby's own copies of the game fonts, so that text can be enlarged without touching the game's.
local fonts, textScale, highContrast = {}, 1, false
local GREY = { GameFontDisableSmall = true, GameFontDisable = true }

local function applyFont(name)
    local font, base = fonts[name], _G[name]
    local file, size, flags = base:GetFont()
    font:SetFont(file, size * textScale, flags)
    if GREY[name] then
        if highContrast then
            font:SetTextColor(0.9, 0.9, 0.9)
        else
            font:SetTextColor(base:GetTextColor())
        end
    end
end

-- Name of the Joby font matching a game font.
function Widgets.font(name)
    local own = "Joby" .. name
    if not fonts[name] then
        fonts[name] = CreateFont(own)
        fonts[name]:CopyFontObject(_G[name])
        applyFont(name)
    end
    return own
end

function Widgets.accessibility(settings)
    Widgets.bigPins = settings.bigPins
    if settings.textScale == textScale and settings.contrast == highContrast then
        return
    end
    textScale, highContrast = settings.textScale, settings.contrast
    for name in pairs(fonts) do
        applyFont(name)
    end
end

function Widgets.textScale()
    return textScale
end

function Widgets.highContrast()
    return highContrast
end

function Widgets.text(parent, font, text)
    local label = parent:CreateFontString(nil, "OVERLAY", Widgets.font(font))
    label:SetText(text or "")
    return label
end

-- The sunken panel Blizzard windows use behind lists and maps.
function Widgets.inset(parent, region)
    local inset = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
    inset:SetFrameLevel(parent:GetFrameLevel())
    inset:SetPoint("TOPLEFT", region, "TOPLEFT", -3, 3)
    inset:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 3, -3)
    return inset
end

function Widgets.button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

function Widgets.dropdown(parent, width, generator)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dropdown:SetWidth(width)
    dropdown:SetupMenu(generator)
    return dropdown
end

-- Dialog styled like the game's own, used for the options and confirmation popups.
function Widgets.popup(parent, width, height, title)
    local popup = CreateFrame("Frame", nil, parent)
    popup:SetSize(width, height)
    popup:SetPoint("CENTER")
    popup:SetFrameStrata("DIALOG")
    popup:EnableMouse(true)
    local border = CreateFrame("Frame", nil, popup, "DialogBorderDarkTemplate")
    border:SetAllPoints()
    local header = CreateFrame("Frame", nil, popup, "DialogHeaderTemplate")
    header:Setup(title)
    popup:Hide()
    return popup
end

local function dialog(parent, message, cancelText)
    local popup = Widgets.popup(parent, 276, 160, ns.L.ADDON_NAME)
    popup:SetFrameLevel(popup:GetFrameLevel() + 20)

    local label = Widgets.text(popup, "GameFontHighlight", message)
    label:SetPoint("TOP", 0, -48)
    label:SetWidth(232)

    local cancel = Widgets.button(popup, cancelText or ns.L.CANCEL, 110, function()
        popup:Hide()
    end)
    cancel:SetPoint("BOTTOMLEFT", popup, "BOTTOM", 6, 20)
    return popup
end

function Widgets.confirm(parent, message, onAccept, acceptText, cancelText)
    local popup = dialog(parent, message, cancelText)
    local accept = Widgets.button(popup, acceptText or ns.L.ACCEPT, 110, function()
        popup:Hide()
        onAccept()
    end)
    accept:SetPoint("BOTTOMRIGHT", popup, "BOTTOM", -6, 20)
    return popup
end

-- Addons cannot open a web browser, so the address is offered ready to be copied.
function Widgets.link(parent, title, url)
    local popup = Widgets.popup(parent, 330, 150, title)
    popup:SetFrameLevel(popup:GetFrameLevel() + 20)

    local label = Widgets.text(popup, "GameFontHighlight", ns.L.COPY_LINK)
    label:SetPoint("TOP", 0, -42)
    label:SetWidth(290)

    local box = CreateFrame("EditBox", nil, popup, "InputBoxTemplate")
    box:SetSize(280, 20)
    box:SetPoint("TOP", label, "BOTTOM", 0, -10)
    box:SetAutoFocus(false)
    local function select()
        box:SetText(url)
        box:SetFocus()
        box:HighlightText()
    end
    box:SetScript("OnTextChanged", function(_, typed)
        if typed then
            select()
        end
    end)
    box:SetScript("OnEscapePressed", function()
        popup:Hide()
    end)

    local close = Widgets.button(popup, ns.L.CLOSE, 110, function()
        popup:Hide()
    end)
    close:SetPoint("BOTTOM", 0, 16)
    popup:SetScript("OnShow", select)
    return popup
end

-- Addons may not reload the interface themselves, so accepting presses one of the game's secure
-- buttons, which runs /reload. Create and show it only out of combat. It hangs from UIParent
-- because a secure button would also lock Joby's window during combat.
function Widgets.reloadConfirm(message, beforeReload)
    local popup = dialog(UIParent, message)
    popup:SetFrameStrata("FULLSCREEN_DIALOG")

    local accept = CreateFrame("Button", nil, popup, "SecureActionButtonTemplate, UIPanelButtonTemplate")
    accept:SetSize(110, 24)
    accept:SetText(ns.L.ACCEPT)
    accept:SetPoint("BOTTOMRIGHT", popup, "BOTTOM", -6, 20)
    accept:RegisterForClicks("AnyUp", "AnyDown")
    accept:SetAttribute("type", "macro")
    accept:SetAttribute("macrotext", "/reload")
    accept:SetScript("PreClick", beforeReload)

    -- Fires just before the game forbids hiding secure frames.
    popup:RegisterEvent("PLAYER_REGEN_DISABLED")
    popup:SetScript("OnEvent", popup.Hide)
    return popup
end
