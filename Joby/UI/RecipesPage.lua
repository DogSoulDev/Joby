local _, ns = ...

local L, Format, Controls, Browser = ns.L, ns.Format, ns.Controls, ns.Browser

local RecipesPage = {}
ns.RecipesPage = RecipesPage

function RecipesPage.create(parent, app, catalog)
    local page = Browser.create(parent, app, 80)
    local selected, lastSkill, shownDetail, render

    local function refresh()
        if render then
            render()
        end
    end
    local filter = Controls.choice(page, 130, {
        { key = "missing", text = L.FILTER_MISSING },
        { key = "known", text = L.FILTER_KNOWN },
        { key = "all", text = L.FILTER_ALL },
    }, refresh)
    ns.Widgets.responsive(function(scale)
        filter:SetPoint("TOPLEFT", 8, -36 * scale)
    end)
    local search = Controls.search(page, 170, refresh)
    search:SetPoint("LEFT", filter, "RIGHT", 16, 0)

    local function detail()
        local recipe = selected and catalog:recipe(selected)
        if not recipe then
            return {}
        end
        local share = function(owner)
            Browser.shareMenu(owner, catalog, selected)
        end
        local entries = {
            { text = Format.recipeName(catalog, recipe), sub = Format.recipeInfo(catalog, recipe),
                header = true, share = share },
        }
        if recipe.new then
            entries[#entries + 1] = { text = L.NEW_RECIPE, sub = L.NEW_RECIPE_HINT,
                tooltip = { L.NEW_RECIPE, L.NEW_RECIPE_HINT } }
        end
        local product = recipe.m and catalog:item(recipe.m)
        if product then
            entries[#entries + 1] = { text = L.CREATES, header = true }
            entries[#entries + 1] = {
                text = Format.quality(product),
                sub = Format.rarity(product.q),
                right = (recipe.c or 1) > 1 and ("x" .. recipe.c) or "",
                icon = ns.Game.itemIcon(recipe.m),
                item = recipe.m,
                share = function()
                    Browser.shareItem(recipe.m, product.n)
                end,
            }
        end
        local reagents = Browser.reagentRows(app, catalog, recipe, Browser.pricing(app, catalog))
        if #reagents > 0 then
            entries[#entries + 1] = { text = L.REAGENTS, header = true }
            for _, row in ipairs(reagents) do
                entries[#entries + 1] = row
            end
        end
        entries[#entries + 1] = { text = L.WHERE_TO_GET, header = true }
        local official = app.character.sources[selected]
        if official then
            entries[#entries + 1] = { text = L.GAME_SAYS, sub = official, tooltip = { L.GAME_SAYS, official } }
        end
        local sources = catalog:recipeSources(selected)
        for _, source in ipairs(sources) do
            entries[#entries + 1] = Browser.sourceLine(app, catalog, source)
        end
        if #sources == 0 and not official then
            entries[#entries + 1] = { text = L.NO_SOURCES }
        end
        return entries
    end

    function render()
        local profession = page.bar.update()
        local skill = profession and profession.skillLine
        if skill ~= lastSkill then
            lastSkill, selected = skill, nil
        end
        local character = app.character
        local read = skill and character.read[skill]
        local mode = filter.value()
        local entries, total = {}, 0
        for _, entry in ipairs(skill and catalog:recipesFor(skill) or {}) do
            local id, recipe = entry.id, entry.recipe
            local known = character.known[id]
            local visible = mode == "all" or (mode == "known") == (known == true)
            if visible and search.matches(recipe.n) then
                total = total + 1
                entries[#entries + 1] = {
                    text = Format.recipeName(catalog, recipe),
                    right = known and Format.color("ff20ff20", L.KNOWN)
                        or recipe.new and Format.color("ff00ccff", L.NEW_TAG)
                        or recipe.l > 0 and tostring(recipe.l) or "",
                    icon = recipe.m and ns.Game.itemIcon(recipe.m) or "Interface\\Icons\\INV_Misc_Note_01",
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
        if not skill then
            page.status:SetText("")
        elseif not read then
            page.status:SetText(Format.color("ffffd100", L.OPEN_PROFESSION:format(profession.name)))
        else
            page.status:SetText(L.RECIPE_COUNT:format(total))
        end
        page.list:set(entries, L.NOTHING_FOUND, true)
        page.detail:set(detail(), L.SELECT_RECIPE, selected == shownDetail)
        shownDetail = selected
    end

    page.update = render
    return page
end
