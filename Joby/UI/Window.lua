local _, ns = ...

local L, Widgets, Layout = ns.L, ns.Widgets, ns.Layout

local Window = {}
ns.Window = Window

-- Global name required so the Escape key can close the window (UISpecialFrames).
local FRAME_NAME = "JobyWindow"

local TABS = {
    { key = "home", text = "TAB_HOME", icon = "Interface\\Icons\\INV_Misc_Rune_01" },
    { key = "prices", text = "TAB_PRICES", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    { key = "professions", text = "TAB_PROFESSIONS", icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { key = "map", text = "TAB_MAP", icon = "Interface\\Icons\\INV_Misc_Map_01" },
    { key = "dungeons", text = "TAB_DUNGEONS", icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" },
    { key = "camp", text = "TAB_CAMP", icon = "Interface\\Icons\\Spell_Fire_Fire" },
    { key = "jobs", text = "TAB_JOBS", icon = "Interface\\Icons\\INV_Misc_Coin_01" },
}
local TAB_NAMES = { thanks = "TAB_THANKS" }
for _, tab in ipairs(TABS) do
    TAB_NAMES[tab.key] = tab.text
end

-- Whether the pointer is on the window itself, not on a menu or another window covering it.
local function pointedAt(window)
    local focus
    if GetMouseFoci then
        focus = GetMouseFoci()[1]
    elseif GetMouseFocus then
        focus = GetMouseFocus()
    else
        return window:IsMouseOver()
    end
    while focus and not (focus.IsForbidden and focus:IsForbidden()) do
        if focus == window then
            return true
        end
        focus = focus:GetParent()
    end
    return false
end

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

-- Every string is created once, so another language needs the interface loaded again, and only
-- the game's secure button may do that. In combat it can only be left for the next /reload.
local function languageDropdown(app, frame, anchor)
    local confirm, wanted
    local function choose(language)
        if language == ns.language then
            return
        end
        wanted = language
        if ns.Game.inCombat() then
            app:setLanguage(language)
            print("|cffffd100" .. L.LANGUAGE_PENDING .. "|r")
            return
        end
        confirm = confirm or Widgets.reloadConfirm(L.LANGUAGE_CONFIRM, function()
            app:setLanguage(wanted)
        end)
        confirm:Show()
    end

    local dropdown = Widgets.dropdown(frame, 90, function(_, menu)
        for _, language in ipairs({ "es", "en" }) do
            menu:CreateRadio(L["LANGUAGE_" .. language:upper()], function()
                return ns.language == language
            end, function()
                choose(language)
            end)
        end
    end)
    dropdown:SetScale(0.8)
    dropdown:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
    dropdown:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    Widgets.tooltip(dropdown, L.LANGUAGE_HELP)
    return dropdown
end

-- The row of tabs starts right of the portrait and ends before the help button.
local TAB_LEFT, TAB_RIGHT, TAB_GAP = 64, 38, 2

local function createTabs(app, frame)
    frame.Tabs = {}
    local template = ns.Game.hasTemplate("PanelTopTabButtonTemplate")
        and "PanelTopTabButtonTemplate" or "PanelTabButtonTemplate"
    for index, tab in ipairs(TABS) do
        local button = CreateFrame("Button", nil, frame, template)
        button:SetID(index)
        button:SetScript("OnClick", function()
            ns.Game.playSound("IG_CHARACTER_INFO_TAB")
            app:selectTab(tab.key)
        end)
        button:SetNormalFontObject(Widgets.font("GameFontNormalSmall"))
        button:SetHighlightFontObject(Widgets.font("GameFontHighlightSmall"))
        button:SetDisabledFontObject(Widgets.font("GameFontHighlightSmall"))
        frame.Tabs[index] = button
    end
    PanelTemplates_SetNumTabs(frame, #TABS)
    -- Standing on the page, under the title; placed after the game's own tab anchoring.
    for index, button in ipairs(frame.Tabs) do
        button:ClearAllPoints()
        if index == 1 then
            button:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", TAB_LEFT, -64)
        else
            button:SetPoint("BOTTOMLEFT", frame.Tabs[index - 1], "BOTTOMRIGHT", TAB_GAP, 0)
        end
    end

    local function resize(icons, width)
        local total = -TAB_GAP
        for index, tab in ipairs(TABS) do
            local button = frame.Tabs[index]
            button:SetText(icons and "|T" .. tab.icon .. ":14:14|t " .. L[tab.text] or L[tab.text])
            if PanelTemplates_TabResize then
                PanelTemplates_TabResize(button, 0, width)
            end
            total = total + button:GetWidth() + TAB_GAP
        end
        return total
    end

    -- A narrow window drops the icons first and then shares the room between the tabs.
    return function(windowWidth)
        local room = windowWidth - TAB_LEFT - TAB_RIGHT
        if resize(true) > room and resize(false) > room then
            resize(false, math.floor(room / #TABS) - TAB_GAP)
        end
    end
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
    -- The title sits right of the portrait and stops before the header buttons.
    local title = frame.TitleContainer
    if title then
        title.TitleText:SetJustifyH("LEFT")
        Widgets.responsive(function(scale)
            title:SetPoint("TOPLEFT", 64, -1)
            title:SetPoint("TOPRIGHT", -100 - 72 * scale, -1)
        end)
    end
    frame:SetPortraitToAsset(Widgets.ICON)
    table.insert(UISpecialFrames, FRAME_NAME)

    local content = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    content:SetPoint("TOPLEFT", 8, -64)
    content:SetPoint("BOTTOMRIGHT", -8, 8)

    local pages = ns.Pages.create(content, app)
    local layoutTabs = createTabs(app, frame)

    -- Takes the player back where a shortcut came from; right click does the same.
    local backButton = Widgets.button(frame, L.BACK, 170, function()
        ns.Game.playSound("IG_CHARACTER_INFO_TAB")
        app:goBack()
    end, 18, "GameFontNormalSmall")
    -- In the title bar, after the name.
    backButton:SetPoint("TOPLEFT", 118, -2)
    backButton:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    Widgets.tooltip(backButton, L.BACK, L.BACK_HELP)

    local function helpTopic()
        if app.settings.view == "compact" then
            return "compact", "VIEW_COMPACT"
        end
        return app.settings.tab, TAB_NAMES[app.settings.tab]
    end
    -- On the row under the header buttons, where every tab leaves room for it.
    local help = Widgets.help(frame, function()
        local _, name = helpTopic()
        return L[name]
    end, function()
        return L["HELP_" .. helpTopic():upper()]
    end)
    help:SetPoint("TOPRIGHT", -14, -33)
    help:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    frame.HelpButton = help

    -- In the small window only: shrinks Joby to a button for the action bars.
    local shrink = CreateFrame("Button", nil, frame)
    shrink:SetSize(20, 20)
    shrink:SetPoint("RIGHT", help, "LEFT", -6, 0)
    shrink:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    shrink:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-Up")
    shrink:SetPushedTexture("Interface\\Buttons\\UI-MinusButton-Down")
    shrink:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
    shrink:SetScript("OnClick", function()
        ns.Game.playSound("IG_MAINMENU_CLOSE")
        app:shrink()
    end)
    Widgets.tooltip(shrink, L.MINI_SHRINK, L.MINI_SHRINK_HELP)
    frame.ShrinkButton = shrink

    local function back()
        if app.optionsShown then
            app:showOptions(false)
        elseif app.settings.view ~= "compact" and not app:goBack() then
            local page = pages[app.settings.tab]
            if page.back then
                page.back()
            end
        end
    end
    -- Heard globally: rows, buttons and the map would swallow a click meant for the window.
    frame:RegisterEvent("GLOBAL_MOUSE_UP")
    -- A new resolution or interface scale changes what fits on screen.
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:SetScript("OnEvent", function(self, event, button)
        if event ~= "GLOBAL_MOUSE_UP" then
            app:render()
        elseif button == "RightButton" and self:IsShown() and pointedAt(self) then
            back()
        end
    end)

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

    local language = languageDropdown(app, frame, toggle)
    local options = headerButton(frame, toggle, L.OPTIONS, nil, function()
        app:showOptions(not app.optionsShown)
    end)
    options:SetSize(16, 16)
    options:SetPoint("RIGHT", language, "LEFT", -4, 0)
    options:SetNormalAtlas("questlog-icon-setting")
    options:SetHighlightAtlas("questlog-icon-setting", "ADD")

    -- Thanks, repair and the developer link, out of the way of the tabs. A second click goes back.
    local thanks = headerButton(frame, options, L.TAB_THANKS, nil, function()
        app:selectTab(app.settings.tab == "thanks" and "home" or "thanks")
    end)
    thanks:SetSize(16, 16)
    thanks:SetPoint("RIGHT", options, "LEFT", -6, 0)
    thanks:SetNormalTexture("Interface\\Icons\\INV_ValentinesCandy")
    thanks:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    frame.ThanksButton = thanks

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

    -- Before Init, which wraps this script to hold the size limits while dragging.
    frame:SetScript("OnSizeChanged", function(_, newWidth)
        layoutTabs(newWidth)
    end)
    local screenWidth, screenHeight = screenSize()
    resize:Init(frame, Layout.bounds(screenWidth, screenHeight, app.settings.scale))
    resize:SetOnResizeStoppedCallback(function()
        savePosition()
        app:saveSize(frame:GetWidth(), frame:GetHeight())
    end)

    -- Once per character: recipes are only known after its profession windows were opened.
    local welcome = Widgets.notify(frame, L.WELCOME, L.GOT_IT, function()
        app:dismissWelcome()
    end)

    local function render()
        if app.status ~= "open" then
            frame:Hide()
            return
        end
        welcome:SetShown(not app.character.welcomed)
        local settings = app.settings
        local compact = settings.view == "compact"
        local width, height = screenSize()

        frame:SetScale(settings.scale)
        frame:SetAlpha(settings.opacity)

        -- Game events redraw the window; they must not move it while the player is dragging it.
        if not frame.busy then
            local text = Widgets.textScale()
            resize.minWidth, resize.minHeight, resize.maxWidth, resize.maxHeight =
                Layout.bounds(width, height, settings.scale, compact, text)
            local saved = compact and settings.compactSize or not compact and settings.expandedSize or nil
            frame:SetSize(Layout.size(saved, width, height, settings.scale, compact, text))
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

        local selectedTab = 0
        local previous = app:previousTab()
        backButton:SetShown(not compact and previous ~= nil)
        if previous then
            backButton:SetText("< " .. L.BACK_TO:format(L[TAB_NAMES[previous]]))
        end
        for index, tab in ipairs(TABS) do
            frame.Tabs[index]:SetShown(not compact)
            if tab.key == settings.tab then
                selectedTab = index
            end
        end
        PanelTemplates_SetTab(frame, selectedTab)
        if not compact then
            layoutTabs(frame:GetWidth())
        end
        thanks:SetShown(not compact)
        shrink:SetShown(compact)
        local fresh = app:takeFresh() and pages[compact and "compact" or settings.tab]
        if fresh and fresh.reset then
            fresh.reset()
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
