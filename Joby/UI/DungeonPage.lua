local _, ns = ...

local L, Widgets, Format, Controls, Browser = ns.L, ns.Widgets, ns.Format, ns.Controls, ns.Browser

local DungeonPage = {}
ns.DungeonPage = DungeonPage

local DUNGEON_ICON = "Interface\\Minimap\\Dungeon"
local RAID_ICON = "Interface\\Minimap\\Raid"
local ENTRANCE_ICON = "Interface\\Minimap\\Dungeon"

local function skillNames(skills)
    local names = {}
    for index, skill in ipairs(skills) do
        names[index] = L["SKILL_" .. skill]
    end
    return table.concat(names, ", ")
end

local function subtitle(dungeon)
    local parts = {}
    if dungeon.l > 0 then
        parts[#parts + 1] = L.LEVEL:format(dungeon.l)
    end
    parts[#parts + 1] = dungeon.raid and L.RAID or L.DUNGEON_KIND
    return table.concat(parts, " · ")
end

function DungeonPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local selected, entrance, lastShown, render = nil, 1, nil, nil
    local function refresh()
        if render then
            render()
        end
    end

    local filter = Controls.choice(page, 180, {
        { key = "all", text = L.FILTER_EVERYTHING },
        { key = "mine", text = L.FILTER_MINE },
        { key = "recipes", text = L.FILTER_RECIPES },
    }, refresh)
    filter:SetPoint("TOPLEFT", 8, -8)

    local search = Controls.search(page, 160, refresh)
    search:SetPoint("LEFT", filter, "RIGHT", 16, 0)

    local back = Widgets.button(page, L.BACK, 80, function()
        selected = nil
        search:SetText("")
        refresh()
    end)
    back:SetPoint("TOPRIGHT", -6, -6)

    local list = ns.List.new(page)
    local canvas = ns.MapCanvas.new(page)
    canvas.frame:SetPoint("TOPLEFT", 6, -40)
    canvas.frame:SetPoint("BOTTOMRIGHT", list.frame, "BOTTOMLEFT", -6, 0)

    local function place(width)
        list.frame:ClearAllPoints()
        list.frame:SetPoint("TOPRIGHT", -6, -40)
        list.frame:SetPoint("BOTTOMRIGHT", -6, 6)
        -- The list carries the information here, so it gets more room than beside the zone map.
        list.frame:SetWidth(math.max(ns.Layout.sidePanel(width), math.floor(width * 0.46)))
    end
    place(page:GetWidth() or 0)
    page:SetScript("OnSizeChanged", function(_, width)
        place(width)
        list:draw()
    end)

    local function mine()
        local skills = {}
        for _, profession in ipairs(app.professions) do
            if profession.skillLine then
                skills[profession.skillLine] = true
            end
        end
        return skills
    end

    local function itemEntry(itemId, chance, extra)
        local item = catalog:item(itemId)
        if not item then
            return nil
        end
        local recipeId = catalog:teaches(itemId)
        local recipe = recipeId and catalog:recipe(recipeId)
        local skills = catalog:usedBy(itemId)
        local mode = filter.value()
        if mode == "recipes" and not recipe then
            return nil
        end
        if mode == "mine" then
            local own = mine()
            local wanted = recipe and own[recipe.s] or false
            for _, skill in ipairs(skills) do
                wanted = wanted or own[skill]
            end
            if not wanted then
                return nil
            end
        end
        local detail = {}
        if recipe then
            detail[#detail + 1] = L.RECIPE_OF:format(L["SKILL_" .. recipe.s])
            if recipe.l > 0 then
                detail[#detail + 1] = L.SKILL_NEEDED:format(recipe.l)
            end
        elseif #skills > 0 then
            detail[#detail + 1] = L.MATERIAL_OF:format(skillNames(skills))
        end
        if extra then
            detail[#detail + 1] = extra
        end
        if chance and chance > 0 then
            detail[#detail + 1] = L.CHANCE:format(chance)
        end
        local sub = table.concat(detail, " · ")
        return {
            text = Format.quality(item),
            sub = sub,
            right = recipeId and app.character.known[recipeId] and Format.color("ff20ff20", L.KNOWN) or "",
            icon = ns.Game.itemIcon(itemId),
            tooltip = { item.n, sub, L.CLICK_FOR_MAP },
            onClick = function()
                app:showOnMap({ item = itemId })
            end,
            share = function()
                Browser.shareItem(itemId, item.n)
            end,
        }
    end

    local function addItems(entries, pairsList)
        local found = 0
        for index = 1, #(pairsList or {}), 2 do
            local entry = itemEntry(pairsList[index], pairsList[index + 1])
            if entry then
                entries[#entries + 1] = entry
                found = found + 1
            end
        end
        return found
    end

    local function section(entries, title, pairsList)
        entries[#entries + 1] = { text = title, header = true }
        if addItems(entries, pairsList) == 0 then
            entries[#entries] = nil
        end
    end

    local function detail(dungeon)
        local entries = { { text = dungeon.n, sub = subtitle(dungeon), header = true } }
        local points = dungeon.x or {}
        for index = 1, #points, 3 do
            local map = catalog:mapName(points[index])
            local number = (index + 2) / 3
            entries[#entries + 1] = {
                text = L.ENTRANCE:format(map or ""),
                sub = Format.coords({ x = points[index + 1] / 10, y = points[index + 2] / 10 }),
                icon = ENTRANCE_ICON,
                selected = #points > 3 and number == entrance,
                onClick = function()
                    entrance = number
                    refresh()
                end,
            }
        end

        for _, boss in ipairs(dungeon.b or {}) do
            entries[#entries + 1] = { text = boss.n, header = true }
            if addItems(entries, boss.i) == 0 then
                entries[#entries + 1] = { text = Format.color("ff9d9d9d", L.BOSS_NOTHING) }
            end
        end
        section(entries, L.TRASH, dungeon.t)
        section(entries, L.SOURCE_SKIN, dungeon.s)

        if dungeon.g then
            entries[#entries + 1] = { text = L.GATHERING, header = true }
            for _, objectId in ipairs(dungeon.g) do
                local object = catalog:entity("o" .. objectId)
                if object then
                    entries[#entries + 1] = {
                        text = object.n,
                        sub = object.sk and object.sk > 0 and L.SKILL_NEEDED:format(object.sk) or nil,
                        icon = Format.SOURCE_ICONS[object.k == "f" and "fishing" or "node"],
                    }
                end
            end
        end
        if dungeon.tr then
            entries[#entries + 1] = { text = L.TRAINERS, header = true }
            for _, npcId in ipairs(dungeon.tr) do
                local npc = catalog:entity("c" .. npcId)
                if npc then
                    entries[#entries + 1] = { text = npc.n, sub = npc.s, icon = Format.SOURCE_ICONS.trainer }
                end
            end
        end
        if dungeon.q then
            entries[#entries + 1] = { text = L.PROFESSION_REWARDS, header = true }
            local found = 0
            for _, reward in ipairs(dungeon.q) do
                local quest = catalog:section("quests")[reward[1]]
                local entry = quest and itemEntry(reward[2], nil, L.QUEST_REWARD:format(quest.n))
                if entry then
                    entries[#entries + 1] = entry
                    found = found + 1
                end
            end
            if found == 0 then
                entries[#entries] = nil
            end
        end
        return entries
    end

    local function matches(dungeon)
        if search.matches(dungeon.n) then
            return true
        end
        for _, boss in ipairs(dungeon.b or {}) do
            if search.matches(boss.n) then
                return true
            end
        end
        return false
    end

    local function overview()
        local entries = {}
        for _, found in ipairs(catalog:dungeons()) do
            local id, dungeon = found.id, found.dungeon
            if matches(dungeon) then
                entries[#entries + 1] = {
                    text = dungeon.n,
                    sub = subtitle(dungeon),
                    icon = dungeon.raid and RAID_ICON or DUNGEON_ICON,
                    onClick = function()
                        selected, entrance = id, 1
                        search:SetText("")
                        refresh()
                    end,
                }
            end
        end
        return entries
    end

    local function showMap(dungeon)
        local points = dungeon and dungeon.x
        if not points then
            local here = C_Map.GetBestMapForUnit("player")
            return canvas:show(here, {}, { title = here and catalog:mapName(here),
                sub = dungeon and L.NO_ENTRANCE or L.SELECT_DUNGEON })
        end
        local first = (math.min(entrance, #points / 3) - 1) * 3 + 1
        local uiMap = points[first]
        local pins = {}
        for index = 1, #points, 3 do
            if points[index] == uiMap then
                local x, y = points[index + 1] / 10, points[index + 2] / 10
                pins[#pins + 1] = { x = x, y = y, icon = ENTRANCE_ICON, title = dungeon.n,
                    detail = Format.coords({ x = x, y = y }) }
            end
        end
        local coords = Format.coords({ x = points[first + 1] / 10, y = points[first + 2] / 10 })
        canvas:show(uiMap, pins, { title = catalog:mapName(uiMap), sub = dungeon.n .. " · " .. coords })
    end

    function render()
        local dungeon = selected and catalog:section("dungeons")[selected]
        back:SetShown(dungeon ~= nil)
        search:SetShown(dungeon == nil)
        local showing = dungeon and selected or "overview"
        list:set(dungeon and detail(dungeon) or overview(), L.NOTHING_FOUND, showing == lastShown)
        lastShown = showing
        showMap(dungeon)
    end

    page.update = render
    return page
end
