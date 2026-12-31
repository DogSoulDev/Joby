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

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        self:UnregisterEvent("ADDON_LOADED")
        repaired = type(JobyDB) == "table" and JobyDB.repaired == true
        local prices = ns.Config.sanitizePrices(type(JobyDB) == "table" and JobyDB.prices)
        local discovered = ns.Config.sanitizeDiscovered(type(JobyDB) == "table" and JobyDB.discovered,
            ns.Game.build())
        JobyDB = ns.Config.sanitize(JobyDB)
        JobyDB.prices, JobyDB.discovered = prices, discovered
        ns.setLanguage(JobyDB.language or ns.Game.language())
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
    elseif event == "SKILL_LINES_CHANGED" then
        app:onProfessionsChanged()
    elseif event == "SPELLS_CHANGED" or event == "NEW_RECIPE_LEARNED" then
        app:onSpellsChanged()
    elseif event == "TRADE_SKILL_LIST_UPDATE" then
        local known, yields, skills, texts, found =
            ns.Game.readRecipes(ns.Data.get("recipes"), ns.Data.get("items"))
        if known then
            local added = false
            for id, recipe in pairs(found.recipes) do
                added = added or not JobyDB.discovered.recipes[id]
                JobyDB.discovered.recipes[id] = recipe
            end
            for id, item in pairs(found.items) do
                JobyDB.discovered.items[id] = item
            end
            learn(found)
            app:onRecipesRead(known, yields, skills, texts, added)
        end
    else
        app:render()
    end
end)
