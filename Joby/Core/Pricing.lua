local _, ns = ...

-- Crafting economics. Pure: auction prices come from the injected function and a
-- missing price stays unknown, it is never treated as zero.
local Pricing = {}
Pricing.__index = Pricing
ns.Pricing = Pricing

Pricing.AUCTION_CUT = 0.05
Pricing.LOW_MARGIN = 0.10

function Pricing.new(catalog, auctionPrice, yield)
    return setmetatable({
        catalog = catalog,
        auctionPrice = auctionPrice,
        yield = yield or function() return 1 end,
        memo = {},
    }, Pricing)
end

local function cheaper(best, method, value, candidateMethod)
    if value and (not best or value < best) then
        return value, candidateMethod
    end
    return best, method
end

function Pricing:buyPrice(itemId)
    local item = self.catalog:item(itemId)
    local best, method = cheaper(nil, nil, item and item.buy, "vendor")
    return cheaper(best, method, self.auctionPrice(itemId), "auction")
end

-- Cheapest way of getting one unit: vendor, auction house or crafting it.
function Pricing:unitCost(itemId, visiting)
    local known = self.memo[itemId]
    if known then
        return known[1], known[2]
    end
    local best, method = self:buyPrice(itemId)
    visiting = visiting or {}
    if visiting[itemId] then
        return best, method
    end
    visiting[itemId] = true
    for _, recipeId in ipairs(self.catalog:producers(itemId)) do
        local total = self:reagentCost(recipeId, visiting)
        best, method = cheaper(best, method, total and total / self.yield(recipeId), "craft")
    end
    visiting[itemId] = nil
    -- Results found inside a cycle are partial, so only top level ones are cached.
    if not next(visiting) then
        self.memo[itemId] = { best, method }
    end
    return best, method
end

function Pricing:reagentCost(recipeId, visiting)
    local reagents = self.catalog:recipe(recipeId).re
    if not reagents then
        return nil
    end
    local total = 0
    for index = 1, #reagents, 2 do
        local unit = self:unitCost(reagents[index], visiting)
        if not unit then
            return nil
        end
        total = total + unit * reagents[index + 1]
    end
    return total
end

-- Verdict: "profit", "low", "loss" or "nodata".
function Pricing:evaluate(recipeId)
    local recipe = self.catalog:recipe(recipeId)
    local result = { verdict = "nodata", cost = self:reagentCost(recipeId, { [recipe.m or 0] = true }) }
    if not recipe.m then
        return result
    end
    local count = self.yield(recipeId)
    local price = self.auctionPrice(recipe.m)
    result.sale = price and math.floor(price * count * (1 - Pricing.AUCTION_CUT))
    local buy = self:buyPrice(recipe.m)
    result.buy = buy and buy * count
    if result.cost then
        if result.buy then
            result.craft = result.cost < result.buy
            result.saving = result.buy - result.cost
        end
        if result.sale then
            result.profit = result.sale - result.cost
            if result.profit >= result.cost * Pricing.LOW_MARGIN and result.profit > 0 then
                result.verdict = "profit"
            elseif result.profit > 0 then
                result.verdict = "low"
            else
                result.verdict = "loss"
            end
        end
    end
    return result
end
