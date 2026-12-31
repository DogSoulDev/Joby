local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

local Icon = {}
ns.Icon = Icon

local function openMenu(app, owner)
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle(L.ADDON_NAME)
        menu:CreateButton(L.VIEW_COMPACT, function()
            app:setView("compact")
        end)
        menu:CreateButton(L.VIEW_EXPANDED, function()
            app:setView("expanded")
        end)
        menu:CreateButton(L.OPTIONS, function()
            app:showOptions(true)
        end)
        menu:CreateCheckbox(L.MENU_LOCK, function()
            return app.settings.locked
        end, function()
            app:setOption("locked", not app.settings.locked)
        end)
        menu:CreateButton(L.MENU_HIDE_ICON, function()
            app:setOption("iconShown", false)
        end)
    end)
end

-- A named button on the minimap, so addons that collect minimap buttons can pick it up.
local BUTTON_NAME = "JobyMinimapButton"

function Icon.create(app)
    local button = CreateFrame("Button", BUTTON_NAME, Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Widgets.ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(18, 18)
    icon:SetPoint("TOPLEFT", 7, -6)

    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(self, mouseButton)
        GameTooltip:Hide()
        if mouseButton == "RightButton" then
            openMenu(app, self)
        else
            app:toggle()
        end
    end)
    local function place()
        -- A button collector owns the position of the buttons it has moved away from the minimap.
        if button:GetParent() ~= Minimap then
            return
        end
        local x, y = ns.Layout.orbit(app.settings.iconAngle, Minimap:GetWidth() / 2 + 5)
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end

    local function followCursor()
        local centerX, centerY = Minimap:GetCenter()
        local x, y = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        app:saveIconAngle(ns.Layout.angle(centerX, centerY, x / scale, y / scale))
        place()
    end

    button:SetScript("OnDragStart", function(self)
        -- A button collector may have moved it into its own bar, which handles dragging itself.
        if not app.settings.locked and self:GetParent() == Minimap then
            GameTooltip:Hide()
            self:SetScript("OnUpdate", followCursor)
        end
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    Widgets.tooltip(button, L.ADDON_NAME, L.ICON_HELP_ABOUT, L.ICON_HELP_CLICK, L.ICON_HELP_RIGHT, function()
        -- Inside a button collector it cannot be dragged around the minimap.
        if button:GetParent() ~= Minimap then
            return nil
        end
        return app.settings.locked and L.ICON_HELP_LOCKED or L.ICON_HELP_DRAG
    end)

    local function render()
        place()
        button:SetShown(app:isIconShown())
    end

    return { render = render }
end
