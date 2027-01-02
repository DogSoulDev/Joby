local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

local Pages = {}
ns.Pages = Pages

local ROW_HEIGHT = 40
-- Width over height of the scene stored in Art\Keep.tga.
local KEEP_ASPECT = 2 / 3

local function createRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_HEIGHT)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(32, 32)
    row.icon:SetPoint("LEFT")

    row.name = Widgets.text(row, "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)

    row.bar = CreateFrame("StatusBar", nil, row)
    -- Same art and colour as the skill bars of the game's character window.
    row.bar:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
    row.bar:SetStatusBarColor(0.25, 0.25, 0.75)
    row.bar:SetHeight(14)
    row.bar:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
    row.bar:SetPoint("BOTTOMRIGHT", -4, 5)

    local background = row.bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.6)

    local function border(left, right)
        local texture = row.bar:CreateTexture(nil, "OVERLAY")
        texture:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder")
        texture:SetTexCoord(left, right, 0.193548, 0.774193)
        texture:SetSize(9, 18)
        return texture
    end
    local first = border(0.007843, 0.043137)
    first:SetPoint("LEFT", -2, 0)
    local last = border(0.043137, 0.007843)
    last:SetPoint("RIGHT", 3, 0)
    local middle = border(0.113726, 0.14902)
    middle:SetPoint("TOPLEFT", first, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT")

    row.value = Widgets.text(row.bar, "GameFontHighlightSmall")
    row.value:SetPoint("CENTER")
    return row
end

local function createQuestRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", 0, -3)
    row.name = Widgets.text(row, "GameFontNormal")
    row.sub = Widgets.text(row, "GameFontHighlightSmall")
    for _, label in ipairs({ row.name, row.sub }) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
    end
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.quest.name, 1, 0.82, 0)
        GameTooltip:AddLine(L.CLICK_FOR_MAP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self)
        self.quest.onClick()
    end)
    return row
end

-- List of the player's professions and their pending quests; returns a function that redraws it.
local function createProfessionList(parent, top)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, top)
    scroll:SetPoint("BOTTOMRIGHT", -28, 10)
    local container = CreateFrame("Frame", nil, scroll)
    container:SetSize(1, 1)
    scroll:SetScrollChild(container)

    local header = Widgets.text(container, "GameFontNormalLarge", L.PROFESSIONS_TITLE)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetJustifyH("LEFT")

    local empty = Widgets.text(container, "GameFontHighlight", L.PROFESSIONS_EMPTY)
    empty:SetJustifyH("LEFT")

    local rows, count = {}, 0
    local questTitle = Widgets.text(container, "GameFontNormalLarge", L.QUESTS_PENDING)
    questTitle:SetJustifyH("LEFT")
    local questRows, quests = {}, {}

    -- Quests follow the professions; their names wrap, so each row is as tall as its words.
    local function layoutQuests(y, width, scale)
        questTitle:SetShown(#quests > 0)
        if #quests > 0 then
            y = y + 10
            questTitle:ClearAllPoints()
            questTitle:SetPoint("TOPLEFT", 0, -y)
            questTitle:SetWidth(width)
            y = y + (questTitle:GetStringHeight() or 16) + 6
        end
        local side = 16 * scale
        for index, quest in ipairs(quests) do
            local row = questRows[index]
            if not row then
                row = createQuestRow(container)
                questRows[index] = row
            end
            row.quest = quest
            row.icon:SetSize(side, side)
            row.icon:SetTexture(quest.icon)
            row.name:ClearAllPoints()
            row.name:SetPoint("TOPLEFT", side + 8, -2)
            row.name:SetWidth(width - side - 8)
            row.name:SetText(quest.name)
            row.sub:ClearAllPoints()
            row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
            row.sub:SetWidth(width - side - 8)
            row.sub:SetText(quest.sub)
            local height = math.max(side, (row.name:GetStringHeight() or 12) + 2
                + (row.sub:GetStringHeight() or 10)) + 6
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetSize(width, height)
            row:Show()
            y = y + height
        end
        for index = #quests + 1, #questRows do
            questRows[index]:Hide()
        end
        return y
    end

    local function fit()
        local width, height = scroll:GetWidth() or 0, scroll:GetHeight() or 0
        if width <= 0 or height <= 0 then
            return
        end
        container:SetWidth(width)
        local scale = Widgets.textScale()
        local contentHeight = count > 0 and (28 + count * (ROW_HEIGHT + 4)) * scale
            or 28 * scale + (empty:GetStringHeight() or 0) + 8
        contentHeight = layoutQuests(contentHeight, width, scale)
        container:SetHeight(math.max(1, contentHeight))
        if scroll.ScrollBar then
            scroll.ScrollBar:SetShown(contentHeight > height)
        end
    end
    scroll:SetScript("OnSizeChanged", fit)
    local function arrange(row, index, scale)
        local y = -(28 + (index - 1) * (ROW_HEIGHT + 4)) * scale
        row:SetPoint("TOPLEFT", 0, y)
        row:SetPoint("TOPRIGHT", 0, y)
        row:SetHeight(ROW_HEIGHT * scale)
        row.icon:SetSize(32 * scale, 32 * scale)
        row.bar:SetHeight(14 * scale)
    end
    Widgets.responsive(function(scale)
        empty:SetPoint("TOPLEFT", 0, -28 * scale)
        empty:SetPoint("TOPRIGHT", 0, -28 * scale)
        for index, row in ipairs(rows) do
            arrange(row, index, scale)
        end
        fit()
    end)
    return function(professions, pending)
        count, quests = #professions, pending or {}
        empty:SetShown(#professions == 0)
        for index, profession in ipairs(professions) do
            local row = rows[index]
            if not row then
                row = createRow(container)
                arrange(row, index, Widgets.textScale())
                rows[index] = row
            end
            row.icon:SetTexture(profession.icon)
            row.name:SetText(profession.name)
            row.bar:SetMinMaxValues(0, math.max(profession.maxRank, 1))
            row.bar:SetValue(profession.rank)
            local bonus = profession.bonus > 0 and (" (+" .. profession.bonus .. ")") or ""
            row.value:SetText(profession.rank .. bonus .. " / " .. profession.maxRank)
            row:Show()
        end
        for index = #professions + 1, #rows do
            rows[index]:Hide()
        end
        fit()
    end
end

-- Scrollable page, so nothing is cut off on small windows.
local function createScrollPage(parent, contentHeight, onWidth)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local scroll = CreateFrame("ScrollFrame", nil, page, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -6)
    scroll:SetPoint("BOTTOMRIGHT", -22, 6)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, contentHeight)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, width, height)
        content:SetWidth(width)
        if onWidth then
            onWidth(width)
        end
        if scroll.ScrollBar then
            scroll.ScrollBar:SetShown(content:GetHeight() > height)
        end
    end)
    return page, content, scroll
end

local function stoneBackground(page)
    local stone = page:CreateTexture(nil, "BACKGROUND")
    stone:SetPoint("TOPLEFT", 3, -3)
    stone:SetPoint("BOTTOMRIGHT", -3, 3)
    stone:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    stone:SetHorizTile(true)
    stone:SetVertTile(true)
    stone:SetVertexColor(0.85, 0.7, 0.55)
end

-- The action bar's end caps, facing each other from the bottom corners.
local function gryphonPair(page)
    local pair = {}
    for index, corner in ipairs({ "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local gryphon = page:CreateTexture(nil, "ARTWORK")
        gryphon:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Human")
        gryphon:SetPoint(corner, index == 1 and 4 or -4, 4)
        if index == 2 then
            gryphon:SetTexCoord(1, 0, 0, 1)
        end
        pair[index] = gryphon
    end
    return pair
end

local DEVELOPER_URL = "https://dogsouldev.github.io/Web/"

local function createThanks(parent, app)
    local wrapped = {}
    local stack = {}
    local body, gryphons, content, scroll

    -- The card is only as tall as its contents, so there is no empty black to scroll through.
    local function layout()
        local width = scroll:GetWidth()
        local bodyWidth = math.max(240, math.min(440, width - 16))
        body:SetWidth(bodyWidth)
        for _, label in ipairs(wrapped) do
            label:SetWidth(bodyWidth - 40)
        end
        local art = math.floor(math.min((width - bodyWidth) / 2, 160))
        for _, gryphon in ipairs(gryphons) do
            gryphon:SetShown(art >= 64)
            gryphon:SetSize(math.max(art, 1), math.max(art, 1))
        end

        local cardHeight = 20 + 20 -- top and bottom padding
        for _, item in ipairs(stack) do
            local region = item.region
            cardHeight = cardHeight + item.gap
                + (region.GetStringHeight and region:GetStringHeight() or region:GetHeight())
        end
        body:SetHeight(cardHeight)
        local height = scroll:GetHeight()
        content:SetHeight(math.max(cardHeight + 16, height))
        if scroll.ScrollBar then
            scroll.ScrollBar:SetShown(cardHeight + 16 > height)
        end
    end

    local page
    page, content, scroll = createScrollPage(parent, 1, function()
        layout()
    end)
    stoneBackground(page)
    gryphons = gryphonPair(page)

    body = CreateFrame("Frame", nil, content)
    body:SetSize(440, 1)
    body:SetPoint("CENTER")
    local border = CreateFrame("Frame", nil, body, "DialogBorderDarkTemplate")
    border:SetAllPoints()

    local icon = body:CreateTexture(nil, "ARTWORK")
    icon:SetSize(56, 56)
    icon:SetPoint("TOP", 0, -20)
    icon:SetTexture(Widgets.ICON)
    stack[1] = { region = icon, gap = 0 }

    local previous = icon
    local function place(region, gap)
        region:SetPoint("TOP", previous, "BOTTOM", 0, -gap)
        previous = region
        stack[#stack + 1] = { region = region, gap = gap }
        return region
    end
    local function add(font, text, gap)
        return place(Widgets.text(body, font, text), gap)
    end

    add("GameFontNormalHuge", L.ADDON_NAME, 8)
    add("GameFontNormal", L.THANKS_CREATOR, 14)
    add("GameFontHighlightLarge", ns.CREATOR, 4)
    add("GameFontNormal", L.THANKS_GUILD, 14)
    local guild = add("GameFontHighlightLarge", ns.GUILD, 18)
    local standard = body:CreateTexture(nil, "ARTWORK")
    standard:SetSize(56, 56)
    standard:SetPoint("RIGHT", guild, "LEFT", -8, 0)
    standard:SetTexture(Widgets.STANDARD)
    add("GameFontNormal", L.THANKS_FACTION, 24)
    add("GameFontHighlightLarge", L.ALLIANCE, 4)

    local emblem = body:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(56, 56)
    emblem:SetTexture("Interface\\Timer\\Alliance-Logo")
    place(emblem, 2)

    local message = add("GameFontNormalLarge", L.THANKS_MESSAGE, 6)
    wrapped[#wrapped + 1] = message

    local confirm, status
    local button = Widgets.button(body, L.REFRESH, 130, function()
        if ns.Game.inCombat() then
            status:SetText(L.REPAIR_COMBAT)
            return
        end
        status:SetText(L.REFRESH_HINT)
        confirm = confirm or Widgets.reloadConfirm(L.REPAIR_CONFIRM, function()
            app:repair()
        end)
        confirm:Show()
    end)
    place(button, 14)

    status = add("GameFontHighlightSmall", L.REFRESH_HINT, 8)
    wrapped[#wrapped + 1] = status

    local ask, link
    local developer = Widgets.button(body, L.DEVELOPER, 96, function()
        link = link or Widgets.link(page, L.DEVELOPER, DEVELOPER_URL)
        ask = ask or Widgets.confirm(page, L.DEVELOPER_CONFIRM, function()
            link:Show()
        end, L.YES, L.NO)
        link:Hide()
        ask:Show()
    end, 18, "GameFontNormalSmall")
    developer:SetPoint("TOPLEFT", 14, -14)

    local function dismiss()
        if ask then
            ask:Hide()
            link:Hide()
        end
        if confirm and confirm:IsShown() and not ns.Game.inCombat() then
            confirm:Hide()
        end
    end
    page:SetScript("OnHide", dismiss)
    page.update = function()
        dismiss()
        layout()
    end
    return page
end

local function createCompact(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local professions = CreateFrame("Frame", nil, page)
    professions:SetAllPoints()
    local updateProfessions = createProfessionList(professions, -46)

    local jobs = CreateFrame("Frame", nil, page)
    jobs:SetAllPoints()
    local heading = Widgets.text(jobs, "GameFontNormalLarge", L.TAB_JOBS)
    heading:SetPoint("TOPLEFT", 20, -46)
    local scene = jobs:CreateTexture(nil, "BACKGROUND")
    scene:SetTexture(Widgets.KEEP)
    local list = ns.JobsPage.panel(jobs)
    local notice = Widgets.notice(jobs)
    local listTop
    Widgets.responsive(function(scale)
        listTop = 46 + 26 * scale
        scene:SetPoint("TOPLEFT", 3, -listTop)
        scene:SetPoint("BOTTOMRIGHT", -3, 3)
    end)

    local function pageSize()
        local width, height = page:GetWidth(), page:GetHeight()
        if not (width and height and width > 0 and height > 0) then
            width, height = 260, 400
        end
        return width, height
    end

    local function fitScene()
        local width, height = pageSize()
        local left, right, top, bottom = ns.Layout.fill(width - 6, height - listTop - 3, KEEP_ASPECT)
        -- Lanterns at the top and guards at the bottom: both ends are trimmed alike.
        local shown = bottom - top
        scene:SetTexCoord(left, right, (1 - shown) / 2, (1 + shown) / 2)
        return width, height
    end

    -- The panel is only as tall as its rows, so that the picture shows in the rest.
    local function showJobList(entries)
        local width, height = fitScene()
        notice:Hide()
        list.frame:Show()
        list.frame:SetWidth(width - 28)
        local wanted = 0
        for _, entry in ipairs(entries) do
            wanted = wanted + list:rowHeight(entry)
        end
        list.frame:SetHeight(math.max(1, math.min(wanted, height - listTop - 12)))
        list.frame:ClearAllPoints()
        list.frame:SetPoint("TOPLEFT", 14, -listTop)
        list:set(entries, "", true)
    end

    local function showWaiting()
        local width = fitScene()
        list.frame:Hide()
        notice:ClearAllPoints()
        notice:SetPoint("TOPLEFT", 14, -listTop)
        notice:fit(width - 28, L.JOBS_LISTENING_TITLE, L.JOBS_EMPTY, true)
        notice:Show()
    end

    local prices = CreateFrame("Frame", nil, page)
    prices:SetAllPoints()
    local priceList, priceStatus, picker
    local priceChanged = true
    local function updatePrices()
        if not priceList then
            return
        end
        local entries, count = picker.rows(function(entry)
            local id = entry.id
            entry.onClick = function() app:openPrice(id) end
        end)
        priceStatus:SetText(ns.Browser.priceStatus(app) .. " · " .. L.PRICES_COUNT:format(count))
        priceList:set(entries, L.NOTHING_FOUND, not priceChanged)
        priceChanged = false
    end
    picker = ns.PricesPage.picker(prices, app, catalog, function()
        priceChanged = true
        updatePrices()
    end)
    local scan = ns.PricesPage.updateButton(prices, app, catalog, 160)
    scan:SetPoint("BOTTOM", 0, 10)
    priceStatus = Widgets.text(prices, "GameFontDisableSmall")
    priceStatus:SetJustifyH("LEFT")
    priceList = ns.List.new(prices)
    -- The two dropdowns share a row only when their labels fit side by side.
    local function layoutPrices()
        local scale = Widgets.textScale()
        local top = -8 - 32 * scale
        local stacked = (page:GetWidth() or 0) < 360 * scale
        picker.filter:ClearAllPoints()
        picker.kind:ClearAllPoints()
        picker.filter:SetPoint("TOPLEFT", 12, top)
        if stacked then
            picker.filter:SetPoint("TOPRIGHT", -12, top)
            top = top - 29 * scale
            picker.kind:SetPoint("TOPLEFT", 12, top)
        else
            -- The left dropdown gets the longer labels, so it takes a little more than half.
            picker.filter:SetPoint("TOPRIGHT", prices, "TOP", 7, top)
            picker.kind:SetPoint("TOPLEFT", prices, "TOP", 13, top)
        end
        picker.kind:SetPoint("TOPRIGHT", -12, top)
        picker.search:SetPoint("TOPLEFT", 20, top - 31 * scale)
        picker.search:SetPoint("TOPRIGHT", -14, top - 31 * scale)
        priceStatus:SetPoint("TOPLEFT", 16, top - 56 * scale)
        priceStatus:SetPoint("TOPRIGHT", -14, top - 56 * scale)
        -- The status wraps in a narrow window, so the list starts wherever it ends.
        priceList.frame:SetPoint("TOPLEFT", priceStatus, "BOTTOMLEFT", -2, -4)
        priceList.frame:SetPoint("BOTTOMRIGHT", -14, 14 + 24 * scale)
    end
    Widgets.responsive(layoutPrices)

    local buttons = {}
    for index, tab in ipairs({ "prices", "professions", "jobs" }) do
        local text = tab == "professions" and L.TAB_PROFESSIONS or tab == "jobs" and L.TAB_JOBS or L.TAB_PRICES
        local button = Widgets.button(page, text, 95, function()
            app:selectCompactTab(tab)
        end, 24, "GameFontNormalSmall")
        if index == 1 then
            button:SetPoint("TOPLEFT", 10, -8)
        else
            button:SetPoint("LEFT", buttons[index - 1], "RIGHT", 4, 0)
        end
        buttons[index] = button
    end
    local showPrices, showProfessions, showJobs = buttons[1], buttons[2], buttons[3]

    local function sizeButtons()
        local width = page:GetWidth()
        if width and width > 0 then
            width = math.max(1, math.min(125 * Widgets.textScale(), (width - 28) / 3))
            for _, button in ipairs(buttons) do
                button:SetWidth(width)
            end
        end
    end
    page:SetScript("OnSizeChanged", function()
        sizeButtons()
        layoutPrices()
        if app.settings.compactTab == "jobs" then
            page.update(app.professions)
        end
    end)
    Widgets.responsive(sizeButtons)

    local function requestRows(requests)
        local ranked, entries = {}, {}
        for index, request in ipairs(requests) do
            local _, label, green = ns.JobsPage.status(app, catalog, request)
            ranked[index] = { request = request, label = label, green = green, order = index }
        end
        table.sort(ranked, function(a, b)
            if a.green ~= b.green then
                return a.green == true
            end
            return a.order < b.order
        end)
        for _, row in ipairs(ranked) do
            local request = row.request
            local recipe = request.recipeId and catalog:recipe(request.recipeId)
            local itemId = request.itemId or recipe and recipe.m
            entries[#entries + 1] = {
                text = ns.JobsPage.subject(catalog, request),
                sub = ns.ContactBook.who(app, request.sender) .. " · " .. request.text,
                note = row.label,
                icon = itemId and ns.Game.itemIcon(itemId) or ns.Browser.LIST_ICON,
                highlight = row.green,
                onClick = function() app:openRequest(request.sender) end,
                button = recipe and { text = L.JOBS_COMPACT_RECIPE, width = 70, onClick = function()
                    app:openRequestedRecipe(request.skill, request.recipeId)
                end } or nil,
            }
        end
        return entries
    end

    -- The profession quests still to do, as lines for the small window.
    local function pendingQuests(professions)
        if ns.Game.isHorde() then
            return {}
        end
        local ranks, names = {}, {}
        for _, profession in ipairs(professions) do
            if profession.skillLine then
                ranks[profession.skillLine] = profession.rank
                names[profession.skillLine] = profession.name
            end
        end
        local lines = {}
        for index, found in ipairs(catalog:pendingQuests(ranks, ns.Game.playerLevel(), ns.Game.questDone,
            ns.Game.questActive)) do
            local quest, giver = found.quest, found.quest.g and found.quest.g[1]
            local location = giver and catalog:location(catalog:entity(giver))
            local where = found.active and ns.Format.color("ffffd100", L.QUEST_ACTIVE)
                or location and location.zone
            lines[index] = {
                name = quest.n,
                sub = names[quest.s] .. (where and " · " .. where or ""),
                icon = found.active and "Interface\\GossipFrame\\ActiveQuestIcon"
                    or "Interface\\GossipFrame\\AvailableQuestIcon",
                onClick = function()
                    app:openQuest(found.id, giver)
                end,
            }
        end
        return lines
    end

    function page.update(currentProfessions)
        sizeButtons()
        local shown = app.settings.compactTab
        local accepted = app.settings.jobsTerms
        local requests = accepted and app.requests:list(ns.Game.now()) or {}
        showProfessions:SetEnabled(shown ~= "professions")
        showJobs:SetEnabled(shown ~= "jobs")
        showPrices:SetEnabled(shown ~= "prices")
        showJobs:SetText(accepted and L.JOBS_COMPACT_COUNT:format(#requests) or L.TAB_JOBS)
        professions:SetShown(shown == "professions")
        jobs:SetShown(shown == "jobs")
        prices:SetShown(shown == "prices")
        scan:SetText(app.scan.running and L.CANCEL or L.UPDATE_PRICES)
        if shown == "professions" then
            updateProfessions(currentProfessions, pendingQuests(currentProfessions))
        elseif shown == "prices" then
            updatePrices()
        elseif not accepted then
            showJobList({ { text = L.JOBS_COMPACT_CONSENT, button = {
                text = L.JOBS_COMPACT_OPEN, width = 70, onClick = function() app:openRequest(nil) end,
            } } })
        elseif #requests == 0 then
            showWaiting()
        else
            showJobList(requestRows(requests))
        end
    end

    function page.reset()
        priceChanged = true
        picker.search:SetText("")
    end

    local waited = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited >= 15 then
            waited = 0
            page.update(app.professions)
        end
    end)
    return page
end

function Pages.create(parent, app)
    local catalog = ns.Catalog.new(ns.Data)
    return {
        compact = createCompact(parent, app, catalog),
        home = ns.HomePage.create(parent, app, catalog, createRow),
        professions = ns.ProfessionPage.create(parent, app, catalog),
        map = ns.MapPage.create(parent, app, catalog),
        dungeons = ns.DungeonPage.create(parent, app, catalog),
        camp = ns.CampPage.create(parent, app, catalog),
        jobs = ns.JobsPage.create(parent, app, catalog),
        prices = ns.PricesPage.create(parent, app, catalog),
        thanks = createThanks(parent, app),
    }
end
