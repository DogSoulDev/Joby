local _, ns = ...

local Widgets, Controls = ns.Widgets, ns.Controls

-- Layout shared by Info and Recipes: profession bar, toolbar, recipe list and detail.
local Browser = {}
ns.Browser = Browser

function Browser.create(parent, app, top)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page.bar = Controls.professionBar(page, app)

    page.status = Widgets.text(page, "GameFontHighlightSmall")
    page.status:SetPoint("TOPLEFT", 8, -top + 18)
    page.status:SetPoint("TOPRIGHT", -8, -top + 18)
    page.status:SetJustifyH("LEFT")
    page.status:SetWordWrap(false)

    page.list = ns.List.new(page)
    page.list.frame:SetPoint("TOPLEFT", 6, -top)
    page.list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -4, 6)

    page.detail = ns.List.new(page)
    page.detail.frame:SetPoint("TOPLEFT", page, "TOP", 4, -top)
    page.detail.frame:SetPoint("BOTTOMRIGHT", -6, 6)
    return page
end

local CHAT_LIMIT = 255

function Browser.shareItem(itemId, name)
    ns.Game.writeChat(ns.Game.itemLink(itemId) or "[" .. name .. "]")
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
