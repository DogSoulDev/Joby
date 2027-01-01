local _, ns = ...

local L, Format, Browser = ns.L, ns.Format, ns.Browser
local Guide, Professions = ns.Guide, ns.Professions

-- What to craft to raise a profession, cheapest first, and what it takes.
local GuidePage = {}
ns.GuidePage = GuidePage

local RANK_CAP = ns.Advisor.RANK_CAP
local GAP_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local LIST_ICON = Browser.LIST_ICON

local function tier(points)
    return math.floor(points / RANK_CAP) + 1
end

function GuidePage.create(parent, app, catalog)
    local page = Browser.create(parent, app, 68, catalog)
    local selected, lastSkill, shownDetail, render

    local function name(step)
        return step.id and Format.recipeName(catalog, catalog:recipe(step.id)) or L.GUIDE_GAP
    end

    local function span(step)
        return L.GUIDE_SPAN:format(step.from, step.to)
    end

    local function price(cost, estimated)
        return (estimated and (L.GUIDE_APPROX .. " ") or "") .. Format.money(math.floor(cost + 0.5))
    end

    local function detail(step, calculator, profession)
        if not step then
            return {}
        end
        local entries = {}
        local function add(entry)
            entries[#entries + 1] = entry
        end
        local gathers = Professions.gathers(profession.skillLine)
        local function gathering()
            add({ text = L.HOME_GATHER, icon = Format.SOURCE_ICONS.node, onClick = function()
                app:showGathering(profession.skillLine)
            end })
        end
        if not step.id then
            add({ text = span(step), sub = gathers and L.GUIDE_GATHER or L.GUIDE_NOTHING, header = true })
            if gathers then
                gathering()
            end
            return entries
        end

        local id = step.id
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
        add({ text = span(step), sub = L.GUIDE_CRAFTS:format(step.crafts),
            right = price(step.cost, step.estimated) })
        add(Browser.listRow(app, id))

        local reagents = {}
        for index = 1, #recipe.re, 2 do
            reagents[index], reagents[index + 1] = recipe.re[index], recipe.re[index + 1] * step.crafts
        end
        add({ text = L.GUIDE_MATERIALS:format(step.crafts), header = true })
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
        return entries
    end

    local function stepRows(steps, profession)
        local entries, current = {}, tier(math.max(profession.rank, 1))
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
            entries[#entries + 1] = {
                text = name(step),
                sub = span(step) .. (step.id and (" · " .. L.GUIDE_CRAFTS:format(step.crafts)) or ""),
                right = not step.id and "" or app.character.known[step.id]
                    and Format.color("ff20ff20", L.KNOWN) or Format.color("ffffd100", L.NOT_LEARNED),
                icon = recipe and (recipe.m and ns.Game.itemIcon(recipe.m) or LIST_ICON) or GAP_ICON,
                selected = index == selected,
                onClick = function()
                    selected = index
                    render()
                end,
            }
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
        local steps, craftable = {}, false
        if skill and #catalog:recipesFor(skill) > 0 then
            steps = Guide.build(catalog, skill, profession.rank, app.character.known, function(itemId)
                return (calculator:unitCost(itemId))
            end)
            craftable = true
        end
        selected = math.min(selected or 1, math.max(#steps, 1))

        local total, estimated = 0, false
        for _, step in ipairs(steps) do
            total, estimated = total + step.cost, estimated or step.estimated
        end

        local entries, empty = stepRows(steps, profession), L.PROFESSIONS_EMPTY
        if not profession then
            page.status:SetText("")
        elseif profession.rank >= Guide.TARGET then
            page.status:SetText(L.GUIDE_DONE)
            empty = L.GUIDE_DONE
        elseif not craftable then
            page.status:SetText(L.GUIDE_GATHER)
            empty = L.GUIDE_GATHER
            if Professions.gathers(skill) then
                entries[1] = { text = L.HOME_GATHER, icon = Format.SOURCE_ICONS.node, onClick = function()
                    app:showGathering(skill)
                end }
            end
        else
            page.status:SetText(L.GUIDE_STATUS:format(profession.rank, Guide.TARGET,
                price(total, estimated)))
        end

        local shown = skill and (skill .. ":" .. selected)
        page.list:set(entries, empty, true)
        page.detail:set(detail(steps[selected], calculator, profession), empty, shown == shownDetail)
        shownDetail = shown
    end

    page.update = render
    return page
end
