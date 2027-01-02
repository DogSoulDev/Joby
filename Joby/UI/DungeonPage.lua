local _, ns = ...

local L, Widgets, Format, Controls, Browser = ns.L, ns.Widgets, ns.Format, ns.Controls, ns.Browser

local Dungeons = ns.Dungeons

local DungeonPage = {}
ns.DungeonPage = DungeonPage

local DUNGEON_ICON = "Interface\\LFGFrame\\LFGIcon-Dungeon"
local RAID_ICON = "Interface\\LFGFrame\\LFGIcon-Raid"
local ENTRANCE_ICON = Format.ENTRANCE_ICON
local BOSS_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local GREEN, GREY, BLUE = "ff20ff20", "ff9d9d9d", "ff00ccff"

local LEVEL_BANDS = Dungeons.LEVEL_BANDS
-- Orgrimmar, Thunder Bluff and Undercity.
local HORDE_CITIES = { [1454] = true, [1456] = true, [1458] = true }
-- Herbalism, skinning and fishing have no recipes to read.
local NO_RECIPES = { [182] = true, [393] = true, [356] = true }

-- The part of a loading screen that shows the place at 16:9, without the logo and the bars.
-- Classic ones are square images stretched to 4:3; the newer ones are letterboxed 16:9.
local CLASSIC_CROP = { 0.12, 0.88, 0.232, 0.802 }
local WIDE_CROP = { 0.157, 0.843, 0.158, 0.842 }

local function artOf(dungeon)
    if dungeon.p then
        return dungeon.p, dungeon.pw and WIDE_CROP or CLASSIC_CROP
    end
    return dungeon.raid and RAID_ICON or DUNGEON_ICON, { 0, 1, 0, 1 }
end

local function skillNames(skills)
    local names = {}
    for index, skill in ipairs(skills) do
        names[index] = L["SKILL_" .. skill]
    end
    return table.concat(names, ", ")
end

-- Short hand-written advice on reaching the bosses.
local function tipOf(id)
    return rawget(L, "DUNGEON_TIP_" .. id)
end

local function levelText(dungeon)
    if dungeon.l <= 0 then
        return nil
    end
    return L.LEVEL:format(dungeon.lm and (dungeon.l .. "-" .. dungeon.lm) or dungeon.l)
end

local function join(...)
    local parts = {}
    for index = 1, select("#", ...) do
        local part = select(index, ...)
        if part then
            parts[#parts + 1] = part
        end
    end
    return table.concat(parts, " · ")
end

function DungeonPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    -- selected: dungeon id (nil for the list of all); pick: which part of it is shown.
    local selected, pick, entrance, mapView, lastShown, render = nil, "all", 1, false, nil, nil
    local function refresh()
        if render then
            render()
        end
    end

    local function box(owner)
        local frame = CreateFrame("Frame", nil, owner)
        frame:SetAllPoints()
        return frame
    end

    -- nil shows what any of the character's professions can use.
    local only
    local bar = Controls.professionBar(page, app, {
        get = function()
            return only
        end,
        set = function(skill)
            only = skill
            if skill then
                app:preferProfession(skill)
            end
            refresh()
        end,
    })

    local function below()
        local frame = CreateFrame("Frame", nil, page)
        frame:SetPoint("BOTTOMRIGHT")
        Widgets.responsive(function(scale)
            frame:SetPoint("TOPLEFT", 0, -40 * scale)
        end)
        return frame
    end

    local overviewBox, detailBox = below(), below()
    local lootBox, mapBox = box(detailBox), box(detailBox)

    local function open(id, showMap)
        selected, pick, entrance, mapView = id, "all", 1, showMap or false
        refresh()
    end

    -- List of all dungeons.
    local kind = Controls.choice(overviewBox, 150, {
        { key = "all", text = L.FILTER_ANY_KIND },
        { key = "dungeon", text = L.FILTER_DUNGEONS },
        { key = "raid", text = L.FILTER_RAIDS },
    }, refresh)
    kind:SetPoint("TOPLEFT", 8, -8)

    local levelOptions = { { key = 0, text = L.FILTER_ANY_LEVEL } }
    for index, band in ipairs(LEVEL_BANDS) do
        levelOptions[#levelOptions + 1] = { key = index, text = L.LEVEL_BAND:format(band[1], band[2]) }
    end
    local levels = Controls.choice(overviewBox, 160, levelOptions, refresh)
    levels:SetPoint("LEFT", kind, "RIGHT", 8, 0)

    local search = Controls.search(overviewBox, 160, refresh)
    search:SetPoint("LEFT", levels, "RIGHT", 16, 0)

    local all = ns.List.new(overviewBox)
    Widgets.responsive(function(scale)
        all.frame:SetPoint("TOPLEFT", 6, -40 * scale)
    end)
    all.frame:SetPoint("BOTTOMRIGHT", -6, 6)

    -- One dungeon.
    local back = Widgets.button(detailBox, L.BACK, 80, function()
        selected = nil
        refresh()
    end)
    back:SetPoint("TOPRIGHT", -6, -7)

    local function step(direction)
        local order = catalog:dungeons()
        for index, found in ipairs(order) do
            if found.id == selected then
                return open(order[(index - 1 + direction) % #order + 1].id, mapView)
            end
        end
    end
    local toggle = Widgets.button(detailBox, L.MAP_BUTTON, 80, function()
        mapView = not mapView
        refresh()
    end)
    toggle:SetPoint("RIGHT", back, "LEFT", -8, 0)

    local following = Widgets.button(detailBox, ">", 28, function()
        step(1)
    end)
    following:SetPoint("RIGHT", toggle, "LEFT", -12, 0)
    local previous = Widgets.button(detailBox, "<", 28, function()
        step(-1)
    end)
    previous:SetPoint("RIGHT", following, "LEFT", -2, 0)

    local filter = Controls.choice(detailBox, 170, {
        { key = "mine", text = L.FILTER_MINE },
        { key = "recipes", text = L.FILTER_RECIPES },
        { key = "missing", text = L.FILTER_TO_LEARN },
    }, refresh)
    filter:SetPoint("TOPLEFT", 8, -7)

    local picture = detailBox:CreateTexture(nil, "ARTWORK")
    local title = Widgets.text(detailBox, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", picture, "TOPRIGHT", 10, -4)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    local info = Widgets.text(detailBox, "GameFontHighlight")
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    info:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -6)
    info:SetJustifyH("LEFT")
    info:SetWordWrap(false)

    local bosses = ns.List.new(detailBox)
    bosses.frame:SetPoint("TOPLEFT", 6, -92)
    bosses.frame:SetPoint("BOTTOMLEFT", 6, 6)

    local loot = ns.List.new(lootBox)
    loot.frame:SetPoint("TOPLEFT", bosses.frame, "TOPRIGHT", 8, 0)
    loot.frame:SetPoint("BOTTOMRIGHT", detailBox, "BOTTOMRIGHT", -6, 6)

    local canvas = ns.MapCanvas.new(mapBox)
    canvas.frame:SetPoint("TOPLEFT", bosses.frame, "TOPRIGHT", 8, 0)
    canvas.frame:SetPoint("BOTTOMRIGHT", detailBox, "BOTTOMRIGHT", -6, 6)

    local function place(width)
        local scale = Widgets.textScale()
        bosses.frame:SetWidth(math.max(220 * scale, math.min(340 * scale, math.floor(width * 0.36))))
        local art = math.max(96 * scale, math.min(160 * scale, math.floor(width * 0.15)))
        local height = math.floor(art * 9 / 16 + 0.5)
        picture:SetSize(art, height)
        picture:SetPoint("TOPLEFT", 8, -38 * scale)
        title:SetPoint("TOPRIGHT", -8, -38 * scale - 4)
        bosses.frame:SetPoint("TOPLEFT", 6, -38 * scale - height - 8)
    end
    Widgets.responsive(function()
        place(page:GetWidth() or 0)
    end)
    page:SetScript("OnSizeChanged", function(_, width)
        place(width)
        all:draw()
        bosses:draw()
        loot:draw()
    end)

    local function query()
        local skills = Dungeons.skills(app.professions)
        if only and skills[only] then
            skills = { [only] = true }
        end
        return { skills = skills, known = app.character.known, mode = filter.value() }
    end

    -- Until a profession's window has been read, nothing says which of its recipes are learned.
    local function unread(own)
        local rows = {}
        for _, profession in ipairs(app.professions) do
            local skill = profession.skillLine
            if skill and own.skills[skill] and not app.character.read[skill] and not NO_RECIPES[skill] then
                rows[#rows + 1] = { text = Format.color("ffffd100", L.OPEN_PROFESSION:format(profession.name)) }
            end
        end
        return rows
    end

    local function gather(own, drops, skins)
        return Dungeons.loot(catalog, own, drops, skins)
    end

    local function forYou(count)
        return count > 0 and Format.color(GREEN, L.FOR_YOU:format(count)) or nil
    end

    local function itemEntry(found, extra)
        local item = catalog:item(found.id)
        local recipe = found.recipe
        local detail = {}
        detail[#detail + 1] = Format.rarity(item.q)
        if recipe then
            detail[#detail + 1] = L.RECIPE_OF:format(L["SKILL_" .. recipe.s])
            if recipe.l > 0 then
                detail[#detail + 1] = L.SKILL_NEEDED:format(recipe.l)
            end
        elseif #found.skills > 0 then
            detail[#detail + 1] = L.MATERIAL_OF:format(skillNames(found.skills))
        end
        if found.skinned then
            detail[#detail + 1] = L.SOURCE_SKIN
        end
        if extra then
            detail[#detail + 1] = extra
        end
        if found.chance and found.chance > 0 then
            detail[#detail + 1] = L.CHANCE:format(found.chance)
        elseif found.chance == 0 and not extra then
            detail[#detail + 1] = L.UNCONFIRMED_DROP
        end
        local sub = table.concat(detail, " · ")
        local mark = found.known and Format.color(GREY, L.KNOWN_ALREADY)
            or Format.color(GREEN, recipe and L.NOT_LEARNED or L.YOURS)
        local dungeonId = selected
        return {
            text = found.known and Format.color(GREY, item.n) or Format.quality(item),
            sub = sub,
            right = mark,
            highlight = not found.known,
            icon = ns.Game.itemIcon(found.id),
            tooltip = { Format.quality(item), sub, L.CLICK_FOR_MAP },
            onClick = function()
                app:showOnMap({ item = found.id, dungeon = dungeonId })
            end,
            share = function()
                Browser.shareItem(found.id, item.n)
            end,
        }
    end

    local function creatureOf(boss)
        return boss.c and { c = boss.c, m = boss.m, name = boss.n } or nil
    end

    local function portraitOf(boss)
        return function(texture)
            return ns.Game.portrait(texture, boss, function()
                if page:IsShown() then
                    refresh()
                end
            end)
        end
    end

    local function bossLevel(boss)
        return boss.l and L.LEVEL:format(boss.l) or nil
    end

    local function itemRows(found, extra)
        local rows = {}
        for index, entry in ipairs(found) do
            rows[index] = itemEntry(entry, extra)
        end
        return rows
    end

    local function append(rows, more)
        for _, entry in ipairs(more) do
            rows[#rows + 1] = entry
        end
    end

    local function questRows(own, dungeon)
        local rows = {}
        for _, reward in ipairs(dungeon.q or {}) do
            local quest = catalog:section("quests")[reward[1]]
            if quest then
                append(rows, itemRows(gather(own, { reward[2], 0 }), L.QUEST_REWARD:format(quest.n)))
            end
        end
        return rows
    end

    local function gatheringRows(own, dungeon)
        local rows, kinds = {}, {}
        for skill in pairs(own.skills) do
            kinds[ns.Professions.GATHER_KIND[skill] or ""] = true
        end
        for _, objectId in ipairs(dungeon.g or {}) do
            local object = catalog:entity("o" .. objectId)
            if object and kinds[object.k] then
                rows[#rows + 1] = {
                    text = object.n,
                    sub = object.sk and object.sk > 0 and L.SKILL_NEEDED:format(object.sk) or nil,
                    icon = Format.GATHER_ICONS[object.k] or Format.SOURCE_ICONS.node,
                }
            end
        end
        return rows
    end

    local function trainerRows(own, dungeon)
        local rows, teachers = {}, {}
        for skill in pairs(own.skills) do
            for _, npcId in ipairs(catalog:trainers(skill)) do
                teachers[npcId] = true
            end
        end
        for _, npcId in ipairs(dungeon.tr or {}) do
            local npc = catalog:entity("c" .. npcId)
            if npc and teachers[npcId] then
                rows[#rows + 1] = { text = npc.n, sub = npc.s, icon = Format.SOURCE_ICONS.trainer }
            end
        end
        return rows
    end

    -- Things found inside that do not belong to a boss: only those with something to show.
    local function extrasOf(own, dungeon)
        local extras = {}
        local function add(key, text, icon, rows)
            if #rows > 0 then
                extras[#extras + 1] = { key = key, text = text, icon = icon, rows = rows }
            end
        end
        add("trash", L.TRASH, Format.SOURCE_ICONS.container, itemRows(gather(own, dungeon.t)))
        add("skin", L.SOURCE_SKIN, Format.SOURCE_ICONS.skin, itemRows(gather(own, nil, dungeon.s)))
        if own.mode ~= "missing" then
            add("gather", L.GATHERING, Format.SOURCE_ICONS.node, gatheringRows(own, dungeon))
            add("trainers", L.TRAINERS, Format.SOURCE_ICONS.trainer, trainerRows(own, dungeon))
        end
        add("quests", L.PROFESSION_REWARDS, Format.SOURCE_ICONS.quest, questRows(own, dungeon))
        return extras
    end

    local function bossRows(own, dungeon, extras)
        local function choose(key)
            return function()
                pick, mapView = key, false
                refresh()
            end
        end
        local rows = { { text = L.ALL_BOSSES, icon = BOSS_ICON, selected = not mapView and pick == "all",
            onClick = choose("all") } }
        for index, boss in ipairs(dungeon.b or {}) do
            rows[#rows + 1] = {
                text = boss.n,
                sub = join(bossLevel(boss), forYou(Dungeons.countForYou(gather(own, boss.i, boss.s)))),
                icon = BOSS_ICON,
                portrait = portraitOf(boss),
                creature = creatureOf(boss),
                selected = not mapView and pick == index,
                onClick = choose(index),
            }
        end
        if #extras > 0 then
            rows[#rows + 1] = { text = L.ALSO_INSIDE, header = true }
            for _, extra in ipairs(extras) do
                rows[#rows + 1] = { text = extra.text, icon = extra.icon,
                    selected = not mapView and pick == extra.key, onClick = choose(extra.key) }
            end
        end
        local points = dungeon.x or {}
        if #points > 0 then
            rows[#rows + 1] = { text = L.ENTRANCES, header = true }
        end
        for index = 1, #points, 3 do
            local number = (index + 2) / 3
            rows[#rows + 1] = {
                text = catalog:mapName(points[index]) or "",
                sub = Format.coords({ x = points[index + 1] / 10, y = points[index + 2] / 10 }),
                icon = ENTRANCE_ICON,
                selected = mapView and number == entrance,
                onClick = function()
                    entrance, mapView = number, true
                    refresh()
                end,
            }
        end
        return rows
    end

    local function lootRows(own, dungeon, extras)
        for _, extra in ipairs(extras) do
            if pick == extra.key then
                local rows = { { text = extra.text, header = true } }
                append(rows, extra.rows)
                return rows
            end
        end
        -- A section emptied by the filter falls back to all the bosses.
        local rows, list = unread(own), dungeon.b or {}
        local single = list[pick] and pick
        local tip = not single and tipOf(selected)
        if tip then
            rows[#rows + 1] = { text = L.HOW_TO, note = tip, header = true }
        end
        for index, boss in ipairs(list) do
            if not single or single == index then
                rows[#rows + 1] = { text = boss.n, sub = bossLevel(boss), header = true,
                    icon = BOSS_ICON, portrait = portraitOf(boss), creature = creatureOf(boss) }
                local found = gather(own, boss.i, boss.s)
                append(rows, itemRows(found))
                if #found == 0 then
                    rows[#rows + 1] = { text = Format.color(GREY, L.BOSS_NOTHING) }
                end
            end
        end
        -- The whole place at a glance: what is not a boss's follows the bosses.
        if not single then
            for _, extra in ipairs(extras) do
                rows[#rows + 1] = { text = extra.text, header = true, icon = extra.icon }
                append(rows, extra.rows)
            end
        end
        return rows
    end

    local function zone(dungeon)
        local map = dungeon.x and dungeon.x[1]
        local name = map and catalog:mapName(map)
        if name and HORDE_CITIES[map] then
            return string.format(L.HORDE_CITY, name)
        end
        return name
    end

    local function kindText(dungeon)
        return dungeon.raid and L.RAID or L.DUNGEON_KIND
    end

    local function overview(own)
        local rows = unread(own)
        local shown = { kind = kind.value(), band = levels.value(), matches = search.matches }
        for _, found in ipairs(catalog:dungeons()) do
            local id, dungeon = found.id, found.dungeon
            if Dungeons.matches(dungeon, shown) then
                local missing, known = Dungeons.recipes(catalog, own, dungeon)
                local summary
                if missing > 0 then
                    summary = Format.color(GREEN, L.RECIPES_TO_LEARN:format(missing))
                elseif known > 0 then
                    summary = Format.color(GREY, L.RECIPES_ALL_LEARNED)
                else
                    summary = forYou(Dungeons.totalForYou(catalog, own, dungeon))
                end
                local art, crop = artOf(dungeon)
                rows[#rows + 1] = {
                    text = dungeon.n,
                    title = true,
                    sub = join(levelText(dungeon), zone(dungeon), kindText(dungeon), summary),
                    note = tipOf(id),
                    right = dungeon.new and Format.color(BLUE, L.NEW_DUNGEON) or "",
                    picture = art,
                    crop = crop,
                    button = dungeon.x and { text = L.MAP_BUTTON, onClick = function()
                        open(id, true)
                    end },
                    onClick = function()
                        open(id)
                    end,
                }
            end
        end
        return rows
    end

    local function showMap(dungeon)
        local points = dungeon.x
        if not points then
            local here = ns.Game.playerMap()
            return canvas:show(here, {}, { title = here and catalog:mapName(here), sub = L.NO_ENTRANCE })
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
        bar.update()
        local dungeon = selected and catalog:section("dungeons")[selected]
        local own = query()
        overviewBox:SetShown(dungeon == nil)
        detailBox:SetShown(dungeon ~= nil)
        if not dungeon then
            all:set(overview(own), L.NOTHING_FOUND, lastShown == "all")
            lastShown = "all"
            return
        end

        lootBox:SetShown(not mapView)
        mapBox:SetShown(mapView)
        toggle:SetText(mapView and L.LOOT_BUTTON or L.MAP_BUTTON)
        local art, crop = artOf(dungeon)
        picture:SetTexture(art)
        picture:SetTexCoord(unpack(crop))
        title:SetText(dungeon.n)
        info:SetText(join(levelText(dungeon), zone(dungeon), kindText(dungeon),
            dungeon.new and Format.color(BLUE, L.NEW_DUNGEON) or nil))

        local extras = extrasOf(own, dungeon)
        local showing = selected .. ":" .. pick
        local sameDungeon = lastShown ~= nil and lastShown:match("^%d+") == tostring(selected)
        bosses:set(bossRows(own, dungeon, extras), nil, sameDungeon)
        if mapView then
            showMap(dungeon)
        else
            loot:set(lootRows(own, dungeon, extras), L.NOTHING_FOUND, showing == lastShown)
        end
        lastShown = showing
    end

    function page.back()
        if mapView then
            mapView = false
        elseif selected then
            selected = nil
        else
            return
        end
        refresh()
    end

    function page.reset()
        selected, pick, mapView, only = nil, "all", false, nil
        search:SetText("")
    end

    page.update = render
    return page
end
