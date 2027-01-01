local _, ns = ...

local L, Widgets, Advisor, Shopping = ns.L, ns.Widgets, ns.Advisor, ns.Shopping

-- Start page: the cover picture, and below it one card per profession with what can be done now.
local HomePage = {}
ns.HomePage = HomePage

local CARD_HEIGHT, ACTION_HEIGHT, GAP = 42, 20, 8
local LIST_ICON = "Interface\\Icons\\INV_Misc_Note_01"

-- How each kind of Advisor action looks and where a click leads.
local ACTIONS = {
    rank = {
        icon = "Interface\\GossipFrame\\TrainerGossipIcon",
        text = function(action)
            return L.HOME_RANK:format(ns.LearnPage.rankName(action.step))
        end,
        run = function(app, skill)
            app:showProfession(skill, "learn")
        end,
    },
    learn = {
        icon = "Interface\\GossipFrame\\AvailableQuestIcon",
        text = function(action)
            return L.HOME_LEARN:format(action.count)
        end,
        run = function(app, skill)
            app:showProfession(skill, "recipes", "learnable")
        end,
    },
    read = {
        icon = "Interface\\GossipFrame\\GossipGossipIcon",
        text = function()
            return L.HOME_READ
        end,
        run = function(app, skill)
            app:showProfession(skill, "recipes")
        end,
    },
    gather = {
        icon = "Interface\\Minimap\\Tracking\\None",
        text = function()
            return L.HOME_GATHER
        end,
        run = function(app, skill)
            app:showGathering(skill)
        end,
    },
}

local function actionLines(app, catalog, profession)
    local lines = {}
    for index, action in ipairs(Advisor.actions(catalog, app.character, profession)) do
        local style = ACTIONS[action.kind]
        lines[index] = {
            icon = style.icon,
            text = style.text(action),
            run = function()
                style.run(app, profession.skillLine)
            end,
        }
    end
    return lines
end

-- The places a profession leads to, always in the same order under its bar.
local SHORTCUTS = {
    { text = "VIEW_RECIPES", run = function(app, skill) app:showProfession(skill, "recipes") end },
    { text = "VIEW_LEARN", run = function(app, skill) app:showProfession(skill, "learn") end },
    { text = "CARD_MAP", run = function(app, skill) app:showGathering(skill) end },
}
local SHORTCUT_HEIGHT = 20

local function createAction(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("LEFT", 4, 0)
    button.label = Widgets.text(button, "GameFontHighlightSmall")
    button.label:SetPoint("LEFT", button.icon, "RIGHT", 6, 0)
    button.label:SetPoint("RIGHT", -4, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(true)
    button:SetScript("OnClick", function(self)
        ns.Game.playSound("IG_MAINMENU_OPTION_CHECKBOX_ON")
        self.run()
    end)
    return button
end

function HomePage.create(parent, app, catalog, stoneBackground, gryphonPair, createRow)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    stoneBackground(page)

    local sides = {}
    for index, gryphon in ipairs(gryphonPair(page)) do
        local crest = page:CreateTexture(nil, "ARTWORK")
        crest:SetTexture("Interface\\Timer\\Alliance-Logo")
        sides[index] = { gryphon = gryphon, crest = crest }
    end

    local scroll = CreateFrame("ScrollFrame", nil, page, "ScrollFrameTemplate")
    scroll:SetPoint("BOTTOM", 0, 8)
    scroll:SetFrameLevel(page:GetFrameLevel() + 1)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local holder = CreateFrame("Frame", nil, page)
    holder:SetFrameLevel(page:GetFrameLevel() + 1)
    local cover = holder:CreateTexture(nil, "ARTWORK")
    cover:SetAllPoints()
    cover:SetTexture(Widgets.COVER)

    local cards, listCard = {}, nil
    local count = 0

    -- Room on both sides for the scroll bar, so the cards stay centred. A page not yet laid out
    -- reports no size, and gets the default one.
    local function pageSize()
        local width, height = page:GetWidth(), page:GetHeight()
        if not (width and height and width > 0 and height > 0) then
            width, height = 760, 460
        end
        return width, height, width - 56
    end

    local function fit()
        local width, height, available = pageSize()
        local side, area = ns.Layout.cover(width, height, count > 0 and content:GetHeight() or 0)
        scroll:SetShown(count > 0)
        scroll:SetSize(available, math.max(area, 1))
        content:SetWidth(available)
        holder:SetSize(side, side)
        holder:ClearAllPoints()
        holder:SetPoint("CENTER", page, "CENTER", 0, area / 2)
        local margin = (width - side) / 2 - 10
        local art = math.floor(math.min(margin, 160, height / 2))
        for index, pieces in ipairs(sides) do
            local direction = index == 1 and -1 or 1
            local shown = count == 0 and art >= 48
            pieces.gryphon:SetShown(shown)
            pieces.crest:SetShown(shown)
            if shown then
                pieces.gryphon:SetSize(art, art)
                pieces.crest:SetSize(art * 0.75, art * 0.75)
                pieces.crest:ClearAllPoints()
                -- Centred in the free space beside the picture.
                pieces.crest:SetPoint("CENTER", page, "CENTER", direction * (width + side) / 4, height / 5)
            end
        end
        if scroll.ScrollBar then
            scroll.ScrollBar:SetShown(count > 0 and content:GetHeight() > area)
        end
    end

    local function createCard()
        local card = CreateFrame("Frame", nil, content)
        local background = card:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0, 0, 0, 0.55)
        card.row = createRow(card)
        card.row:SetPoint("TOPLEFT", 6, -2)
        card.row:SetPoint("TOPRIGHT", -2, -2)
        card.actions = {}
        -- The icon and the bar are a door too: to the recipes.
        card.open = CreateFrame("Button", nil, card)
        card.open:SetAllPoints(card.row)
        card.open:SetFrameLevel(card.row:GetFrameLevel() + 3)
        card.open:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        card.open:SetScript("OnClick", function()
            ns.Game.playSound("IG_CHARACTER_INFO_TAB")
            app:showProfession(card.skill, "recipes")
        end)
        Widgets.tooltip(card.open, L.VIEW_RECIPES)
        card.shortcuts = {}
        for index, shortcut in ipairs(SHORTCUTS) do
            card.shortcuts[index] = Widgets.button(card, L[shortcut.text], 70, function()
                ns.Game.playSound("IG_CHARACTER_INFO_TAB")
                shortcut.run(app, card.skill)
            end, SHORTCUT_HEIGHT, "GameFontNormalSmall")
        end
        return card
    end

    -- The shortcuts share the width of the card.
    local function setShortcuts(card, top, scale, cardWidth)
        local width = (cardWidth - 8 - (#SHORTCUTS - 1) * 4) / #SHORTCUTS
        for index, button in ipairs(card.shortcuts) do
            button:SetSize(width, SHORTCUT_HEIGHT * scale)
            button:SetPoint("TOPLEFT", 4 + (index - 1) * (width + 4), -top)
        end
        return SHORTCUT_HEIGHT * scale + 4
    end

    -- Fills the action lines of a card and returns the height they need.
    local function setActions(card, actions, top, scale, cardWidth)
        local used = 0
        -- What the card leaves beside the icon, so long lines wrap and the card grows with them.
        local labelWidth = cardWidth - 8 - 4 - 14 * scale - 6 - 4
        for index, action in ipairs(actions) do
            local button = card.actions[index]
            if not button then
                button = createAction(card)
                card.actions[index] = button
            end
            button.icon:SetSize(14 * scale, 14 * scale)
            button.icon:SetTexture(action.icon)
            button.label:SetWidth(labelWidth)
            button.label:SetText(action.text)
            button.run = action.run
            local height = math.max(ACTION_HEIGHT * scale, (button.label:GetStringHeight() or 0) + 6)
            button:SetPoint("TOPLEFT", 4, -top - used)
            button:SetPoint("TOPRIGHT", -4, -top - used)
            button:SetHeight(height)
            used = used + height
            button:Show()
        end
        for index = #actions + 1, #card.actions do
            card.actions[index]:Hide()
        end
        return used
    end

    local function place(card, left, top, width, height)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", left, -top)
        card:SetSize(width, height)
        card:Show()
    end

    page.update = function(professions)
        professions = professions or app.professions
        count = #professions
        local scale = Widgets.textScale()
        local _, _, available = pageSize()
        local columns, cardWidth = ns.Layout.cards(available, count, scale, GAP)
        local gridWidth = columns * cardWidth + (columns - 1) * GAP
        local gridLeft = math.floor((available - gridWidth) / 2)
        local top = 0

        local materials = Shopping.materials(catalog, app.character.list)
        if count > 0 and #materials > 0 then
            if not listCard then
                listCard = CreateFrame("Frame", nil, content)
                local background = listCard:CreateTexture(nil, "BACKGROUND")
                background:SetAllPoints()
                background:SetColorTexture(0.25, 0.18, 0, 0.7)
                listCard.actions = {}
            end
            local missing = Shopping.missing(materials, ns.Game.itemCount)
            local text = missing > 0 and L.HOME_LIST_MISSING:format(missing) or L.HOME_LIST_READY
            local height = setActions(listCard, { { icon = LIST_ICON, text = text, run = function()
                app:showList(true)
            end } }, 4, scale, gridWidth) + 8
            place(listCard, gridLeft, top, gridWidth, height)
            top = top + height + GAP
        elseif listCard then
            listCard:Hide()
        end

        for first = 1, count, columns do
            local last = math.min(first + columns - 1, count)
            local heights, tallest = {}, 0
            for index = first, last do
                local profession = professions[index]
                local card = cards[index]
                if not card then
                    card = createCard()
                    cards[index] = card
                end
                card.row:SetHeight((CARD_HEIGHT - 2) * scale)
                card.row.icon:SetSize(32 * scale, 32 * scale)
                card.row.bar:SetHeight(14 * scale)
                card.row.icon:SetTexture(profession.icon)
                card.row.name:SetText(profession.name)
                card.row.bar:SetMinMaxValues(0, math.max(profession.maxRank, 1))
                card.row.bar:SetValue(profession.rank)
                local bonus = profession.bonus > 0 and (" (+" .. profession.bonus .. ")") or ""
                card.row.value:SetText(profession.rank .. bonus .. " / " .. profession.maxRank)
                card.skill = profession.skillLine
                local height = CARD_HEIGHT * scale
                height = height + setShortcuts(card, height, scale, cardWidth)
                heights[index] = height
                    + setActions(card, actionLines(app, catalog, profession), height, scale, cardWidth) + 4
                tallest = math.max(tallest, heights[index])
            end
            -- A shorter last row is centred under the others.
            local rowWidth = (last - first + 1) * (cardWidth + GAP) - GAP
            local left = math.floor((available - rowWidth) / 2)
            for index = first, last do
                place(cards[index], left + (index - first) * (cardWidth + GAP), top, cardWidth, tallest)
            end
            top = top + tallest + GAP
        end
        for index = count + 1, #cards do
            cards[index]:Hide()
        end
        content:SetHeight(math.max(top - GAP, 1))
        fit()
    end
    -- A new size moves the cards to other columns and changes how lines wrap.
    page:SetScript("OnSizeChanged", function()
        page.update()
    end)
    return page
end
