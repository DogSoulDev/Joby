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

-- Link-free text, safe to type into any chat channel.
function Browser.shareMenu(owner, catalog, recipeId)
    local recipe = catalog:recipe(recipeId)
    local L, Format = ns.L, ns.Format
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle(recipe.n)
        menu:CreateButton(L.SHARE_RECIPE, function()
            local parts = {}
            local reagents = recipe.re or {}
            for index = 1, #reagents, 2 do
                parts[#parts + 1] = reagents[index + 1] .. "x " .. catalog:item(reagents[index]).n
            end
            ns.Game.writeChat(L.SHARE_RECIPE_TEXT:format(recipe.n, table.concat(parts, ", ")))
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
            ns.Game.writeChat(L.SHARE_SOURCE_TEXT:format(recipe.n, where))
        end)
    end)
end
