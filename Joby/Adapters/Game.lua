local _, ns = ...

local Game = {}
ns.Game = Game

local EVENTS = {
    "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE", "BAG_UPDATE_DELAYED",
    "SPELLS_CHANGED", "NEW_RECIPE_LEARNED", "LOOT_READY",
    "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
}

local eventFrame

function Game.bindEvents(frame)
    eventFrame = frame
end

function Game.watch()
    for _, event in ipairs(EVENTS) do
        eventFrame:RegisterEvent(event)
    end
end

-- A recipe the shipped data does not know, described with what the client says.
-- Returns nothing while the client is still loading one of its item names.
local function describe(api, id, info, professions, itemData, items)
    local line, _, parent = api.GetTradeSkillLineForRecipe(id)
    local skill = professions[line] and line or professions[parent] and parent
    local schematic = api.GetRecipeSchematic(id, false)
    if not skill or not schematic or not info.name then
        return
    end
    local complete = true
    local function register(itemId)
        local known = itemData[itemId]
        local name = known and known.n or C_Item.GetItemNameByID(itemId)
        if name then
            items[itemId] = { n = name, q = known and known.q or C_Item.GetItemQualityByID(itemId) or 1,
                l = 0, c = 0, sc = 0, new = true }
        else
            C_Item.RequestLoadItemDataByID(itemId)
            complete = false
        end
    end
    local recipe = { n = info.name, s = skill, l = 0, y = 0, g = 0, r = 0, new = true }
    local reagents = {}
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local reagent = slot.reagents and slot.reagents[1]
        if slot.reagentType == Enum.CraftingReagentType.Basic and reagent and reagent.itemID
            and (slot.quantityRequired or 0) > 0 then
            register(reagent.itemID)
            reagents[#reagents + 1] = reagent.itemID
            reagents[#reagents + 1] = slot.quantityRequired
        end
    end
    recipe.re = #reagents > 0 and reagents or nil
    if schematic.outputItemID then
        register(schematic.outputItemID)
        recipe.m = schematic.outputItemID
        recipe.c = (schematic.quantityMin or 0) > 1 and schematic.quantityMin or nil
    end
    return complete and recipe or nil
end

-- Recipes of the open profession window (nil for linked or guild windows).
function Game.readRecipes(recipeData, itemData)
    local api = C_TradeSkillUI
    if not api or (api.IsTradeSkillLinked and api.IsTradeSkillLinked())
        or (api.IsTradeSkillGuild and api.IsTradeSkillGuild())
        or (api.IsNPCCrafting and api.IsNPCCrafting()) then
        return nil
    end
    local getIds = api.GetAllRecipeIDs or api.GetFilteredRecipeIDs
    local known, yields, skills, texts = {}, {}, {}, {}
    local found, professions = { recipes = {}, items = {} }, {}
    for _, profession in ipairs(Game.readProfessions()) do
        professions[profession.skillLine or 0] = true
    end
    for _, id in ipairs(getIds and getIds() or {}) do
        local info = api.GetRecipeInfo(id)
        local recipe = recipeData[id]
        if info and (not recipe or recipe.new) then
            local ok, described = pcall(describe, api, id, info, professions, itemData, found.items)
            if ok and described then
                recipe, found.recipes[id] = described, described
            end
        end
        if info and recipe then
            skills[recipe.s] = true
            -- The game's own "where to learn it" text, when this client offers it.
            if api.GetRecipeSourceText then
                local ok, text = pcall(api.GetRecipeSourceText, id)
                texts[id] = ok and text or nil
            end
            if info.learned then
                known[id] = true
                local schematic = api.GetRecipeSchematic and api.GetRecipeSchematic(id, false)
                if schematic and (schematic.quantityMin or 0) > 1 then
                    yields[id] = schematic.quantityMin
                end
            end
        end
    end
    return known, yields, skills, texts, found
end

-- Recipes the spellbook reports for these professions, without opening any window.
-- Returns { [recipeId] = skillLine }; empty when the client cannot tell.
function Game.knownRecipes(skills)
    local api = C_SpellBook
    local known = {}
    if not (api and api.IsSpellKnown and next(skills)) then
        return known
    end
    for id, recipe in pairs(ns.Data.get("recipes")) do
        if skills[recipe.s] then
            local ok, isKnown = pcall(api.IsSpellKnown, id)
            if ok and isKnown then
                known[id] = recipe.s
            end
        end
    end
    return known
end

-- Bags plus bank.
function Game.itemCount(itemId)
    return C_Item.GetItemCount(itemId, true) or 0
end

function Game.itemIcon(itemId)
    return C_Item.GetItemIconByID(itemId)
end

function Game.playerLevel()
    return UnitLevel("player")
end

-- The shipped quests are the ones an Alliance character can take.
function Game.isHorde()
    return UnitFactionGroup("player") == "Horde"
end

function Game.questDone(questId)
    return C_QuestLog ~= nil and C_QuestLog.IsQuestFlaggedCompleted(questId) == true
end

function Game.questActive(questId)
    return C_QuestLog ~= nil and C_QuestLog.IsOnQuest(questId) == true
end

function Game.playerMap()
    return C_Map.GetBestMapForUnit("player")
end

function Game.mapName(uiMap)
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(uiMap)
    return info and info.name
end

-- Position of the player on that map in percentages, or nil when elsewhere.
function Game.playerPosition(uiMap)
    local position = C_Map.GetPlayerMapPosition(uiMap, "player")
    if position then
        local x, y = position:GetXY()
        return x * 100, y * 100
    end
end

-- Nil when the client has no way to tell where the player looks.
function Game.playerFacing()
    if GetPlayerFacing then
        return GetPlayerFacing() or 0
    end
end

function Game.mapLayer(uiMap)
    local layers = C_Map.GetMapArtLayers(uiMap)
    return layers and layers[1]
end

function Game.mapTiles(uiMap)
    return C_Map.GetMapArtLayerTextures(uiMap, 1) or {}
end

function Game.exploredTiles(uiMap)
    return C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures(uiMap) or {}
end

local function lootSlot(slot)
    local guid = GetLootSourceInfo(slot)
    local node = guid and guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if node then
        local link = GetLootSlotLink(slot)
        return { guid = guid, node = tonumber(node), item = link and tonumber(link:match("item:(%d+)")) }
    end
end

-- The world objects in the open loot window: { guid, node = objectId, item = first item taken }.
function Game.lootedObjects()
    local list, seen = {}, {}
    for slot = 1, GetNumLootItems and GetNumLootItems() or 0 do
        -- The game may keep the source secret in some places; then there is nothing to note.
        local ok, loot = pcall(lootSlot, slot)
        if ok and loot and not seen[loot.guid] then
            seen[loot.guid] = true
            list[#list + 1] = loot
        end
    end
    return list
end

function Game.inCombat()
    return InCombatLockdown()
end

function Game.later(seconds, callback)
    C_Timer.After(seconds, callback)
end

-- Version of the running game, like "1.60.1.71619".
function Game.build()
    local version, build = GetBuildInfo()
    return version .. "." .. build
end

function Game.language()
    return GetLocale():sub(1, 2) == "es" and "es" or "en"
end

function Game.realmKey()
    return (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")
end

function Game.now()
    return time()
end

function Game.formatTime(timestamp)
    return date("%d/%m %H:%M", timestamp)
end

-- Optional: use Auctionator's last known price when Joby has none.
function Game.externalPrice(itemId)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, price = pcall(api.GetAuctionPriceByItemID, "Joby", itemId)
        if ok and type(price) == "number" and price > 0 then
            return price
        end
    end
end

-- Asks the client for an item before its link is needed.
function Game.loadItem(itemId)
    C_Item.RequestLoadItemDataByID(itemId)
end

-- Real game links, the only kind other players can click. Nil while unknown to the client.
function Game.itemLink(itemId)
    local ok, _, link = pcall(C_Item.GetItemInfo, itemId)
    if ok and link then
        return link
    end
    Game.loadItem(itemId)
end

function Game.spellLink(spellId)
    local api = C_Spell
    if api and api.GetSpellLink then
        local ok, link = pcall(api.GetSpellLink, spellId)
        return ok and link or nil
    end
end

-- Finds or creates the macro and leaves it on the cursor. Returns why not, as a locale key.
function Game.pickupMacro(name, body)
    if InCombatLockdown() then
        return "MACRO_COMBAT"
    end
    local index = GetMacroIndexByName(name)
    if not index or index == 0 then
        -- Addons cannot give a macro their own art; this game icon matches the murloc of Joby's.
        local made, created = pcall(CreateMacro, name, "INV_Misc_Head_Murloc_01", body)
        if not made or not created then
            return "MACRO_FULL"
        end
        index = created
    end
    PickupMacro(index)
end

-- Whether an action bar slot holds the macro of that name.
function Game.isMacroSlot(slot, name)
    return GetActionText(slot) == name and GetActionInfo(slot) == "macro"
end

-- A notice only the player sees; nothing is sent to anyone.
function Game.announce(key, ...)
    print("|cffffd100Joby:|r " .. ns.L[key]:format(...))
end

-- Only writes into the chat box: the player decides whether to send it.
function Game.writeChat(text)
    if #text > 255 then
        local last = 255
        -- Never cut an accented letter in half: step back over UTF-8 continuation bytes.
        while last > 0 and text:byte(last + 1) >= 128 and text:byte(last + 1) < 192 do
            last = last - 1
        end
        text = text:sub(1, last)
    end
    if not ChatFrameUtil.InsertLink(text) then
        ChatFrameUtil.OpenChat(text)
    end
end

-- The game's own "click a name" whisper, which copes with two-word names. Nothing is sent.
function Game.whisper(name, text)
    ChatFrameUtil.SendTellWithMessage(name, text)
end

function Game.playerGUID()
    return UnitGUID("player")
end

function Game.shiftDown()
    return IsShiftKeyDown()
end

function Game.readProfessions()
    local list = {}
    local indices = { GetProfessions() }
    -- The number of slots differs between game versions and empty slots are nil.
    for slot = 1, select("#", GetProfessions()) do
        local index = indices[slot]
        if index then
            local name, icon, rank, maxRank, _, _, skillLine, bonus = GetProfessionInfo(index)
            list[#list + 1] = {
                name = name,
                icon = icon,
                rank = rank,
                maxRank = maxRank,
                skillLine = skillLine,
                bonus = bonus,
            }
        end
    end
    return list
end

-- Display ids the shipped data lacks are asked to the client, once per session.
local models = {}

local function learnModel(npcId, onLearned)
    models[npcId] = false
    local model = CreateFrame("PlayerModel", nil, UIParent)
    model:SetSize(1, 1)
    -- Off screen: a hidden model never loads.
    model:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -10, 0)
    local tries = 0
    local function check()
        local id = model.GetDisplayInfo and model:GetDisplayInfo()
        if id and id > 0 then
            models[npcId] = id
            model:Hide()
            -- Without a callback the face shows at the next redraw.
            if onLearned then
                onLearned()
            end
        elseif tries < 5 then
            tries = tries + 1
            -- The first request may only make the client fetch the creature.
            model:SetCreature(npcId)
            C_Timer.After(1, check)
        else
            model:Hide()
        end
    end
    model:SetCreature(npcId)
    C_Timer.After(0.5, check)
end

-- The look of a creature, from the shipped data or as learnt from the client; nil if unknown.
function Game.displayId(creature)
    return creature.m or models[creature.c] or nil
end

-- Draws a boss face into the texture; false while there is none to draw.
function Game.portrait(texture, boss, onLearned)
    local id = Game.displayId(boss)
    if not SetPortraitTextureFromCreatureDisplayID then
        return false
    end
    if id then
        SetPortraitTextureFromCreatureDisplayID(texture, id)
        return true
    end
    if boss.c and models[boss.c] == nil then
        pcall(learnModel, boss.c, onLearned)
    end
    return false
end

function Game.playSound(name)
    local sound = SOUNDKIT and SOUNDKIT[name]
    if sound then
        PlaySound(sound)
    end
end

function Game.hasTemplate(name)
    return (C_XMLUtil and C_XMLUtil.GetTemplateInfo(name)) ~= nil
end
