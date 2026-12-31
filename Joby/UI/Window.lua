local _, ns = ...

local L, Widgets, Layout = ns.L, ns.Widgets, ns.Layout

local Window = {}
ns.Window = Window

-- Global name required so the Escape key can close the window (UISpecialFrames).
local FRAME_NAME = "JobyWindow"

local TABS = {
    { key = "home", text = L.TAB_HOME },
    { key = "map", text = L.TAB_MAP },
    { key = "dungeons", text = L.TAB_DUNGEONS },
    { key = "info", text = L.TAB_INFO },
    { key = "recipes", text = L.TAB_RECIPES },
    { key = "thanks", text = L.TAB_THANKS },
}

local function headerButton(frame, anchor, title, help, onClick)
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(24, 24)
    button:SetPoint("RIGHT", anchor, "LEFT", 0, 0)
    button:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    button:SetScript("OnClick", onClick)
    if title then
        Widgets.tooltip(button, title, help)
    end
    return button
end

local function setAtlasStates(button, normal, pushed)
    button:SetNormalAtlas(normal)
    button:SetPushedAtlas(pushed)
    button:SetHighlightAtlas("RedButton-Highlight", "ADD")
end

local function createTabs(app, frame, content)
    frame.Tabs = {}
    for index, tab in ipairs(TABS) do
        local button = CreateFrame("Button", nil, frame, "PanelTopTabButtonTemplate")
        button:SetID(index)
        button:SetText(tab.text)
        button:SetScript("OnClick", function()
            ns.Game.playSound("IG_CHARACTER_INFO_TAB")
            app:selectTab(tab.key)
        end)
        frame.Tabs[index] = button
    end
    frame.Tabs[1]:SetPoint("BOTTOMLEFT", content, "TOPLEFT", 64, -2)
    PanelTemplates_SetNumTabs(frame, #TABS)
end

function Window.create(app)
    local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "PortraitFrameTemplate")
    frame:Hide()
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetTitle(L.ADDON_NAME)
    frame:SetPortraitToAsset(Widgets.ICON)
    table.insert(UISpecialFrames, FRAME_NAME)

    local content = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    content:SetPoint("TOPLEFT", 8, -64)
    content:SetPoint("BOTTOMRIGHT", -8, 8)

    local pages = ns.Pages.create(content, app)
    createTabs(app, frame, content)

    local function positionKey()
        return app.settings.view == "compact" and "compactPosition" or "expandedPosition"
    end

    local function savePosition()
        frame:SetUserPlaced(false)
        local point, _, relativePoint, x, y = frame:GetPoint()
        app:savePosition(positionKey(), point, relativePoint, x, y)
    end

    frame:SetScript("OnDragStart", function(self)
        if not app.settings.locked then
            self.busy = true
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.busy = false
        savePosition()
    end)
    -- Escape hides the frame directly; keep the application state in sync.
    frame:SetScript("OnHide", function(self)
        if self.busy then
            self:StopMovingOrSizing()
            self.busy = false
        end
        if not self:IsShown() and app.status == "open" then
            app:minimize()
        end
    end)

    frame.CloseButton:SetScript("OnClick", function()
        ns.Game.playSound("IG_MAINMENU_CLOSE")
        app:minimize()
    end)
    Widgets.tooltip(frame.CloseButton, L.CLOSE, L.CLOSE_HELP)

    local toggle = headerButton(frame, frame.CloseButton, nil, nil, function()
        app:toggleView()
    end)

    local options = headerButton(frame, toggle, L.OPTIONS, nil, function()
        app:showOptions(not app.optionsShown)
    end)
    options:SetSize(16, 16)
    options:SetPoint("RIGHT", toggle, "LEFT", -4, 0)
    options:SetNormalAtlas("questlog-icon-setting")
    options:SetHighlightAtlas("questlog-icon-setting", "ADD")

    toggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(app.settings.view == "compact" and L.VIEW_EXPANDED or L.VIEW_COMPACT)
        GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local resize = CreateFrame("Button", nil, frame, "PanelResizeButtonTemplate")
    resize:SetPoint("BOTTOMRIGHT", -4, 4)
    resize:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    Widgets.tooltip(resize, L.RESIZE_HELP)
    resize:HookScript("OnMouseDown", function()
        frame.busy = true
    end)
    resize:HookScript("OnMouseUp", function()
        frame.busy = false
    end)

    local function screenSize()
        return UIParent:GetWidth(), UIParent:GetHeight()
    end

    local screenWidth, screenHeight = screenSize()
    resize:Init(frame, Layout.bounds(screenWidth, screenHeight, app.settings.scale))
    resize:SetOnResizeStoppedCallback(function()
        savePosition()
        app:saveSize(frame:GetWidth(), frame:GetHeight())
    end)

    local function render()
        if app.status ~= "open" then
            frame:Hide()
            return
        end
        local settings = app.settings
        local compact = settings.view == "compact"
        local width, height = screenSize()

        frame:SetScale(settings.scale)
        frame:SetAlpha(settings.opacity)

        -- Game events redraw the window; they must not move it while the player is dragging it.
        if not frame.busy then
            resize.minWidth, resize.minHeight, resize.maxWidth, resize.maxHeight =
                Layout.bounds(width, height, settings.scale, compact)
            local saved = compact and settings.compactSize or not compact and settings.expandedSize or nil
            frame:SetSize(Layout.size(saved, width, height, settings.scale, compact))
            local position = settings[positionKey()]
            frame:ClearAllPoints()
            if position then
                frame:SetPoint(position.point, UIParent, position.relativePoint, position.x, position.y)
            else
                frame:SetPoint("CENTER")
            end
        end
        if compact then
            setAtlasStates(toggle, "RedButton-Expand", "RedButton-Expand-Pressed")
        else
            setAtlasStates(toggle, "RedButton-Condense", "RedButton-Condense-Pressed")
        end

        for index, tab in ipairs(TABS) do
            frame.Tabs[index]:SetShown(not compact)
            if tab.key == settings.tab then
                PanelTemplates_SetTab(frame, index)
            end
        end
        for key, page in pairs(pages) do
            local active = key == (compact and "compact" or settings.tab)
            page:SetShown(active)
            if active then
                page.update(app.professions)
            end
        end

        if not frame:IsShown() then
            ns.Game.playSound("IG_MAINMENU_OPEN")
            frame:Show()
            frame:Raise()
        end
    end

    return { frame = frame, render = render }
end
