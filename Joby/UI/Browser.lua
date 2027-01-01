local _, ns = ...

local Widgets, Controls = ns.Widgets, ns.Controls

-- Layout shared by the views of the professions tab: profession bar, toolbar, list and detail.
local Browser = {}
ns.Browser = Browser

Browser.LIST_ICON = "Interface\\Icons\\INV_Misc_Note_01"

-- The views of a profession as sub-tabs at the end of the profession bar; returns their redraw.
local function viewSwitch(bar, app, catalog)
    local buttons, previous = {}, nil
    for _, view in ipairs({ "list", "recipes", "guide", "learn" }) do
        local button = Widgets.button(bar, "", 92, function()
            ns.Game.playSound("IG_CHARACTER_INFO_TAB")
            if view == "list" then
                app:showList(true)
            else
                app:showProfession(app.skill, view)
            end
        end, 24)
        if previous then
            button:SetPoint("RIGHT", previous, "LEFT", -4, 0)
        else
            button:SetPoint("RIGHT", 0, 0)
        end
        button.line = button:CreateTexture(nil, "OVERLAY")
        button.line:SetColorTexture(1, 0.82, 0, 1)
        button.line:SetHeight(3)
        button.line:SetPoint("BOTTOMLEFT", 4, -3)
        button.line:SetPoint("BOTTOMRIGHT", -4, -3)
        buttons[view], previous = button, button
    end
    return function()
        local active = app.listOpen and "list" or app.professionView
        for view, button in pairs(buttons) do
            button:SetText(view == "list" and ns.L.VIEW_LIST:format(#ns.Shopping.recipes(catalog, app.character.list))
                or ns.L["VIEW_" .. view:upper()])
            button.line:SetShown(view == active)
            if view == active then
                button:LockHighlight()
            else
                button:UnlockHighlight()
            end
        end
    end, buttons.list
end

-- Auction prices and their button, in the same place on every view; returns their redraw.
local function priceBar(page, app, catalog)
    local L = ns.L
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
    priceTime:SetJustifyH("LEFT")
    priceTime:SetWordWrap(false)
    Widgets.responsive(function(scale)
        update:SetPoint("TOPRIGHT", -8, -42 * scale)
        priceTime:SetPoint("TOPLEFT", 8, -47 * scale)
        -- Cut short before it runs under the button.
        priceTime:SetPoint("TOPRIGHT", update, "TOPLEFT", -8, -5 * scale)
    end)

    local function status()
        local scan = app.scan
        if scan.running then
            if scan.total > 0 then
                return L.SCAN_PROGRESS:format(math.floor(scan.done / scan.total * 100))
            end
            return L.SCAN_WAITING
        elseif scan.error == "closed" then
            return ns.Format.color("ffff4040", L.SCAN_CLOSED)
        elseif scan.error == "throttled" then
            return ns.Format.color("ffff4040", L.SCAN_THROTTLED)
        end
        local time = app:pricesTime()
        return time and L.PRICES_FROM:format(ns.Game.formatTime(time)) or L.PRICES_NEVER
    end
    return function()
        update:SetText(app.scan.running and L.CANCEL or L.UPDATE_PRICES)
        priceTime:SetText(status())
    end
end

function Browser.create(parent, app, top, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page.bar = Controls.professionBar(page, app)
    local update = page.bar.update
    local switch, leftmost = viewSwitch(page.bar, app, catalog)
    local prices = priceBar(page, app, catalog)
    page.bar.update = function()
        switch()
        prices()
        local selected = update()
        -- A long name is cut short before it reaches the sub-tabs.
        page.bar.text:SetPoint("RIGHT", leftmost, "LEFT", -8, 0)
        return selected
    end

    page.status = Widgets.text(page, "GameFontHighlightSmall")
    page.status:SetJustifyH("LEFT")
    page.status:SetWordWrap(false)

    page.list = ns.List.new(page)
    page.list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -4, 6)

    page.detail = ns.List.new(page)
    page.detail.frame:SetPoint("BOTTOMRIGHT", -6, 6)

    Widgets.responsive(function(scale)
        page.status:SetPoint("TOPLEFT", 8, (18 - top) * scale)
        page.status:SetPoint("TOPRIGHT", -8, (18 - top) * scale)
        page.list.frame:SetPoint("TOPLEFT", 6, -top * scale)
        page.detail.frame:SetPoint("TOPLEFT", page, "TOP", 4, -top * scale)
    end)
    return page
end

local CHAT_LIMIT = 255
local METHODS = { vendor = "BUY_VENDOR", auction = "BUY_AUCTION", craft = "CRAFT_IT" }

function Browser.shareItem(itemId, name)
    ns.Game.writeChat(ns.Game.itemLink(itemId) or "[" .. name .. "]")
end

function Browser.pricing(app, catalog)
    return ns.Pricing.new(catalog, function(itemId)
        return app:auctionPrice(itemId)
    end, function(recipeId)
        return app.character.yields[recipeId] or catalog:recipe(recipeId).c or 1
    end)
end

-- A source as a list line that opens the map when the place is known.
function Browser.sourceLine(app, catalog, source)
    local L = ns.L
    local line = ns.Format.source(catalog, source)
    line.tooltip = { line.text, line.sub, line.reliability }
    if line.location then
        line.tooltip[#line.tooltip + 1] = L.CLICK_FOR_MAP
        line.right = L.MAP_SHORT
        local key, kind, quest = line.key, source.kind, source.quest
        line.onClick = function()
            app:showOnMap({ key = key, kind = kind, quest = quest })
        end
    end
    return line
end

-- A gathering zone of the guide as a list line.
function Browser.zoneLine(catalog, zone)
    local L, Format = ns.L, ns.Format
    local level = zone.level and L.GUIDE_ZONE_LEVEL:format(zone.level)
    if not zone.safe then
        level = Format.color("ffff4040", L.GUIDE_ZONE_DANGER:format(zone.level))
    end
    return {
        text = catalog:mapName(zone.map) or "?",
        sub = level,
        right = zone.count and L.GUIDE_SPOTS:format(zone.count) or nil,
        icon = zone.safe and Format.ZONE_ICON or Format.DANGER_ICON,
        tooltip = { catalog:mapName(zone.map) or "?", L.CLICK_FOR_MAP },
    }
end

-- The first place an item can be obtained, in one line.
local function whereToGet(catalog, itemId)
    local sources = catalog:itemSources(itemId)
    if not sources[1] then
        return ns.L.NO_SOURCES
    end
    local line = ns.Format.source(catalog, sources[1])
    local text = line.text
    if line.location and line.location.zone then
        text = text .. " · " .. line.location.zone
    end
    if sources[1].anywhere then
        text = text .. " · " .. ns.L.FISH_ANYWHERE
    end
    if #sources > 1 then
        text = text .. " · " .. ns.L.MORE_SOURCES:format(#sources - 1)
    end
    return text
end

-- The row that puts a recipe on the shopping list, with a button to take one off.
function Browser.listRow(app, recipeId)
    local listed = app.character.list[recipeId]
    return {
        text = ns.L.LIST_ADD,
        sub = listed and ns.L.LIST_COUNT:format(listed) or nil,
        icon = Browser.LIST_ICON,
        highlight = listed ~= nil,
        onClick = function()
            app:addToList(recipeId, 1)
        end,
        button = listed and { text = "-1", onClick = function()
            app:addToList(recipeId, -1)
        end } or nil,
    }
end

-- One row per material: what is owned, the cheapest way to get it and where.
function Browser.reagentRows(app, catalog, recipe, calculator)
    local L, Format = ns.L, ns.Format
    local rows, reagents = {}, recipe.re or {}
    for index = 1, #reagents, 2 do
        local id, need = reagents[index], reagents[index + 1]
        local item = catalog:item(id)
        local have = ns.Game.itemCount(id)
        local unit, method = calculator:unitCost(id)
        local price = unit and (L[METHODS[method]] .. ": " .. Format.money(unit)) or L.PRICE_UNKNOWN
        local where = whereToGet(catalog, id)
        rows[#rows + 1] = {
            text = Format.quality(item),
            sub = price .. "\n" .. where,
            right = Format.color(have >= need and "ff20ff20" or "ffff4040", have .. "/" .. need),
            icon = ns.Game.itemIcon(id),
            item = id,
            tooltip = { L.HAVE_NEED .. ": " .. have .. "/" .. need, price, where, L.CLICK_FOR_MAP },
            onClick = function()
                app:showOnMap({ item = id })
            end,
            share = function()
                Browser.shareItem(id, item.n)
            end,
        }
    end
    return rows
end

-- Recipe and reagents as clickable links, as many as fit in one chat message.
local function recipeText(catalog, recipeId)
    local recipe = catalog:recipe(recipeId)
    local reagents = recipe.re or {}
    local names, links = {}, {}
    for index = 1, #reagents, 2 do
        local id, count = reagents[index], reagents[index + 1]
        names[#names + 1] = count .. "x " .. catalog:item(id).n
        links[#links + 1] = ns.Game.itemLink(id)
    end
    local title = recipe.m and ns.Game.itemLink(recipe.m) or ns.Game.spellLink(recipeId)
        or "[" .. recipe.n .. "]"
    local function compose()
        return ns.L.SHARE_RECIPE_TEXT:format(title, table.concat(names, ", "))
    end
    local text = compose()
    for index = 1, #names do
        local plain = names[index]
        local link = ns.Game.itemLink(reagents[index * 2 - 1])
        if link then
            names[index] = reagents[index * 2] .. "x " .. link
            if #compose() > CHAT_LIMIT then
                names[index] = plain
            else
                text = compose()
            end
        end
    end
    return text
end

function Browser.shareMenu(owner, catalog, recipeId)
    local recipe = catalog:recipe(recipeId)
    local L, Format = ns.L, ns.Format
    -- Requested now so the links are ready when an option is chosen.
    local teaching = recipe.i and recipe.i[1]
    if recipe.m then
        ns.Game.loadItem(recipe.m)
    end
    if teaching then
        ns.Game.loadItem(teaching)
    end
    for index = 1, #(recipe.re or {}), 2 do
        ns.Game.loadItem(recipe.re[index])
    end
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle(Format.recipeName(catalog, recipe))
        menu:CreateButton(L.SHARE_RECIPE, function()
            ns.Game.writeChat(recipeText(catalog, recipeId))
        end)
        menu:CreateButton(L.SHARE_SOURCE, function()
            local source = catalog:recipeSources(recipeId)[1]
            local where = L.NO_SOURCES
            if source then
                -- Coin icons cannot be typed in chat, so the price is left out.
                source.price = nil
                local line = Format.source(catalog, source)
                local text = line.sub ~= "" and (line.text .. " - " .. line.sub) or line.text
                where = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            end
            local product = teaching or recipe.m
            local title = product and ns.Game.itemLink(product) or ns.Game.spellLink(recipeId)
                or "[" .. recipe.n .. "]"
            ns.Game.writeChat(L.SHARE_SOURCE_TEXT:format(title, where))
        end)
    end)
end
