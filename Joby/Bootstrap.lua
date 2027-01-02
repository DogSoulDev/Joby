local addonName, ns = ...

local frame = CreateFrame("Frame")
local app

local function learn(found)
    ns.Data.extend("items", found.items)
    ns.Data.extend("recipes", found.recipes)
end

-- After a repair, tell the player whether every data file loaded.
local function reportRepair()
    local message = ns.L.REPAIR_DONE
    for _, section in ipairs({ "recipes", "items", "npcs", "objects", "quests", "maps", "dungeons", "ranks" }) do
        if not next(ns.Data.get(section)) then
            message = ns.L.REPAIR_BROKEN
        end
    end
    print("|cffffd100" .. message .. "|r")
end

local function buildNumber(version)
    return tonumber((version or ""):match("%d+$")) or 0
end

-- An addon cannot download anything: all it can do is say that the game is newer.
local function reportOutdated()
    local data, game = ns.Data.get("meta").build, ns.Game.build()
    if data and buildNumber(game) > buildNumber(data) then
        print("|cffffd100" .. ns.L.DATA_OUTDATED:format(data, game) .. "|r")
    end
end

local repaired
local chatCatalog

-- The game may keep chat secret in some places; comparing or reading it then fails.
local function readChat(text, sender, ...)
    local guid = select(10, ...)
    if sender ~= "" and guid ~= ns.Game.playerGUID() then
        chatCatalog = chatCatalog or ns.Catalog.new(ns.Data)
        app:onChat(chatCatalog, text, sender)
    end
end

-- Only who the whisper was with, never what it said.
local function readWhisper(_, name)
    app:whispered(name)
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg1, ...)
    if event:find("^CHAT_MSG_WHISPER") then
        pcall(readWhisper, arg1, ...)
    elseif event:find("^CHAT_MSG_") then
        pcall(readChat, arg1, ...)
    elseif event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        self:UnregisterEvent("ADDON_LOADED")
        repaired = type(JobyDB) == "table" and JobyDB.repaired == true
        local prices = ns.Config.sanitizePrices(type(JobyDB) == "table" and JobyDB.prices)
        local discovered = ns.Config.sanitizeDiscovered(type(JobyDB) == "table" and JobyDB.discovered,
            ns.Game.build())
        local spots = ns.Config.sanitizeSpots(type(JobyDB) == "table" and JobyDB.spots)
        local contacts = ns.Contacts.sanitize(type(JobyDB) == "table" and JobyDB.contacts)
        JobyDB = ns.Config.sanitize(JobyDB)
        JobyDB.prices, JobyDB.discovered, JobyDB.spots, JobyDB.contacts = prices, discovered, spots, contacts
        ns.setLanguage(JobyDB.language or ns.Game.language())
        -- A change of language reloads the interface, so the other names are never needed.
        if ns.language ~= "en" then
            ns.Data.release("^en_")
        end
        learn(discovered)
        JobyCharDB = ns.Config.sanitizeCharacter(JobyCharDB)
        ns.Game.bindEvents(self)
        app = ns.App.new(JobyDB, ns.Game, ns.View.new(), JobyCharDB, prices)
        self:RegisterEvent("PLAYER_LOGIN")
    elseif event == "PLAYER_LOGIN" then
        self:RegisterEvent("DISPLAY_SIZE_CHANGED")
        self:RegisterEvent("UI_SCALE_CHANGED")
        app:start()
        if repaired then
            reportRepair()
        end
        reportOutdated()
    elseif event == "BAG_UPDATE_DELAYED" then
        app:onBagsChanged()
    elseif event == "SKILL_LINES_CHANGED" then
        app:onProfessionsChanged()
    elseif event == "SPELLS_CHANGED" or event == "NEW_RECIPE_LEARNED" then
        app:onSpellsChanged()
    elseif event:find("^QUEST_") then
        -- The client may flag a quest as done a moment after the event.
        app:redrawSoon()
    elseif event == "LOOT_READY" then
        app:onLoot(ns.Data.get("objects"))
    elseif event == "TRADE_SKILL_LIST_UPDATE" then
        local known, yields, skills, texts, found =
            ns.Game.readRecipes(ns.Data.get("recipes"), ns.Data.get("items"))
        if known then
            learn(found)
            app:onRecipesRead(known, yields, skills, texts, app:onDiscovered(found))
        end
    else
        app:render()
    end
end)
