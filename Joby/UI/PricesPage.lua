local _, ns = ...

local L, Widgets, Format, Controls, Browser = ns.L, ns.Widgets, ns.Format, ns.Controls, ns.Browser

-- The price of every item at the last auction house scan, and how it moved.
local PricesPage = {}
ns.PricesPage = PricesPage

-- Stock market arrows beside the price: green when it rose, red when it fell.
local UP = "|TInterface\\AddOns\\Joby\\Art\\PriceUp.tga:12:12|t "
local DOWN = "|TInterface\\AddOns\\Joby\\Art\\PriceDown.tga:12:12|t "

-- The price with its arrow; none when there is nothing to compare with or it did not move.
local function priced(price, now, before)
    local text = Format.money(price)
    if now and before and now ~= before then
        return (now > before and UP or DOWN) .. text
    end
    return text
end

-- nil when there is nothing to compare with.
local function trend(now, before)
    if not now or not before or before == 0 then
        return nil
    end
    if now == before then
        return L.PRICE_SAME
    end
    local percent = math.max(1, math.floor(math.abs(now - before) / before * 100 + 0.5))
    if now > before then
        return Format.color("ff20ff20", L.PRICE_UP:format(percent))
    end
    return Format.color("ffff4040", L.PRICE_DOWN:format(percent))
end

-- A price line. Thousands are listed, so its lettering is worked out only when it is looked at.
local function priceEntry(app, catalog, id)
    return setmetatable({ id = id, item = id }, { __index = function(entry, key)
        local value
        if key == "text" then
            value = Format.quality(catalog:item(id))
        elseif key == "sub" then
            value = trend(app:priceHistory(id))
        elseif key == "right" then
            value = priced(app:auctionPrice(id), app:priceHistory(id))
        elseif key == "icon" then
            value = ns.Game.itemIcon(id)
        end
        rawset(entry, key, value)
        return value
    end })
end

-- The two dropdowns and the search box that choose which items to list. Both the tab and the
-- small window use them. `rows` returns the lines, grouped by type, and how many items they
-- are; `decorate` completes the line of each item.
function PricesPage.picker(page, app, catalog, onChange)
    local picker = {}
    picker.filter = Controls.choice(page, 170, {
        { key = "all", text = L.PRICES_ALL },
        { key = "mine", text = L.PRICES_MINE },
        { key = "priced", text = L.PRICES_PRICED },
    }, onChange)
    local types = { { key = "all", text = L.PRICES_ANY_TYPE } }
    local groupNames = {}
    for _, kind in ipairs(ns.Catalog.MATERIAL_KINDS) do
        groupNames[#groupNames + 1] = kind
        types[#types + 1] = { key = kind, text = L["MATERIAL_" .. kind:upper()] }
    end
    local headers = { crafted = L.PRICES_CRAFTED, recipes = L.PRICES_RECIPES }
    for _, kind in ipairs({ "crafted", "recipes" }) do
        groupNames[#groupNames + 1] = kind
        types[#types + 1] = { key = kind, text = headers[kind] }
    end
    picker.kind = Controls.choice(page, 170, types, onChange)
    picker.search = Controls.search(page, 150, onChange)

    local function ownSkills()
        local skills = {}
        for _, profession in ipairs(app.professions) do
            if profession.skillLine then
                skills[profession.skillLine] = true
            end
        end
        return skills
    end

    -- The items of each group, of every profession or only of the character's.
    local function grouped(mine, wanted)
        local skills = mine and ownSkills() or nil
        local groups, listed = {}, {}
        for _, id in ipairs(skills and catalog:materialsOf(skills) or catalog:allMaterials()) do
            local kind = catalog:materialKind(id)
            groups[kind] = groups[kind] or {}
            table.insert(groups[kind], id)
            listed[id] = true
        end
        -- What is both made and used is listed once, unless only the made ones are asked for.
        local crafted = {}
        for _, id in ipairs(catalog:products(skills)) do
            if wanted == "crafted" or not listed[id] then
                crafted[#crafted + 1] = id
            end
        end
        groups.crafted, groups.recipes = crafted, catalog:recipeItems(skills)
        return groups
    end

    function picker.rows(decorate)
        local mode, wanted = picker.filter.value(), picker.kind.value()
        local groups = grouped(mode == "mine", wanted)
        local entries, count = {}, 0
        for _, kind in ipairs(groupNames) do
            local titled = false
            for _, id in ipairs((wanted == "all" or wanted == kind) and groups[kind] or {}) do
                if picker.search.matches(catalog:item(id).n) and (mode ~= "priced" or app:auctionPrice(id)) then
                    if wanted == "all" and not titled then
                        titled = true
                        entries[#entries + 1] = { text = headers[kind] or L["MATERIAL_" .. kind:upper()],
                            header = true }
                    end
                    count = count + 1
                    local entry = priceEntry(app, catalog, id)
                    decorate(entry)
                    entries[#entries + 1] = entry
                end
            end
        end
        return entries, count
    end

    -- Shows one item whatever was chosen before.
    function picker.show(id)
        picker.filter.select("all")
        picker.kind.select("all")
        picker.search:SetText(catalog:item(id).n)
    end
    return picker
end

function PricesPage.updateButton(parent, app, catalog, width)
    return Widgets.button(parent, L.UPDATE_PRICES, width, function()
        if app.scan.running then
            app:cancelPriceUpdate()
        else
            app:updatePrices(function(itemId)
                return catalog:item(itemId) ~= nil
            end)
        end
    end)
end

function PricesPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local selected, shownDetail, changed, render

    local function filtered()
        changed = true
        if render then
            render()
        end
    end

    local picker = PricesPage.picker(page, app, catalog, filtered)
    local filter, search = picker.filter, picker.search
    picker.kind:SetPoint("LEFT", filter, "RIGHT", 10, 0)
    search:SetPoint("LEFT", picker.kind, "RIGHT", 16, 0)

    local update = PricesPage.updateButton(page, app, catalog, 140)
    local status = Widgets.text(page, "GameFontDisableSmall")
    status:SetJustifyH("LEFT")
    status:SetWordWrap(true)

    local list = ns.List.new(page)
    list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -4, 6)
    local detail = ns.List.new(page)
    detail.frame:SetPoint("BOTTOMRIGHT", -6, 6)

    Widgets.responsive(function(scale)
        filter:SetPoint("TOPLEFT", 8, -8 * scale)
        update:SetPoint("TOPRIGHT", -8, -8 * scale)
        status:SetPoint("TOPLEFT", 10, -40 * scale)
        status:SetPoint("TOPRIGHT", -10, -40 * scale)
        list.frame:SetPoint("TOPLEFT", 6, -62 * scale)
        detail.frame:SetPoint("TOPLEFT", page, "TOP", 4, -62 * scale)
    end)

    local function detailEntries()
        if not selected then
            return {}
        end
        local item = catalog:item(selected)
        local now, before, beforeTime = app:priceHistory(selected)
        local entries = {}
        local function add(entry)
            entries[#entries + 1] = entry
        end
        local id = selected
        add({ text = Format.quality(item), icon = ns.Game.itemIcon(id), item = id, title = true,
            share = function()
                Browser.shareItem(id, item.n)
            end })
        add({ text = L.PRICE_NOW, right = priced(app:auctionPrice(id), now, before), sub = trend(now, before) })
        if before then
            add({ text = L.PRICE_BEFORE:format(ns.Game.formatTime(beforeTime)), right = Format.money(before) })
        end

        add({ text = L.WHERE_TO_GET, header = true })
        local sources = catalog:itemSources(id)
        for _, source in ipairs(sources) do
            add(Browser.sourceLine(app, catalog, source))
        end
        if #sources == 0 then
            add({ text = L.NO_SOURCES })
        end

        local own = {}
        for _, profession in ipairs(app.professions) do
            own[profession.skillLine or 0] = true
        end
        local function addRecipe(recipeId)
            local recipe = catalog:recipe(recipeId)
            -- Only the character's own professions have a recipe page to open.
            add({
                text = Format.recipeName(catalog, recipe),
                sub = L["SKILL_" .. recipe.s],
                icon = recipe.m and ns.Game.itemIcon(recipe.m) or Browser.LIST_ICON,
                item = recipe.m,
                onClick = own[recipe.s] and function()
                    app:openRequestedRecipe(recipe.s, recipeId)
                end or nil,
            })
        end

        local taught = catalog:teaches(id)
        if taught then
            add({ text = L.PRICE_TEACHES, header = true })
            addRecipe(taught)
        end
        local recipes = catalog:recipesUsing(id)
        if #recipes > 0 then
            add({ text = L.PRICE_USED_IN, header = true })
        end
        for _, recipeId in ipairs(recipes) do
            addRecipe(recipeId)
        end
        return entries
    end

    function render()
        local requested = app:takeRequestedPrice()
        if requested then
            selected, changed = requested, true
            picker.show(selected)
        end

        local shown, first = false, nil
        local entries, count = picker.rows(function(entry)
            local id, name = entry.id, catalog:item(entry.id).n
            first = first or id
            shown = shown or id == selected
            entry.onClick = function()
                selected = id
                render()
            end
            entry.share = function()
                Browser.shareItem(id, name)
            end
        end)
        if not shown then
            selected = first
        end
        for _, entry in ipairs(entries) do
            entry.selected = not entry.header and entry.id == selected
        end

        update:SetText(app.scan.running and L.CANCEL or L.UPDATE_PRICES)
        status:SetText(Browser.priceStatus(app) .. " · " .. L.PRICES_COUNT:format(count))
        list:set(entries, L.NOTHING_FOUND, not changed)
        detail:set(detailEntries(), L.NOTHING_FOUND, selected == shownDetail)
        shownDetail, changed = selected, false
    end

    function page.reset()
        selected, changed = nil, true
        search:SetText("")
    end

    page.update = render
    return page
end
