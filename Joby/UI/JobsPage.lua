local _, ns = ...

local L, Widgets, Format, Browser = ns.L, ns.Widgets, ns.Format, ns.Browser

-- What players in the chat are asking for and the character's professions can serve.
local JobsPage = {}
ns.JobsPage = JobsPage

local REFRESH = 15
local BUTTON = 80

local STATUS = {
    ready = { color = "ff20ff20", green = true },
    known = { color = "ff20ff20", green = true },
    unknown = { color = "ff9d9d9d" },
    lacking = { color = "ffff8040" },
    profession = { color = "ffffd100" },
}

function JobsPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local help = Widgets.text(page, "GameFontHighlightSmall")
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)

    local list = ns.List.new(page)
    list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -4, 6)
    local detail = ns.List.new(page)
    detail.frame:SetPoint("BOTTOMRIGHT", -6, 6)

    Widgets.responsive(function(scale)
        help:SetPoint("TOPLEFT", 10, -8 * scale)
        help:SetPoint("TOPRIGHT", -10, -8 * scale)
        list.frame:SetPoint("TOPLEFT", 6, -42 * scale)
        detail.frame:SetPoint("TOPLEFT", page, "TOP", 4, -42 * scale)
    end)

    local selected, shownDetail, render

    local function status(request)
        local key = ns.Requests.status(request, catalog, app.character.known, ns.Game.itemCount)
        local style = STATUS[key]
        return key, Format.color(style.color, L["JOBS_" .. key:upper()]), style.green
    end

    local function subject(request)
        if request.recipeId then
            return Format.recipeName(catalog, catalog:recipe(request.recipeId))
        elseif request.itemId then
            return Format.quality(catalog:item(request.itemId))
        end
        return L["SKILL_" .. request.skill]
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

    local function replyText(request, key)
        local recipe = request.recipeId and catalog:recipe(request.recipeId)
        if recipe and (key == "ready" or key == "known") then
            local link
            if recipe.m then
                link = ns.Game.itemLink(recipe.m)
            else
                link = ns.Game.spellLink(request.recipeId)
            end
            return L.JOBS_REPLY_CRAFT:format(link or recipe.n)
        elseif request.itemId and key == "ready" then
            return L.JOBS_REPLY_MATERIAL:format(ns.Game.itemLink(request.itemId)
                or catalog:item(request.itemId).n)
        end
        return L.JOBS_REPLY_ASK:format(L["SKILL_" .. request.skill])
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
            sub = request.sender .. " · " .. age(request),
            icon = icon(request),
            item = request.itemId or recipe and recipe.m and catalog:item(recipe.m) and recipe.m or nil,
            title = true,
        })
        add({ text = request.text })
        add({
            text = label,
            sub = request.replied and L.JOBS_REPLIED or L.JOBS_REPLY_HELP,
            button = { text = L.JOBS_REPLY, width = BUTTON, onClick = function()
                app:replyRequest(request, replyText(request, key))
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

    local function notice()
        return {
            { text = L.JOBS_NOTICE_TITLE, title = true },
            { text = L.JOBS_NOTICE_LOCAL },
            { text = L.JOBS_NOTICE_LIABILITY },
            { text = L.JOBS_NOTICE_SAFETY },
            { text = "", button = { text = L.ACCEPT, width = BUTTON, onClick = function()
                app:acceptJobsNotice()
            end } },
        }
    end

    function render()
        help:SetText(L.JOBS_HELP)
        local accepted = app.settings.jobsNotice
        list.frame:SetShown(accepted)
        list.inset:SetShown(accepted)
        detail.frame:ClearAllPoints()
        detail.frame:SetPoint("BOTTOMRIGHT", -6, 6)
        detail.frame:SetPoint("TOPLEFT", page, accepted and "TOP" or "TOPLEFT", accepted and 4 or 6,
            -42 * Widgets.textScale())
        if not accepted then
            detail:set(notice(), nil, false)
            shownDetail = nil
            return
        end

        local rows, bySender = {}, {}
        for _, request in ipairs(app.requests:list(ns.Game.now())) do
            local _, label, green = status(request)
            bySender[request.sender] = request
            rows[#rows + 1] = { request = request, label = label, green = green, order = #rows }
        end
        -- What can be done goes first; otherwise the newest.
        table.sort(rows, function(a, b)
            if a.green ~= b.green then
                return a.green == true
            end
            return a.order < b.order
        end)
        if not bySender[selected] then
            selected = rows[1] and rows[1].request.sender
        end

        local entries = {}
        for _, row in ipairs(rows) do
            local request = row.request
            entries[#entries + 1] = {
                text = request.sender,
                sub = request.text,
                note = row.label .. (request.replied and (" · " .. L.JOBS_REPLIED) or ""),
                right = age(request),
                icon = icon(request),
                highlight = row.green,
                selected = request.sender == selected,
                onClick = function()
                    selected = request.sender
                    render()
                end,
            }
        end
        local empty = #app.professions == 0 and L.PROFESSIONS_EMPTY or L.JOBS_EMPTY
        list:set(entries, empty, true)
        detail:set(detailEntries(bySender[selected]), "", selected == shownDetail)
        shownDetail = selected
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

    page.update = render
    return page
end
