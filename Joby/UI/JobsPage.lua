local _, ns = ...

local L, Widgets, Format, Browser = ns.L, ns.Widgets, ns.Format, ns.Browser

-- What players in the chat are asking for and the character's professions can serve.
local JobsPage = {}
ns.JobsPage = JobsPage

local REFRESH = 15
local BUTTON = 80
local CONTACTS_WIDTH = 120
-- Width over height of the scene stored in Art\Tavern.tga.
local SCENE_ASPECT = 1536 / 1024
local CHIP_WIDTH, CHIP_HEIGHT, CHIP_ICON, GAP = 130, 36, 24, 6
local CARD_WIDTH = 520
local TERMS_WIDTH, ACCEPT_WIDTH, ACCEPT_HEIGHT = 680, 260, 40
-- The terms, in order; those marked are section titles.
local TERMS = {
    { "TITLE" }, { "INTRO" },
    { "WHAT", true }, { "LOCAL" },
    { "RULES", true }, { "EULA" }, { "MONEY" }, { "ADS" }, { "CONDUCT" }, { "BLIZZARD" },
    { "TRADE", true }, { "SAFETY" },
    { "LIABILITY", true }, { "WARRANTY" }, { "NO_LIABILITY" }, { "YOURS" },
    { "ACCEPTING", true }, { "DECLARE" },
}

local STATUS = {
    ready = { color = "ff20ff20", green = true },
    known = { color = "ff20ff20", green = true },
    unchecked = { color = "ff20ff20", green = true },
    unknown = { color = "ff9d9d9d" },
    lacking = { color = "ffff8040" },
    profession = { color = "ffffd100" },
}

function JobsPage.status(app, catalog, request)
    local key = ns.Requests.status(request, catalog, app.character.known, ns.Game.itemCount)
    local style = STATUS[key]
    local label = key == "ready" and (request.recipeId and L.JOBS_READY_RECIPE or L.JOBS_READY_ITEM)
        or L["JOBS_" .. key:upper()]
    return key, Format.color(style.color, label), style.green
end

function JobsPage.subject(catalog, request)
    if request.recipeId then
        return Format.recipeName(catalog, catalog:recipe(request.recipeId))
    elseif request.itemId then
        return Format.quality(catalog:item(request.itemId))
    end
    return L["SKILL_" .. request.skill]
end

-- A list over the scene: see-through, with a gold line on top instead of the game's inset.
local function panel(page)
    local list = ns.List.new(page)
    list.inset:Hide()
    list.frame:SetFrameLevel(page:GetFrameLevel() + 1)
    local back = list.frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.78)
    local line = list.frame:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(1, 0.82, 0, 0.7)
    return list
end

local function createChip(page, onClick)
    local chip = CreateFrame("Button", nil, page)
    chip:SetFrameLevel(page:GetFrameLevel() + 2)
    chip.back = chip:CreateTexture(nil, "BACKGROUND")
    chip.back:SetAllPoints()
    chip:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    chip.icon = chip:CreateTexture(nil, "ARTWORK")
    chip.icon:SetPoint("LEFT", 6, 0)
    chip.name = Widgets.text(chip, "GameFontNormalSmall")
    chip.count = Widgets.text(chip, "GameFontHighlightSmall")
    for _, label in ipairs({ chip.name, chip.count }) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
    end
    chip:SetScript("OnClick", function(self)
        ns.Game.playSound("IG_CHARACTER_INFO_TAB")
        onClick(self.skill)
    end)
    Widgets.tooltip(chip, function()
        return L["SKILL_" .. chip.skill]
    end, L.JOBS_FILTER)
    return chip
end

function JobsPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local scene = page:CreateTexture(nil, "BACKGROUND")
    scene:SetPoint("TOPLEFT", 3, -3)
    scene:SetPoint("BOTTOMRIGHT", -3, 3)
    scene:SetTexture(Widgets.TAVERN)

    local header = page:CreateTexture(nil, "BORDER")
    header:SetPoint("TOPLEFT", 3, -3)
    header:SetPoint("TOPRIGHT", -3, -3)
    header:SetColorTexture(0, 0, 0, 0.72)

    local help = Widgets.text(page, "GameFontHighlightSmall")
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)

    local list, detail = panel(page), panel(page)
    -- The notice and the waiting state: a card low enough to leave the scene in sight.
    local card = panel(page)
    -- Nothing on it can be pressed, so its rows do not light up under the mouse.
    card.still = true
    -- Outside the card, so it is in sight however far the terms have been scrolled.
    local accept = Widgets.button(page, L.ACCEPT, ACCEPT_WIDTH, function()
        ns.Game.playSound("IG_MAINMENU_OPTION_CHECKBOX_ON")
        app:acceptJobsTerms()
    end, ACCEPT_HEIGHT, "GameFontNormalLarge")
    accept:SetFrameLevel(page:GetFrameLevel() + 3)

    local book = ns.ContactBook.create(page, app)
    local sheet = ns.OrderSheet.create(page, app, catalog)
    local selected
    local contacts = Widgets.button(page, L.CONTACTS_OPEN, CONTACTS_WIDTH, function()
        sheet:Hide()
        book.open(selected)
    end)
    contacts:SetFrameLevel(page:GetFrameLevel() + 3)
    -- Under the request: one press marks its sender, another takes the mark away.
    local marks = {}
    for index, mark in ipairs({ ns.Contacts.GOOD, ns.Contacts.BAD }) do
        marks[index] = ns.ContactBook.button(page, mark, 100, function()
            app:toggleContact(selected, mark)
        end)
        marks[index]:SetFrameLevel(page:GetFrameLevel() + 3)
    end

    local chips = {}
    local shownDetail, filter, cardAccepted, render

    local function status(request)
        return JobsPage.status(app, catalog, request)
    end

    local function subject(request)
        return JobsPage.subject(catalog, request)
    end

    local function icon(request)
        local recipe = request.recipeId and catalog:recipe(request.recipeId)
        local itemId = request.itemId or recipe and recipe.m
        if itemId then
            return ns.Game.itemIcon(itemId)
        end
        for _, profession in ipairs(app.professions) do
            if profession.skillLine == request.skill then
                return profession.icon
            end
        end
        return Browser.LIST_ICON
    end

    local function age(request)
        local minutes = math.floor((ns.Game.now() - request.time) / 60)
        return minutes < 1 and L.JOBS_NOW or L.JOBS_AGO:format(minutes)
    end

    -- A quick answer, in the language the customer wrote in.
    local function replyText(request, key)
        local words = ns.Locales[ns.Orders.language(request.text, ns.language)]
        if request.itemId and key == "ready" then
            return words.JOBS_REPLY_MATERIAL:format(ns.Game.itemLink(request.itemId)
                or catalog:item(request.itemId).n)
        end
        return words.JOBS_REPLY_ASK:format(words["SKILL_" .. request.skill])
    end

    local function detailEntries(request)
        if not request then
            return {}
        end
        local key, label = status(request)
        local recipe = request.recipeId and catalog:recipe(request.recipeId)
        local entries = {}
        local function add(entry)
            entries[#entries + 1] = entry
        end
        add({
            text = subject(request),
            sub = ns.ContactBook.who(app, request.sender) .. " · " .. age(request),
            icon = icon(request),
            item = request.itemId or recipe and recipe.m and catalog:item(recipe.m) and recipe.m or nil,
            title = true,
        })
        local _, note = app:contact(request.sender)
        if note and note ~= "" then
            add({ text = L.CONTACT_NOTE:format(note) })
        end
        add({ text = request.text })
        -- A recipe the character knows gets the full order sheet.
        local craft = recipe and (key == "ready" or key == "known" or key == "unchecked")
        add({
            text = label,
            sub = request.replied and L.JOBS_REPLIED or (craft and L.ORDER_HELP or L.JOBS_REPLY_HELP),
            button = { text = craft and L.ORDER_OPEN or L.JOBS_REPLY, width = BUTTON, onClick = function()
                if craft then
                    book:Hide()
                    sheet.open(request)
                else
                    app:replyRequest(request, replyText(request, key))
                end
            end },
        })
        add({
            text = L.JOBS_DISMISS_HELP,
            button = { text = L.JOBS_DISMISS, width = BUTTON, onClick = function()
                app:dismissRequest(request.sender)
            end },
        })

        if recipe then
            local calculator = Browser.pricing(app, catalog)
            local reagents = Browser.reagentRows(app, catalog, recipe, calculator)
            if #reagents > 0 then
                local cost = calculator:reagentCost(request.recipeId)
                add({ text = L.MATERIALS, header = true, right = cost and Format.money(cost) or L.PRICE_UNKNOWN })
                for _, row in ipairs(reagents) do
                    add(row)
                end
            end
        end
        return entries
    end

    local function terms()
        local entries = {}
        for index, part in ipairs(TERMS) do
            entries[index] = {
                text = L["JOBS_TERMS_" .. part[1]],
                title = index == 1,
                header = part[2],
            }
        end
        return entries
    end

    -- A page not yet laid out reports no size, and gets the default one.
    local function pageSize()
        local width, height = page:GetWidth(), page:GetHeight()
        if not (width and height and width > 0 and height > 0) then
            width, height = 760, 460
        end
        return width, height
    end

    -- One chip for each profession, in as many rows as the width asks for. Returns their height.
    local function setChips(counts, width)
        local scale = Widgets.textScale()
        local professions = app.settings.jobsTerms and app.professions or {}
        local room = width - 2 * GAP
        local perRow = math.max(1, math.min(#professions,
            math.floor((room + GAP) / (CHIP_WIDTH * scale + GAP))))
        local chipWidth = (room - (perRow - 1) * GAP) / perRow
        local textWidth = chipWidth - CHIP_ICON * scale - 18

        local height = CHIP_HEIGHT * scale
        for index, profession in ipairs(professions) do
            local chip = chips[index]
            if not chip then
                chip = createChip(page, function(skill)
                    filter = filter ~= skill and skill or nil
                    render()
                end)
                chips[index] = chip
            end
            local count = counts[profession.skillLine]
            chip.skill = profession.skillLine
            chip.icon:SetSize(CHIP_ICON * scale, CHIP_ICON * scale)
            chip.icon:SetTexture(profession.icon)
            chip.name:SetWidth(textWidth)
            chip.name:SetText(L["SKILL_" .. chip.skill])
            chip.count:SetWidth(textWidth)
            if not count then
                chip.count:SetText(Format.color("ff9d9d9d", L.JOBS_LISTENING))
            elseif count.green > 0 then
                chip.count:SetText(Format.color("ff20ff20", L.JOBS_COUNT_GREEN:format(count.all, count.green)))
            else
                chip.count:SetText(L.JOBS_COUNT:format(count.all))
            end
            if filter == chip.skill then
                chip.back:SetColorTexture(0.35, 0.27, 0.02, 0.95)
            else
                chip.back:SetColorTexture(0.04, 0.07, 0.18, 0.9)
            end
            height = math.max(height, (chip.name:GetStringHeight() or 0)
                + (chip.count:GetStringHeight() or 0) + 8)
        end

        for index, chip in ipairs(chips) do
            chip:SetShown(index <= #professions)
            if index <= #professions then
                local column = (index - 1) % perRow
                local row = math.floor((index - 1) / perRow)
                chip:SetSize(chipWidth, height)
                chip:ClearAllPoints()
                chip:SetPoint("TOPLEFT", GAP + column * (chipWidth + GAP), -GAP - row * (height + GAP))
                chip.name:ClearAllPoints()
                chip.name:SetPoint("BOTTOMLEFT", chip, "LEFT", CHIP_ICON * scale + 12, 0)
                chip.count:ClearAllPoints()
                chip.count:SetPoint("TOPLEFT", chip, "LEFT", CHIP_ICON * scale + 12, -1)
            end
        end
        return #professions > 0 and math.ceil(#professions / perRow) * (height + GAP) or 0
    end

    -- Places everything under the header and returns how far down it ends.
    local function layout(counts)
        local width, height = pageSize()
        scene:SetTexCoord(ns.Layout.fill(width - 6, height - 6, SCENE_ASPECT))
        local chipsHeight = setChips(counts, width)
        local accepted = app.settings.jobsTerms
        help:SetShown(accepted)
        header:SetShown(accepted)
        contacts:SetShown(accepted)
        local top = GAP
        if accepted then
            local scale = Widgets.textScale()
            contacts:ClearAllPoints()
            contacts:SetPoint("TOPRIGHT", -GAP, -chipsHeight - GAP)
            help:SetText(L.JOBS_HELP)
            help:SetWidth(width - 24 - CONTACTS_WIDTH * scale - GAP)
            help:ClearAllPoints()
            help:SetPoint("TOPLEFT", 12, -chipsHeight - GAP)
            top = chipsHeight + GAP + math.max(24 * scale, help:GetStringHeight() or 0) + GAP
            header:SetHeight(top - 3)
            top = top + GAP
        end

        list.frame:ClearAllPoints()
        list.frame:SetPoint("TOPLEFT", GAP, -top)
        list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -GAP / 2, GAP)
        detail.frame:ClearAllPoints()
        detail.frame:SetPoint("TOPLEFT", page, "TOP", GAP / 2, -top)
        local markHeight = 24 * Widgets.textScale()
        detail.frame:SetPoint("BOTTOMRIGHT", -GAP, 2 * GAP + markHeight)
        local markWidth = (width / 2 - GAP / 2 - 2 * GAP) / 2
        for index, button in ipairs(marks) do
            button:SetSize(markWidth, markHeight)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMRIGHT", -GAP - (#marks - index) * (markWidth + GAP), GAP)
        end
        return top
    end

    local function setCard(entries, top, accepted)
        local width, height = pageSize()
        local scale = Widgets.textScale()
        -- Until they are accepted, the button sits under the card.
        local bottom = accepted and 2 * GAP or ACCEPT_HEIGHT * scale + 3 * GAP
        accept:ClearAllPoints()
        accept:SetPoint("BOTTOM", 0, 2 * GAP)
        card.frame:ClearAllPoints()
        card.frame:SetPoint("BOTTOM", 0, bottom)
        card.frame:SetWidth(math.min((accepted and CARD_WIDTH or TERMS_WIDTH) * scale, width - 4 * GAP))
        local wanted = 0
        for _, entry in ipairs(entries) do
            wanted = wanted + card:rowHeight(entry)
        end
        card.frame:SetHeight(math.min(wanted, height - top - bottom - GAP))
        -- Redrawing must not send the reader back to the top.
        card:set(entries, "", cardAccepted == accepted)
        cardAccepted = accepted
    end

    local function waiting()
        if #app.professions == 0 then
            return { { text = L.PROFESSIONS_EMPTY } }
        end
        return { { text = L.JOBS_LISTENING_TITLE, sub = L.JOBS_EMPTY, icon = Browser.LIST_ICON, title = true } }
    end

    function render()
        local accepted = app.settings.jobsTerms
        local requests = accepted and app.requests:list(ns.Game.now()) or {}

        local rows, bySender, counts = {}, {}, {}
        local known = false
        for _, profession in ipairs(app.professions) do
            known = known or profession.skillLine == filter
        end
        filter = known and filter or nil
        local requestedSender = app:takeJobRequest()
        if requestedSender then
            filter = nil
        end
        for _, request in ipairs(requests) do
            local _, label, green = status(request)
            local count = counts[request.skill] or { all = 0, green = 0 }
            counts[request.skill] = count
            count.all = count.all + 1
            count.green = count.green + (green and 1 or 0)
            if not filter or request.skill == filter then
                bySender[request.sender] = request
                rows[#rows + 1] = { request = request, label = label, green = green, order = #rows }
            end
        end

        local top = layout(counts)
        local busy = #requests > 0
        list.frame:SetShown(busy)
        detail.frame:SetShown(busy)
        for _, button in ipairs(marks) do
            button:SetShown(false)
        end
        card.frame:SetShown(not busy)
        accept:SetShown(not accepted)
        if not busy then
            setCard(accepted and waiting() or terms(), top, accepted)
            shownDetail = nil
            return
        end
        -- What can be done goes first; otherwise the newest.
        table.sort(rows, function(a, b)
            if a.green ~= b.green then
                return a.green == true
            end
            return a.order < b.order
        end)
        if requestedSender then
            selected = bySender[requestedSender] and requestedSender or selected
        end
        if not bySender[selected] then
            selected = rows[1] and rows[1].request.sender
        end

        local entries = {}
        for _, row in ipairs(rows) do
            local request = row.request
            entries[#entries + 1] = {
                text = ns.ContactBook.who(app, request.sender),
                sub = request.text,
                note = row.label .. (request.replied and (" · " .. L.JOBS_REPLIED) or ""),
                right = age(request),
                icon = icon(request),
                highlight = row.green,
                highlightSelected = true,
                selected = request.sender == selected,
                onClick = function()
                    selected = request.sender
                    render()
                end,
            }
        end
        local empty = filter and L.JOBS_NOTHING_FOR:format(L["SKILL_" .. filter]) or L.JOBS_EMPTY
        list:set(entries, empty, true)
        detail:set(detailEntries(bySender[selected]), "", selected == shownDetail)
        shownDetail = selected
        local current = bySender[selected] and app:contact(selected)
        for index, mark in ipairs({ ns.Contacts.GOOD, ns.Contacts.BAD }) do
            local key = mark == ns.Contacts.GOOD and "CONTACT_GOOD" or "CONTACT_BAD"
            marks[index].label:SetText(current == mark and L.CONTACT_UNMARK:format(L[key]) or L[key])
            marks[index]:SetShown(bySender[selected] ~= nil)
        end
    end

    -- Ages and expired requests change even when nobody writes.
    local waited = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited >= REFRESH then
            waited = 0
            render()
        end
    end)

    page:SetScript("OnSizeChanged", function()
        render()
    end)
    page:SetScript("OnHide", function()
        book:Hide()
        sheet:Hide()
    end)
    Widgets.responsive(function()
        render()
    end)

    page.update = render
    return page
end
