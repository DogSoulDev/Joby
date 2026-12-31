local _, ns = ...

local L, Widgets, Advisor, Shopping = ns.L, ns.Widgets, ns.Advisor, ns.Shopping

-- Start page: one card per profession with what can be done now, beside the cover picture.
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
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMLEFT", 8, 8)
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

    local function columnWidth()
        local width = page:GetWidth()
        if count == 0 or not (width and width > 0) then
            return 0
        end
        return math.floor(math.min(width * 0.52, 380 * Widgets.textScale()))
    end

    -- The cards take the left side when there are professions; the picture fills what is left.
    local function fit()
        local width, height = page:GetWidth(), page:GetHeight()
        if not (width and height and width > 0 and height > 0) then
            return
        end
        local column = columnWidth()
        if column > 0 then
            scroll:SetWidth(column - 30)
            content:SetWidth(column - 30)
        end
        scroll:SetShown(count > 0)
        local free = width - column
        local side = math.max(1, math.min(free, height) - 24)
        holder:SetSize(side, side)
        holder:ClearAllPoints()
        holder:SetPoint("CENTER", page, "CENTER", column / 2, 0)
        local margin = (free - side) / 2 - 10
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
            scroll.ScrollBar:SetShown(count > 0 and content:GetHeight() > height - 16)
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
        return card
    end

    -- Fills the action lines of a card and returns the height they need.
    local function setActions(card, actions, top, scale)
        local used = 0
        -- What the column leaves beside the icon, so long lines wrap and the card grows with them.
        local labelWidth = columnWidth() - 30 - 8 - 4 - 14 * scale - 6 - 4
        for index, action in ipairs(actions) do
            local button = card.actions[index]
            if not button then
                button = createAction(card)
                card.actions[index] = button
            end
            button.icon:SetSize(14 * scale, 14 * scale)
            button.icon:SetTexture(action.icon)
            if labelWidth > 0 then
                button.label:SetWidth(labelWidth)
            end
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

    local function place(card, top, height)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", 0, -top)
        card:SetPoint("TOPRIGHT", 0, -top)
        card:SetHeight(height)
        card:Show()
        return top + height + GAP
    end

    page.update = function(professions)
        professions = professions or app.professions
        count = #professions
        local scale = Widgets.textScale()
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
            end } }, 4, scale)
            top = place(listCard, top, height + 8)
        elseif listCard then
            listCard:Hide()
        end

        for index, profession in ipairs(professions) do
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
            local height = CARD_HEIGHT * scale
            height = height + setActions(card, actionLines(app, catalog, profession), height, scale)
            top = place(card, top, height + 4)
        end
        for index = count + 1, #cards do
            cards[index]:Hide()
        end
        content:SetHeight(math.max(top, 1))
        fit()
    end
    -- A new width changes how lines wrap, so the cards are laid out again.
    page:SetScript("OnSizeChanged", function()
        page.update()
    end)
    return page
end
