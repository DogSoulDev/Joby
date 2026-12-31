local _, ns = ...

local L, Widgets, Catalog, Shopping = ns.L, ns.Widgets, ns.Catalog, ns.Shopping

-- Start page: one card per profession with what can be done now, beside the cover picture.
local HomePage = {}
ns.HomePage = HomePage

local GATHERING = { [182] = true, [186] = true, [356] = true, [393] = true }
local CARD_HEIGHT, ACTION_HEIGHT, GAP = 42, 20, 8
local ICONS = {
    rank = "Interface\\GossipFrame\\TrainerGossipIcon",
    learn = "Interface\\GossipFrame\\AvailableQuestIcon",
    read = "Interface\\GossipFrame\\GossipGossipIcon",
    gather = "Interface\\Minimap\\Tracking\\None",
    list = "Interface\\Icons\\INV_Misc_Note_01",
}

-- What deserves the player's attention for one profession, each with the place it is solved.
function HomePage.actions(app, catalog, profession)
    local actions, skill = {}, profession.skillLine
    if not skill then
        return actions
    end
    local function add(icon, text, run)
        actions[#actions + 1] = { icon = icon, text = text, run = run }
    end
    local step = ns.LearnPage.nextRank(catalog, profession)
    if step then
        add(ICONS.rank, L.HOME_RANK:format(ns.LearnPage.rankName(step)), function()
            app:showProfession(skill, "learn")
        end)
    end
    local recipes = catalog:recipesFor(skill)
    if #recipes > 0 then
        if not app.character.read[skill] then
            add(ICONS.read, L.HOME_READ, function()
                app:showProfession(skill, "recipes")
            end)
        else
            local count = 0
            for _, entry in ipairs(recipes) do
                if Catalog.learnable(entry, profession.rank, app.character.known) then
                    count = count + 1
                end
            end
            if count > 0 then
                add(ICONS.learn, L.HOME_LEARN:format(count), function()
                    app:showProfession(skill, "recipes", "learnable")
                end)
            end
        end
    end
    if GATHERING[skill] then
        add(ICONS.gather, L.HOME_GATHER, function()
            app:showGathering(skill)
        end)
    end
    return actions
end

-- Materials of the shopping list that the bags and the bank do not cover.
function HomePage.missing(app, catalog)
    local count = 0
    for _, material in ipairs(Shopping.materials(catalog, app.character.list)) do
        if ns.Game.itemCount(material.id) < material.need then
            count = count + 1
        end
    end
    return count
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
    button.label:SetWordWrap(false)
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

    -- The cards take the left side when there are professions; the picture fills what is left.
    local function fit()
        local width, height = page:GetWidth(), page:GetHeight()
        if not (width and height and width > 0 and height > 0) then
            return
        end
        local column = 0
        if count > 0 then
            column = math.floor(math.min(width * 0.52, 380 * Widgets.textScale()))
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
        for index, action in ipairs(actions) do
            local button = card.actions[index]
            if not button then
                button = createAction(card)
                card.actions[index] = button
            end
            local y = -top - (index - 1) * ACTION_HEIGHT * scale
            button:SetPoint("TOPLEFT", 4, y)
            button:SetPoint("TOPRIGHT", -4, y)
            button:SetHeight(ACTION_HEIGHT * scale)
            button.icon:SetSize(14 * scale, 14 * scale)
            button.icon:SetTexture(action.icon)
            button.label:SetText(action.text)
            button.run = action.run
            button:Show()
        end
        for index = #actions + 1, #card.actions do
            card.actions[index]:Hide()
        end
        return #actions * ACTION_HEIGHT * scale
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

        local missing = HomePage.missing(app, catalog)
        if count > 0 and next(app.character.list) then
            if not listCard then
                listCard = CreateFrame("Frame", nil, content)
                local background = listCard:CreateTexture(nil, "BACKGROUND")
                background:SetAllPoints()
                background:SetColorTexture(0.25, 0.18, 0, 0.7)
                listCard.actions = {}
            end
            local text = missing > 0 and L.HOME_LIST_MISSING:format(missing) or L.HOME_LIST_READY
            local height = setActions(listCard, { { icon = ICONS.list, text = text, run = function()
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
            height = height + setActions(card, HomePage.actions(app, catalog, profession), height, scale)
            top = place(card, top, height + 4)
        end
        for index = count + 1, #cards do
            cards[index]:Hide()
        end
        content:SetHeight(math.max(top, 1))
        fit()
    end
    page:SetScript("OnSizeChanged", fit)
    return page
end
