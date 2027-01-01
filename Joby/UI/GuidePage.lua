local _, ns = ...

local L, Format, Browser = ns.L, ns.Format, ns.Browser
local Guide, Professions, Routes = ns.Guide, ns.Professions, ns.Routes

-- What is worth doing right now to raise a profession, and the whole way after it.
local GuidePage = {}
ns.GuidePage = GuidePage

local RANK_CAP = ns.Advisor.RANK_CAP
local GAP_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local PRICE_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local LIST_ICON = Browser.LIST_ICON
local MINING = 186
-- The auction house keeps this share of a sale.
local AUCTION_CUT = 0.05

local function tier(points)
    return math.floor(points / RANK_CAP) + 1
end

local function money(amount)
    return Format.money(math.floor(amount + 0.5))
end

function GuidePage.create(parent, app, catalog)
    local page = Browser.create(parent, app, 68, catalog)
    -- A step of the route by number, or "advice:n" / "pick:n".
    local selected, lastSkill, shownDetail, render

    local function name(step)
        return step.id and Format.recipeName(catalog, catalog:recipe(step.id)) or L.GUIDE_GAP
    end

    local function span(step)
        return L.GUIDE_SPAN:format(step.from, step.to)
    end

    local function price(cost, estimated)
        return (estimated and (L.GUIDE_APPROX .. " ") or "") .. money(cost)
    end

    local function resale(recipeId)
        local recipe = catalog:recipe(recipeId)
        local unit = recipe.m and app:auctionPrice(recipe.m)
        return unit and unit * (1 - AUCTION_CUT) * (app.character.yields[recipeId] or recipe.c or 1)
    end

    local function itemName(id)
        local item = catalog:item(id)
        return item and Format.quality(item) or "?"
    end

    local function pickName(pick)
        if pick.from then
            return L.GUIDE_BEASTS:format(pick.from, pick.to)
        end
        return pick.item and itemName(pick.item) or L.GUIDE_WATERS:format(pick.required)
    end

    -- What rests on Classic rules or data is said so.
    local function unconfirmed(add, text)
        add({ text = Format.color("ff999999", text) })
    end

    local function recipeHead(add, id)
        local recipe = catalog:recipe(id)
        local product = recipe.m and catalog:item(recipe.m)
        add({
            text = Format.recipeName(catalog, recipe),
            sub = Format.recipeInfo(catalog, recipe),
            icon = product and ns.Game.itemIcon(recipe.m) or LIST_ICON,
            item = product and recipe.m or nil,
            title = true,
            share = function(owner)
                Browser.shareMenu(owner, catalog, id)
            end,
        })
    end

    local function recipeBody(add, id, crafts, calculator)
        local recipe = catalog:recipe(id)
        add(Browser.listRow(app, id))

        local reagents = {}
        for index = 1, #recipe.re, 2 do
            reagents[index], reagents[index + 1] = recipe.re[index], recipe.re[index + 1] * crafts
        end
        add({ text = L.GUIDE_MATERIALS:format(crafts), header = true })
        for _, row in ipairs(Browser.reagentRows(app, catalog, { re = reagents }, calculator)) do
            add(row)
        end

        if not app.character.known[id] then
            add({ text = L.WHERE_TO_GET, header = true })
            local sources = catalog:recipeSources(id)
            for _, source in ipairs(sources) do
                add(Browser.sourceLine(app, catalog, source))
            end
            if #sources == 0 then
                add({ text = L.NO_SOURCES })
            end
        end
    end

    local function adviceDetail(add, option, calculator)
        recipeHead(add, option.id)
        local text = L["GUIDE_SAY_" .. option.kind:upper()]:format(option.from, option.to, option.crafts)
        add({ text = text })
        add({ text = L.SUMMARY, header = true })
        add({ text = L.GUIDE_SPEND, right = price(option.cost, option.estimated) })
        if option.back then
            local balance = option.back - option.cost
            add({ text = L.GUIDE_BACK, right = money(option.back) })
            add({
                text = balance >= 0 and Format.color("ff20ff20", L.GUIDE_WIN)
                    or Format.color("ffff8040", L.GUIDE_LOSE),
                right = money(math.abs(balance)),
            })
            unconfirmed(add, L.GUIDE_NOTE_CUT)
        end
        add({
            text = L.GUIDE_ADD_CRAFTS:format(option.crafts),
            icon = LIST_ICON,
            onClick = function()
                app:ensureInList({ [option.id] = option.crafts })
            end,
        })
        recipeBody(add, option.id, option.crafts, calculator)
    end

    local function pickDetail(add, pick, profession)
        local skill = profession.skillLine
        local function show(map)
            app:showOnMap({ zones = pick.zones, map = map, title = pickName(pick), skill = skill,
                item = pick.item, node = pick.node, from = pick.from, to = pick.to })
        end
        add({
            text = pickName(pick),
            sub = L["GUIDE_PICK_" .. pick.kind:upper()],
            icon = pick.item and ns.Game.itemIcon(pick.item) or profession.icon,
            item = pick.item,
            title = true,
        })
        if pick.kind == "next" then
            add({ text = L.GUIDE_SAY_NEXT:format(pick.required, profession.rank + (profession.bonus or 0)) })
        elseif pick.kind == "gold" then
            add({ text = L.GUIDE_SAY_GOLD:format(itemName(pick.item)) })
        elseif pick.from then
            add({ text = L.GUIDE_SAY_SKIN:format(pick.from, pick.to, pick.required) })
        elseif pick.item then
            local node = catalog:section("objects")[pick.node]
            add({ text = L.GUIDE_SAY_NODE:format(node and node.n or itemName(pick.item), pick.required) })
        else
            add({ text = L.GUIDE_SAY_FISH:format(pick.required) })
        end
        if pick.price then
            add({ text = L.GUIDE_UNIT_PRICE:format(itemName(pick.item), money(pick.price)) })
        end
        if pick.from and pick.item then
            add({ text = L.GUIDE_GIVES:format(itemName(pick.item)), icon = ns.Game.itemIcon(pick.item),
                item = pick.item, onClick = function()
                    app:showOnMap({ item = pick.item })
                end })
        end
        unconfirmed(add, pick.from and L.GUIDE_NOTE_SKIN or pick.node and L.GUIDE_NOTE_NODE
            or L.GUIDE_NOTE_FISH)
        add({ text = L.GUIDE_WHERE, header = true })
        for _, zone in ipairs(pick.zones) do
            local line = Browser.zoneLine(catalog, zone)
            line.onClick = function()
                show(zone.map)
            end
            add(line)
        end
    end

    local function stepDetail(add, step, calculator, profession)
        if not step.id then
            add({ text = span(step), sub = L.GUIDE_NOTHING, header = true })
            return
        end
        recipeHead(add, step.id)
        add({ text = span(step), sub = L.GUIDE_CRAFTS:format(step.crafts),
            right = price(step.cost, step.estimated) })
        recipeBody(add, step.id, step.crafts, calculator)
    end

    local function priceRow()
        local scan, time = app.scan, app:pricesTime()
        local sub = time and L.GUIDE_SCANNED:format(ns.Game.formatTime(time)) or L.GUIDE_NO_PRICES
        if scan.running then
            sub = scan.total > 0 and L.SCAN_PROGRESS:format(math.floor(scan.done / scan.total * 100))
                or L.SCAN_WAITING
        elseif scan.error == "closed" then
            sub = Format.color("ffff4040", L.SCAN_CLOSED)
        elseif scan.error == "throttled" then
            sub = Format.color("ffff4040", L.SCAN_THROTTLED)
        end
        return {
            text = scan.running and L.CANCEL or L.GUIDE_SCAN,
            sub = sub,
            icon = PRICE_ICON,
            title = true,
            onClick = function()
                if app.scan.running then
                    app:cancelPriceUpdate()
                else
                    app:updatePrices(function(itemId)
                        return catalog:item(itemId) ~= nil
                    end)
                end
            end,
        }
    end

    local function choice(key, entry)
        entry.selected = key == selected
        entry.onClick = function()
            selected = key
            render()
        end
        return entry
    end

    -- What the advice leaves in the purse: won, lost, or only spent when it cannot be sold.
    local function outcome(option)
        if not option.back then
            return L.GUIDE_PAY .. "\n" .. price(option.cost, option.estimated)
        end
        local balance = option.back - option.cost
        local word = balance >= 0 and Format.color("ff20ff20", L.GUIDE_WIN)
            or Format.color("ffff8040", L.GUIDE_LOSE)
        return word .. "\n" .. price(math.abs(balance), option.estimated)
    end

    local function adviceRows(entries, options)
        if #options == 0 then
            return
        end
        entries[#entries + 1] = { text = L.GUIDE_ADVICE, header = true }
        for index, option in ipairs(options) do
            local recipe = catalog:recipe(option.id)
            entries[#entries + 1] = choice("advice:" .. index, {
                text = Format.recipeName(catalog, recipe),
                sub = L["GUIDE_KIND_" .. option.kind:upper()] .. "\n"
                    .. span(option) .. " · " .. L.GUIDE_CRAFTS:format(option.crafts),
                right = outcome(option),
                icon = recipe.m and ns.Game.itemIcon(recipe.m) or LIST_ICON,
            })
        end
    end

    local function pickRows(entries, picks, profession)
        if #picks == 0 then
            return
        end
        entries[#entries + 1] = { text = L.GUIDE_GATHER_NOW, header = true }
        for index, pick in ipairs(picks) do
            local zone = pick.zones[1]
            entries[#entries + 1] = choice("pick:" .. index, {
                text = pickName(pick),
                sub = L["GUIDE_PICK_" .. pick.kind:upper()] .. "\n"
                    .. (zone and catalog:mapName(zone.map) or ""),
                right = pick.price and (money(pick.price) .. "\n" .. L.GUIDE_EACH) or nil,
                icon = pick.item and ns.Game.itemIcon(pick.item) or profession.icon,
            })
        end
    end

    local function stepRows(entries, steps, profession)
        if #steps == 0 then
            return
        end
        entries[#entries + 1] = { text = L.GUIDE_ROUTE:format(Guide.TARGET), header = true }
        local current = tier(math.max(profession.rank, 1))
        local learned = math.floor((profession.maxRank or 0) / RANK_CAP)
        local shownTier
        for index, step in ipairs(steps) do
            local rank = tier(step.from)
            if rank ~= shownTier then
                shownTier = rank
                local locked = rank > learned
                entries[#entries + 1] = {
                    text = ns.LearnPage.rankName(rank),
                    sub = locked and Format.color("ffffd100", L.GUIDE_NEEDS_RANK) or nil,
                    header = true,
                    onClick = locked and function()
                        app:showProfession(profession.skillLine, "learn")
                    end or nil,
                }
                if rank == current then
                    local amounts = {}
                    for _, other in ipairs(steps) do
                        if other.id and tier(other.from) == rank then
                            amounts[other.id] = (amounts[other.id] or 0) + other.crafts
                        end
                    end
                    if next(amounts) then
                        entries[#entries + 1] = {
                            text = L.GUIDE_ADD_RANK,
                            icon = LIST_ICON,
                            onClick = function()
                                app:ensureInList(amounts)
                            end,
                        }
                    end
                end
            end
            local recipe = step.id and catalog:recipe(step.id)
            entries[#entries + 1] = choice(index, {
                text = name(step),
                sub = span(step) .. (step.id and (" · " .. L.GUIDE_CRAFTS:format(step.crafts)) or ""),
                right = not step.id and "" or app.character.known[step.id]
                    and Format.color("ff20ff20", L.KNOWN) or Format.color("ffffd100", L.NOT_LEARNED),
                icon = recipe and (recipe.m and ns.Game.itemIcon(recipe.m) or LIST_ICON) or GAP_ICON,
            })
        end
    end

    -- Keeps the choice while it exists; otherwise the first advice.
    local function settle(options, picks, steps)
        local kind, index = tostring(selected):match("^(%a+):(%d+)$")
        local list = kind == "advice" and options or kind == "pick" and picks or nil
        if list and list[tonumber(index)] or type(selected) == "number" and steps[selected] then
            return
        end
        selected = picks[1] and "pick:1" or options[1] and "advice:1" or steps[1] and 1 or nil
    end

    local function detail(options, picks, steps, calculator, profession)
        local entries = {}
        local function add(entry)
            entries[#entries + 1] = entry
        end
        local kind, index = tostring(selected):match("^(%a+):(%d+)$")
        if kind == "advice" then
            adviceDetail(add, options[tonumber(index)], calculator)
        elseif kind == "pick" then
            pickDetail(add, picks[tonumber(index)], profession)
        elseif selected then
            stepDetail(add, steps[selected], calculator, profession)
        end
        return entries
    end

    function render()
        local profession = page.bar.update()
        local skill = profession and profession.skillLine
        if skill ~= lastSkill then
            lastSkill, selected = skill, nil
        end
        local calculator = Browser.pricing(app, catalog)
        local gathers = skill and Professions.gathers(skill)
        local options, picks, steps = {}, {}, {}
        if gathers then
            picks = Routes.gathering(catalog, skill, profession.rank, profession.bonus, ns.Game.playerLevel(),
                function(itemId)
                    return app:auctionPrice(itemId)
                end)
        end
        -- Mining is the one gathering profession that also levels by crafting.
        if skill and (not gathers or skill == MINING) and #catalog:recipesFor(skill) > 0 then
            local function unitCost(itemId)
                return (calculator:unitCost(itemId))
            end
            options = Guide.options(catalog, skill, profession.rank, app.character.known, unitCost, resale)
            steps = Guide.build(catalog, skill, profession.rank, app.character.known, unitCost)
        end
        settle(options, picks, steps)

        local total, estimated = 0, false
        for _, step in ipairs(steps) do
            total, estimated = total + step.cost, estimated or step.estimated
        end

        local entries, empty = {}, L.PROFESSIONS_EMPTY
        if not profession then
            page.status:SetText("")
        else
            entries[1] = priceRow()
            pickRows(entries, picks, profession)
            adviceRows(entries, options)
            stepRows(entries, steps, profession)
            if gathers then
                entries[#entries + 1] = { text = L.HOME_GATHER, icon = Format.ZONE_ICON, onClick = function()
                    app:showGathering(skill)
                end }
            end
            if profession.rank >= Guide.TARGET then
                page.status:SetText(L.GUIDE_DONE)
                empty = L.GUIDE_DONE
            elseif #steps > 0 and not gathers then
                page.status:SetText(L.GUIDE_STATUS:format(profession.rank, Guide.TARGET,
                    price(total, estimated)))
            else
                page.status:SetText(L.GUIDE_GATHER_STATUS:format(profession.rank))
            end
        end

        local shown = skill and (skill .. ":" .. tostring(selected))
        page.list:set(entries, empty, true)
        page.detail:set(detail(options, picks, steps, calculator, profession), empty, shown == shownDetail)
        shownDetail = shown
    end

    page.update = render
    return page
end
