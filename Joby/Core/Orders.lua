local _, ns = ...

-- The whispers that answer a customer. Pure: the words of the wanted language are passed in.
local Orders = {}
ns.Orders = Orders

-- The most the game's chat takes in one message.
Orders.LIMIT = 255
Orders.GOLD_MAX = 999999

local HINTS = {
    es = { "busco", "buscando", "necesito", "necesita", "alguien", "algun", "quien", "hola", "hacer",
        "haces", "puede", "pueden", "quiero", "pago", "propina", "favor", "porfa", "un", "una", "para",
        "sastre", "herrero", "encantador", "alquimista", "peletero", "ingeniero", "cocinero", "minero" },
    en = { "lf", "wtb", "need", "needs", "anyone", "any", "someone", "can", "looking", "want",
        "buying", "please", "pls", "plz", "hi", "the", "for", "my", "tailor", "blacksmith", "enchanter",
        "alchemist", "leatherworker", "engineer", "cook", "miner" },
}

-- The language the customer wrote in, "es" or "en"; the fallback when the line does not tell.
function Orders.language(text, fallback)
    if text:find("¿", 1, true) or text:find("¡", 1, true) then
        return "es"
    end
    -- Link names are in the language of the game, not necessarily in the customer's words.
    local line = ns.Requests.plain((text:gsub("|H.-|h.-|h", " ")))
    local score = {}
    for language, words in pairs(HINTS) do
        score[language] = 0
        for _, word in ipairs(words) do
            if line:find(" " .. word .. " ", 1, true) then
                score[language] = score[language] + 1
            end
        end
    end
    if score.es ~= score.en then
        return score.es > score.en and "es" or "en"
    end
    return fallback
end

-- Cuts a long text into messages between words, never inside a link.
function Orders.split(text)
    local joined = text:gsub("|H.-|h.-|h", function(link)
        return (link:gsub(" ", "\1"))
    end)
    local messages, current = {}, nil
    for word in joined:gmatch("%S+") do
        word = word:gsub("\1", " ")
        if current and #current + 1 + #word <= Orders.LIMIT then
            current = current .. " " .. word
        else
            messages[#messages + 1] = current
            current = word
        end
    end
    messages[#messages + 1] = current
    return messages
end

local function listed(materials, mine)
    local parts = {}
    for _, material in ipairs(materials) do
        if material.mine == mine then
            parts[#parts + 1] = material.count .. "x " .. material.name
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

local SAID = { free = "ORDER_FREE", asktip = "ORDER_ASKTIP", tip = "ORDER_TIP" }

-- order: { item, materials = { { name, count, mine } }, money = "none"|"free"|"asktip"|"tip"|"price", gold }.
-- The payment goes before the closing question, so that the answer covers both.
function Orders.craft(words, order)
    local mine, theirs = listed(order.materials, true), listed(order.materials, false)
    local key, text
    if mine and theirs then
        key = "ORDER_SHARED"
        text = words[key]:format(order.item, mine, theirs)
    elseif theirs then
        key = "ORDER_BRING"
        text = words[key]:format(order.item, theirs)
    else
        key = mine and "ORDER_ALL_MINE" or "ORDER_PLAIN"
        text = words[key]:format(order.item)
    end
    local gold = tonumber(order.gold)
    if SAID[order.money] then
        text = text .. " " .. words[SAID[order.money]]
    elseif order.money == "price" and gold and gold >= 1 then
        text = text .. " " .. words.ORDER_PRICE:format(math.min(math.floor(gold), Orders.GOLD_MAX))
    end
    return Orders.split(text .. " " .. words[key .. "_ASK"])
end
