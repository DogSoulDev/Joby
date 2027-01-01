local _, ns = ...

-- Reads the whole auction house once and keeps the cheapest buyout per unit.
-- Joby never buys, bids or posts anything.
local Game = ns.Game

local BATCH = 500
local TIMEOUT_SECONDS = 60

local frame = CreateFrame("Frame")
local scan

local function finish(prices, failure)
    local current = scan
    scan = nil
    frame:UnregisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    frame:UnregisterEvent("AUCTION_HOUSE_CLOSED")
    if current then
        current.onDone(prices, failure)
    end
end

local function readBatch(current, index, total)
    if scan ~= current then
        return
    end
    for position = index, math.min(index + BATCH, total) - 1 do
        local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemId =
            C_AuctionHouse.GetReplicateItemInfo(position)
        if itemId and count and count > 0 and buyout and buyout > 0 and current.wanted(itemId) then
            local unit = math.ceil(buyout / count)
            if not current.prices[itemId] or unit < current.prices[itemId] then
                current.prices[itemId] = unit
            end
        end
    end
    local done = math.min(index + BATCH, total)
    if done >= total then
        return finish(current.prices)
    end
    current.onProgress(done, total)
    C_Timer.After(0, function()
        readBatch(current, done, total)
    end)
end

frame:SetScript("OnEvent", function(_, event)
    if not scan then
        return
    end
    if event == "AUCTION_HOUSE_CLOSED" then
        return finish(nil, "closed")
    end
    if scan.reading then
        return
    end
    scan.reading = true
    local current = scan
    -- The list keeps filling for a moment after the first event.
    C_Timer.After(1, function()
        if scan == current then
            local total = C_AuctionHouse.GetNumReplicateItems()
            -- An empty list is a refused scan, not an empty auction house: keep the old prices.
            if total == 0 then
                return finish(nil, "throttled")
            end
            readBatch(current, 0, total)
        end
    end)
end)

function Game.isAuctionOpen()
    return C_AuctionHouse ~= nil and AuctionHouseFrame ~= nil and AuctionHouseFrame:IsShown()
end

function Game.scanAuctions(wanted, onProgress, onDone)
    local current = { wanted = wanted, onProgress = onProgress, onDone = onDone, prices = {} }
    scan = current
    frame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
    C_AuctionHouse.ReplicateItems()
    -- The server silently ignores a full scan requested again within 15 minutes.
    C_Timer.After(TIMEOUT_SECONDS, function()
        if scan == current and not current.reading then
            finish(nil, "throttled")
        end
    end)
end

function Game.cancelScan()
    scan = nil
    frame:UnregisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    frame:UnregisterEvent("AUCTION_HOUSE_CLOSED")
end
