local _, ns = ...

local L, Format = ns.L, ns.Format

-- Adds to the game's item tooltips what the item is good for.
local Tooltips = {}
ns.Tooltips = Tooltips

local NAMES_SHOWN = 2

-- Lines for one item: which of the player's professions use it, and what the list still needs.
function Tooltips.lines(app, catalog, itemId)
    local lines = {}
    for _, profession in ipairs(app.professions) do
        local ids = profession.skillLine and catalog:recipesUsing(itemId, profession.skillLine) or {}
        if #ids > 0 then
            -- Recipes already known come first: they are the ones that can be made now.
            local ordered = {}
            for _, id in ipairs(ids) do
                if app.character.known[id] then
                    table.insert(ordered, 1, id)
                else
                    ordered[#ordered + 1] = id
                end
            end
            local names = {}
            for index = 1, math.min(NAMES_SHOWN, #ordered) do
                names[index] = Format.recipeName(catalog, catalog:recipe(ordered[index]))
            end
            local text = profession.name .. ": " .. table.concat(names, ", ")
            if #ordered > NAMES_SHOWN then
                text = text .. " " .. L.TOOLTIP_MORE:format(#ordered - NAMES_SHOWN)
            end
            lines[#lines + 1] = text
        end
    end
    for _, material in ipairs(ns.Shopping.materials(catalog, app.character.list)) do
        if material.id == itemId then
            local have = ns.Game.itemCount(itemId)
            lines[#lines + 1] = Format.color(have >= material.need and "ff20ff20" or "ffff4040",
                L.TOOLTIP_LIST:format(have, material.need))
        end
    end
    return lines
end

function Tooltips.install(app, catalog)
    local processor = TooltipDataProcessor
    if not (processor and Enum.TooltipDataType) then
        return
    end
    processor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if not app.settings.tooltips or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then
            return
        end
        -- A tooltip must never break because of Joby, so anything unexpected adds nothing.
        local ok, lines = pcall(function()
            return Tooltips.lines(app, catalog, data.id)
        end)
        if ok and lines[1] then
            tooltip:AddLine("Joby", 0.35, 0.7, 1)
            for _, line in ipairs(lines) do
                tooltip:AddLine(line, 1, 1, 1, true)
            end
        end
    end)
end
