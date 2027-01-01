local _, ns = ...

local L, Widgets, Format, Browser = ns.L, ns.Widgets, ns.Format, ns.Browser

-- What each profession sets up at a campfire: what it does, what it takes and how to get it.
local CampPage = {}
ns.CampPage = CampPage

function CampPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local status = Widgets.text(page, "GameFontHighlightSmall")
    status:SetJustifyH("LEFT")
    status:SetWordWrap(true)

    local list = ns.List.new(page)
    list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -4, 6)
    local detail = ns.List.new(page)
    detail.frame:SetPoint("BOTTOMRIGHT", -6, 6)

    Widgets.responsive(function(scale)
        status:SetPoint("TOPLEFT", 10, -8 * scale)
        status:SetPoint("TOPRIGHT", -10, -8 * scale)
        list.frame:SetPoint("TOPLEFT", 6, -42 * scale)
        detail.frame:SetPoint("TOPLEFT", page, "TOP", 4, -42 * scale)
    end)

    local selected, shownDetail, render

    local function icon(recipe)
        return recipe.m and ns.Game.itemIcon(recipe.m) or Browser.LIST_ICON
    end

    local function detailEntries(object)
        if not object then
            return {}
        end
        local id, recipe, camp = object.id, object.recipe, object.camp
        local entries = {}
        local function add(entry)
            entries[#entries + 1] = entry
        end
        add({
            text = Format.recipeName(catalog, recipe),
            sub = L["SKILL_" .. recipe.s] .. " · " .. Format.recipeInfo(catalog, recipe),
            icon = icon(recipe),
            item = recipe.m and catalog:item(recipe.m) and recipe.m or nil,
            title = true,
            share = function(owner)
                Browser.shareMenu(owner, catalog, id)
            end,
        })
        add({ text = L.CAMP_EFFECT, header = true })
        add({ text = ns.Camp.effect(camp.d, ns.Game.playerLevel()) })
        if camp.f then
            add({ text = L.CAMP_SLOTS:format(camp.f) })
        end
        add(Browser.listRow(app, id))

        local calculator = Browser.pricing(app, catalog)
        local reagents = Browser.reagentRows(app, catalog, recipe, calculator)
        if #reagents > 0 then
            add({ text = L.MATERIALS, header = true })
            for _, row in ipairs(reagents) do
                add(row)
            end
        end

        add({ text = L.WHERE_TO_GET, header = true })
        local official = app.character.sources[id]
        if official then
            add({ text = L.GAME_SAYS, sub = official, tooltip = { L.GAME_SAYS, official } })
        end
        local sources = catalog:recipeSources(id)
        for _, source in ipairs(sources) do
            add(Browser.sourceLine(app, catalog, source))
        end
        if #sources == 0 and not official then
            add({ text = L.NO_SOURCES })
        end
        return entries
    end

    function render()
        local groups = ns.Camp.groups(catalog, app.professions)
        local byId, first = {}, nil
        for _, group in ipairs(groups) do
            for _, object in ipairs(group.objects) do
                byId[object.id] = object
                first = first or object.id
            end
        end
        if not byId[selected] then
            selected = first
        end

        local entries = {}
        for _, group in ipairs(groups) do
            local title = L["SKILL_" .. group.skill]
            entries[#entries + 1] = {
                text = group.mine and Format.color("ff20ff20", title .. " · " .. L.CAMP_MINE) or title,
                header = true,
            }
            for _, object in ipairs(group.objects) do
                local id, recipe = object.id, object.recipe
                entries[#entries + 1] = {
                    text = Format.recipeName(catalog, recipe),
                    sub = L.SKILL_NEEDED:format(recipe.l),
                    right = app.character.known[id] and Format.color("ff20ff20", L.KNOWN) or "",
                    icon = icon(recipe),
                    selected = id == selected,
                    onClick = function()
                        selected = id
                        render()
                    end,
                    share = function(owner)
                        Browser.shareMenu(owner, catalog, id)
                    end,
                }
            end
        end

        local cooldown = catalog:section("meta").campCooldown
        status:SetText(L.CAMP_HELP .. (cooldown and (" " .. L.CAMP_COOLDOWN:format(cooldown)) or ""))
        list:set(entries, L.NOTHING_FOUND, true)
        detail:set(detailEntries(byId[selected]), L.NOTHING_FOUND, selected == shownDetail)
        shownDetail = selected
    end

    page.update = render
    return page
end
