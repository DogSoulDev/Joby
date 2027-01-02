local _, ns = ...

local L, Widgets, Format, Browser = ns.L, ns.Widgets, ns.Format, ns.Browser
-- What players in the chat are asking for and the character's professions can serve.
local JobsPage = {}
ns.JobsPage = JobsPage

local REFRESH = 15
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

local GREEN, ORANGE = { 0.12, 0.8, 0.2 }, { 1, 0.5, 0.15 }
local GOLD, GREY, BLUE = { 1, 0.78, 0 }, { 0.6, 0.6, 0.6 }, { 0.2, 0.55, 1 }
local STATUS = {
    ready = { color = "ff20ff20", green = true, rgb = GREEN, tag = "JOBS_TAG_READY" },
    known = { color = "ff20ff20", green = true, rgb = ORANGE, tag = "JOBS_TAG_MISSING" },
    unchecked = { color = "ff20ff20", green = true, rgb = GREEN, tag = "JOBS_TAG_READY" },
    unknown = { color = "ff9d9d9d", rgb = GREY, tag = "JOBS_TAG_UNKNOWN" },
    lacking = { color = "ffff8040", rgb = ORANGE, tag = "JOBS_TAG_LACKING" },
    profession = { color = "ffffd100", rgb = GOLD, tag = "JOBS_TAG_ASK" },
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
function JobsPage.panel(page)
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

    local list = JobsPage.panel(page)
    local detail = ns.RequestCard.new(page)
    -- The legal notice: a card low enough to leave the scene in sight.
    local card = JobsPage.panel(page)
    -- Nothing on it can be pressed, so its rows do not light up under the mouse.
    card.still = true
    local notice = Widgets.notice(page)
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

    local chips = {}
    local filter, render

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

    -- The usual first answers to a request, worded in the language the customer wrote in:
    -- { button label, whisper }.
    local function quickReplies(request, key)
        local words = ns.Locales[ns.Orders.language(request.text, ns.language)]
        local crafter = words["CRAFTER_" .. request.skill]
        local ask = { L.JOBS_QUICK_ASK, words.JOBS_REPLY_ASK:format(crafter) }
        local where = { L.JOBS_QUICK_WHERE, words.JOBS_REPLY_WHERE }
        if request.itemId then
            local item = ns.Game.itemLink(request.itemId) or catalog:item(request.itemId).n
            local first = key == "ready" and { L.JOBS_QUICK_HAVE, words.JOBS_REPLY_MATERIAL:format(item) } or ask
            return { first, { L.JOBS_QUICK_COUNT, words.JOBS_REPLY_COUNT:format(item) }, where }
        end
        if ns.Professions.GATHER_KIND[request.skill] or request.skill == ns.Professions.SKINNING then
            return { ask, where }
        end
        local mats = { L.JOBS_QUICK_MATS, words.JOBS_REPLY_MATS:format(crafter) }
        if request.recipeId and key ~= "unknown" then
            local recipe = { L.JOBS_QUICK_RECIPE,
                Browser.recipeText(catalog, request.recipeId, words.JOBS_REPLY_RECIPE) }
            return { mats, recipe, where }
        end
        return { mats, ask, where }
    end

    local function minutesLeft(request)
        return math.max(1, math.ceil((ns.Requests.TTL - (ns.Game.now() - request.time)) / 60))
    end

    -- What the card of one request says and does.
    local function detailOf(request)
        local key, label = status(request)
        local recipe = request.recipeId and catalog:recipe(request.recipeId)
        local mark, note = app:contact(request.sender)
        local function quick(text, reply, tip)
            return { text = text, tip = tip or reply, onClick = function()
                app:replyRequest(request, reply)
            end }
        end
        local replies = {}
        for index, reply in ipairs(quickReplies(request, key)) do
            replies[index] = quick(reply[1], reply[2])
        end
        -- A recipe the character knows gets the full order sheet.
        local craft = recipe and (key == "ready" or key == "known" or key == "unchecked")
        local primary
        if craft then
            primary = { text = L.ORDER_OPEN, tip = L.ORDER_HELP, onClick = function()
                book:Hide()
                sheet.open(request)
            end }
        else
            -- An empty whisper, for the player's own words.
            primary = quick(L.JOBS_REPLY, "", L.JOBS_REPLY_HELP)
        end

        local materials, total
        if recipe then
            local calculator = Browser.pricing(app, catalog)
            materials = Browser.reagentRows(app, catalog, recipe, calculator)
            local cost = calculator:reagentCost(request.recipeId)
            total = cost and Format.money(cost) or L.PRICE_UNKNOWN
        end

        return {
            key = request.sender,
            name = ns.ContactBook.who(app, request.sender),
            subject = subject(request),
            icon = icon(request),
            item = request.itemId or recipe and recipe.m and catalog:item(recipe.m) and recipe.m or nil,
            info = subject(request) .. " · " .. age(request) .. " · " .. L.JOBS_EXPIRES:format(minutesLeft(request)),
            mark = mark,
            note = note and note ~= "" and L.CONTACT_NOTE:format(note) or nil,
            message = request.text,
            status = label,
            color = STATUS[key].rgb,
            step = request.done and 3 or request.replied and 2 or 1,
            materials = materials,
            total = total,
            quick = replies,
            primary = primary,
            onMark = function(wanted)
                app:toggleContact(request.sender, wanted)
            end,
            onDone = function()
                app:completeRequest(request, not request.done)
            end,
            onDismiss = function()
                app:dismissRequest(request.sender)
            end,
        }
    end

    -- The card of a request in the list: where it stands and how long it has left.
    local function listEntry(request, key, green)
        local style = STATUS[key]
        local tag = L[key == "ready" and request.itemId and "JOBS_TAG_HAVE" or style.tag]
        local color = style.rgb
        if request.done then
            tag, color = L.JOBS_STEP_DONE, GREY
        elseif request.replied then
            tag, color = L.JOBS_STEP_REPLIED, BLUE
        end
        local left = math.max(0, 1 - (ns.Game.now() - request.time) / ns.Requests.TTL)
        return {
            text = ns.ContactBook.who(app, request.sender),
            sub = request.text,
            note = subject(request),
            right = age(request),
            icon = icon(request),
            iconSize = 32,
            accent = { style.rgb[1], style.rgb[2], style.rgb[3], 1 },
            badge = { text = tag, color = color },
            bar = left,
            barColor = left > 0.5 and GREEN or left > 0.2 and GOLD or ORANGE,
            highlight = green,
            highlightSelected = true,
            selected = request.sender == selected,
            onClick = function()
                selected = request.sender
                render()
            end,
        }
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
        detail.frame:SetPoint("BOTTOMRIGHT", -GAP, GAP)
        return top
    end

    -- The legal notice, with the button to accept it under the card.
    local function showTerms(top)
        local width, height = pageSize()
        local scale = Widgets.textScale()
        local bottom = ACCEPT_HEIGHT * scale + 3 * GAP
        accept:ClearAllPoints()
        accept:SetPoint("BOTTOM", 0, 2 * GAP)
        card.frame:ClearAllPoints()
        card.frame:SetPoint("BOTTOM", 0, bottom)
        card.frame:SetWidth(math.min(TERMS_WIDTH * scale, width - 4 * GAP))
        local entries, wanted = terms(), 0
        for _, entry in ipairs(entries) do
            wanted = wanted + card:rowHeight(entry)
        end
        card.frame:SetHeight(math.min(wanted, height - top - bottom - GAP))
        -- Redrawing must not send the reader back to the top.
        card:set(entries, "", card.shown == true)
        card.shown = true
    end

    local function showWaiting()
        local width = pageSize()
        notice:ClearAllPoints()
        notice:SetPoint("BOTTOM", 0, 2 * GAP)
        local room = math.min(CARD_WIDTH * Widgets.textScale(), width - 4 * GAP)
        if #app.professions == 0 then
            notice:fit(room, L.TAB_JOBS, L.PROFESSIONS_EMPTY)
        else
            notice:fit(room, L.JOBS_LISTENING_TITLE, L.JOBS_EMPTY, true)
        end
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
            local key, _, green = status(request)
            local count = counts[request.skill] or { all = 0, green = 0 }
            counts[request.skill] = count
            count.all = count.all + 1
            count.green = count.green + (green and 1 or 0)
            if not filter or request.skill == filter then
                bySender[request.sender] = request
                rows[#rows + 1] = { request = request, key = key, green = green, order = #rows }
            end
        end

        local top = layout(counts)
        local busy = #requests > 0
        list.frame:SetShown(busy)
        card.frame:SetShown(not accepted)
        notice:SetShown(accepted and not busy)
        accept:SetShown(not accepted)
        if not busy then
            detail.frame:Hide()
            if accepted then
                showWaiting()
            else
                showTerms(top)
            end
            return
        end
        -- What can be done goes first, then the newest; served requests go last.
        table.sort(rows, function(a, b)
            local servedA, servedB = a.request.done == true, b.request.done == true
            if servedA ~= servedB then
                return servedB
            end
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
            entries[#entries + 1] = listEntry(row.request, row.key, row.green)
        end
        local empty = filter and L.JOBS_NOTHING_FOR:format(L["SKILL_" .. filter]) or L.JOBS_EMPTY
        list:set(entries, empty, true)
        if bySender[selected] then
            local width, height = pageSize()
            detail:show(detailOf(bySender[selected]), width / 2 - GAP * 1.5, height - top - GAP)
        else
            detail.frame:Hide()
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
