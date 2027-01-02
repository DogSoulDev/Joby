local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

-- Joby shrunk to a button the size of a skill, to sit by the action bars. A macro that clicks
-- it (by its global name) can also go on a bar.
local MiniButton = {}
ns.MiniButton = MiniButton

local BUTTON_NAME = "JobyMiniButton"
local SIZE, REFRESH = 36, 15

local function openMenu(app, owner)
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle(L.ADDON_NAME)
        menu:CreateButton(L.MINI_MACRO, function()
            app:putOnActionBar()
        end)
        menu:CreateCheckbox(L.MENU_LOCK, function()
            return app.settings.locked
        end, function()
            app:setOption("locked", not app.settings.locked)
        end)
        menu:CreateButton(L.MINI_REMOVE, function()
            app:removeMini()
        end)
    end)
end

function MiniButton.create(app)
    local button = CreateFrame("Button", BUTTON_NAME, UIParent)
    button:SetSize(SIZE, SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Widgets.SKILL)
    icon:SetAllPoints()
    -- The frame of an action button, so that it looks at home beside them.
    local slot = button:CreateTexture(nil, "ARTWORK", nil, 1)
    slot:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    slot:SetSize(SIZE * 1.7, SIZE * 1.7)
    slot:SetPoint("CENTER")

    local showCount = Widgets.countBadge(button)

    local function refresh()
        showCount(app:requestCount())
    end

    button:SetScript("OnClick", function(self, mouseButton)
        GameTooltip:Hide()
        if mouseButton == "RightButton" then
            openMenu(app, self)
        else
            app:toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        if not app.settings.locked then
            GameTooltip:Hide()
            self:StartMoving()
        end
    end)
    button:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)
        local point, _, relativePoint, x, y = self:GetPoint()
        app:savePosition("miniPosition", point, relativePoint, x, y)
    end)
    -- Requests expire even when nobody writes.
    local waited = 0
    button:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited >= REFRESH then
            waited = 0
            refresh()
        end
    end)
    Widgets.tooltip(button, L.ADDON_NAME, L.ICON_HELP_CLICK, L.ICON_HELP_RIGHT, function()
        return app.settings.locked and L.ICON_HELP_LOCKED or L.MINI_HELP_DRAG
    end)

    local function render()
        button:SetShown(app.settings.mini)
        if not app.settings.mini then
            return
        end
        local position = app.settings.miniPosition
        button:ClearAllPoints()
        if position then
            button:SetPoint(position.point, UIParent, position.relativePoint, position.x, position.y)
        else
            -- Above the main action bar, in sight the first time.
            button:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 140)
        end
        refresh()
    end

    return { render = render }
end
