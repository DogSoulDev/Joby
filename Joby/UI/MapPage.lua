local _, ns = ...

local L, Widgets, Format, Controls = ns.L, ns.Widgets, ns.Format, ns.Controls

local MapPage = {}
ns.MapPage = MapPage

local PANEL_WIDTH = 236
local MAX_PINS = 150

local function pinsFor(catalog, sources)
    local byMap, order, seen = {}, {}, {}
    for _, source in ipairs(sources) do
        local entity = source.key and catalog:entity(source.key)
        if source.location and not source.location.x and not byMap[source.location.map] then
            byMap[source.location.map] = {}
            order[#order + 1] = source.location.map
        end
        -- Many sources share one dungeon entrance, which gets a single pin.
        local entrance = entity and entity.dg
        local icon = entrance and Format.ENTRANCE_ICON or source.icon
        local portrait = not entrance and source.portrait or nil
        local creature = not entrance and source.creature or nil
        for _, spawn in ipairs(source.spots or catalog:positions(entity)) do
            local uiMap = spawn[1]
            if not byMap[uiMap] then
                byMap[uiMap] = {}
                order[#order + 1] = uiMap
            end
            for index = 2, #spawn - 1, 2 do
                local x, y = spawn[index] / 10, spawn[index + 1] / 10
                local spot = table.concat({ uiMap, x, y, source.title }, ":")
                if #byMap[uiMap] < MAX_PINS and not seen[spot] then
                    seen[spot] = true
                    table.insert(byMap[uiMap], {
                        x = x,
                        y = y,
                        icon = icon,
                        portrait = portrait,
                        creature = creature,
                        quest = source.icon == Format.SOURCE_ICONS.quest,
                        title = source.title,
                        detail = Format.coords({ x = x, y = y }),
                    })
                end
            end
        end
    end
    return byMap, order
end

local function difficultyOf(required, profession)
    return profession and ns.Gathering.difficulty(required, profession.rank, profession.bonus)
end

-- Pins of the player's own finds, by map. `hideGrey` leaves out what no longer raises the skill.
local function spotPins(found, profession, hideGrey)
    local byMap, order = {}, {}
    for _, spot in ipairs(found) do
        local level = difficultyOf(spot.required, profession)
        if not (hideGrey and level == "grey") then
            if not byMap[spot.map] then
                byMap[spot.map] = {}
                order[#order + 1] = spot.map
            end
            local detail = { Format.coords(spot), L.SPOT_TIMES:format(spot.times) }
            if level then
                table.insert(detail, 1, Format.difficulty(level))
            end
            if #byMap[spot.map] < MAX_PINS then
                table.insert(byMap[spot.map], {
                    x = spot.x,
                    y = spot.y,
                    icon = spot.item and ns.Game.itemIcon(spot.item) or Format.SOURCE_ICONS.node,
                    color = level and Format.DIFFICULTY_COLORS[level],
                    title = spot.name,
                    detail = table.concat(detail, " · "),
                })
            end
        end
    end
    return byMap, order
end

function MapPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local bar = Controls.professionBar(page, app)
    local mode, target, shownMap, byMap, order = "materials", nil, nil, {}, {}
    local lastSkill, lastRequest, lastList, focus, jump
    local render

    -- The list sits under the profession icons that fill it, and the map to its right.
    local panel = CreateFrame("Frame", nil, page)
    Widgets.responsive(function(scale)
        panel:SetPoint("TOPLEFT", 6, -46 * scale)
    end)
    panel:SetPoint("BOTTOMLEFT", 6, 6)
    panel:SetWidth(PANEL_WIDTH)

    local modes
    modes = Controls.choice(panel, 150, {
        { key = "materials", text = L.MATERIALS },
        { key = "trainers", text = L.TRAINERS },
        { key = "quests", text = L.PROFESSION_QUESTS },
        { key = "rares", text = L.MAP_RARES },
        { key = "spots", text = L.MY_SPOTS },
        { key = "future", text = L.FILTER_FUTURE },
    }, function()
        mode, target = modes.value(), nil
        jump = mode == "spots"
        render()
    end)
    modes:SetPoint("TOPLEFT", 2, 0)

    -- Whether another tab brought the player here, so "back" can still lead there after browsing;
    -- `direct` while what it asked for is still on screen.
    local arrived, direct = false, false
    local back = Widgets.button(panel, L.BACK, 80, function()
        if arrived and (direct or not target) and app:previousTab() then
            arrived, direct, target = false, false, nil
            app:goBack()
            return
        end
        target = nil
        render()
    end)
    back:SetPoint("LEFT", modes, "RIGHT", 8, 0)

    local search = Controls.search(panel, PANEL_WIDTH - 12, function()
        if render then
            render()
        end
    end)

    local list = ns.List.new(panel)
    list.frame:SetPoint("BOTTOMRIGHT")

    local canvas = ns.MapCanvas.new(page)
    Widgets.responsive(function(scale)
        search:SetPoint("TOPLEFT", 8, -28 * scale)
        list.frame:SetPoint("TOPLEFT", 0, -52 * scale)
        canvas.frame:SetPoint("TOPLEFT", panel, "TOPRIGHT", 8, -28 * scale)
        canvas.frame:SetPoint("BOTTOMRIGHT", -6, 18 * scale)
    end)

    local zone = Widgets.dropdown(page, 200, function(_, menu)
        menu:CreateTitle(L.ZONES_WITH_RESULTS)
        for _, uiMap in ipairs(order) do
            menu:CreateRadio(catalog:mapName(uiMap) or tostring(uiMap), function()
                return shownMap == uiMap
            end, function()
                shownMap = uiMap
                render()
            end)
        end
        menu:CreateButton(L.MY_ZONE, function()
            shownMap = ns.Game.playerMap()
            render()
        end)
    end)
    zone:SetPoint("TOPLEFT", panel, "TOPRIGHT", 8, 0)

    local coords = Widgets.text(page, "GameFontHighlightSmall")
    coords:SetPoint("BOTTOMLEFT", panel, "BOTTOMRIGHT", 8, 0)

    local function fit(width)
        local scale = Widgets.textScale()
        local side = ns.Layout.sidePanel(width, scale)
        panel:SetWidth(side)
        modes:SetWidth(side - 80 * scale - 12)
        search:SetWidth(side - 12)
    end
    page:SetScript("OnSizeChanged", function(_, width)
        fit(width)
    end)
    -- Registered after the dropdown and the search box, whose own widths it replaces.
    Widgets.responsive(function()
        fit(page:GetWidth() or 0)
    end)

    local elapsed = 0
    page:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < 0.1 then
            return
        end
        elapsed = 0
        canvas:movePlayer()
        local parts = {}
        local x, y = canvas:playerPosition()
        if x then
            parts[#parts + 1] = L.PLAYER_COORDS:format(x, y)
        end
        local cursorX, cursorY = canvas:cursor()
        if cursorX then
            parts[#parts + 1] = L.CURSOR_COORDS:format(cursorX, cursorY)
        end
        coords:SetText(table.concat(parts, "    "))
    end)

    local function sourcesOf()
        local sources
        if target.zones then
            -- Only what that stretch of skill gathers, not every way to get the item.
            if target.node then
                sources = { { kind = "node", key = "o" .. target.node } }
            else
                sources = {}
                for _, source in ipairs(target.item and catalog:itemSources(target.item) or {}) do
                    if source.kind == "fishing" or source.kind == "skin" and source.level
                        and source.level >= (target.from or 0) and source.level <= (target.to or 0) then
                        sources[#sources + 1] = source
                    end
                end
            end
        elseif target.item then
            sources = catalog:itemSources(target.item)
        elseif target.recipe then
            sources = catalog:recipeSources(target.recipe)
        else
            sources = { { kind = target.kind, key = target.key, quest = target.quest } }
        end
        local lines = {}
        -- An item picked in a dungeon leads with the way in, whatever else drops it.
        local dungeon = target.dungeon and catalog:section("dungeons")[target.dungeon]
        if dungeon then
            lines[1] = Format.entrance(catalog, dungeon)
        end
        for _, source in ipairs(sources) do
            lines[#lines + 1] = Format.source(catalog, source)
        end
        return lines
    end

    local function open(new)
        direct = false
        if new.overview then
            target, focus, byMap, order = nil, nil, {}, {}
            -- Coming from the home page always shows the materials, whatever was open last.
            mode, jump = "materials", false
            modes.select(mode)
            return
        end
        target, focus = new, nil
        if new.spot then
            local here = ns.Game.playerMap()
            local found = ns.Gathering.find(catalog, app.settings.spots, lastSkill, new.spot)
            byMap, order = spotPins(found, app:selectedProfession())
            shownMap = byMap[here] and here or order[1] or shownMap
            return
        end
        local lines = sourcesOf()
        byMap, order = pinsFor(catalog, lines)
        if target.zones then
            shownMap = target.map
            return
        end
        local here = ns.Game.playerMap()
        shownMap = byMap[here] and here or order[1] or shownMap
        if target.key then
            local location = catalog:location(catalog:entity(target.key))
            shownMap = location and location.map or shownMap
        end
        local entrance = target.dungeon and lines[1].location
        if entrance then
            shownMap = entrance.map
            focus = { map = shownMap, title = lines[1].title, detail = Format.coords(entrance) }
        end
    end

    local function overview(skill)
        local entries = {}
        local function add(name, sub, icon, new, tooltip, shown, face)
            if search.matches(name) then
                entries[#entries + 1] = {
                    text = shown or name, sub = sub, icon = icon, tooltip = tooltip,
                    portrait = face and face.portrait, face = face and face.face, creature = face and face.creature,
                    onClick = function()
                        open(new)
                        render()
                    end,
                }
            end
        end
        if mode == "spots" then
            local profession = app:selectedProfession()
            for _, resource in ipairs(ns.Gathering.resources(catalog, app.settings.spots, skill)) do
                local level = difficultyOf(resource.required, profession)
                local sub = L.SPOT_TIMES:format(resource.times)
                if level then
                    sub = Format.difficulty(level) .. " (" .. resource.required .. ") · " .. sub
                end
                add(resource.name, sub, resource.item and ns.Game.itemIcon(resource.item)
                    or Format.SOURCE_ICONS.node, { spot = resource.key, name = resource.name })
            end
        elseif mode == "materials" or mode == "future" then
            local function price(itemId)
                return app:auctionPrice(itemId)
            end
            for _, id in ipairs(catalog:materials(skill)) do
                local future = ns.Advisor.futureItem(catalog, app.character, id, price, ns.Game.itemCount)
                if future == (mode == "future") then
                    local item = catalog:item(id)
                    add(item.n, nil, ns.Game.itemIcon(id), { item = id }, nil, Format.quality(item))
                end
            end
        elseif mode == "rares" then
            for _, enemy in ipairs(catalog:rares(skill, app.character.known)) do
                local line = Format.source(catalog, { kind = "drop", key = enemy.key })
                add(enemy.npc.n, line.sub .. " · " .. L.RECIPE_COUNT:format(#enemy.recipes), line.icon,
                    { key = enemy.key, kind = "drop", enemy = true }, nil, nil, line)
            end
        elseif mode == "trainers" then
            for _, id in ipairs(catalog:trainers(skill)) do
                local npc = catalog:entity("c" .. id)
                local location = catalog:location(npc)
                add(npc.n, location and location.zone, Format.SOURCE_ICONS.trainer,
                    { key = "c" .. id, kind = "trainer" })
            end
        else
            for _, id in ipairs(catalog:quests(skill)) do
                local quest = catalog:section("quests")[id]
                local sub = L.QUEST_REQUIREMENT:format(quest.l, quest.sv or 0)
                local location = quest.g and catalog:location(catalog:entity(quest.g[1]))
                if location and location.zone then
                    sub = Format.color("ffffd100", location.zone) .. " · " .. sub
                end
                add(quest.n, sub, Format.SOURCE_ICONS.quest,
                    { quest = id, kind = "quest", key = quest.g and quest.g[1] })
            end
        end
        return entries
    end

    function render()
        local selected = bar.update()
        local skill = selected and selected.skillLine
        if skill ~= lastSkill then
            lastSkill, target, byMap, order = skill, nil, {}, {}
            jump = mode == "spots"
        end
        if app.mapTarget and app.mapTarget ~= lastRequest then
            lastRequest = app.mapTarget
            open(app.mapTarget)
            arrived, direct = true, true
        end
        shownMap = shownMap or ns.Game.playerMap()

        local entries, empty = {}, L.NOTHING_FOUND
        local profession, own = selected, {}
        if target and target.spot then
            -- Found again on every redraw: something may have been gathered meanwhile.
            byMap, order = spotPins(ns.Gathering.find(catalog, app.settings.spots, skill, target.spot), profession)
            entries[1] = { text = target.name, header = true }
            for _, uiMap in ipairs(order) do
                entries[#entries + 1] = {
                    text = catalog:mapName(uiMap) or ns.Game.mapName(uiMap) or tostring(uiMap),
                    sub = L.SPOT_PLACES:format(#byMap[uiMap]),
                    icon = byMap[uiMap][1].icon,
                    onClick = function()
                        shownMap = uiMap
                        render()
                    end,
                }
            end
        elseif target and target.zones then
            entries[1] = { text = target.title, header = true }
            entries[2] = { text = L.GUIDE_WHERE, header = true }
            for _, place in ipairs(target.zones) do
                local line = ns.Browser.zoneLine(catalog, place)
                line.selected = place.map == shownMap
                line.onClick = function()
                    shownMap = place.map
                    render()
                end
                entries[#entries + 1] = line
            end
        elseif target then
            local title = target.item and Format.quality(catalog:item(target.item))
                or target.recipe and Format.recipeName(catalog, catalog:recipe(target.recipe))
            if title then
                entries[#entries + 1] = { text = title, header = true }
            end
            for _, line in ipairs(sourcesOf()) do
                line.tooltip = { line.text, line.sub, line.reliability }
                line.onClick = line.location and function()
                    shownMap = line.location.map
                    focus = line.title and line.location.x
                        and { map = shownMap, title = line.title, detail = Format.coords(line.location) }
                    render()
                end
                entries[#entries + 1] = line
            end
            if target.enemy then
                for _, enemy in ipairs(catalog:rares(skill, app.character.known)) do
                    if enemy.key == target.key then
                        entries[#entries + 1] = { text = L.MISSING_RECIPES, header = true }
                        for _, drop in ipairs(enemy.recipes) do
                            local detail = L.SKILL_NEEDED:format(drop.recipe.l)
                            if drop.chance > 0 then
                                detail = detail .. " · " .. L.CHANCE:format(drop.chance)
                            end
                            entries[#entries + 1] = {
                                text = Format.recipeName(catalog, drop.recipe),
                                sub = detail,
                                icon = ns.Game.itemIcon(drop.item),
                                onClick = function()
                                    open({ recipe = drop.id })
                                    render()
                                end,
                            }
                        end
                    end
                end
            end
            empty = L.NO_SOURCES
        elseif skill then
            entries = overview(skill)
            if mode == "rares" then
                empty = L.NO_RARES
            elseif mode == "future" and (search:GetText() or "") == "" then
                empty = L.NO_FUTURE
            end
            local found = ns.Gathering.find(catalog, app.settings.spots, skill)
            if mode == "spots" then
                byMap, order = spotPins(found, profession, app.settings.hideGrey)
                own = byMap
                empty = ns.Professions.GATHER_KIND[skill] and L.NO_SPOTS or L.NO_SPOTS_PROFESSION
                -- Entering the view goes to where there is something to see.
                if jump then
                    jump = false
                    local here = ns.Game.playerMap()
                    shownMap = byMap[here] and here or order[1] or shownMap
                end
            elseif app.settings.showSpots then
                own = spotPins(found, profession, app.settings.hideGrey)
            end
        end
        back:SetShown(target ~= nil or arrived and app:previousTab() ~= nil)
        -- Scroll back to the top only when the list shows something else.
        local showing = target or mode
        list:set(entries, empty, showing == lastList)
        lastList = showing
        local name = shownMap and (catalog:mapName(shownMap) or ns.Game.mapName(shownMap))
        zone:OverrideText(name or L.ZONE)
        local pins = (target and byMap or own)[shownMap] or {}
        local point = focus and focus.map == shownMap and focus or pins[1]
        local sub = point and (point.title .. " · " .. point.detail)
        if not target and point then
            sub = L.SPOT_PLACES:format(#pins)
        end
        canvas:show(shownMap, pins, { title = name, sub = sub })
    end

    function page.reset()
        target, focus, byMap, order = nil, nil, {}, {}
        arrived, direct = false, false
        jump = mode == "spots"
        search:SetText("")
    end

    page.update = render
    return page
end
