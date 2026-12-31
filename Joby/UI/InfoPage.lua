local _, ns = ...

local L, Widgets, Format, Controls, Browser = ns.L, ns.Widgets, ns.Format, ns.Controls, ns.Browser

local InfoPage = {}
ns.InfoPage = InfoPage

local METHODS = { vendor = "BUY_VENDOR", auction = "BUY_AUCTION", craft = "CRAFT_IT" }

-- Recipes that still give skill points at the given rank.
local function skillColor(recipe, rank)
    if rank >= recipe.r then
        return nil
    elseif rank >= recipe.g then
        return 1, "ff20ff20"
    elseif rank >= recipe.y then
        return 2, "ffffff00"
    end
    return 3, "ffff8040"
end

function InfoPage.create(parent, app, catalog)
    local page = Browser.create(parent, app, 104)
    local selected, lastSkill, shownDetail, render

    local function refresh()
        if render then
            render()
        end
    end

    local update = Widgets.button(page, L.UPDATE_PRICES, 140, function()
        if app.scan.running then
            app:cancelPriceUpdate()
        else
            app:updatePrices(function(itemId)
                return catalog:item(itemId) ~= nil
            end)
        end
    end)
    update:SetPoint("TOPLEFT", 6, -38)

    local order = Controls.choice(page, 130, {
        { key = "level", text = L.SORT_LEVEL },
        { key = "profit", text = L.SORT_PROFIT },
        { key = "saving", text = L.SORT_SAVING },
        { key = "skillup", text = L.SORT_SKILLUP },
        { key = "favorite", text = L.SORT_FAVORITES },
    }, refresh)
    order:SetPoint("LEFT", update, "RIGHT", 10, 0)
    local search = Controls.search(page, 140, refresh)
    search:SetPoint("LEFT", order, "RIGHT", 16, 0)

    local priceTime = Widgets.text(page, "GameFontDisableSmall")
    priceTime:SetPoint("TOPLEFT", 8, -66)

    local function pricing()
        return ns.Pricing.new(catalog, function(itemId)
            return app:auctionPrice(itemId)
        end, function(recipeId)
            return app.character.yields[recipeId] or catalog:recipe(recipeId).c or 1
        end)
    end

    local function priceStatus()
        local scan = app.scan
        if scan.running then
            if scan.total > 0 then
                return L.SCAN_PROGRESS:format(math.floor(scan.done / scan.total * 100))
            end
            return L.SCAN_WAITING
        elseif scan.error == "closed" then
            return Format.color("ffff4040", L.SCAN_CLOSED)
        elseif scan.error == "throttled" then
            return Format.color("ffff4040", L.SCAN_THROTTLED)
        end
        local time = app:pricesTime()
        return time and L.PRICES_FROM:format(ns.Game.formatTime(time)) or L.PRICES_NEVER
    end

    local function detail(calculator)
        local recipe = selected and catalog:recipe(selected)
        if not recipe then
            return {}
        end
        local result = calculator:evaluate(selected)
        local verdict = Format.VERDICTS[result.verdict]
        local favorite = app.character.favorites[selected]
        local entries = {
            {
                text = Format.recipeName(catalog, recipe),
                sub = Format.recipeInfo(catalog, recipe),
                header = true,
                share = function(owner)
                    Browser.shareMenu(owner, catalog, selected)
                end,
            },
            {
                text = favorite and L.REMOVE_FAVORITE or L.ADD_FAVORITE,
                icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
                onClick = function()
                    app:toggleFavorite(selected)
                end,
            },
            { text = L.MATERIALS, header = true },
        }
        local reagents = recipe.re or {}
        for index = 1, #reagents, 2 do
            local id, need = reagents[index], reagents[index + 1]
            local have = ns.Game.itemCount(id)
            local unit, method = calculator:unitCost(id)
            local count = Format.color(have >= need and "ff20ff20" or "ffff4040", have .. "/" .. need)
            entries[#entries + 1] = {
                text = Format.quality(catalog:item(id)),
                sub = unit and (L[METHODS[method]] .. " · " .. Format.money(unit)) or L.VERDICT_NODATA,
                right = count,
                icon = ns.Game.itemIcon(id),
                tooltip = { Format.quality(catalog:item(id)), Format.rarity(catalog:item(id).q), L.HAVE_NEED,
                    L.CLICK_FOR_MAP },
                onClick = function()
                    app:showOnMap({ item = id })
                end,
                share = function()
                    Browser.shareItem(id, catalog:item(id).n)
                end,
            }
        end

        entries[#entries + 1] = { text = L.SUMMARY, header = true }
        local function money(label, value)
            entries[#entries + 1] = { text = label, right = Format.money(value) }
        end
        money(L.COST, result.cost)
        if recipe.m then
            money(L.SALE, result.sale)
            money(L.PROFIT, result.profit)
            entries[#entries + 1] = {
                text = Format.color(verdict.color, L[verdict.text]),
                icon = verdict.icon,
                right = result.craft == nil and ""
                    or (result.craft and L.BETTER_CRAFT or L.BETTER_BUY),
            }
        end
        local disenchant = recipe.m and catalog:disenchant(recipe.m)
        if disenchant then
            entries[#entries + 1] = { text = L.DISENCHANT_RESULTS, header = true }
            for _, outcome in ipairs(disenchant) do
                local id, chance, low, high = unpack(outcome)
                local price = app:auctionPrice(id)
                entries[#entries + 1] = {
                    text = Format.quality(catalog:item(id)),
                    sub = L.CHANCE:format(chance) .. (price and (" · " .. Format.money(price)) or ""),
                    right = low == high and ("x" .. low) or ("x" .. low .. "-" .. high),
                    icon = ns.Game.itemIcon(id),
                }
            end
        end
        return entries
    end

    function render()
        local profession = page.bar.update()
        local skill = profession and profession.skillLine
        if skill ~= lastSkill then
            lastSkill, selected = skill, nil
        end
        local calculator = pricing()
        local mode = order.value()
        local rows = {}
        for _, entry in ipairs(skill and catalog:recipesFor(skill) or {}) do
            local id, recipe = entry.id, entry.recipe
            if search.matches(recipe.n) then
                local result = calculator:evaluate(id)
                local key, keep
                if mode == "profit" then
                    key, keep = result.profit, result.profit and result.profit > 0
                elseif mode == "saving" then
                    key, keep = result.saving, result.saving and result.saving > 0
                elseif mode == "skillup" then
                    local color = skillColor(recipe, profession.rank)
                    key = color and color * 1e10 - (result.cost or 1e9)
                    keep = color and recipe.l <= profession.rank and app.character.known[id]
                elseif mode == "favorite" then
                    key, keep = -recipe.l, app.character.favorites[id]
                else
                    key, keep = -recipe.l, true
                end
                if keep then
                    rows[#rows + 1] = { id = id, recipe = recipe, result = result, key = key, index = #rows }
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.key ~= b.key then
                return a.key > b.key
            end
            return a.index < b.index
        end)

        local entries = {}
        for index, row in ipairs(rows) do
            local verdict = Format.VERDICTS[row.result.verdict]
            local _, color = skillColor(row.recipe, profession.rank)
            local amount = mode == "saving" and row.result.saving or row.result.profit
            -- The name keeps its rarity colour; the second line shows whether it still gives skill.
            entries[index] = {
                text = Format.recipeName(catalog, row.recipe),
                sub = Format.color(color or "ff9d9d9d", L.SKILL_NEEDED:format(row.recipe.l)),
                right = amount and Format.money(amount) or "",
                icon = verdict.icon,
                selected = row.id == selected,
                tooltip = { Format.recipeName(catalog, row.recipe), L[verdict.text] },
                onClick = function()
                    selected = row.id
                    render()
                end,
                share = function(owner)
                    Browser.shareMenu(owner, catalog, row.id)
                end,
            }
        end

        update:SetText(app.scan.running and L.CANCEL or L.UPDATE_PRICES)
        priceTime:SetText(priceStatus())
        page.status:SetText("")
        local empty = L.NOTHING_FOUND
        if mode == "profit" or mode == "saving" then
            empty = L.NEEDS_PRICES
        elseif mode == "skillup" then
            empty = app.character.read[skill] and L.NO_SKILLUP or L.NEEDS_KNOWN
        end
        page.list:set(entries, empty, true)
        page.detail:set(detail(calculator), L.SELECT_RECIPE, selected == shownDetail)
        shownDetail = selected
    end

    page.update = render
    return page
end
