local support = dofile("tests/support.lua")
local ns = support.load({
    "Joby/Core/Config.lua",
    "Joby/Core/Contacts.lua",
    "Joby/Core/Layout.lua",
    "Joby/Core/Professions.lua",
    "Joby/Core/Catalog.lua",
    "Joby/Core/Pricing.lua",
    "Joby/Core/Shopping.lua",
    "Joby/Core/Advisor.lua",
    "Joby/Core/Dungeons.lua",
    "Joby/Core/Gathering.lua",
    "Joby/Core/Camp.lua",
    "Joby/Core/Guide.lua",
    "Joby/Core/Routes.lua",
    "Joby/Core/Requests.lua",
    "Joby/Core/Orders.lua",
    "Joby/Core/App.lua",
})

-- Saved data is untrusted: bad types, ranges and unknown keys must not survive.
local clean = ns.Config.sanitize({
    view = "evil",
    tab = 5,
    scale = 99,
    opacity = 0 / 0,
    locked = "yes",
    injected = "x",
    iconPosition = { point = "CENTER", relativePoint = "CENTER", x = math.huge, y = 0 },
    compactPosition = { point = "CENTER", relativePoint = "TOP", x = 1e9, y = -5, extra = 1 },
    expandedSize = { width = "900", height = 500 },
})
assert(clean.view == "expanded" and clean.tab == "home")
assert(clean.scale == ns.Config.SCALE_MAX and clean.opacity == 1 and clean.locked == false)
assert(clean.injected == nil and clean.iconPosition == nil and clean.expandedSize == nil)
assert(clean.compactPosition.x == 10000 and clean.compactPosition.extra == nil)
assert(ns.Config.sanitize("corrupt").iconShown == true)
assert(ns.Config.sanitize({ compactTab = "jobs" }).compactTab == "jobs")

-- Order whispers: the customer's language, who brings what, and messages the chat can take.
do
    local Orders = ns.Orders
    assert(Orders.language("busco sastre", "en") == "es" and Orders.language("LF tailor pls", "es") == "en")
    assert(Orders.language("¿alguien?", "en") == "es" and Orders.language("xyz", "en") == "en")
    local words = { ORDER_BRING = "%s bring %s", ORDER_ALL_MINE = "%s all", ORDER_PLAIN = "%s plain",
        ORDER_SHARED = "%s mine %s yours %s", ORDER_TIP = "tip", ORDER_PRICE = "%d gold",
        ORDER_ASKTIP = "asktip", ORDER_BRING_ASK = "ok?", ORDER_ALL_MINE_ASK = "ok?",
        ORDER_PLAIN_ASK = "ok?", ORDER_SHARED_ASK = "ok?" }
    local order = { item = "Bag", money = "tip",
        materials = { { name = "Cloth", count = 4, mine = true }, { name = "Thread", count = 1, mine = false } } }
    assert(Orders.craft(words, order)[1] == "Bag mine 4x Cloth yours 1x Thread tip ok?")
    order.materials[1].mine, order.money, order.gold = false, "price", "2"
    assert(Orders.craft(words, order)[1] == "Bag bring 4x Cloth, 1x Thread 2 gold ok?")
    order.money = "asktip"
    assert(Orders.craft(words, order)[1] == "Bag bring 4x Cloth, 1x Thread asktip ok?")
    order.materials, order.money, order.gold = {}, "price", ""
    assert(Orders.craft(words, order)[1] == "Bag plain ok?")
    local link = "|cffffffff|Hitem:1::::|h[Linen Cloth " .. ("x"):rep(80) .. "]|h|r"
    local messages = Orders.split("a " .. link .. " " .. link .. " " .. link .. ".")
    assert(#messages > 1 and table.concat(messages, " ") == "a " .. link .. " " .. link .. " " .. link .. ".")
    for _, message in ipairs(messages) do
        assert(#message <= Orders.LIMIT)
        local _, opened = message:gsub("|H", "")
        local _, closed = message:gsub("%]|h", "")
        assert(opened == closed, "a link is never cut")
    end
end

-- Contacts: one short string per person, found however the name is written.
do
    local Contacts, book = ns.Contacts, {}
    assert(Contacts.set(book, "  ana   SOL ", "+") and book["Ana Sol"] == "+")
    assert(Contacts.get(book, "Ana Sol-Reino") == "+", "a name without realm covers any realm")
    assert(Contacts.set(book, "ana sol", "-", "no pagó") and book["Ana Sol"] == "-no pagó")
    assert(Contacts.set(book, "Ana Sol", "+") and book["Ana Sol"] == "+no pagó", "the note is kept")
    assert(Contacts.set(book, "Ana Sol", "+", "") and book["Ana Sol"] == "+")
    assert(not Contacts.set(book, "   ", "+") and not Contacts.set(book, "Leo", "?"))
    assert(Contacts.set(book, "Leo-Uno", "-") and not Contacts.get(book, "Leo-Dos"))
    assert(#Contacts.list(book, "LEO") == 1 and Contacts.list(book)[1].name == "Ana Sol")
    Contacts.remove(book, "ana sol")
    assert(not book["Ana Sol"])
    local clean = Contacts.sanitize({ ["Eva"] = "+|cffff0000roja|r", ["Mal"] = "x", [3] = "+", Num = 1 })
    assert(clean.Eva == "+roja" and not clean.Mal and not clean.Num and next(clean, next(clean)) == nil)
    local settings = { contacts = book }
    ns.Config.resetInterface(settings)
    assert(settings.contacts == book, "resetting the interface keeps the contacts")
end
assert(ns.Config.sanitize({ compactTab = "invalid" }).compactTab == "professions")

local readable = ns.Config.sanitize({ textScale = 9, contrast = "yes", bigPins = true })
assert(readable.textScale == ns.Config.TEXT_MAX and readable.contrast == false and readable.bigPins)
assert(ns.Config.sanitize({}).textScale == 1)

-- Larger text needs a larger window, and only grows while that window fits the screen.
assert(ns.Layout.textScale(1.3, 1920, 1080, 1) == 1.3)
assert(ns.Layout.textScale(1.3, 1024, 768, 1.6) == 1, "a tiny screen keeps the normal text")
assert(ns.Layout.bounds(1920, 1080, 1, false, 1.3) == 962)

-- The window always fits the screen, even a tiny one at a large scale.
local compactWidth, compactHeight = ns.Layout.size({ width = 5000, height = 10 }, 1920, 1080, 1, true)
assert(compactWidth == 480 and compactHeight == 400, "the compact view resizes within its own limits")
assert(ns.Layout.sidePanel(600) == 236 and ns.Layout.sidePanel(1200) == 380)

-- Home page: the cards change columns with the width, and the picture keeps half of the height.
local columns, cardWidth = ns.Layout.cards(700, 5, 1, 8)
assert(columns == 3 and cardWidth == 228)
assert(ns.Layout.cards(420, 5, 1, 8) == 1 and ns.Layout.cards(700, 5, 1.5, 8) == 2)
columns, cardWidth = ns.Layout.cards(1100, 1, 1, 8)
assert(columns == 1 and cardWidth == 310, "a single card does not stretch")
-- The background keeps its shape: a wider page trims height, a taller one trims the sides.
local left, right, top, bottom = ns.Layout.fill(1000, 250, 2)
assert(left == 0 and right == 1 and top == 0.125 and bottom == 0.625)
left, right, top, bottom = ns.Layout.fill(500, 500, 2)
assert(left == 0.25 and right == 0.75 and top == 0 and bottom == 1)
assert(ns.Layout.cards(700, 0, 1, 8) == 1)
local coverSide, cardsArea = ns.Layout.cover(760, 700, 170)
assert(coverSide == 506 and cardsArea == 170)
coverSide, cardsArea = ns.Layout.cover(660, 360, 500)
assert(coverSide == 172 and cardsArea == 164, "too many cards scroll instead of hiding the picture")

local width, height = ns.Layout.size({ width = 5000, height = 10 }, 1920, 1080, 1)
assert(width == 1200 and height == 440)
width, height = ns.Layout.size(nil, 800, 600, 1.4)
assert(width == 571 and height == 428, "a small screen still holds the window")
assert(select(2, ns.Layout.size(nil, 800, 600, 1.4, true)) == 420)

local list = ns.Professions.build({
    { name = "Sastrería|r", rank = 500, maxRank = 150, bonus = -3 },
    { name = "" },
    { name = 7 },
})
assert(#list == 1 and list[1].name == "Sastrería||r" and list[1].rank == 150 and list[1].bonus == 0)

local watching, renders = false, 0
local game = {
    watch = function()
        watching = true
    end,
    readProfessions = function()
        return { { name = "Minería", rank = 1, maxRank = 75 } }
    end,
    knownRecipes = function()
        return {}
    end,
}
local view = {
    render = function()
        renders = renders + 1
    end,
}
local app = ns.App.new(ns.Config.sanitize({ iconShown = false }), game, view)

app:start()
assert(watching and not app:isIconShown(), "a hidden icon stays hidden at login")
app:open()
app:minimize()
assert(app:isIconShown(), "minimizing must leave a way back")
app:setOption("iconShown", false)
assert(not app:isIconShown(), "an explicit hide wins")
app:setOption("view", "compact")
assert(app.settings.view == "expanded", "only whitelisted options can be set")
local before = renders
app:onProfessionsChanged()
assert(watching and renders == before + 1, "a closed window keeps following the game")

local queued = {}
game.later = function(_, callback)
    queued[#queued + 1] = callback
end
app:onBagsChanged()
assert(#queued == 0, "a closed window has nothing to redraw")
app:open()
before = renders
app:onBagsChanged()
app:onBagsChanged()
assert(#queued == 1 and renders == before, "a burst of bag changes waits for one redraw")
queued[1]()
app:onBagsChanged()
assert(renders == before + 1 and #queued == 2, "the next change is scheduled again")
app:minimize()

local character = ns.Config.sanitizeCharacter({
    known = { [5] = true, [-1] = true, x = true, [6] = "yes" },
    yields = { [5] = 2, [6] = 1e9 },
    list = "corrupt",
})
assert(character.known[5] and not character.known[-1] and not character.known.x and not character.known[6])
assert(character.yields[5] == 2 and character.yields[6] == nil and next(character.list) == nil)
local prices = ns.Config.sanitizePrices({
    ["Reino-Alliance"] = { time = 10, items = { [1] = 50, [2] = -3, [3] = 0 / 0 } },
    broken = { items = {} },
})
assert(prices["Reino-Alliance"].items[1] == 50 and not prices["Reino-Alliance"].items[2])
assert(not prices["Reino-Alliance"].items[3] and prices.broken == nil)
assert(not prices["Reino-Alliance"].previous)
local history = ns.Config.sanitizePrices({
    ["Reino-Alliance"] = { time = 20, items = { [1] = 50 }, previousTime = 10, previous = { [1] = 40, [2] = "x" } },
})["Reino-Alliance"]
assert(history.previousTime == 10 and history.previous[1] == 40 and not history.previous[2])
-- Real scan dates are far above the id range.
local dated = ns.Config.sanitizePrices({
    ["Reino-Alliance"] = { time = 1800000900, items = { [1] = 50 }, previousTime = 1800000000, previous = { [1] = 40 } },
})["Reino-Alliance"]
assert(dated and dated.time == 1800000900 and dated.previous[1] == 40, "prices survive a reload")

-- Crafting economics on a tiny fake database. Items 3 and 4 are crafted from each other.
local data = {
    items = { [1] = { n = "a", buy = 100 }, [2] = { n = "b" }, [3] = { n = "c" }, [4] = { n = "d" } },
    recipes = {
        [10] = { n = "r", s = 197, l = 1, m = 2, re = { 1, 2 } },
        [11] = { n = "s", s = 197, l = 1, m = 3, re = { 4, 1 } },
        [12] = { n = "t", s = 197, l = 1, m = 4, re = { 3, 1 } },
    },
}
local catalog = ns.Catalog.new({ get = function(section) return data[section] or {} end })
local market = {}
local function evaluate(id)
    return ns.Pricing.new(catalog, function(item) return market[item] end):evaluate(id)
end

assert(evaluate(10).verdict == "nodata", "a missing price is never zero")
market[2] = 1000
local result = evaluate(10)
assert(result.cost == 200 and result.sale == 950 and result.profit == 750 and result.verdict == "profit")
market[2] = 220
assert(evaluate(10).verdict == "low")
market[2] = 100
assert(evaluate(10).verdict == "loss")
assert(evaluate(11).cost == nil, "recipe cycles must end")
market[4] = 7
assert(evaluate(11).cost == 7)

-- Repairing starts the saved data over, keeping the shopping list and the contacts.
local settings = ns.Config.sanitize({ view = "compact", locked = true })
settings.contacts = { ["Ana Sol"] = "+" }
local kept = ns.Config.sanitizeCharacter({ known = { [5] = true }, list = { [7] = 2 } })
ns.App.new(settings, game, view, kept):repair()
assert(settings.contacts["Ana Sol"] == "+")
assert(settings.repaired and settings.view == "expanded" and not settings.locked)
assert(next(settings.prices) == nil and next(settings.discovered.recipes) == nil)
assert(kept.list[7] == 2 and not kept.known[5])
assert(not ns.Config.sanitize(settings).repaired, "reported only once")

-- Shortcuts remember where they came from; picking a tab starts over.
local walker = ns.App.new(ns.Config.sanitize({}), game, view)
walker:showProfession(197, "learn")
walker:showOnMap({ key = "c1" })
walker:showOnMap({ key = "c2" })
assert(walker:previousTab() == "professions", "staying on a tab is not a step")
assert(walker:goBack() and walker.settings.tab == "professions" and walker.professionView == "learn")
assert(walker:goBack() and walker.settings.tab == "home" and not walker:goBack())
walker:showOnMap({ key = "c1" })
walker:minimize()
walker:open()
assert(not walker:previousTab(), "reopening starts on Home with nothing to go back to")
walker:showGathering(186)
walker:selectTab("dungeons")
assert(not walker:previousTab())

-- The shopping list: saved counts are checked, materials add up, and a repair keeps it.
local shopper = ns.Config.sanitizeCharacter({ list = { [10] = 2, [11] = 1, [12] = 5000, [99] = 1 } })
assert(shopper.list[10] == 2 and shopper.list[12] == nil)
local needed = ns.Shopping.materials(catalog, shopper.list)
assert(#needed == 2 and needed[1].id == 1 and needed[1].need == 4 and needed[2].id == 4 and needed[2].need == 1,
    "a recipe that no longer exists is left out")
local shop = ns.App.new(ns.Config.sanitize({}), game, view, shopper)
shop:addToList(10, 5000)
assert(shopper.list[10] == ns.Shopping.MAX)
shop:addToList(11, -1)
assert(shopper.list[11] == nil)
shop:repair()
assert(shopper.list[10] == ns.Shopping.MAX)

local teachable = { id = 1, recipe = { l = 50, t = { 7 } } }
assert(ns.Catalog.learnable(teachable, 50, {}) and not ns.Catalog.learnable(teachable, 49, {}))
assert(not ns.Catalog.learnable(teachable, 50, { [1] = true }))
assert(not ns.Catalog.learnable({ id = 2, recipe = { l = 1 } }, 50, {}), "no trainer teaches it")

local short, cost = ns.Shopping.missing({ { id = 1, need = 4 }, { id = 2, need = 1 } },
    function() return 1 end, function() return 10 end)
assert(short == 1 and cost == 30)
short, cost = ns.Shopping.missing({ { id = 1, need = 4 } }, function() return 0 end, function() end)
assert(short == 1 and cost == nil, "an unknown price is never zero")

-- What a profession can do next, and its recipes filtered and ordered.
local craft = ns.Catalog.new({ get = function(section)
    return ({
        recipes = {
            [1] = { n = "a", s = 197, l = 1, y = 20, g = 30, r = 40, t = { 7 } },
            [2] = { n = "b", s = 197, l = 60, y = 90, g = 100, r = 110, t = { 7 } },
        },
        ranks = { [197] = { {}, { req = 50 } } },
    })[section] or {}
end })
local tailor = { skillLine = 197, rank = 60, maxRank = 75 }
local notes = { read = {}, known = {}, sources = {} }
local function kinds()
    local found = {}
    for index, action in ipairs(ns.Advisor.actions(craft, notes, tailor)) do
        found[index] = action.kind
    end
    return table.concat(found, " ")
end
assert(kinds() == "rank read")
notes.read[197] = true
assert(kinds() == "rank learn")
assert(ns.Advisor.skillUp(craft:recipe(1), 10) == 3 and ns.Advisor.skillUp(craft:recipe(1), 40) == nil)
local function listed(filter, order)
    local found = {}
    for index, row in ipairs(ns.Advisor.recipes(craft, notes, tailor, {
        filter = filter, order = order,
        matches = function() return true end,
        evaluate = function() return {} end,
    })) do
        found[index] = row.id
    end
    return table.concat(found, " ")
end
assert(listed("missing", "level") == "1 2" and listed("all", "profit") == "")
notes.known[1], notes.known[2] = true, true
assert(listed("known", "skillup") == "2", "grey recipes give no skill")

-- Dungeons: what is shown and what counts for the player.
local deadmines = { n = "Deadmines", l = 18, b = { { n = "VanCleef" } } }
local function shows(kind, band, text)
    return ns.Dungeons.matches(deadmines, { kind = kind, band = band,
        matches = function(name) return name:find(text, 1, true) ~= nil end })
end
assert(shows("all", 0, "") and shows("dungeon", 1, "Cleef"))
assert(not shows("raid", 0, "") and not shows("all", 2, "") and not shows("all", 0, "Onyxia"))
assert(ns.Dungeons.countForYou({ { mine = true }, { mine = true, known = true }, {},
    { mine = true, chance = 0 } }) == 1, "an unconfirmed drop is not counted")

-- Only the player's professions show, and shared materials name no others.
local books = { [1] = { n = "Cloth", c = 7 }, [2] = { n = "Ore", c = 7 } }
local stub = {
    loot = function(_, drops, own, _, _, into)
        local list = into or {}
        for index = 1, #(drops or {}), 2 do
            local mine = drops[index] == 1 and own[197] == true
            list[#list + 1] = { id = drops[index], mine = mine, professions = {}, skills = { 129, 197 } }
        end
        return list
    end,
    item = function(_, id) return books[id] end,
    sortLoot = function(list) return list end,
}
local function looted(skills)
    return ns.Dungeons.loot(stub, { skills = skills, known = {}, mode = "mine" }, { 1, 5, 2, 5 })
end
local tailored = looted({ [197] = true })
assert(#tailored == 1 and #tailored[1].skills == 1 and tailored[1].skills[1] == 197)
assert(#looted({}) == 0)

-- Learned recipes are told apart from missing ones, each counted once.
local taught = {
    loot = function(_, drops, _, known, _, into)
        local list = into or {}
        for index = 1, #(drops or {}), 2 do
            local id = drops[index]
            list[#list + 1] = { id = id, mine = true, recipe = {}, recipeId = id, known = known[id] == true,
                professions = { 197 }, skills = {} }
        end
        return list
    end,
    item = function() return { c = 9 } end,
    sortLoot = function(list) return list end,
    section = function() return {} end,
}
local place = { b = { { i = { 1, 5, 2, 5 } }, { i = { 2, 5 } } }, t = { 3, 5 } }
local learned = { skills = { [197] = true }, known = { [1] = true }, mode = "missing" }
local missing, known = ns.Dungeons.recipes(taught, learned, place)
assert(missing == 2 and known == 1)
local still = ns.Dungeons.loot(taught, learned, place.b[1].i)
assert(#still == 1 and still[1].id == 2, "only what is still to learn")

-- Architecture, checked on the files the game loads: the core never reaches for the interface or
-- the game, the interface asks the adapters about the game and never writes the application state,
-- and the adapters do not know the interface.
local RULES = {
    Core = { "CreateFrame", "UIParent", "GameTooltip", "ns%.Game%.", "ns%.Widgets" },
    UI = { "C_%u%w+%.", "InCombatLockdown", "GetPlayerFacing", "app%.[%w_%.]+ =[^=]" },
    Adapters = { "ns%.Widgets", "ns%.View", "ns%.Window", "ns%.Format", "ns%.%w+Page" },
}
local checked = 0
for line in io.lines("Joby/Joby.toc") do
    local layer = line:match("^(%a+)\\%w+%.lua")
    if RULES[layer] then
        checked = checked + 1
        local path = "Joby/" .. line:match("^%S+"):gsub("\\", "/")
        local file = assert(io.open(path))
        local code = file:read("*a")
        file:close()
        for _, forbidden in ipairs(RULES[layer]) do
            assert(not code:find(forbidden), path .. " must not use " .. forbidden)
        end
    end
end
assert(checked >= 25, "the architecture check must read every layer")

-- The chosen language survives a repair; anything unknown falls back to the game's.
assert(ns.Config.sanitize({ language = "fr" }).language == nil)
local english = ns.Config.sanitize({ language = "en" })
ns.App.new(english, game, view, kept):repair()
assert(english.language == "en")

-- English names go over the Spanish data, boss by boss; without them the data stays as it is.
local translated = support.load({ "Joby/Core/Data.lua" })
translated.language = "en"
translated.Data.add("dungeons", function() return { [1] = { n = "Minas", l = 17, b = { { n = "Jefe" }, { n = "Otro" } } } } end)
translated.Data.add("en_dungeons", function() return { [1] = { n = "Mines", bosses = { "Boss" } } } end)
translated.Data.add("maps", function() return { [1] = "Bosque", [2] = "Teldrassil" } end)
translated.Data.add("en_maps", function() return { [1] = "Forest" } end)
local mines = translated.Data.get("dungeons")[1]
assert(mines.n == "Mines" and mines.l == 17 and mines.b[1].n == "Boss" and mines.b[2].n == "Otro")
assert(translated.Data.get("maps")[1] == "Forest" and translated.Data.get("maps")[2] == "Teldrassil")

-- A game update forgets what was learnt, as any of it may have been removed.
local learnt = { build = "1.0.0.1", recipes = { [9] = { n = "Receta", s = 197 } }, items = {} }
assert(ns.Config.sanitizeDiscovered(learnt, "1.0.0.1").recipes[9])
assert(not ns.Config.sanitizeDiscovered(learnt, "1.0.0.2").recipes[9])

-- Gathering: what was looted is remembered where the player stood.
local gathered = ns.App.new(ns.Config.sanitize({}), {
    lootedObjects = function()
        return { { guid = "g1", node = 1, item = 4 }, { guid = "g2", node = 3 } }
    end,
    playerMap = function() return 7 end,
    playerPosition = function() return 41.23, 60 end,
}, view)
local nodes = { [1] = { n = "Vena", k = "m", sk = 65 }, [2] = { n = "vena", k = "m", sk = 65 }, [3] = { n = "Cofre" } }
gathered:onLoot(nodes)
gathered:onLoot(nodes)
local spots = gathered.settings.spots
assert(#spots[7] == 1 and spots[7][1].n == 1 and spots[7][1].x == 412 and spots[7][1].i == 4,
    "each loot counts once and chests are not gathering")
ns.Gathering.add(spots, 7, 1, nil, 41.9, 60)
ns.Gathering.add(spots, 7, 2, nil, 80, 10)
assert(#spots[7] == 2 and spots[7][1].n == 2)
local mining = ns.Catalog.new({ get = function() return nodes end })
local resources = ns.Gathering.resources(mining, spots, 186)
assert(#resources == 1 and resources[1].times == 3 and resources[1].item == 4)
assert(#ns.Gathering.resources(mining, spots, 182) == 0)
local difficulty = ns.Gathering.difficulty
assert(difficulty(65, 60) == "red" and difficulty(65, 60, 5) == "orange" and difficulty(65, 90) == "yellow"
    and difficulty(65, 115) == "green" and difficulty(65, 165) == "grey" and difficulty(nil, 1) == nil)
local saved = ns.Config.sanitizeSpots({ [7] = { spots[7][1], { o = 1, x = 2000, y = 1, n = 1 }, "no" }, bad = {} })
assert(#saved[7] == 1 and saved[7][1].o == 1 and not saved.bad)
gathered:repair()
assert(#gathered.settings.spots[7] == 2, "a repair keeps the gathering spots")
gathered:clearSpots()
assert(next(gathered.settings.spots) == nil)

-- What an item is good for, and dungeons from easiest to hardest.
data.recipes[10].i = { 4 }
data.dungeons = { [1] = { n = "b", l = 30 }, [2] = { n = "a", l = 10 }, [3] = { n = "a", l = 30 } }
local fresh = ns.Catalog.new({ get = function(section) return data[section] or {} end })
assert(fresh:teaches(4) == 10 and fresh:teaches(1) == nil)
assert(fresh:usedBy(1)[1] == 197 and #fresh:usedBy(1) == 1 and #fresh:usedBy(99) == 0)

-- Boss loot: the player's missing recipes, then materials, then known ones, then the rest.
local drops = { 99, 90, 4, 5, 1, 50 }
local function ids(list)
    local result = {}
    for index, entry in ipairs(fresh.sortLoot(list)) do
        result[index] = entry.id
    end
    return table.concat(result, ",")
end
assert(ids(fresh:loot(drops, { [197] = true }, {})) == "4,1,99")
assert(ids(fresh:loot(drops, { [197] = true }, { [10] = true })) == "1,4,99")
assert(ids(fresh:loot(drops, {}, {})) == "4,99,1")
assert(fresh:loot({ 99, 1 }, { [393] = true }, {}, true)[1].mine)
assert(not fresh:loot({ 99, 1 }, { [393] = true }, {})[1].mine)
assert(table.concat(fresh:loot({ 99, 1 }, {}, {}, true)[1].professions, ",") == "393")
-- An unknown recipe item still says which profession it is for; a class book has none.
data.items[500], data.items[501] = { n = "Formula", c = 9, sc = 8 }, { n = "Tome", c = 9, sc = 0 }
local books = fresh:loot({ 500, 1, 501, 1 }, { [333] = true }, {})
assert(books[1].mine and books[1].professions[1] == 333 and #books[2].professions == 0)

-- What is inside a dungeon is reached through its entrance.
local caves = { dungeons = { [1] = { n = "Cave", l = 1, x = { 1449, 480, 60 } } } }
local inside = ns.Catalog.new({ get = function(section) return caves[section] or {} end })
local spot = inside:location({ n = "Boss", dg = "Cave", p = { { 1, 10, 10 } } })
assert(spot.map == 1449 and spot.x == 48 and spot.y == 6)
assert(inside:location({ n = "Lost", dg = "Nowhere" }) == nil)
local order = fresh:dungeons()
assert(order[1].id == 2 and order[2].id == 3 and order[3].id == 1)

-- A damaged data block must not take the rest of its section with it.
local dataNs = support.load({ "Joby/Core/Data.lua" })
dataNs.Data.add("items", function() error("damaged") end)
dataNs.Data.add("items", function() return { [1] = { n = "shipped" } } end)
assert(dataNs.Data.get("items")[1])
dataNs.Data.add("en_items", function() return { [1] = { n = "english" } } end)
dataNs.Data.add("npcs", function() return { [1] = { n = "kept" } } end)
dataNs.Data.release("^en_")
assert(next(dataNs.Data.get("en_items")) == nil and dataNs.Data.get("npcs")[1], "only English is freed")

-- Learnt entries fill gaps only, also in an already built section.
dataNs.Data.extend("items", { [1] = { new = true }, [2] = { new = true } })
assert(dataNs.Data.get("items")[1].n == "shipped" and dataNs.Data.get("items")[2].new)
local learnt = ns.Config.sanitizeDiscovered({
    recipes = { [9] = { n = "x|r", s = 197, re = { 1, 2, 404, 1 }, m = 404 }, [8] = { n = 5, s = 197 } },
    items = { [1] = { n = "a", q = 99 } },
})
assert(learnt.recipes[9].n == "x" and #learnt.recipes[9].re == 2 and not learnt.recipes[9].m)
assert(not learnt.recipes[8] and learnt.items[1].q == 5)

-- Every filter and order of the recipe list.
notes.known = { [1] = true }
assert(listed("known", "level") == "1" and listed("missing", "level") == "2")
assert(listed("learnable", "level") == "2" and listed("all", "saving") == "")
local function valued(order, values)
    local found = {}
    for index, row in ipairs(ns.Advisor.recipes(craft, notes, tailor, {
        filter = "all", order = order,
        matches = function() return true end,
        evaluate = function(id) return values[id] end,
    })) do
        found[index] = row.id
    end
    return table.concat(found, " ")
end
assert(valued("profit", { { profit = 5 }, { profit = 9 } }) == "2 1", "the most profitable first")
assert(valued("profit", { { profit = -5 }, { profit = 9 } }) == "2", "a loss is not a way to earn")
assert(valued("saving", { { saving = 7 }, { saving = 0 } }) == "1")
notes.known = { [1] = true, [2] = true }
assert(valued("skillup", { { cost = 50 }, {} }) == "2", "only recipes that still give skill")
assert(#ns.Advisor.actions(craft, notes, { rank = 1, maxRank = 75 }) == 0, "an unknown profession has no actions")
assert(kinds() == "rank", "nothing left to learn")
local miner = ns.Advisor.actions(craft, notes, { skillLine = 186, rank = 1, maxRank = 75 })
assert(#miner == 1 and miner[1].kind == "gather")

-- What nobody knows how to get is set apart until something says otherwise.
local pending = { items = {
        [1] = { n = "lost" }, [2] = { n = "sold", v = { 5 } }, [3] = { n = "made" }, [4] = { n = "formula" },
    }, recipes = {
        [10] = { n = "a", s = 197, l = 1, y = 2, g = 3, r = 4, i = { 4 }, m = 3, re = { 1, 1, 2, 1 } },
        [11] = { n = "b", s = 197, l = 2, y = 3, g = 4, r = 5, t = { 5 } },
    } }
local later = ns.Catalog.new({ get = function(section) return pending[section] or {} end })
local mine, prices, bags = { known = {}, sources = {} }, {}, {}
local function price(id) return prices[id] end
local function have(id) return bags[id] or 0 end
local function filtered(filter)
    local found = {}
    for index, row in ipairs(ns.Advisor.recipes(later, mine, tailor, {
        filter = filter, order = "level", price = price,
        matches = function() return true end,
        evaluate = function() return {} end,
    })) do
        found[index] = row.id
    end
    return table.concat(found, " ")
end
local function waiting(id) return ns.Advisor.futureItem(later, mine, id, price, have) end
assert(filtered("future") == "10" and filtered("missing") == "11" and filtered("all") == "11",
    "an auction line alone is not a source")
assert(waiting(1) and not waiting(2) and waiting(3), "made only by a recipe nobody can get")
bags[1] = 1
assert(not waiting(1), "what is owned stays")
bags[1], prices[1], prices[4] = nil, 5, 9
assert(not waiting(1) and filtered("future") == "" and filtered("missing") == "10 11", "somebody sells it")
prices[4], mine.sources[10] = nil, "Vendor"
assert(filtered("future") == "", "the game says where")
mine.sources[10], mine.known[10] = nil, true
assert(filtered("future") == "" and filtered("known") == "10" and not waiting(3), "already known")
pending.recipes[12] = { n = "starter", s = 197, l = 1, y = 2, g = 3, r = 4, a = 1 }
assert(later:recipeSourced(12), "learnt by itself with the profession")

-- Every way of getting a material, each with what the player needs to know.
local world = {
    items = {
        [1] = { n = "mat", c = 7, how = "LOTUS", v = { 5 }, buy = 10, g = { 100, 101, 999 }, fz = { 7, 8 }, fa = { 7 },
            sk = { { 6, 20, 30 } }, dn = 500, d = { { "c1", 0.01 }, { "c2", 0.01 }, { "c3", 0.01 },
                { "c4", 0.01 }, { "o7", 0.01 } } },
        [2] = { n = "formula", i = true, how = "FISH", qr = { 44 }, v = { 5 }, d = { { "o7", 50 } } },
        [3] = { n = "bound", bop = true },
    },
    recipes = { [20] = { n = "r", s = 197, l = 1, t = { 5 }, i = { 2, 3, 404 } } },
    objects = { [100] = { n = "vein", k = "m", sk = 1 }, [101] = { n = "school", k = "f" }, [7] = { n = "chest" } },
    npcs = { [1] = { n = "a" }, [2] = { n = "b", dg = "Cave" }, [3] = { n = "c" }, [4] = { n = "d" } },
}
local sourced = ns.Catalog.new({ get = function(section) return world[section] or {} end })
local function kindsOf(list)
    local found = {}
    for index, source in ipairs(list) do
        found[index] = source.kind
    end
    return table.concat(found, " ")
end
local mat = kindsOf(sourced:itemSources(1))
for _, kind in ipairs({ "note", "vendor", "node", "fishing", "water", "skin", "world", "drop", "dungeon" }) do
    assert(mat:find(kind, 1, true), kind)
end
local taught = kindsOf(sourced:recipeSources(20))
local anywhere = {}
for _, source in ipairs(sourced:itemSources(1)) do
    if source.kind == "water" then
        anywhere[source.map] = source.anywhere or false
    end
end
assert(anywhere[7] == true and anywhere[8] == false, "only the zones in fa are fished anywhere")
assert(taught == "trainer note vendor quest container auction", taught)
assert(#sourced:itemSources(404) == 0 and #sourced:recipeSources(404) == 0)

-- A container leads to where it is found; one nobody can place comes last.
local boxes = ns.Catalog.new({ get = function(section)
    return ({
        items = { [1] = { n = "pearl", d = { { "i2", 50 }, { "i3", 10 } } },
            [2] = { n = "lost box", d = { { "i2", 1 } } },
            [3] = { n = "clam", d = { { "c1", 5 }, { "c2", 5 }, { "i2", 5 } } } },
        npcs = { [1] = { n = "crab", p = { { 1, 1, 1 } } }, [2] = { n = "ghost" } },
    })[section] or {}
end })
assert(#boxes:origins(2) == 0 and table.concat(boxes:origins(3), " ") == "c1")
assert(boxes:itemSources(1)[1].key == "i3" and boxes:itemSources(1)[2].key == "i2")

-- World enemies worth hunting: ranked, outdoors, hostile to the Alliance, for unknown recipes
-- whose drop is not just random world loot.
local spot = { { 1, 1, 1 } }
local hunt = {
    recipes = { [1] = { n = "a", s = 197, l = 1, i = { 10, 11 } }, [2] = { n = "known", s = 197, l = 1, i = { 10 } },
        [3] = { n = "random", s = 197, l = 1, i = { 12 } } },
    items = {
        [10] = { d = { { "c1", 5 }, { "c2", 5 }, { "c3", 5 }, { "c4", 5 }, { "c5", 5 }, { "o1", 5 } } },
        [11] = { d = { { "c1", 5 } } },
        [12] = { dn = 40, d = { { "c1", 1 } } },
    },
    npcs = { [1] = { n = "rare", a = 9, r = 4, p = spot }, [2] = { n = "plain", p = spot },
        [3] = { n = "inside", r = 1, p = spot, dg = "Cave" }, [4] = { n = "guard", r = 1, p = spot, f = "AH" },
        [5] = { n = "horde", a = 2, r = 1, p = spot, f = "H" } },
}
local rares = ns.Catalog.new({ get = function(section) return hunt[section] or {} end }):rares(197, { [2] = true })
assert(#rares == 2 and rares[1].key == "c5" and rares[2].key == "c1")
assert(#rares[2].recipes == 1 and rares[2].recipes[1].id == 1)

-- Gathered resources come easiest first, then by name.
local herbs = ns.Catalog.new({ get = function()
    return { [1] = { n = "B", k = "h", sk = 50 }, [2] = { n = "A", k = "h", sk = 50 },
        [3] = { n = "C", k = "h", sk = 1 }, [4] = { n = "D", k = "h" } }
end })
local field = {}
for node = 1, 4 do
    ns.Gathering.add(field, 1, node, nil, node * 10, 10)
end
local names = {}
for index, resource in ipairs(ns.Gathering.resources(herbs, field, 182)) do
    names[index] = resource.name
end
assert(table.concat(names) == "DCAB", table.concat(names))
-- The oldest spot goes first when a map is full.
local full = {}
for index = 1, ns.Config.SPOTS_PER_MAP + 1 do
    ns.Gathering.add(full, 1, index, nil, 10, 10)
end
assert(#full[1] == ns.Config.SPOTS_PER_MAP and full[1][1].o == 2)

-- Navigation history stays bounded.
local long = ns.App.new(ns.Config.sanitize({}), game, view)
for _ = 1, 30 do
    long:showProfession(197, "recipes")
    long:showOnMap({ key = "c1" })
end
assert(#long.history == 20)

-- A price update can be cancelled, and the window remembers its size and view.
local cancelled = false
local trader = ns.App.new(ns.Config.sanitize({}), {
    cancelScan = function() cancelled = true end,
    readProfessions = function() return {} end,
    knownRecipes = function() return {} end,
}, view)
trader.scan = { running = true }
trader:cancelPriceUpdate()
assert(cancelled and not trader.scan.running)
trader:saveSize(900, 500)
assert(trader.settings.expandedSize.width == 900 and not trader.settings.compactSize)
trader:toggleView()
assert(trader.settings.view == "compact")
trader:saveSize(300, 420)
assert(trader.settings.compactSize.height == 420)
trader:toggleView()
assert(trader.settings.view == "expanded")

-- Quests without a skill value sort with those that ask for 0, by id.
local asked = ns.Catalog.new({ get = function()
    return { [1] = { s = 197 }, [2] = { s = 197, sv = 0 }, [3] = { s = 197, sv = 50 }, [4] = { s = 197 } }
end })
assert(table.concat(asked:quests(197), ",") == "1,2,4,3")

-- Saved window sizes, and texts taken from the game, are checked on load.
local sized = ns.Config.sanitize({ compactSize = { width = 300, height = 420, x = 1 } })
assert(sized.compactSize.width == 300 and sized.compactSize.x == nil)
local texts = ns.Config.sanitizeCharacter({ sources = { [5] = "Vendor|r", [-1] = "no", [6] = 7 } })
assert(texts.sources[5] and not texts.sources[-1])

-- Leveling guide: the cheapest recipe the character can get, split at every rank.
local leveling = {
    items = { [1] = { sell = 5 }, [2] = { sell = 5 }, [3] = { v = { 9 } } },
    recipes = {
        [10] = { n = "Cheap", s = 197, l = 1, y = 80, r = 100, t = { 1 }, re = { 1, 1 } },
        [11] = { n = "Dear", s = 197, l = 1, y = 200, r = 220, t = { 1 }, re = { 2, 5 } },
        [12] = { n = "Locked", s = 197, l = 1, y = 300, r = 320, re = { 1, 1 } },
        [13] = { n = "Daily", s = 197, l = 1, y = 300, r = 320, t = { 1 }, cd = 1, re = { 1, 1 } },
        [14] = { n = "Sold", s = 197, l = 150, y = 180, r = 200, i = { 3 }, re = { 1, 1 } },
    },
}
local book = ns.Catalog.new({ get = function(section) return leveling[section] or {} end })
local function priced(id) return id == 1 and 10 or 100 end
local function route(rank, known, target)
    local parts = {}
    for _, step in ipairs(ns.Guide.build(book, 197, rank, known, priced, target)) do
        parts[#parts + 1] = (step.id or "-") .. ":" .. step.from .. "-" .. step.to
    end
    return table.concat(parts, " ")
end
assert(route(1, {}, 230) == "10:1-75 10:75-100 11:100-150 14:150-200 11:200-220 -:220-225 -:225-230",
    route(1, {}, 230))
assert(route(220, { [12] = true }, 223) == "12:220-223", "a known recipe needs no source")
local seasonal = ns.Catalog.new({ get = function(section)
    return section == "recipes" and { [30] = { n = "S", s = 197, l = 1, y = 5, r = 10, re = { 1, 1 }, a = 1, ev = 1 } }
        or {}
end })
assert(not ns.Guide.build(seasonal, 197, 1, {}, priced, 2)[1].id, "a seasonal recipe is not proposed")
assert(ns.Guide.build(seasonal, 197, 1, { [30] = true }, priced, 2)[1].id == 30)
assert(route(300, {}) == "" and route(0, {}, 3) == "10:1-3")
local first = ns.Guide.build(book, 197, 79, {}, priced, 81)[1]
assert(first.crafts == 2 and first.cost == 20 and not first.estimated)
assert(ns.Guide.build(book, 197, 90, {}, priced, 91)[1].crafts == 2, "a yellow recipe may need more tries")
local guessed = ns.Guide.build(book, 197, 1, {}, function() end, 2)[1]
assert(guessed.estimated and guessed.cost == 20, "an unpriced reagent is estimated and said so")

-- Advice: the best deal at auction first; the cheapest and the known one only when they differ.
local function advise(rank, known, resale)
    local parts = {}
    for _, option in ipairs(ns.Guide.options(book, 197, rank, known, priced, resale)) do
        parts[#parts + 1] = option.kind .. ":" .. option.id .. ":" .. option.from .. "-" .. option.to
    end
    return table.concat(parts, " ")
end
local function sells(id) return id == 11 and 1000 or nil end
assert(advise(1, {}, sells) == "auction:11:1-11 cheap:10:1-11", advise(1, {}, sells))
assert(advise(70, { [11] = true }, function() end) == "cheap:10:70-75 known:11:70-75",
    "advice stops at the rank cap and needs prices to speak of gold")
assert(advise(300, {}, sells) == "")

-- Pending profession quests: chains, exclusive branches, repeatables and what is in the log.
local errands = { quests = {
    [1] = { n = "a", s = 202, sv = 200, l = 40, g = { "c1" }, x = { 2 } },
    [2] = { n = "b", s = 202, sv = 200, l = 40, g = { "c1" }, x = { 1 } },
    [3] = { n = "c", s = 202, sv = 210, l = 40, g = { "c1" }, pa = { 1, 2 } },
    [4] = { n = "d", s = 202, sv = 1, l = 1, g = { "c1" }, r = true },
    [5] = { n = "e", s = 202, sv = 300, l = 60, g = { "c1" } },
    [6] = { n = "f", s = 202, sv = 1, l = 1, g = { "c1" }, pn = { 8, 9 } },
    [7] = { n = "a", s = 202, sv = 200, l = 40, g = { "c1" }, x = { 1, 2 } },
} }
local errand = ns.Catalog.new({ get = function(section) return errands[section] or {} end })
local function pending(done, active)
    local ids = {}
    for index, found in ipairs(errand:pendingQuests({ [202] = 225 }, 45, function(id) return done[id] end,
        function(id) return active and active[id] end)) do
        ids[index] = found.id
    end
    return table.concat(ids, " ")
end
assert(pending({}) == "1 2", pending({}))
assert(pending({ [1] = true }) == "3", "the other branch is closed and the next step opens")
assert(pending({ [8] = true }, { [2] = true }) == "2", pending({ [8] = true }, { [2] = true }))
assert(pending({ [2] = true, [8] = true, [9] = true }) == "6 3")

-- Gathering: what trains, what sells and what comes next, reachable zones first.
local wilds = {
    routes = {
        h = { { n = 1, sk = 1, i = 101, z = { 10, 50, 11, 5 } }, { n = 2, sk = 50, i = 102, z = { 10, 8 } },
            { n = 3, sk = 100, i = 103, z = { 11, 9 } } },
        s = { [10] = { i = 201, z = { 10, 4 } }, [12] = { i = 201, z = { 10, 6 } },
            [22] = { i = 202, z = { 11, 30 } } },
        zl = { [10] = 10, [11] = 40 },
    },
    items = { [301] = { fz = { 1429 } }, [302] = { fz = { 1439 } } },
}
local nature = ns.Catalog.new({ get = function(section) return wilds[section] or {} end })
local function auction(id) return ({ [101] = 5, [102] = 90, [302] = 7 })[id] end
local function gathered(skill, rank, level)
    local found = {}
    for _, pick in ipairs(ns.Routes.gathering(nature, skill, rank, 0, level, auction)) do
        found[pick.kind] = pick
    end
    return found
end
local herbs = gathered(182, 60, 10)
assert(herbs.train.item == 101 and herbs.gold.item == 102 and herbs.next.item == 103)
assert(herbs.train.zones[1].map == 10 and herbs.train.zones[1].safe and not herbs.train.zones[2].safe)
assert(gathered(182, 130, 10).train.item == 102, "a grey node no longer trains")
local hides = gathered(393, 20, 10)
assert(hides.train.from == 9 and hides.train.to == 12 and hides.train.item == 201)
assert(hides.train.zones[1].count == 10 and hides.next.to >= 22)
assert(ns.Routes.skinSkill(5) == 1 and ns.Routes.skinSkill(15) == 50 and ns.Routes.skinSkill(40) == 200)
local waters = gathered(356, 80, 20)
assert(waters.train.required == 75 and waters.gold.item == 302 and waters.next.required == 150)
assert(gathered(356, 300, 60).train == nil)

-- Camp objects: own professions only, and the effect that matches the player's level.
local camping = {
    camps = { [20] = { d = "a" }, [21] = { d = "b" }, [22] = { d = "c" }, [99] = { d = "gone" } },
    recipes = { [20] = { n = "B", s = 164, l = 50 }, [21] = { n = "A", s = 197, l = 90 },
        [22] = { n = "C", s = 197, l = 10 } },
}
local camp = ns.Camp.groups(ns.Catalog.new({ get = function(section) return camping[section] or {} end }),
    { { skillLine = 197 } })
assert(#camp == 1 and camp[1].skill == 197, "only the character's professions")
assert(camp[1].objects[1].id == 22 and camp[1].objects[2].id == 21)
local scaled = { 1, "low", 40, "mid", 60, "high" }
assert(ns.Camp.effect(scaled, 39) == "low" and ns.Camp.effect(scaled, 40) == "mid")
assert(ns.Camp.effect(scaled, 60) == "high" and ns.Camp.effect("flat", 1) == "flat")

-- Adding a stretch of the guide twice does not double the list.
local shopper = ns.App.new(ns.Config.sanitize({}), game, view)
shopper:ensureInList({ [10] = 5 })
shopper:ensureInList({ [10] = 3, [11] = 5000 })
assert(shopper.character.list[10] == 5 and shopper.character.list[11] == ns.Shopping.MAX)
shopper:showProfession(197, "guide")
assert(shopper.professionView == "guide")

-- Chat requests: only people asking, and only for the character's professions.
local asking = {
    recipes = { [100] = { n = "Encantar botas: aguante menor", s = 333, l = 1 },
        [101] = { n = "Camisa de lino", s = 197, l = 1, m = 501, re = { 600, 2 } },
        [102] = { n = "Crear jubón", s = 197, l = 1, m = 502 },
        [103] = { n = "Otro jubón", s = 197, l = 1, m = 502 } },
    items = { [501] = { n = "Camisa de lino" }, [600] = { n = "Tela de lino" },
        [502] = { n = "Jubón de seda" }, [700] = { n = "Mineral de cobre", g = { 1 } } },
    objects = { [1] = { n = "Filón de cobre", k = ns.Professions.GATHER_KIND[186] } },
}
local market = ns.Catalog.new({ get = function(section) return asking[section] or {} end })
local function ask(text, skills)
    return ns.Requests.parse(market, text, skills or { 333, 197 }, {})
end
local shirt = "|cffffffff|Hitem:501::|h[Camisa de lino]|h|r"
assert(ask("busco " .. shirt .. " pago bien").recipeId == 101)
assert(ask("Alguien que haga camisa de LINO?").recipeId == 101)
assert(ask("busco jubón de seda").recipeId == 102, "matches the crafted item's name")
assert(ns.Requests.parse(market, "busco jubón de seda", { 197 }, { [103] = true }).recipeId == 103,
    "prefers the learned recipe when several make the same item")
assert(ask("LF |cffffd000|Henchant:100|h[Encantar botas]|h|r").recipeId == 100)
assert(ask("busco encantar botas, aguante menor").recipeId == 100)
assert(ask("¿Algún encantador?").skill == 333)
assert(ask("encantador?").skill == 333)
assert(ask("LFW encantador, todas las recetas") == nil, "other sellers are ignored")
assert(ask("WTS " .. shirt) == nil and ask("Sastre con tus mats, alguien?") == nil)
assert(ask("la hermandad recluta, se busca sastre") == nil)
assert(ask("busco |Htrade:x|h[Encantamiento]|h") == nil, "a profession link is an advert")
assert(ask("mi encantador favorito") == nil, "no intent, no request")
assert(ask("busco herrero") == nil and ask("busco sastre", {}) == nil)
assert(ask("busco sanador para mazmorra") == nil)
assert(ask("compro mineral de cobre", { 186 }).itemId == 700)
assert(ask("compro mineral de cobre") == nil, "materials only matter to who gathers them")
assert(ask("ocupo encantador").skill == 333 and ask("me hacen falta bolsas").skill == 197)
assert(ask("can you enchant my boots").skill == 333)
assert(ask("paying for potions", { 171 }).skill == 171)
assert(ask("quiero lingotes de hierro", { 186 }).skill == 186)
assert(ask("os hago bolsas, alguien?") == nil and ask("anyone need enchants? tips appreciated") == nil)
assert(ask("alguien que venda hierbas?", { 129 }) == nil, "«venda» is not a bandage")
assert(ask("LFenchanter").skill == 333 and ask("lf1enchant").skill == 333)
assert(ask("WTBbags").skill == 197 and ask("buscosastre").skill == 197)
assert(ask("encantador porfa").skill == 333 and ask("ISO engi", { 202 }).skill == 202)
assert(ask("LFW") == nil and ask("LFwork enchanter") == nil and ask("LFguild tailor") == nil)

local bags = {}
local function count(id)
    return bags[id] or 0
end
local wanted = { recipeId = 101, skill = 197 }
assert(ns.Requests.status(wanted, market, {}, count) == "unknown")
assert(ns.Requests.status(wanted, market, { [101] = true }, count) == "known")
bags[600] = 2
assert(ns.Requests.status(wanted, market, { [101] = true }, count) == "ready")
assert(ns.Requests.status({ recipeId = 102, skill = 197 }, market, { [102] = true }, count) == "unchecked",
    "missing reagent data does not imply materials are available")
assert(ns.Requests.status({ itemId = 700 }, market, {}, count) == "lacking")
assert(ns.Requests.status({ skill = 333 }, market, {}, count) == "profession")

-- One request per player, forgotten after a while or when dismissed.
local requests = ns.Requests.new()
requests:add("Ana Sol", "a", { skill = 333 }, 0)
requests:add("Ana Sol", "b", { skill = 333 }, 10)
requests:add("Leo", "c", { skill = 197 }, 20)
assert(#requests:list(20) == 2 and requests:list(20)[1].sender == "Leo")
requests:dismiss("Leo", 20)
assert(not requests:add("Leo", "c", { skill = 197 }, 30) and #requests:list(30) == 1)
assert(#requests:list(10 + ns.Requests.TTL) == 0)
assert(requests:add("Leo", "c", { skill = 197 }, 20 + ns.Requests.TTL))
for index = 1, ns.Requests.MAX + 5 do
    requests:add("P" .. index, "x", { skill = 333 }, 1000 + index)
end
assert(#requests:list(1100) == ns.Requests.MAX)


