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
    "lf", "wtb", "busco", "buscando", "buscamos", "busca", "necesito", "necesitamos", "need",
    "needed", "looking for", "alguien", "algun", "alguno", "alguna", "quien", "anyone", "any",
    "someone", "can someone", "compro", "me hace", "me haceis", "me puede", "me podria", "seeking",
}

-- Other sellers, people looking for work and guild recruitment.
local OFFERING = {
    "lfw", "wts", "ofrezco", "ofreciendo", "ofrecemos", "ofrecen", "vendo", "vendemos", "vendiendo",
    "se vende", "looking for work", "lf work", "busco trabajo", "busco curro", "busco clientes",
    "tus mats", "tus materiales", "your mats", "your materials", "hago", "my services",
    "mis servicios", "free enchants", "recluta", "reclutando", "reclutamos", "recruiting",
    "busco hermandad", "looking for guild", "lf guild", "busca miembros",
}

local KEYWORDS = {
    [129] = { "primeros auxilios", "first aid" },
    [164] = { "herrero", "herrera", "herreria", "blacksmith", "blacksmithing", "bs" },
    [165] = { "peletero", "peletera", "peleteria", "leatherworker", "leatherworking", "lw" },
    [171] = { "alquimista", "alquimia", "alqui", "alchemist", "alchemy", "alch" },
    [182] = { "herborista", "herboristeria", "botanico", "botanica", "herbalist", "herbalism" },
    [185] = { "cocinero", "cocinera", "cocina", "cook", "cooking" },
    [186] = { "minero", "minera", "mineria", "miner", "mining" },
    [197] = { "sastre", "sastra", "sastreria", "costura", "costurera", "modista", "tailor", "tailoring" },
    [202] = { "ingeniero", "ingeniera", "ingenieria", "engineer", "engineering" },
    [333] = { "encantador", "encantadora", "encantamiento", "encantamientos", "encantar", "encante",
        "enchant", "enchanter", "enchanting", "ench" },
    [356] = { "pescador", "pescadora", "fisher", "fishing" },
    [393] = { "desollador", "desolladora", "skinner", "skinning" },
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
    local line = Requests.plain(text)
    if has(line, OFFERING) or not (has(line, SEEKING) or text:find("?", 1, true)) then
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

-- How well the character can serve it: "ready", "known" (materials missing), "unknown"
-- (recipe not learnt), "lacking" (material not owned) or "profession" (nothing precise asked).
function Requests.status(request, catalog, known, count)
    if request.recipeId then
        if not known[request.recipeId] then
            return "unknown"
        end
        local reagents = catalog:recipe(request.recipeId).re or {}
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
    found.replied = previous and previous.recipeId == found.recipeId
        and previous.itemId == found.itemId and previous.skill == found.skill and previous.replied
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
