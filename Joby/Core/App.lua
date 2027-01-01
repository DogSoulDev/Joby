local _, ns = ...

-- Application state and use cases. The game and the view are injected, so this runs without WoW.
local App = {}
App.__index = App
ns.App = App

local OPTIONS = { scale = true, opacity = true, locked = true, iconShown = true,
    textScale = true, contrast = true, bigPins = true, tooltips = true, showSpots = true, hideGrey = true }

function App.new(settings, game, view, character, priceBook)
    settings.spots = settings.spots or {}
    return setmetatable({
        -- Loot already counted: the game may announce the same one more than once.
        looted = {},
        settings = settings,
        game = game,
        view = view,
        character = character or ns.Config.sanitizeCharacter(),
        priceBook = priceBook or {},
        status = "minimized",
        forceIcon = false,
        optionsShown = false,
        professions = {},
        -- Shared by the tabs: chosen profession and what the map must show.
        skill = nil,
        mapTarget = nil,
        -- Inside the professions tab: which view, a filter asked for, and the shopping list.
        professionView = "recipes",
        recipeFilter = nil,
        listOpen = false,
        -- Where the player was before each shortcut took them to another tab.
        history = {},
        scan = { running = false },
        requests = ns.Requests.new(),
    }, App)
end

-- Listens even while the window is closed, so the list is there when it is opened.
function App:onChat(catalog, text, sender)
    -- Nothing is read until the player accepts the terms.
    if not self.settings.jobsTerms then
        return
    end
    local skills = {}
    for _, profession in ipairs(self.professions) do
        skills[#skills + 1] = profession.skillLine
    end
    local found = ns.Requests.parse(catalog, text, skills, self.character.known)
    if found and self.requests:add(sender, text, found, self.game.now())
        and (self.settings.tab == "jobs" or self.settings.view == "compact") then
        self:redrawSoon()
    end
end

function App:openRequest(sender)
    self:open()
    self.settings.view = "expanded"
    self.settings.tab = "jobs"
    self.jobRequest = sender
    self:render()
end

function App:openRequestedRecipe(skill, recipeId)
    self:open()
    self.settings.view = "expanded"
    self.requestedRecipe = recipeId
    self:showProfession(skill, "recipes", "all")
end

function App:takeJobRequest()
    local sender = self.jobRequest
    self.jobRequest = nil
    return sender
end

function App:takeRequestedRecipe()
    local recipeId = self.requestedRecipe
    self.requestedRecipe = nil
    return recipeId
end

function App:dismissRequest(sender)
    self.requests:dismiss(sender, self.game.now())
    self:render()
end

-- Only prepares the whisper: the player reads it and decides whether to send it.
function App:replyRequest(request, text)
    request.replied = true
    self.game.whisper(request.sender, text)
    self:render()
end

function App:acceptJobsTerms()
    self.settings.jobsTerms = true
    self:render()
end

function App:selectedProfession()
    for _, profession in ipairs(self.professions) do
        if profession.skillLine == self.skill then
            return profession
        end
    end
    local first = self.professions[1]
    self.skill = first and first.skillLine
    return first
end

function App:selectProfession(skill)
    self.skill = skill
    self.mapTarget = nil
    self:render()
end

local MAX_HISTORY = 20

-- Notes where the player is before a shortcut leaves for another tab.
function App:remember(tab)
    if self.settings.tab == tab then
        return
    end
    self.history[#self.history + 1] = { tab = self.settings.tab, skill = self.skill,
        view = self.professionView, list = self.listOpen }
    if #self.history > MAX_HISTORY then
        table.remove(self.history, 1)
    end
end

function App:previousTab()
    local last = self.history[#self.history]
    return last and last.tab
end

function App:goBack()
    local last = table.remove(self.history)
    if not last then
        return false
    end
    self.settings.tab, self.skill = last.tab, last.skill
    self.professionView, self.listOpen = last.view, last.list
    self.mapTarget = nil
    self:render()
    return true
end

function App:showOnMap(target)
    self:remember("map")
    self.mapTarget = target
    self.settings.tab = "map"
    self:render()
end

local PROFESSION_VIEWS = { recipes = true, learn = true, guide = true }

-- Opens the professions tab on one profession; `view` is "recipes", "learn" or "guide".
function App:showProfession(skill, view, filter)
    self:remember("professions")
    self.skill = skill
    self.mapTarget = nil
    self.professionView = PROFESSION_VIEWS[view] and view or "recipes"
    self.recipeFilter = filter
    self.listOpen = false
    self.settings.tab = "professions"
    self:render()
end

-- The filter a page was asked to show, handed out once.
function App:takeRecipeFilter()
    local filter = self.recipeFilter
    self.recipeFilter = nil
    return filter
end

function App:showList(open)
    if open then
        self:remember("professions")
        self.professionView = "recipes"
        self.settings.tab = "professions"
    end
    self.listOpen = open
    self:render()
end

function App:addToList(recipeId, amount)
    local count = math.min((self.character.list[recipeId] or 0) + amount, ns.Shopping.MAX)
    self.character.list[recipeId] = count > 0 and count or nil
    self:render()
end

-- Raises the list to at least these amounts, so asking twice adds nothing.
function App:ensureInList(amounts)
    local list = self.character.list
    for recipeId, amount in pairs(amounts) do
        list[recipeId] = math.max(list[recipeId] or 0, math.min(amount, ns.Shopping.MAX))
    end
    self:render()
end

function App:clearList()
    for id in pairs(self.character.list) do
        self.character.list[id] = nil
    end
    self:render()
end

function App:showGathering(skill)
    self:remember("map")
    self.skill = skill
    -- The profession's own lists, not whatever was last looked up.
    self.mapTarget = { overview = true }
    self.settings.tab = "map"
    self:render()
end

-- Writes down where a plant, vein or pool was looted. Inside dungeons there is no position.
function App:onLoot(objects)
    local added = false
    for _, loot in ipairs(self.game.lootedObjects()) do
        if not self.looted[loot.guid] and ns.Gathering.isNode(objects[loot.node]) then
            local uiMap = self.game.playerMap()
            if uiMap then
                local x, y = self.game.playerPosition(uiMap)
                if x then
                    self.looted[loot.guid], added = true, true
                    ns.Gathering.add(self.settings.spots, uiMap, loot.node, loot.item, x, y)
                end
            end
        end
    end
    if added and self.status == "open" and self.settings.tab == "map" then
        self:render()
    end
end

function App:clearSpots()
    for uiMap in pairs(self.settings.spots) do
        self.settings.spots[uiMap] = nil
    end
    self:render()
end

-- Keeps what the client knows and the shipped data does not; true when a recipe is new.
function App:onDiscovered(found)
    local discovered, added = self.settings.discovered, false
    for id, recipe in pairs(found.recipes) do
        added = added or not discovered.recipes[id]
        discovered.recipes[id] = recipe
    end
    for id, item in pairs(found.items) do
        discovered.items[id] = item
    end
    return added
end

function App:onRecipesRead(known, yields, skills, texts, added)
    for skill in pairs(skills) do
        self.character.read[skill] = true
    end
    local changed = added == true
    for id in pairs(known) do
        changed = changed or not self.character.known[id]
        self.character.known[id] = true
    end
    for id, amount in pairs(yields) do
        self.character.yields[id] = amount
    end
    for id, raw in pairs(texts or {}) do
        local text = ns.Config.plainText(raw)
        changed = changed or self.character.sources[id] ~= text
        self.character.sources[id] = text
    end
    if changed and self.status == "open" then
        self:render()
    end
end

function App:auctionPrice(itemId)
    local book = self.priceBook[self.game.realmKey()]
    return book and book.items[itemId] or self.game.externalPrice(itemId)
end

function App:pricesTime()
    local book = self.priceBook[self.game.realmKey()]
    return book and book.time
end

function App:updatePrices(wanted)
    if self.scan.running then
        return
    end
    if not self.game.isAuctionOpen() then
        self.scan = { running = false, error = "closed" }
        return self:render()
    end
    local realm = self.game.realmKey()
    self.scan = { running = true, done = 0, total = 0 }
    self:render()
    self.game.scanAuctions(wanted, function(done, total)
        self.scan.done, self.scan.total = done, total
        self:render()
    end, function(prices, failure)
        self.scan = { running = false, error = failure }
        if prices then
            self.priceBook[realm] = { time = self.game.now(), items = prices }
        end
        self:render()
    end)
end

function App:cancelPriceUpdate()
    self.game.cancelScan()
    self.scan = { running = false }
    self:render()
end

function App:render()
    self.view.render(self)
end

-- Bags change many times in a row while crafting or looting: one redraw covers them all.
function App:onBagsChanged()
    self:redrawSoon()
end

-- Chat lines also come in bursts.
function App:redrawSoon()
    if self.status ~= "open" or self.redrawPending then
        return
    end
    self.redrawPending = true
    self.game.later(0.2, function()
        self.redrawPending = false
        self:render()
    end)
end

function App:loadProfessions()
    self.professions = ns.Professions.build(self.game.readProfessions())
end

function App:start()
    self.game.watch()
    self:loadProfessions()
    self:render()
end

-- Only adds: a profession with no known recipe reported stays "pending" until its window is read.
function App:detectKnown()
    local skills = {}
    for _, profession in ipairs(self.professions) do
        if profession.skillLine then
            skills[profession.skillLine] = true
        end
    end
    local changed = false
    for id, skill in pairs(self.game.knownRecipes(skills)) do
        changed = changed or not self.character.known[id]
        self.character.known[id] = true
        self.character.read[skill] = true
    end
    return changed
end

function App:onProfessionsChanged()
    self:loadProfessions()
    if self.status == "open" then
        self:detectKnown()
    end
    self:render()
end

-- For a broken installation of saved data: everything but the shopping list and
-- the gathering spots starts over. The caller then reloads the interface, which reads the addon's files again.
function App:repair()
    local settings, character = self.settings, self.character
    self.history = {}
    -- Emptied rather than replaced: the price service holds on to this table.
    local prices = settings.prices or {}
    for key in pairs(prices) do
        prices[key] = nil
    end
    local language, spots = settings.language, ns.Config.sanitizeSpots(settings.spots)
    for key in pairs(settings) do
        settings[key] = nil
    end
    for key, value in pairs(ns.Config.sanitize({ language = language })) do
        settings[key] = value
    end
    settings.prices, settings.discovered = prices, ns.Config.sanitizeDiscovered()
    settings.spots = spots
    settings.repaired = true
    for key, value in pairs(ns.Config.sanitizeCharacter({ list = character.list })) do
        character[key] = value
    end
end

function App:onSpellsChanged()
    if self.status == "open" and self:detectKnown() then
        self:render()
    end
end

function App:open()
    -- Every opening starts on the home tab; changing the view of an open window keeps the tab.
    if self.status ~= "open" then
        self.settings.tab = "home"
        self.history = {}
    end
    self.status = "open"
    self:loadProfessions()
    self:detectKnown()
    self:render()
end

function App:minimize()
    self.status = "minimized"
    -- Never leave the player without a way back, even if the icon is turned off.
    self.forceIcon = true
    self.optionsShown = false
    self:render()
end

function App:toggle()
    if self.status == "open" then
        self:minimize()
    else
        self:open()
    end
end

-- Takes effect when the interface is loaded again.
function App:setLanguage(language)
    self.settings.language = ns.Config.sanitize({ language = language }).language
end

function App:isIconShown()
    return self.settings.iconShown or self.forceIcon
end

function App:setView(view)
    local settings = self.settings
    settings.view = ns.Config.sanitize({ view = view }).view
    self:open()
end

function App:toggleView()
    self:setView(self.settings.view == "compact" and "expanded" or "compact")
end

function App:selectCompactTab(tab)
    self.settings.compactTab = ns.Config.sanitize({ compactTab = tab }).compactTab
    self:render()
end

-- Picking a tab is a fresh start: there is nowhere to go back to.
function App:selectTab(tab)
    self.history = {}
    self.settings.tab = ns.Config.sanitize({ tab = tab }).tab
    self:render()
end

function App:showOptions(shown)
    self.optionsShown = shown
    if shown then
        self:open()
    else
        self:render()
    end
end

function App:setOption(key, value)
    if not OPTIONS[key] then
        return
    end
    self.settings[key] = ns.Config.sanitize({ [key] = value })[key]
    if key == "iconShown" then
        self.forceIcon = false
    end
    self:render()
end

function App:savePosition(key, point, relativePoint, x, y)
    local position = { point = point, relativePoint = relativePoint, x = x, y = y }
    self.settings[key] = ns.Config.sanitize({ [key] = position })[key]
end

function App:saveIconAngle(angle)
    self.settings.iconAngle = ns.Config.sanitize({ iconAngle = angle }).iconAngle
end

-- Each view remembers its own size.
function App:saveSize(width, height)
    local key = self.settings.view == "compact" and "compactSize" or "expandedSize"
    self.settings[key] = ns.Config.sanitize({ [key] = { width = width, height = height } })[key]
end

-- Takes effect when the interface is loaded again, which the caller does right after.
function App:resetInterface()
    ns.Config.resetInterface(self.settings)
end
