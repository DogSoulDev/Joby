local _, ns = ...

local L, Widgets, Format, Controls, Browser = ns.L, ns.Widgets, ns.Format, ns.Controls, ns.Browser
local Catalog, Shopping = ns.Catalog, ns.Shopping

-- A profession's recipes with their materials and worth, and the shopping list made from them.
local RecipesPage = {}
ns.RecipesPage = RecipesPage

local LIST_ICON = "Interface\\Icons\\INV_Misc_Note_01"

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

function RecipesPage.create(parent, app, catalog)
    local page = Browser.create(parent, app, 104, "recipes")
    local selected, lastSkill, shownDetail, render

    local function refresh()
        if render then
            render()
        end
    end

    local filter = Controls.choice(page, 130, {
        { key = "missing", text = L.FILTER_MISSING },
        { key = "learnable", text = L.FILTER_LEARNABLE },
        { key = "known", text = L.FILTER_KNOWN },
        { key = "all", text = L.FILTER_ALL },
        { key = "favorite", text = L.SORT_FAVORITES },
    }, refresh)
    local order = Controls.choice(page, 130, {
        { key = "level", text = L.SORT_LEVEL },
        { key = "profit", text = L.SORT_PROFIT },
        { key = "saving", text = L.SORT_SAVING },
        { key = "skillup", text = L.SORT_SKILLUP },
    }, refresh)
    order:SetPoint("LEFT", filter, "RIGHT", 10, 0)
    local search = Controls.search(page, 130, refresh)
    search:SetPoint("LEFT", order, "RIGHT", 16, 0)

    local listButton = Widgets.button(page, L.LIST_BUTTON:format(0), 110, function()
        app:showList(not app.listOpen)
    end)
    local update = Widgets.button(page, L.UPDATE_PRICES, 140, function()
        if app.scan.running then
            app:cancelPriceUpdate()
        else
            app:updatePrices(function(itemId)
                return catalog:item(itemId) ~= nil
            end)
        end
    end)
    local priceTime = Widgets.text(page, "GameFontDisableSmall")
    Widgets.responsive(function(scale)
        filter:SetPoint("TOPLEFT", 8, -36 * scale)
        listButton:SetPoint("TOPRIGHT", -8, -36 * scale)
        update:SetPoint("TOPRIGHT", -8, -61 * scale)
        priceTime:SetPoint("TOPLEFT", 8, -66 * scale)
    end)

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
        local listed = app.character.list[selected]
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
                text = L.LIST_ADD,
                sub = listed and L.LIST_COUNT:format(listed) or nil,
                icon = LIST_ICON,
                highlight = listed ~= nil,
                onClick = function()
                    app:addToList(selected, 1)
                end,
                button = listed and { text = "-1", onClick = function()
                    app:addToList(selected, -1)
                end } or nil,
            },
            {
                text = favorite and L.REMOVE_FAVORITE or L.ADD_FAVORITE,
                icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
                onClick = function()
                    app:toggleFavorite(selected)
                end,
            },
        }
        local function add(entry)
            entries[#entries + 1] = entry
        end
        if recipe.new then
            add({ text = L.NEW_RECIPE, sub = L.NEW_RECIPE_HINT,
                tooltip = { L.NEW_RECIPE, L.NEW_RECIPE_HINT } })
        end

        local product = recipe.m and catalog:item(recipe.m)
        if product then
            add({ text = L.CREATES, header = true })
            add({
                text = Format.quality(product),
                sub = Format.rarity(product.q),
                right = (recipe.c or 1) > 1 and ("x" .. recipe.c) or "",
                icon = ns.Game.itemIcon(recipe.m),
                item = recipe.m,
                share = function()
                    Browser.shareItem(recipe.m, product.n)
                end,
            })
        end

        local reagents = Browser.reagentRows(app, catalog, recipe, calculator)
        if #reagents > 0 then
            add({ text = L.MATERIALS, header = true })
            for _, row in ipairs(reagents) do
                add(row)
            end
        end

        add({ text = L.SUMMARY, header = true })
        local function money(label, value)
            add({ text = label, right = Format.money(value) })
        end
        money(L.COST, result.cost)
        if recipe.m then
            money(L.SALE, result.sale)
            money(L.PROFIT, result.profit)
            add({
                text = Format.color(verdict.color, L[verdict.text]),
                icon = verdict.icon,
                right = result.craft == nil and ""
                    or (result.craft and L.BETTER_CRAFT or L.BETTER_BUY),
            })
        end

        add({ text = L.WHERE_TO_GET, header = true })
        local official = app.character.sources[selected]
        if official then
            add({ text = L.GAME_SAYS, sub = official, tooltip = { L.GAME_SAYS, official } })
        end
        local sources = catalog:recipeSources(selected)
        for _, source in ipairs(sources) do
            add(Browser.sourceLine(app, catalog, source))
        end
        if #sources == 0 and not official then
            add({ text = L.NO_SOURCES })
        end

        local disenchant = recipe.m and catalog:disenchant(recipe.m)
        if disenchant then
            add({ text = L.DISENCHANT_RESULTS, header = true })
            for _, outcome in ipairs(disenchant) do
                local id, chance, low, high = unpack(outcome)
                local price = app:auctionPrice(id)
                add({
                    text = Format.quality(catalog:item(id)),
                    sub = L.CHANCE:format(chance) .. (price and (" · " .. Format.money(price)) or ""),
                    right = low == high and ("x" .. low) or ("x" .. low .. "-" .. high),
                    icon = ns.Game.itemIcon(id),
                })
            end
        end
        return entries
    end

    local function recipeRows(profession, calculator)
        local skill = profession.skillLine
        local show, mode = filter.value(), order.value()
        local known = app.character.known
        local rows = {}
        for _, entry in ipairs(catalog:recipesFor(skill)) do
            local id, recipe = entry.id, entry.recipe
            local keep
            if show == "missing" then
                keep = not known[id]
            elseif show == "known" then
                keep = known[id] == true
            elseif show == "learnable" then
                keep = Catalog.learnable(entry, profession.rank, known)
            elseif show == "favorite" then
                keep = app.character.favorites[id] == true
            else
                keep = true
            end
            if keep and search.matches(recipe.n) then
                local result = calculator:evaluate(id)
                local key = -recipe.l
                if mode == "profit" then
                    key, keep = result.profit, result.profit and result.profit > 0
                elseif mode == "saving" then
                    key, keep = result.saving, result.saving and result.saving > 0
                elseif mode == "skillup" then
                    local color = skillColor(recipe, profession.rank)
                    key = color and color * 1e10 - (result.cost or 1e9)
                    keep = color and recipe.l <= profession.rank and known[id]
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
            local id, recipe = row.id, row.recipe
            local verdict = Format.VERDICTS[row.result.verdict]
            local _, color = skillColor(recipe, profession.rank)
            local money
            if mode == "profit" then
                money = row.result.profit
            elseif mode == "saving" then
                money = row.result.saving
            end
            local right = money and Format.money(money)
                or known[id] and Format.color("ff20ff20", L.KNOWN)
                or recipe.new and Format.color("ff00ccff", L.NEW_TAG)
                or ""
            -- The name keeps its rarity colour; the second line shows whether it still gives skill.
            entries[index] = {
                text = Format.recipeName(catalog, recipe),
                sub = recipe.l > 0
                    and Format.color(color or "ff9d9d9d", L.SKILL_NEEDED:format(recipe.l)) or nil,
                right = right,
                icon = money and verdict.icon or recipe.m and ns.Game.itemIcon(recipe.m) or LIST_ICON,
                selected = id == selected,
                tooltip = { Format.recipeName(catalog, recipe), L[verdict.text] },
                onClick = function()
                    selected = id
                    render()
                end,
                share = function(owner)
                    Browser.shareMenu(owner, catalog, id)
                end,
            }
        end

        local empty = L.NOTHING_FOUND
        if mode == "profit" or mode == "saving" then
            empty = L.NEEDS_PRICES
        elseif mode == "skillup" then
            empty = app.character.read[skill] and L.NO_SKILLUP or L.NEEDS_KNOWN
        end
        return entries, empty
    end

    local function listRecipes()
        local entries = {}
        for _, entry in ipairs(Shopping.recipes(catalog, app.character.list)) do
            local id, recipe = entry.id, entry.recipe
            entries[#entries + 1] = {
                text = Format.recipeName(catalog, recipe),
                right = "x" .. entry.count,
                icon = recipe.m and ns.Game.itemIcon(recipe.m) or LIST_ICON,
                tooltip = { Format.recipeName(catalog, recipe), L.LIST_ROW_HELP },
                onClick = function()
                    app:addToList(id, 1)
                end,
                button = { text = "-1", onClick = function()
                    app:addToList(id, -1)
                end },
            }
        end
        if #entries > 0 then
            entries[#entries + 1] = {
                text = L.LIST_CLEAR,
                icon = "Interface\\RaidFrame\\ReadyCheck-NotReady",
                onClick = function()
                    app:clearList()
                end,
            }
        end
        return entries
    end

    local function listMaterials(calculator)
        local reagents, missing = {}, 0
        for _, material in ipairs(Shopping.materials(catalog, app.character.list)) do
            reagents[#reagents + 1] = material.id
            reagents[#reagents + 1] = material.need
            local short = material.need - ns.Game.itemCount(material.id)
            if short > 0 then
                local unit = calculator:unitCost(material.id)
                -- One material without a price leaves the total unknown.
                missing = unit and missing and missing + unit * short or nil
            end
        end
        if #reagents == 0 then
            return {}
        end
        local entries = { { text = L.LIST_MATERIALS, header = true } }
        for _, row in ipairs(Browser.reagentRows(app, catalog, { re = reagents }, calculator)) do
            entries[#entries + 1] = row
        end
        entries[#entries + 1] = { text = L.LIST_MISSING_COST, right = Format.money(missing) }
        return entries
    end

    function render()
        local profession = page.bar.update()
        local skill = profession and profession.skillLine
        if skill ~= lastSkill then
            lastSkill, selected = skill, nil
        end
        if app.recipeFilter then
            filter.select(app.recipeFilter)
            app.recipeFilter = nil
        end
        local calculator = Browser.pricing(app, catalog)
        local open = app.listOpen
        filter:SetShown(not open)
        order:SetShown(not open)
        search:SetShown(not open)
        update:SetText(app.scan.running and L.CANCEL or L.UPDATE_PRICES)
        priceTime:SetText(priceStatus())
        local count = #Shopping.recipes(catalog, app.character.list)
        listButton:SetText(open and L.LIST_BACK or L.LIST_BUTTON:format(count))
        -- Only there once it has something to do.
        listButton:SetShown(open or count > 0)

        if open then
            page.status:SetText(L.LIST_TITLE)
            page.list:set(listRecipes(), L.LIST_EMPTY, true)
            page.detail:set(listMaterials(calculator), L.LIST_EMPTY, shownDetail == "list")
            shownDetail = "list"
            return
        end

        local entries, empty = {}, L.NOTHING_FOUND
        if profession then
            entries, empty = recipeRows(profession, calculator)
        end
        if not skill then
            page.status:SetText("")
        elseif not app.character.read[skill] then
            page.status:SetText(Format.color("ffffd100", L.OPEN_PROFESSION:format(profession.name)))
        else
            page.status:SetText(L.RECIPE_COUNT:format(#entries))
        end
        page.list:set(entries, empty, true)
        page.detail:set(detail(calculator), L.SELECT_RECIPE, selected == shownDetail)
        shownDetail = selected
    end

    page.update = render
    return page
end
