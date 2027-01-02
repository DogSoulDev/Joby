local _, ns = ...

-- Chat lines of players asking for something one of the character's professions offers.
-- Pure, and kept only in memory: nothing about other players is saved or shared.
local Requests = {}
Requests.__index = Requests
ns.Requests = Requests

Requests.TTL = 600
Requests.MAX = 50

local SHORTEST_NAME = 6

local ACCENTS = {
    ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n",
    ["¿"] = " ", ["¡"] = " ",
}

-- Words a buyer uses. A line without any of them (or a question mark) is not a request.
local SEEKING = {
    -- Spanish
    "busco", "buscando", "buscamos", "busca", "necesito", "necesitamos", "necesitaria",
    "se necesita", "se busca", "ocupo", "ocupamos", "quiero", "queria", "quisiera", "queremos",
    "me gustaria", "me falta", "me faltan", "hace falta", "hacen falta", "alguien", "algun",
    "alguno", "alguna", "quien", "compro", "compramos", "comprando", "se compra", "me hace",
    "me haces", "me hacen", "me haceis", "me puede", "me pueden", "me puedes", "me podria",
    "me podrian", "donde consigo", "pago", "pagamos", "pagando", "doy propina", "con propina",
    "urge", "urgente", "hazme", "encantame", "necesita", "necesitan", "nesecito", "nececito",
    "busko", "bsco", "requiero", "requerimos", "solicito", "solicitamos", "porfa", "porfavor",
    "por favor", "porfis", "porfi", "xfa",
    -- English
    "lf", "wtb", "need", "needs", "needed", "needing", "in need", "looking for", "looking to buy",
    "seeking", "anyone", "any", "someone", "somebody", "who can", "can someone", "can anyone",
    "can somebody", "can you", "can u", "could someone", "could anyone", "want", "wanted",
    "buying", "paying", "will pay", "will tip", "lf1", "iso", "ltb", "pls", "plz", "plox",
    "please", "any1", "some1", "can i get", "where can i",
}

-- Other sellers, people looking for work and guild recruitment.
local OFFERING = {
    "lfw", "wts", "ofrezco", "ofreciendo", "ofrecemos", "ofrecen", "vendo", "vendemos", "vendiendo",
    "se vende", "looking for work", "lf work", "busco trabajo", "busco curro", "busco clientes",
    "tus mats", "tus materiales", "your mats", "your materials", "hago", "my services",
    "mis servicios", "free enchants", "recluta", "reclutando", "reclutamos", "recruiting",
    "busco hermandad", "looking for guild", "lf guild", "busca miembros", "selling", "offering",
    "ofrezo", "con tus mats", "con vuestros mats", "vuestros mats", "vuestros materiales",
    "your own mats", "i can craft", "i can make", "i can enchant", "i craft", "puedo hacer",
    "puedo encantar", "os hago", "te hago", "se hacen", "acepto propina", "acepto propinas",
    "propinas bienvenidas", "tips appreciated", "tips welcome",
}

-- The trade itself, and what people ask it for. Left out on purpose, as they usually mean
-- something else: "comida" and "food" (mage food), "venda" (selling), "forja" (the anvil).
local KEYWORDS = {
    [129] = { "primeros auxilios", "first aid", "vendas", "vendajes", "bandage", "bandages" },
    [164] = { "herrero", "herrera", "herreros", "herreria", "forjar", "forje", "piedra de afilar",
        "piedras de afilar", "blacksmith", "blacksmiths", "blacksmithing", "bs", "sharpening stone",
        "sharpening stones", "herre", "bser", "bsmith", "smith", "smiths", "skeleton key",
        "llave esqueleto" },
    [165] = { "peletero", "peletera", "peleteros", "peleteria", "kit de armadura",
        "kits de armadura", "leatherworker", "leatherworkers", "leatherworking", "lw", "armor kit",
        "armor kits", "pele", "lwer", "lwers", "leather worker", "leather working" },
    [171] = { "alquimista", "alquimistas", "alquimia", "alqui", "pocion", "pociones", "elixir",
        "elixires", "transmutar", "transmutacion", "alchemist", "alchemists", "alchemy", "alch",
        "potion", "potions", "elixirs", "flask", "flasks", "transmute", "alchi", "alchy", "pots" },
    [182] = { "herborista", "herboristas", "herboristeria", "botanico", "botanica", "hierbas",
        "herbalist", "herbalists", "herbalism", "herbs", "herbo" },
    [185] = { "cocinero", "cocinera", "cocineros", "cocina", "cocinar", "cocine", "cook",
        "cooking", "buff food", "chef", "cooker" },
    [186] = { "minero", "minera", "mineros", "mineria", "mineral", "minerales", "menas", "lingote",
        "lingotes", "miner", "miners", "mining", "ore", "ores", "smelt", "smelter", "smelting",
        "fundir", "fundidor", "fundicion" },
    [197] = { "sastre", "sastra", "sastres", "sastreria", "costura", "costurera", "modista",
        "bolsa", "bolsas", "tailor", "tailors", "tailoring", "bag", "bags", "taylor" },
    [202] = { "ingeniero", "ingeniera", "ingenieros", "ingenieria", "bombas", "dinamita",
        "engineer", "engineers", "engineering", "bombs", "dynamite", "scope", "engi", "engy",
        "enginer", "enginner", "enginering", "inge", "ingi" },
    [333] = { "encantador", "encantadora", "encantadores", "encantamiento", "encantamientos",
        "encantar", "encante", "encantes", "encantame", "encantarme", "desencantar", "enchant",
        "enchants", "enchantment", "enchanter", "enchanters", "enchanting", "disenchant", "ench",
        "encanta", "encantan", "enchantador", "enchantadora", "chanter", "enchater", "enchanment",
        "crusader", "cruzado" },
    [356] = { "pescador", "pescadora", "pescadores", "pescado", "fisher", "fisherman", "fishing" },
    [393] = { "desollador", "desolladora", "desolladores", "desuello", "cuero", "cueros", "pieles",
        "skinner", "skinners", "skinning", "leather", "hides" },
}

local function fold(text)
    text = text:gsub("[\194\195][\128-\191]", ACCENTS):lower()
    -- Padded so that " word " only ever finds whole words.
    return " " .. text:gsub("[%p%s]+", " ") .. " "
end

-- The words of a chat line, with links reduced to their names.
function Requests.plain(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|H.-|h(.-)|h", "%1")
        :gsub("|T.-|t", " "):gsub("|A.-|a", " "):gsub("|r", "")
    return fold(text)
end

-- "LFenchanter" and "WTBpotions" are written without the space.
local function unglue(line)
    for _, prefix in ipairs({ "lf1", "lf", "wtb", "busco" }) do
        line = line:gsub(" " .. prefix .. "(%a%a+)", " " .. prefix .. " %1")
    end
    return line
end

local function has(line, phrases)
    for _, phrase in ipairs(phrases) do
        if line:find(" " .. phrase .. " ", 1, true) then
            return true
        end
    end
    return false
end

local function recipeNames(catalog, skill)
    local cache, key = catalog:derived(), "chatRecipes" .. skill
    if not cache[key] then
        local names = {}
        for _, entry in ipairs(catalog:recipesFor(skill)) do
            names[#names + 1] = { id = entry.id, name = fold(entry.recipe.n) }
            local item = entry.recipe.m and catalog:item(entry.recipe.m)
            if item and item.n ~= entry.recipe.n then
                names[#names + 1] = { id = entry.id, name = fold(item.n) }
            end
        end
        cache[key] = names
    end
    return cache[key]
end

local function materialNames(catalog, skill)
    local cache, key = catalog:derived(), "chatMaterials" .. skill
    if not cache[key] then
        local names = {}
        if ns.Professions.GATHER_KIND[skill] or skill == ns.Professions.SKINNING then
            for _, id in ipairs(catalog:materials(skill)) do
                names[#names + 1] = { id = id, name = fold(catalog:item(id).n) }
            end
        end
        cache[key] = names
    end
    return cache[key]
end

-- The longest name written in the line; among equals, one the character knows.
local function named(line, skills, names, known)
    local best, bestSkill
    for _, skill in ipairs(skills) do
        for _, entry in ipairs(names(skill)) do
            if #entry.name >= SHORTEST_NAME + 2 and line:find(entry.name, 1, true)
                and (not best or #entry.name > #best.name
                    or (#entry.name == #best.name and known[entry.id])) then
                best, bestSkill = entry, skill
            end
        end
    end
    return best and best.id, bestSkill
end

local function linkedRecipe(catalog, text, mine, known)
    local found, foundSkill
    local function consider(id)
        local recipe = catalog:recipe(id)
        if recipe and mine[recipe.s] and (not found or known[id]) then
            found, foundSkill = id, recipe.s
        end
    end
    for id in text:gmatch("|Henchant:(%d+)") do
        consider(tonumber(id))
    end
    for id in text:gmatch("|Hspell:(%d+)") do
        consider(tonumber(id))
    end
    for itemId in text:gmatch("|Hitem:(%d+)") do
        for _, id in ipairs(catalog:producers(tonumber(itemId))) do
            consider(id)
        end
    end
    return found, foundSkill
end

local function linkedMaterial(catalog, text, skills)
    for itemId in text:gmatch("|Hitem:(%d+)") do
        itemId = tonumber(itemId)
        for _, skill in ipairs(skills) do
            for _, entry in ipairs(materialNames(catalog, skill)) do
                if entry.id == itemId then
                    return itemId, skill
                end
            end
        end
    end
end

-- What a chat line asks of these professions (a list of skill lines): { skill, recipeId?,
-- itemId? }, or nil when it is not a request the character could serve.
function Requests.parse(catalog, text, skills, known)
    -- A profession link is how crafters advertise themselves.
    if #skills == 0 or text:find("|Htrade:", 1, true) then
        return nil
    end
    local written = Requests.plain(text)
    local line = unglue(written)
    -- Checked before and after, so that neither "lfw" nor "LFwork" slips through.
    if has(written, OFFERING) or has(line, OFFERING)
        or not (has(line, SEEKING) or text:find("?", 1, true)) then
        return nil
    end
    local mine = {}
    for _, skill in ipairs(skills) do
        mine[skill] = true
    end

    local recipeId, skill = linkedRecipe(catalog, text, mine, known)
    if recipeId then
        return { skill = skill, recipeId = recipeId }
    end
    local itemId
    itemId, skill = linkedMaterial(catalog, text, skills)
    if itemId then
        return { skill = skill, itemId = itemId }
    end
    recipeId, skill = named(line, skills, function(id)
        return recipeNames(catalog, id)
    end, known)
    if recipeId then
        return { skill = skill, recipeId = recipeId }
    end
    itemId, skill = named(line, skills, function(id)
        return materialNames(catalog, id)
    end, known)
    if itemId then
        return { skill = skill, itemId = itemId }
    end
    for _, id in ipairs(skills) do
        if has(line, KEYWORDS[id] or {}) then
            return { skill = id }
        end
    end
end

-- How well the character can serve it: "ready", "known" (materials missing), "unchecked"
-- (materials unavailable), "unknown" (recipe not recorded), "lacking" or "profession".
function Requests.status(request, catalog, known, count)
    if request.recipeId then
        if not known[request.recipeId] then
            return "unknown"
        end
        local reagents = catalog:recipe(request.recipeId).re
        if not reagents or #reagents == 0 then
            return "unchecked"
        end
        for index = 1, #reagents, 2 do
            if count(reagents[index]) < reagents[index + 1] then
                return "known"
            end
        end
        return "ready"
    elseif request.itemId then
        return count(request.itemId) > 0 and "ready" or "lacking"
    end
    return "profession"
end

function Requests.new()
    return setmetatable({ entries = {}, ignored = {} }, Requests)
end

function Requests:prune(now)
    for sender, entry in pairs(self.entries) do
        if now - entry.time >= Requests.TTL then
            self.entries[sender] = nil
        end
    end
    for sender, time in pairs(self.ignored) do
        if now - time >= Requests.TTL then
            self.ignored[sender] = nil
        end
    end
end

-- One request per player, so that repeating it does not fill the list.
function Requests:add(sender, text, found, now)
    self:prune(now)
    if self.ignored[sender] then
        return false
    end
    local previous = self.entries[sender]
    found.sender, found.text, found.time = sender, text, now
    local repeated = previous and previous.recipeId == found.recipeId
        and previous.itemId == found.itemId and previous.skill == found.skill
    found.replied = repeated and previous.replied
    found.done = repeated and previous.done
    self.entries[sender] = found

    local all = self:list(now)
    for index = Requests.MAX + 1, #all do
        self.entries[all[index].sender] = nil
    end
    return true
end

-- Newest first.
function Requests:list(now)
    self:prune(now)
    local list = {}
    for _, entry in pairs(self.entries) do
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b)
        if a.time ~= b.time then
            return a.time > b.time
        end
        return a.sender < b.sender
    end)
    return list
end

-- Drops a player's request and what they repeat for a while.
function Requests:dismiss(sender, now)
    self.entries[sender] = nil
    self.ignored[sender] = now
end
