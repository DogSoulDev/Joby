local _, ns = ...

local Config = {}
ns.Config = Config

Config.VERSION = 1
Config.SCALE_MIN, Config.SCALE_MAX = 0.6, 1.6
Config.OPACITY_MIN, Config.OPACITY_MAX = 0.4, 1.0
Config.TEXT_MIN, Config.TEXT_MAX = 1.0, 1.3
Config.SPOTS_PER_MAP = 200

local OFFSET_LIMIT = 10000

local VIEWS = { compact = true, expanded = true }
local COMPACT_TABS = { professions = true, jobs = true, prices = true }
local TABS = { home = true, professions = true, map = true, dungeons = true, camp = true, jobs = true,
    prices = true, thanks = true }
local ANCHORS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true,
    LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
local POSITION_KEYS = { "compactPosition", "expandedPosition", "miniPosition" }
local DEFAULT_ICON_ANGLE = 200
local LANGUAGES = { es = true, en = true }

local function isFiniteNumber(value)
    -- NaN is the only value that differs from itself.
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function number(value, minimum, maximum, fallback)
    if not isFiniteNumber(value) then
        return fallback
    end
    return math.max(minimum, math.min(maximum, value))
end

local function boolean(value, fallback)
    if type(value) == "boolean" then
        return value
    end
    return fallback
end

local function choice(value, allowed, fallback)
    if type(value) == "string" and allowed[value] then
        return value
    end
    return fallback
end

local function position(value)
    if type(value) ~= "table" or not ANCHORS[value.point] or not ANCHORS[value.relativePoint] then
        return nil
    end
    if not isFiniteNumber(value.x) or not isFiniteNumber(value.y) then
        return nil
    end
    return {
        point = value.point,
        relativePoint = value.relativePoint,
        x = number(value.x, -OFFSET_LIMIT, OFFSET_LIMIT, 0),
        y = number(value.y, -OFFSET_LIMIT, OFFSET_LIMIT, 0),
    }
end

local function size(value)
    if type(value) ~= "table" or not isFiniteNumber(value.width) or not isFiniteNumber(value.height) then
        return nil
    end
    return {
        width = number(value.width, 1, OFFSET_LIMIT, 1),
        height = number(value.height, 1, OFFSET_LIMIT, 1),
    }
end

-- Builds a clean settings table from untrusted saved data; unknown keys are dropped.
function Config.sanitize(raw)
    if type(raw) ~= "table" then
        raw = {}
    end
    local clean = {
        version = Config.VERSION,
        view = choice(raw.view, VIEWS, "expanded"),
        compactTab = choice(raw.compactTab, COMPACT_TABS, "professions"),
        tab = choice(raw.tab, TABS, "home"),
        -- Unset until the player picks one: the game's language decides.
        language = choice(raw.language, LANGUAGES, nil),
        scale = number(raw.scale, Config.SCALE_MIN, Config.SCALE_MAX, 1),
        opacity = number(raw.opacity, Config.OPACITY_MIN, Config.OPACITY_MAX, 1),
        textScale = number(raw.textScale, Config.TEXT_MIN, Config.TEXT_MAX, 1),
        contrast = boolean(raw.contrast, false),
        bigPins = boolean(raw.bigPins, false),
        tooltips = boolean(raw.tooltips, true),
        showSpots = boolean(raw.showSpots, true),
        hideGrey = boolean(raw.hideGrey, false),
        jobsTerms = boolean(raw.jobsTerms, false),
        locked = boolean(raw.locked, false),
        iconShown = boolean(raw.iconShown, true),
        iconAngle = number(raw.iconAngle, 0, 360, DEFAULT_ICON_ANGLE),
        -- Whether Joby stays on screen as a small button the size of a skill.
        mini = boolean(raw.mini, false),
        expandedSize = size(raw.expandedSize),
        compactSize = size(raw.compactSize),
    }
    for _, key in ipairs(POSITION_KEYS) do
        clean[key] = position(raw[key])
    end
    return clean
end

local function isId(value)
    return isFiniteNumber(value) and value > 0 and value < 1e9 and value == math.floor(value)
end

local function idSet(value)
    local clean = {}
    if type(value) == "table" then
        for id, flag in pairs(value) do
            if isId(id) and flag == true then
                clean[id] = true
            end
        end
    end
    return clean
end

local function idNumbers(value, maximum)
    local clean = {}
    if type(value) == "table" then
        for id, amount in pairs(value) do
            if isId(id) and isId(amount) and amount <= maximum then
                clean[id] = amount
            end
        end
    end
    return clean
end

local SOURCE_TEXT_LIMIT = 500

-- Removes the game's markup so saved text can never inject links or textures.
function Config.plainText(value)
    if type(value) ~= "string" then
        return nil
    end
    local text = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
        :gsub("|H.-|h", ""):gsub("|h", ""):gsub("|n", "\n"):gsub("|", "")
        :gsub("%s*[\r\n]+%s*", " · "):match("^%s*(.-)%s*$")
    if text ~= "" and #text <= SOURCE_TEXT_LIMIT then
        return text
    end
end

local function idTexts(value)
    local clean = {}
    if type(value) == "table" then
        for id, text in pairs(value) do
            if isId(id) then
                clean[id] = Config.plainText(text)
            end
        end
    end
    return clean
end

-- Per character data: recipes read from the profession windows and the shopping list.
function Config.sanitizeCharacter(raw)
    if type(raw) ~= "table" then
        raw = {}
    end
    return {
        known = idSet(raw.known),
        read = idSet(raw.read),
        yields = idNumbers(raw.yields, 1000),
        list = idNumbers(raw.list, 999),
        sources = idTexts(raw.sources),
        welcomed = raw.welcomed == true,
    }
end

local function entryName(entry)
    local name = type(entry) == "table" and Config.plainText(entry.n)
    return name and #name <= 100 and name or nil
end

-- Recipes read from the game that the shipped data does not have yet. A game update
-- may remove any of them, so those of another build are forgotten and read again.
function Config.sanitizeDiscovered(raw, build)
    local clean = { recipes = {}, items = {}, build = build }
    if type(raw) ~= "table" or type(raw.recipes) ~= "table" or type(raw.items) ~= "table"
        or build and raw.build ~= build then
        return clean
    end
    clean.build = type(raw.build) == "string" and raw.build or nil
    for id, item in pairs(raw.items) do
        local name = entryName(item)
        if isId(id) and name then
            clean.items[id] = { n = name, q = number(item.q, 0, 5, 1), l = 0, c = 0, sc = 0, new = true }
        end
    end
    for id, recipe in pairs(raw.recipes) do
        local name = entryName(recipe)
        if isId(id) and name and isId(recipe.s) then
            local entry = { n = name, s = recipe.s, l = 0, y = 0, g = 0, r = 0, new = true }
            entry.m = clean.items[recipe.m] and recipe.m or nil
            entry.c = isId(recipe.c) and recipe.c <= 1000 and recipe.c or nil
            local reagents, listed = {}, type(recipe.re) == "table" and recipe.re or {}
            for index = 1, math.min(#listed, 40) - 1, 2 do
                if clean.items[listed[index]] and isId(listed[index + 1]) then
                    reagents[#reagents + 1] = listed[index]
                    reagents[#reagents + 1] = listed[index + 1]
                end
            end
            entry.re = #reagents > 0 and reagents or nil
            clean.recipes[id] = entry
        end
    end
    return clean
end

-- A date in seconds; far larger than any id.
local function isTime(value)
    return isFiniteNumber(value) and value > 0
end

-- Auction prices in copper, kept per realm and faction.
function Config.sanitizePrices(raw)
    local clean = {}
    if type(raw) == "table" then
        for realm, entry in pairs(raw) do
            if type(realm) == "string" and #realm <= 100 and type(entry) == "table" and isTime(entry.time) then
                clean[realm] = { time = entry.time, items = idNumbers(entry.items, 999999999) }
                if isTime(entry.previousTime) then
                    clean[realm].previousTime = entry.previousTime
                    clean[realm].previous = idNumbers(entry.previous, 999999999)
                end
            end
        end
    end
    return clean
end

local function isTenth(value)
    return isFiniteNumber(value) and value >= 0 and value <= 1000 and value == math.floor(value)
end

-- Gathering spots by map; anything malformed is dropped.
function Config.sanitizeSpots(raw)
    local clean = {}
    if type(raw) ~= "table" then
        return clean
    end
    for uiMap, list in pairs(raw) do
        if isId(uiMap) and type(list) == "table" then
            local kept = {}
            for index = math.max(1, #list - Config.SPOTS_PER_MAP + 1), #list do
                local spot = list[index]
                if type(spot) == "table" and isId(spot.o) and isTenth(spot.x) and isTenth(spot.y)
                    and isId(spot.n) then
                    kept[#kept + 1] = { o = spot.o, x = spot.x, y = spot.y, n = spot.n,
                        i = isId(spot.i) and spot.i or nil }
                end
            end
            clean[uiMap] = #kept > 0 and kept or nil
        end
    end
    return clean
end

-- Everything the player can change goes back to how it was installed. What Joby has collected
-- for them (prices, gathering spots and recipes) and their contacts are not settings and stay.
function Config.resetInterface(settings)
    local prices, spots, discovered = settings.prices, settings.spots, settings.discovered
    local contacts = settings.contacts
    for key in pairs(settings) do
        settings[key] = nil
    end
    for key, value in pairs(Config.sanitize()) do
        settings[key] = value
    end
    settings.prices, settings.spots, settings.discovered = prices, spots, discovered
    settings.contacts = contacts
end
