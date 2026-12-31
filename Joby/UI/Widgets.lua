local _, ns = ...

local Widgets = {}
ns.Widgets = Widgets

Widgets.ICON = "Interface\\Icons\\INV_Misc_Book_09"
-- Relative to the game folder, so it works wherever the player installed World of Warcraft.
Widgets.COVER = "Interface\\AddOns\\Joby\\Art\\Cover.tga"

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

function Widgets.text(parent, font, text)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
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

-- A frame with its own close button, used for the options and confirmation popups.
function Widgets.popup(parent, width, height, title)
    local popup = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    popup:SetSize(width, height)
    popup:SetPoint("CENTER")
    popup:SetFrameStrata("DIALOG")
    popup:EnableMouse(true)
    popup:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 32,
        insets = { left = 11, right = 11, top = 11, bottom = 11 },
    })
    popup.title = Widgets.text(popup, "GameFontNormalLarge", title)
    popup.title:SetPoint("TOP", 0, -20)
    popup:Hide()
    return popup
end

function Widgets.confirm(parent, message, onAccept)
    local popup = Widgets.popup(parent, 276, 160, ns.L.ADDON_NAME)
    popup:SetFrameLevel(popup:GetFrameLevel() + 20)

    local label = Widgets.text(popup, "GameFontHighlight", message)
    label:SetPoint("TOP", 0, -48)
    label:SetWidth(232)

    local accept = Widgets.button(popup, ns.L.ACCEPT, 110, function()
        popup:Hide()
        onAccept()
    end)
    accept:SetPoint("BOTTOMRIGHT", popup, "BOTTOM", -6, 20)

    local cancel = Widgets.button(popup, ns.L.CANCEL, 110, function()
        popup:Hide()
    end)
    cancel:SetPoint("BOTTOMLEFT", popup, "BOTTOM", 6, 20)
    return popup
end
