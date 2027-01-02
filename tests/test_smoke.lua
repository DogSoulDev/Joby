-- Loads the whole addon against a minimal WoW stub and drives the UI like a player would.
-- It catches Lua errors and wiring mistakes, not visual problems: those need the game.
local support = dofile("tests/support.lua")

local frames = {}

local Widget = {}

local labels = {}
local function widget()
    local object = { shown = true, scripts = {}, events = {}, points = {}, width = 600, height = 900 }
    return setmetatable(object, Widget)
end

-- Lettering is kept apart from the frames, to be searched for on screen.
local function fontString(parent)
    local label = widget()
    label.parent = parent
    labels[#labels + 1] = label
    return label
end

local methods = {
    SetText = function(self, text)
        self.text = text
    end,
    GetText = function(self)
        return self.text
    end,
    SetTexture = function(self, texture)
        self.texture = texture
    end,
    SetNormalAtlas = function(self, atlas)
        self.normalAtlas = atlas
    end,
    SetColorTexture = function(self, ...)
        self.color = { ... }
    end,
    GetLeft = function()
        return 0
    end,
    GetTop = function()
        return 600
    end,
    IsMouseOver = function()
        return true
    end,
    GetEffectiveScale = function()
        return 1
    end,
    SetScript = function(self, name, handler)
        self.scripts[name] = handler
    end,
    GetScript = function(self, name)
        return self.scripts[name]
    end,
    HookScript = function(self, name, handler)
        local previous = self.scripts[name]
        self.scripts[name] = function(...)
            if previous then
                previous(...)
            end
            handler(...)
        end
    end,
    Fire = function(self, name, ...)
        if self.scripts[name] then
            self.scripts[name](self, ...)
        end
    end,
    RegisterEvent = function(self, event)
        self.events[event] = true
    end,
    UnregisterEvent = function(self, event)
        self.events[event] = nil
    end,
    Show = function(self)
        self.shown = true
        self:Fire("OnShow")
    end,
    Hide = function(self)
        local wasShown = self.shown
        self.shown = false
        if wasShown then
            self:Fire("OnHide")
        end
    end,
    SetShown = function(self, shown)
        if shown then
            self:Show()
        else
            self:Hide()
        end
    end,
    IsShown = function(self)
        return self.shown
    end,
    IsVisible = function(self)
        while self do
            if self.shown == false then
                return false
            end
            self = self.parent
        end
        return true
    end,
    SetDisplayInfo = function(self, display)
        self.modelShown = display
    end,
    SetCreature = function(self, creature)
        self.modelShown = creature
    end,
    SetPoint = function(self, point, ...)
        self.points = { point, ... }
        self.anchors = self.anchors or {}
        self.anchors[point] = true
        -- In game, a top or bottom corner plus a vertically centred side stretches the region.
        local corner = false
        for name in pairs(self.anchors) do
            corner = corner or name:match("^TOP") ~= nil or name:match("^BOTTOM") ~= nil
        end
        local centred = self.anchors.LEFT or self.anchors.RIGHT
        assert(not (corner and centred), "anchors stretch this region vertically")
    end,
    ClearAllPoints = function(self)
        self.anchors = nil
    end,
    GetStringWidth = function(self)
        return #(self.text or "") * 6
    end,
    GetStringHeight = function(self)
        return math.max(1, math.ceil(#(self.text or "") * 6 / math.max(self.width, 1))) * 12
    end,
    SetWidth = function(self, width)
        self.width = width
    end,
    SetHeight = function(self, height)
        self.height = height
    end,
    GetPoint = function()
        return "CENTER", nil, "CENTER", 12, -34
    end,
    SetSize = function(self, width, height)
        self.width, self.height = width, height
    end,
    GetWidth = function(self)
        return self.width
    end,
    GetHeight = function(self)
        return self.height
    end,
    GetParent = function(self)
        return self.parent
    end,
    GetFrameLevel = function()
        return 1
    end,
    SetChecked = function(self, checked)
        self.checked = checked
    end,
    GetChecked = function(self)
        return self.checked
    end,
    SetValue = function(self, value)
        self.value = value
        self:Fire("OnValueChanged", value)
    end,
    GetValue = function(self)
        return self.value
    end,
    SetAttribute = function(self, name, value)
        self.attributes = self.attributes or {}
        self.attributes[name] = value
    end,
    CreateTexture = widget,
    CreateFontString = fontString,
    CreateMaskTexture = widget,
    CreateAnimationGroup = widget,
    CreateAnimation = widget,
    Play = function() end,
    GetDisplayInfo = function()
        return 123
    end,
    SetupMenu = function(self, generator)
        self.generator = generator
        self.scripts.OnClick = function()
            MenuUtil.CreateContextMenu(self, generator)
        end
        MenuUtil.CreateContextMenu(self, generator)
    end,
    GenerateMenu = function(self)
        MenuUtil.CreateContextMenu(self, self.generator)
    end,
    OverrideText = function(self, text)
        self.text = text
    end,
    RegisterCallback = function(self, event, handler, owner)
        self.scripts[event] = function(_, ...)
            handler(owner, ...)
        end
    end,
    SetScrollPercentage = function(self, percentage)
        self.percentage = percentage
        self:Fire("OnScroll", percentage)
    end,
    SetScrollChild = function(self, child)
        self.scrollChild = child
    end,
    GetScrollPercentage = function(self)
        return self.percentage or 0
    end,
}

Widget.__index = function(_, key)
    if methods[key] then
        return methods[key]
    end
    -- Purely visual setters do nothing; unknown fields stay nil.
    if key:match("^Set") or key:match("^Add") or key:match("^Register") or key:match("^Enable")
        or key:match("^Clear") or key:match("^Start") or key:match("^Stop") or key:match("^Highlight") or key:match("^Lock") or key:match("^Unlock")
        or key == "Raise" then
        return function() end
    end
end

function CreateFrame(_, name, parent, template)
    local frame = widget()
    frame.parent = parent
    frame.template = template
    if template == "PortraitFrameTemplate" then
        frame.CloseButton = widget()
    elseif template == "PanelResizeButtonTemplate" then
        -- Like the game's mixin: it wraps the target's script to hold the size limits.
        frame.Init = function(_, target)
            local previous = target:GetScript("OnSizeChanged")
            target:SetScript("OnSizeChanged", function(...)
                if previous then
                    previous(...)
                end
                target.limited = true
            end)
        end
    elseif template == "UICheckButtonTemplate" then
        frame.Text = widget()
    elseif template == "ScrollFrameTemplate" then
        frame.ScrollBar = widget()
    end
    if name then
        _G[name] = frame
    end
    frames[#frames + 1] = frame
    return frame
end

UIParent = widget()
UIParent:SetSize(1920, 1080)
Minimap = widget()
Minimap.GetCenter = function()
    return 100, 100
end
Minimap.GetEffectiveScale = function()
    return 1
end
function GetCursorPosition()
    return 100, 200
end
GameTooltip = widget()
GameTooltip.SetOwner = function() end
UISpecialFrames = {}
SOUNDKIT = {}
PanelTemplates_SetNumTabs = function() end
PanelTemplates_SetTab = function(frame, index)
    frame.selectedTab = index
end

local menuButtons = {}
MenuUtil = {
    CreateContextMenu = function(owner, generator)
        local menu = {
            CreateTitle = function() end,
            CreateButton = function(_, text, onClick)
                menuButtons[text] = onClick
            end,
            -- Like the game's dropdown, the chosen option becomes the text of its button.
            CreateRadio = function(_, text, isSelected, onClick)
                if isSelected() then
                    owner.text = text
                end
                menuButtons[text] = function()
                    onClick()
                    owner.text = text
                end
            end,
            CreateCheckbox = function(_, text, isSelected, onClick)
                isSelected()
                menuButtons[text] = onClick
            end,
        }
        generator(owner, menu)
    end,
}
Settings = {
    RegisterCanvasLayoutCategory = function(panel)
        return panel
    end,
    RegisterAddOnCategory = function() end,
}

-- Profession slot 2 is empty, as happens in game.
function GetProfessions()
    return 1, nil, 3, nil, nil
end
function GetProfessionInfo(index)
    return "Profesión " .. index, 134400, 10, 75, 0, 0, index == 1 and 197 or 186, 0
end

C_Map = {
    GetMapArtLayers = function()
        return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
    end,
    GetMapArtLayerTextures = function()
        return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }
    end,
    GetBestMapForUnit = function()
        return 1453
    end,
    GetPlayerMapPosition = function()
        return { GetXY = function() return 0.5, 0.5 end }
    end,
    GetMapInfo = function()
        return { name = "Zona" }
    end,
}
C_MapExplorationInfo = {
    GetExploredMapTextures = function()
        return { { textureWidth = 300, textureHeight = 200, offsetX = 1, offsetY = 1, fileDataIDs = { 1, 2 } } }
    end,
}
C_Item = {
    GetItemCount = function() return 1 end,
    GetItemIconByID = function() return 134400 end,
    GetItemNameByID = function(id) return "Objeto " .. id end,
    GetItemQualityByID = function() return 2 end,
    RequestLoadItemDataByID = function() end,
    GetItemInfo = function(id)
        return "Objeto " .. id, "|cffffffff|Hitem:" .. id .. "|h[Objeto " .. id .. "]|h|r"
    end,
}
C_Spell = {
    GetSpellLink = function(id)
        return "|cff71d5ff|Hspell:" .. id .. "|h[Hechizo " .. id .. "]|h|r"
    end,
}
local function font()
    local object = widget()
    object.GetFont = function(self)
        return "font.ttf", self.size or 12, ""
    end
    object.SetFont = function(self, _, size)
        self.size = size
    end
    object.GetTextColor = function()
        return 0.5, 0.5, 0.5
    end
    object.CopyFontObject = function() end
    return object
end
for _, name in ipairs({ "Normal", "NormalSmall", "NormalLarge", "NormalHuge", "Highlight", "HighlightSmall",
    "HighlightLarge", "Disable", "DisableSmall", "DisableLarge", "WhiteTiny" }) do
    _G["GameFont" .. name] = font()
end
function CreateFont(name)
    _G[name] = font()
    return _G[name]
end
local inCombat = false
function InCombatLockdown()
    return inCombat
end
Enum = { CraftingReagentType = { Basic = 1 }, TooltipDataType = { Item = 0 } }
ItemRefTooltip = widget()
local itemTooltip
TooltipDataProcessor = {
    AddTooltipPostCall = function(_, callback)
        itemTooltip = callback
    end,
}
local timers = {}
C_Timer = {
    After = function(_, callback)
        timers[#timers + 1] = callback
    end,
}
local function runTimers()
    while #timers > 0 do
        table.remove(timers, 1)()
    end
end
local auctionRows = {}
C_AuctionHouse = {
    ReplicateItems = function() end,
    GetNumReplicateItems = function()
        return #auctionRows
    end,
    GetReplicateItemInfo = function(position)
        local row = auctionRows[position + 1]
        return nil, nil, row.count, nil, nil, nil, nil, nil, nil, row.buyout,
            nil, nil, nil, nil, nil, nil, row.item
    end,
}
AuctionHouseFrame = widget()
AuctionHouseFrame.shown = false
local known = {}
C_TradeSkillUI = {
    GetAllRecipeIDs = function()
        return known
    end,
    GetRecipeInfo = function()
        return { learned = true, name = "Receta del parche" }
    end,
    GetTradeSkillLineForRecipe = function()
        return 197
    end,
    GetRecipeSchematic = function()
        return {
            quantityMin = 2,
            outputItemID = 990001,
            reagentSlotSchematics = {
                { reagentType = 1, quantityRequired = 3, reagents = { { itemID = 990002 } } },
            },
        }
    end,
    GetRecipeSourceText = function()
        return "|cffffd000Vendedor:|r Ana|nPrecio: 5|TInterface\\x:0|t"
    end,
}
local spellbook = {}
C_SpellBook = {
    IsSpellKnown = function(id)
        return spellbook[id] == true
    end,
}
local chat
local whispers = {}
ChatFrameUtil = {
    InsertLink = function() return false end,
    OpenChat = function(text) chat = text end,
    SendTellWithMessage = function(name, text)
        whispers[#whispers + 1] = { name = name, text = text }
    end,
}
function UnitGUID()
    return "Player-1"
end
local shift = false
function IsShiftKeyDown()
    return shift
end
function GetRealmName()
    return "Reino"
end
function GetLocale()
    return SMOKE_LOCALE or "esES"
end
function UnitLevel()
    return 30
end
local questsDone = true
C_QuestLog = {
    IsQuestFlaggedCompleted = function() return questsDone end,
    IsOnQuest = function() return false end,
}
function UnitFactionGroup()
    return "Alliance"
end
time, date = os.time, os.date
local printed, realPrint = {}, print
print = function(text, ...)
    printed[#printed + 1] = text
    if type(text) ~= "string" or not text:find("9.9.9.999999", 1, true) then
        realPrint(text, ...)
    end
end
function GetBuildInfo()
    return "9.9.9", "999999"
end
local portraits = 0
function SetPortraitTextureFromCreatureDisplayID()
    portraits = portraits + 1
end

JobyDB = { view = "bogus", tab = "recipes" }

local ns = support.load(support.tocFiles())

local function findFrame(predicate)
    for _, frame in ipairs(frames) do
        if predicate(frame) then
            return frame
        end
    end
end

local loader = findFrame(function(frame) return frame.events.ADDON_LOADED end)
loader:Fire("OnEvent", "ADDON_LOADED", "OtherAddon")
assert(JobyDB.view == "bogus", "other addons must be ignored")
loader:Fire("OnEvent", "ADDON_LOADED", "Joby")
loader:Fire("OnEvent", "PLAYER_LOGIN")
assert(JobyDB.view == "expanded" and loader.events.SKILL_LINES_CHANGED)
assert(printed[#printed]:find("9.9.9.999999", 1, true), "a game newer than the data is reported")
print = realPrint
-- Nothing in the data points to an item that is not in the game.
for _, recipe in pairs(ns.Data.get("recipes")) do
    assert(not recipe.m or ns.Data.get("items")[recipe.m], recipe.n)
    for index = 1, #(recipe.re or {}), 2 do
        assert(ns.Data.get("items")[recipe.re[index]], recipe.n)
    end
end

local window = JobyWindow
assert(not window:IsShown(), "Joby starts minimized")
window:Fire("OnSizeChanged", 900, 600)
assert(window.limited == true, "the size limits survive the tab layout")

local icon = JobyMinimapButton
assert(icon:IsShown() and icon.parent == Minimap)

icon:Fire("OnClick", "LeftButton")
assert(window:IsShown() and window.selectedTab == 1, "Joby opens on the home tab")

-- The first opening says to open the profession windows, until it is acknowledged.
local gotIt = findFrame(function(frame) return frame.text == ns.L.GOT_IT end)
assert(gotIt.parent:IsShown() and gotIt.parent.message.text == ns.L.WELCOME, "the welcome is shown")
gotIt:Fire("OnClick")
assert(JobyCharDB.welcomed and not gotIt.parent:IsShown())
icon:Fire("OnClick", "LeftButton")
icon:Fire("OnClick", "LeftButton")
assert(window:IsShown() and not gotIt.parent:IsShown(), "the welcome is shown only once")

-- The question mark explains whatever tab is open.
for _, tab in ipairs(window.Tabs) do
    tab:Fire("OnClick")
    assert(ns.L["HELP_" .. JobyDB.tab:upper()] ~= "HELP_" .. JobyDB.tab:upper(), "every tab has its help")
end
window.HelpButton:Fire("OnEnter")
window.HelpButton:Fire("OnLeave")
window.Tabs[1]:Fire("OnClick")

-- The cover must point at a file that ships inside the addon folder.
local coverFile = ns.Widgets.COVER:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/")
assert(io.open(coverFile, "rb"), "missing cover texture"):close()

for _, tab in ipairs(window.Tabs) do
    tab:Fire("OnClick")
end
assert(JobyDB.tab == "jobs" and #window.Tabs == 7)
for index, key in ipairs({ "home", "prices", "professions", "map", "dungeons", "camp", "jobs" }) do
    window.Tabs[index]:Fire("OnClick")
    assert(JobyDB.tab == key, "tab " .. index .. " is " .. key)
end
window.ThanksButton:Fire("OnClick")
assert(JobyDB.tab == "thanks" and window.selectedTab == 0, "thanks has no tab")
window.ThanksButton:Fire("OnClick")
assert(JobyDB.tab == "home", "a second click goes back")

-- The small window shrinks Joby to a button, which opens it again and can go on an action bar.
local macros, picked = {}, nil
function GetMacroIndexByName(name)
    return macros[name] and 1 or 0
end
function CreateMacro(name, _, body)
    macros[name] = body
    return 1
end
function PickupMacro(index)
    picked = index
end
icon:Fire("OnClick", "RightButton")
menuButtons[ns.L.VIEW_COMPACT]()
window.ShrinkButton:Fire("OnClick")
local mini = JobyMiniButton
assert(not window:IsShown() and mini:IsShown() and JobyDB.mini, "Joby shrinks to a button")
mini:Fire("OnClick", "LeftButton")
assert(window:IsShown() and JobyDB.view == "compact", "the button opens the small window again")
mini:Fire("OnClick", "LeftButton")
assert(not window:IsShown() and mini:IsShown())
local quiet = print
print = function() end
mini:Fire("OnClick", "RightButton")
menuButtons[ns.L.MINI_MACRO]()
print = quiet
assert(macros.Joby == "/click JobyMiniButton" and picked == 1, "a macro for the bar is on the cursor")
-- Dropped on one of the game's bars, the macro wears Joby's art.
local art
ActionButton1 = CreateFrame("Button")
ActionButton1.action = 5
ActionButton1.CreateTexture = function()
    art = CreateFrame("Frame")
    return art
end
function GetActionText(slot)
    return slot == 5 and "Joby" or nil
end
function GetActionInfo()
    return "macro"
end
local bars = findFrame(function(frame) return frame.events.ACTIONBAR_SLOT_CHANGED end)
bars:Fire("OnEvent", "ACTIONBAR_SLOT_CHANGED")
runTimers()
assert(art and art.texture == ns.Widgets.SKILL and art:IsShown())
ActionButton1.action = 6
bars:Fire("OnEvent", "ACTIONBAR_PAGE_CHANGED")
runTimers()
assert(not art:IsShown(), "another action keeps its own icon")
mini:Fire("OnDragStart")
mini:Fire("OnDragStop")
assert(JobyDB.miniPosition.x == 12, "the button remembers where it was put")
mini:Fire("OnClick", "RightButton")
menuButtons[ns.L.MINI_REMOVE]()
assert(not mini:IsShown() and not JobyDB.mini)
icon:Fire("OnClick", "LeftButton")
menuButtons[ns.L.VIEW_EXPANDED]()

icon:Fire("OnClick", "RightButton")
menuButtons[ns.L.VIEW_COMPACT]()
assert(JobyDB.view == "compact" and window.width == ns.Layout.COMPACT.width)
menuButtons[ns.L.OPTIONS]()
menuButtons[ns.L.MENU_LOCK]()
assert(JobyDB.locked)
menuButtons[ns.L.VIEW_EXPANDED]()

window:Fire("OnDragStop")
assert(JobyDB.expandedPosition.x == 12)
JobyDB.locked = false
icon:Fire("OnDragStart")
icon:Fire("OnUpdate")
icon:Fire("OnDragStop")
assert(JobyDB.iconAngle == 90 and not icon.scripts.OnUpdate)

-- Once a collector reparents the button, Joby must not fight it.
icon.parent = UIParent
icon:Fire("OnDragStart")
assert(not icon.scripts.OnUpdate)
icon.parent = Minimap

for _, frame in ipairs(frames) do
    if frame.template == "UIPanelButtonTemplate" or frame.template == "UIPanelCloseButton" then
        frame:Fire("OnClick")
    end
    if frame.template == "UISliderTemplate" then
        frame:Fire("OnMouseUp")
    end
end

-- Escape hides the frame directly and must behave like minimizing.
window:Show()
icon:Fire("OnClick", "LeftButton")
if not window:IsShown() then
    icon:Fire("OnClick", "LeftButton")
end
window:Hide()
assert(icon:IsShown())
icon:Fire("OnClick", "LeftButton")
assert(window:IsShown())

-- The tabs, used like a player would with the real bundled data.
local L = ns.L
local catalog = ns.Catalog.new(ns.Data)

local function visible(frame)
    while frame do
        if frame.shown == false then
            return false
        end
        frame = frame.parent
    end
    return true
end

local function find(predicate, what)
    local frame = findFrame(function(candidate)
        return visible(candidate) and predicate(candidate)
    end)
    return assert(frame, "not on screen: " .. what)
end

local function row(text)
    return find(function(frame)
        return frame.entry and frame.entry.text:find(text, 1, true)
    end, text)
end

local function search(text)
    local box = find(function(frame) return frame.template == "SearchBoxTemplate" end, "search box")
    box.text = text
    box:Fire("OnTextChanged")
end

local function choose(current, wanted)
    find(function(frame) return frame.text == current end, current):Fire("OnClick")
    menuButtons[wanted]()
end

local function openTab(index)
    window.Tabs[index]:Fire("OnClick")
end

local function openView(label)
    openTab(3)
    find(function(frame) return frame.text == label end, label):Fire("OnClick")
end

local function action(text)
    return find(function(frame) return frame.label and frame.label.text == text end, text)
end

-- Any line of lettering on screen.
local function shows(text)
    for _, label in ipairs(labels) do
        if visible(label) and type(label.text) == "string" and label.text:find(text, 1, true) then
            return label
        end
    end
    error("not on screen: " .. text)
end

-- A tailoring recipe that is crafted and has a place to get it on the map.
local recipeId, recipe, placed
for _, entry in ipairs(catalog:recipesFor(197)) do
    if entry.recipe.m and entry.recipe.re then
        for _, source in ipairs(catalog:recipeSources(entry.id)) do
            if source.key and catalog:location(catalog:entity(source.key)) then
                recipeId, recipe, placed = entry.id, entry.recipe, source
                break
            end
        end
    end
    if recipe then
        break
    end
end
assert(recipe, "the data must contain a locatable tailoring recipe")

openTab(4)
-- Whatever was pressed above, the rest of the visit is about tailoring.
find(function(frame) return frame.profession and frame.profession.skillLine == 197 end, "tailoring"):Fire("OnClick")
local material = catalog:materials(197)[1]
search(catalog:item(material).n)
row(catalog:item(material).n):Fire("OnClick")
find(function(frame) return frame.text == L.BACK end, "back"):Fire("OnClick")
search("")
-- A chosen material and what was typed do not follow the player to another tab or profession.
local function noText()
    return find(function(frame) return frame.template == "SearchBoxTemplate" end, "search box").text == ""
end
local function picked()
    search(catalog:item(material).n)
    row(catalog:item(material).n):Fire("OnClick")
end
local function overviewBack()
    assert(noText(), "the search starts empty")
    assert(not findFrame(function(frame) return visible(frame) and frame.text == L.BACK end), "nothing is picked")
end
picked()
openTab(1)
openTab(4)
overviewBack()
picked()
find(function(frame) return frame.profession and frame.profession.skillLine == 197 end, "tailoring"):Fire("OnClick")
overviewBack()
choose(L.MATERIALS, L.TRAINERS)
row(catalog:entity("c" .. catalog:trainers(197)[1]).n):Fire("OnClick")
find(function(frame) return frame.title end, "map pin"):Fire("OnEnter")
find(function(frame) return frame.text == L.BACK end, "back"):Fire("OnClick")
choose(L.TRAINERS, L.PROFESSION_QUESTS)

openView(L.VIEW_RECIPES)
search(recipe.n)
row(recipe.n):Fire("OnClick")
local share = row(recipe.n)

-- The shopping list is filled from a recipe and adds its materials up.
row(L.LIST_ADD):Fire("OnClick")
row(L.LIST_ADD):Fire("OnClick")
assert(JobyCharDB.list[recipeId] == 2)
row(L.LIST_ADD).button:Fire("OnClick")
assert(JobyCharDB.list[recipeId] == 1)
local press = function(text)
    find(function(frame) return frame.text == text end, text):Fire("OnClick")
end
press(L.VIEW_LIST:format(1))
row(L.LIST_MATERIALS)
assert(row(catalog:item(recipe.re[1]).n).entry.right:find("1/" .. recipe.re[2], 1, true))
row(recipe.n):Fire("OnClick")
assert(JobyCharDB.list[recipeId] == 2, "a click on the list makes one more")

-- What the list needs shows on the home page and in item tooltips.
openTab(1)
local text = recipe.re[2] * 2 > 1 and L.HOME_LIST_MISSING:format(#recipe.re / 2) or L.HOME_LIST_READY
action(text):Fire("OnClick")
assert(JobyDB.tab == "professions")
row(L.LIST_MATERIALS)
local lines = {}
GameTooltip.AddLine = function(_, line)
    lines[#lines + 1] = line
end
itemTooltip(GameTooltip, { id = recipe.re[1] })
assert(lines[1] == "Joby" and lines[#lines]:find(L.TOOLTIP_LIST:format(1, recipe.re[2] * 2), 1, true))
lines = {}
JobyDB.tooltips = false
itemTooltip(GameTooltip, { id = recipe.re[1] })
assert(#lines == 0, "tooltips can be turned off")
JobyDB.tooltips = true
GameTooltip.AddLine = nil
row(L.LIST_CLEAR):Fire("OnClick")
assert(next(JobyCharDB.list) == nil)
press(L.VIEW_RECIPES)

-- The jobs tab lists what the chat asks of the character and only prepares replies.
JobyDB.jobsTerms = false
openTab(7)
row(L.JOBS_TERMS_TITLE)
local function say(event, message, sender, guid)
    loader:Fire("OnEvent", event, message, sender, "", "", "", "", 2, 2, "", 0, 1, guid)
    runTimers()
end
local compactToggle = find(function(frame)
    return frame.parent == window and frame.normalAtlas == "RedButton-Condense"
end, "compact window button")
JobyDB.compactTab = "professions"
compactToggle:Fire("OnClick")
assert(JobyDB.view == "compact" and JobyDB.compactTab == "professions",
    "compact state: " .. tostring(JobyDB.view) .. ", " .. tostring(JobyDB.compactTab))
local compactJobs = find(function(frame) return frame.text == L.TAB_JOBS and frame.scripts.OnClick end, "compact jobs")
local compactProfessions = find(function(frame)
    return frame.text == L.TAB_PROFESSIONS and frame.scripts.OnClick
end, "compact professions")
local compactPage = compactJobs.parent
local compactPrices = find(function(frame)
    return frame.text == L.TAB_PRICES and frame.scripts.OnClick and frame.parent == compactPage
end, "compact prices")
local originalWidth = compactPage:GetWidth()
compactPage:SetWidth(230)
compactPage:Fire("OnSizeChanged")
assert(compactJobs:GetWidth() + compactProfessions:GetWidth() + compactPrices:GetWidth() + 28 <= 230,
    "the compact selectors fit a narrow window")
-- Prices in the small window: a material opens it in the big one.
compactPrices:Fire("OnClick")
assert(JobyDB.compactTab == "prices")
local compactMaterial = find(function(frame)
    return visible(frame) and frame.entry and frame.entry.id and frame.entry.right
end, "compact price").entry
compactMaterial.onClick()
assert(JobyDB.view == "expanded" and JobyDB.tab == "prices", "a material opens the prices tab")
assert(row(catalog:item(compactMaterial.id).n).entry.selected)
compactToggle:Fire("OnClick")
compactProfessions:Fire("OnClick")
local professionScroll = find(function(frame)
    return frame.template == "ScrollFrameTemplate" and frame.parent.parent == compactPage
end, "compact professions scroll")
professionScroll:SetSize(200, 100)
professionScroll:Fire("OnSizeChanged", 200, 100)
local previousProfessions, previousInfo = GetProfessions, GetProfessionInfo
function GetProfessions() return 1, 2, 3, 4, 5, 6 end
function GetProfessionInfo(index)
    local skills = { 197, 164, 129, 356, 185, 186 }
    return "Profesión " .. index, 134400, 10, 75, 0, 0, skills[index], 0
end
loader:Fire("OnEvent", "SKILL_LINES_CHANGED")
runTimers()
assert(professionScroll.scrollChild:GetHeight() > professionScroll:GetHeight()
    and professionScroll.ScrollBar:IsShown(), "all professions remain reachable in a short compact window")
GetProfessions, GetProfessionInfo = previousProfessions, previousInfo
loader:Fire("OnEvent", "SKILL_LINES_CHANGED")
runTimers()
professionScroll:SetSize(200, 300)
professionScroll:Fire("OnSizeChanged", 200, 300)
assert(not professionScroll.ScrollBar:IsShown(), "the professions scrollbar hides when everything fits")
-- Quests still to do are listed under the professions, and one opens on the map.
questsDone = false
loader:Fire("OnEvent", "QUEST_TURNED_IN")
runTimers()
local quest = find(function(frame) return frame.quest and frame.quest.name end, "pending quest")
assert(quest.quest.sub:find(L.SKILL_197, 1, true) or quest.quest.sub:find(L.SKILL_186, 1, true),
    "with the profession it belongs to: " .. quest.quest.sub)
quest:Fire("OnEnter")
quest:Fire("OnLeave")
quest:Fire("OnClick")
assert(JobyDB.view == "expanded" and JobyDB.tab == "map", "a quest opens on the map")
questsDone = true
compactToggle:Fire("OnClick")
assert(not findFrame(function(frame) return frame.quest and visible(frame) end), "done quests are gone")
compactPage:SetWidth(originalWidth)
compactPage:Fire("OnSizeChanged")
compactJobs:Fire("OnClick")
assert(JobyDB.compactTab == "jobs")
row(L.JOBS_COMPACT_CONSENT)
say("CHAT_MSG_CHANNEL", "busco sastre", "Muy Pronto", "Player-5")
row(L.JOBS_COMPACT_CONSENT).button:Fire("OnClick")
assert(JobyDB.view == "expanded" and JobyDB.tab == "jobs")
row(L.JOBS_TERMS_TITLE)
press(L.ACCEPT)
assert(JobyDB.jobsTerms, "the terms are accepted once")
-- Nothing said before accepting was read.
shows(L.JOBS_LISTENING_TITLE)
local previouslyRead = JobyCharDB.read[recipe.s]
JobyCharDB.known[recipeId] = nil
say("CHAT_MSG_CHANNEL", "busco " .. recipe.n, "Ana Sol", "Player-2")
assert(not row("Ana Sol").entry.highlight, "unrecorded recipes are not marked as learned")
shows(L.JOBS_UNKNOWN)
spellbook[recipeId] = true
loader:Fire("OnEvent", "SPELLS_CHANGED")
assert(JobyCharDB.known[recipeId], "the spellbook updates the learned recipe")
say("CHAT_MSG_SAY", "busco sastre", "Yo Mismo", "Player-1")
say("CHAT_MSG_CHANNEL", "WTS " .. recipe.n, "Vende Dor", "Player-3")
say("CHAT_MSG_YELL", "¿algún sastre?", "Leo Mar", "Player-4")
assert(row("Ana Sol").entry.highlight, "what the character can make is green")
assert(row("Ana Sol").entry.selected and row("Ana Sol").selection.color[2] == 1,
    "a selected learned recipe stays green")
assert(not row("Leo Mar").entry.highlight)
row("Leo Mar"):Fire("OnClick")
assert(shows(L.JOBS_PROFESSION))
row("Ana Sol"):Fire("OnClick")
-- A profession chip leaves only its requests; pressing it again brings them all back.
local function chip(skill)
    for _, frame in ipairs(frames) do
        if visible(frame) and frame.skill == skill and frame.count then
            return frame
        end
    end
    error("no chip " .. skill)
end
local function listed(name)
    for _, frame in ipairs(frames) do
        if visible(frame) and frame.entry and frame.entry.text == name then
            return true
        end
    end
    return false
end
chip(186):Fire("OnClick")
assert(not listed("Leo Mar"))
chip(186):Fire("OnClick")
assert(listed("Leo Mar"))
-- Marking a sender colours their name; the same icon takes the mark away.
local function markIcon(mark)
    return find(function(frame) return frame.toggles == mark end, "mark " .. mark)
end
markIcon("-"):Fire("OnClick")
assert(JobyDB.contacts["Ana Sol"] == "-" and row("Ana Sol").entry.text:find(L.CONTACT_BAD, 1, true))
markIcon("-"):Fire("OnClick")
assert(not JobyDB.contacts["Ana Sol"] and row("Ana Sol").entry.text == "Ana Sol")
-- A quick reply only prepares the whisper, and the card moves on to "replied".
assert(row("Ana Sol").entry.badge.text == L.JOBS_TAG_READY or row("Ana Sol").entry.badge.text == L.JOBS_TAG_MISSING)
press(L.JOBS_QUICK_MATS)
assert(whispers[#whispers].name == "Ana Sol"
    and whispers[#whispers].text == ns.Locales.es.JOBS_REPLY_MATS:format(ns.Locales.es.CRAFTER_197))
table.remove(whispers)
-- The recipe goes with its materials, as links the customer can open.
press(L.JOBS_QUICK_RECIPE)
assert(whispers[#whispers].text:find("|Hitem:" .. recipe.m, 1, true) and whispers[#whispers].text:find("x ", 1, true))
table.remove(whispers)
assert(row("Ana Sol").entry.badge.text == L.JOBS_STEP_REPLIED)
local function doneStep()
    return find(function(frame) return frame.step == 3 end, "done step")
end
doneStep():Fire("OnClick")
assert(row("Ana Sol").entry.badge.text == L.JOBS_STEP_DONE)
doneStep():Fire("OnClick")
assert(row("Ana Sol").entry.badge.text == L.JOBS_STEP_REPLIED)
-- A name added by hand, with a note, in the contacts window.
say("CHAT_MSG_WHISPER", "hola", "leo mar", "Player-4")
press(L.CONTACTS_OPEN)
press(L.CONTACTS_LAST)
local function box(index)
    return find(function(frame)
        if frame.template ~= "InputBoxTemplate" then
            return false
        end
        index = index - 1
        return index == 0
    end, "contact box")
end
-- In the form the search box is hidden: the name comes first, then the note.
assert(box(1):GetText() == "Leo Mar", "the last whisper fills in the name")
box(2):SetText("pagó bien")
press(L.CONTACTS_SAVE)
assert(not JobyDB.contacts["Leo Mar"], "nothing is saved without a verdict")
find(function(frame) return frame.choice == "+" end, "trusted choice"):Fire("OnClick")
press(L.CONTACTS_SAVE)
assert(JobyDB.contacts["Leo Mar"] == "+pagó bien")
local function card()
    return find(function(frame)
        return frame.entry and frame.entry.tint and frame.entry.text == "Leo Mar"
    end, "contact card")
end
assert(card().entry.sub == "pagó bien")
-- The window is zoomed as a whole: with large text its card buttons must not grow a second time.
ns.Widgets.accessibility({ textScale = 1.3 })
card():Fire("OnClick")
press(L.CANCEL)
assert(card().button:GetWidth() == 24, "card button inside a zoomed popup")
assert(card().button.points[2] == -28, "the remove button leaves the chat icon free")
ns.Widgets.accessibility(JobyDB)
local function section()
    return find(function(frame)
        return frame.entry and frame.entry.header and frame.entry.text:find(L.CONTACT_GOOD .. " (1)", 1, true)
    end, "trusted section")
end
section():Fire("OnClick")
assert(not pcall(card), "a folded section hides its contacts")
JobyDB.contacts["Leo Mar"] = "+"
section():Fire("OnClick")
assert(card().entry.sub == L.CONTACTS_NO_NOTE)
card().share:Fire("OnClick")
assert(whispers[#whispers].name == "Leo Mar" and whispers[#whispers].text == "")
table.remove(whispers)
-- Removing asks first, both from the card and from the form.
card().button:Fire("OnClick")
press(L.CANCEL)
assert(JobyDB.contacts["Leo Mar"])
card():Fire("OnClick")
press(L.CONTACTS_DELETE)
press(L.CONTACTS_REMOVE)
assert(not JobyDB.contacts["Leo Mar"] and not pcall(card))
press(L.CLOSE)
-- A known recipe opens the order sheet; its whisper follows the customer's language.
press(L.ORDER_OPEN)
local spanish = ns.Locales.es
press(L.ORDER_LANGUAGE:format("ES"))
press(L.ORDER_LANGUAGE:format("EN"))
press(L.ORDER_ALL_THEIRS)
find(function(frame)
    return frame.entry and frame.entry.button and frame.entry.sub
        and frame.entry.sub:find(L.HAVE:match("^[^%%]+"), 1, true)
end, "owned material count")
press(L.ORDER_MONEY_PRICE)
press(L.ORDER_MONEY_ASKTIP)
assert(#whispers == 0, "nothing is prepared until asked")
local sends = find(function(frame)
    return frame.text == L.ORDER_SEND or frame.text == L.ORDER_SEND_PART:format(1, 2)
        or frame.text == L.ORDER_SEND_PART:format(1, 3)
end, "prepare whisper")
sends:Fire("OnClick")
assert(whispers[#whispers].name == "Ana Sol" and #whispers == 1)
assert(whispers[1].text:find("¡Hola!", 1, true) and #whispers[1].text <= ns.Orders.LIMIT)
press(L.ORDER_THANK)
assert(whispers[#whispers].text == spanish.ORDER_THANKS and #whispers == 2)
assert(row("Ana Sol").entry.badge.text == L.JOBS_STEP_DONE, "saying thanks closes the request")
press(L.CLOSE)
press(L.JOBS_DISMISS)
for _, frame in ipairs(frames) do
    assert(not (visible(frame) and frame.entry and frame.entry.text == "Ana Sol"), "dismissed")
end
row("Leo Mar"):Fire("OnClick")
press(L.JOBS_DISMISS)
compactToggle:Fire("OnClick")
assert(window:IsShown() and JobyDB.view == "compact" and JobyDB.compactTab == "jobs",
    "the compact window remembers its jobs view")
JobyCharDB.known[recipeId], spellbook[recipeId] = nil, nil
say("CHAT_MSG_CHANNEL", "busco " .. recipe.n, "Marta Sol", "Player-6")
local compactRow = row(recipe.n)
assert(compactRow.entry.sub:find("Marta Sol", 1, true) and compactRow.entry.button,
    "the compact view shows the sender, message and recipe shortcut")
assert(compactRow.entry.note:find(L.JOBS_UNKNOWN, 1, true))
spellbook[recipeId] = true
loader:Fire("OnEvent", "SPELLS_CHANGED")
assert(row(recipe.n).entry.highlight, "learning a recipe updates the compact request")
find(function(frame) return frame.text == L.TAB_PROFESSIONS and frame.scripts.OnClick end,
    "compact professions"):Fire("OnClick")
assert(JobyDB.compactTab == "professions")
say("CHAT_MSG_CHANNEL", "busco sastre", "Julia Sol", "Player-7")
find(function(frame) return frame.text == L.JOBS_COMPACT_COUNT:format(2) and frame.scripts.OnClick end,
    "compact request count"):Fire("OnClick")
assert(JobyDB.compactTab == "jobs", "the request count updates while professions are shown")
window.CloseButton:Fire("OnClick")
say("CHAT_MSG_CHANNEL", "busco sastre", "Nora Sol", "Player-8")
assert(not window:IsShown(), "new requests do not open a separate window")
icon:Fire("OnClick", "LeftButton")
assert(JobyDB.view == "compact" and JobyDB.compactTab == "jobs",
    "requests are still collected while Joby is closed")
find(function(frame) return frame.text == L.JOBS_COMPACT_COUNT:format(3) end, "closed request count")
row(recipe.n):Fire("OnClick")
assert(window:IsShown() and JobyDB.tab == "jobs" and row("Marta Sol").entry.selected,
    "opening a request selects its detail")
compactToggle:Fire("OnClick")
row(recipe.n).button:Fire("OnClick")
assert(window:IsShown() and JobyDB.tab == "professions", "the recipe shortcut opens Joby's profession")
assert(row(recipe.n).entry.selected, "the requested recipe is selected")
row(L.MATERIALS)
choose(L.FILTER_ALL, L.FILTER_MISSING)
compactToggle:Fire("OnClick")
compactPage = row(recipe.n).parent.parent.parent
local realTime = time
time = function() return realTime() + ns.Requests.TTL end
compactPage:Fire("OnUpdate", 15)
time = realTime
find(function(frame) return frame.text == L.JOBS_COMPACT_COUNT:format(0) end, "expired request count")
find(function(frame) return frame.text == L.TAB_PROFESSIONS and frame.scripts.OnClick end,
    "compact professions"):Fire("OnClick")
compactToggle:Fire("OnClick")
JobyCharDB.known[recipeId] = nil
JobyCharDB.read[recipe.s] = previouslyRead
spellbook[recipeId] = nil
-- The macro on a bar counts the waiting requests, even with Joby closed and no small button.
do
    window.CloseButton:Fire("OnClick")
    assert(not window:IsShown() and not JobyDB.mini)
    ActionButton1.action = 5
    local bars = findFrame(function(frame) return frame.events.ACTIONBAR_SLOT_CHANGED end)
    bars:Fire("OnEvent", "ACTIONBAR_SLOT_CHANGED")
    runTimers()
    local function barCount()
        for _, label in ipairs(labels) do
            if label.parent and label.parent.parent == ActionButton1 then
                return tonumber(label.text) or 0
            end
        end
    end
    local before = barCount()
    say("CHAT_MSG_CHANNEL", "busco sastre", "Barra Sol", "Player-9")
    assert(barCount() == before, "nothing is redrawn while Joby is closed")
    bars:Fire("OnUpdate", 1)
    assert(barCount() == before + 1, "the bar counts the new request on its own")
    ActionButton1.action = 6
    bars:Fire("OnEvent", "ACTIONBAR_SLOT_CHANGED")
    runTimers()
    icon:Fire("OnClick", "LeftButton")
end

-- The bar of a profession on the home page and its shortcuts lead inside it.
-- A narrow tab reads like the shortcut, so the card is looked for inside the page.
local function pressCardMap()
    find(function(frame) return frame.text == L.CARD_MAP and frame.parent ~= window end, "card map"):Fire("OnClick")
end
openTab(1)
pressCardMap()
assert(JobyDB.tab == "map", "a card shortcut opens the map")
choose(L.MATERIALS, L.TRAINERS)
openTab(1)
pressCardMap()
-- The dropdown only reads «Materiales» again if the shortcut put it back.
choose(L.MATERIALS, L.MATERIALS)
GetMouseFoci = function() return { UIParent } end
window:Fire("OnEvent", "GLOBAL_MOUSE_UP", "RightButton")
assert(JobyDB.tab == "map", "a right click on something covering the window is not for Joby")
GetMouseFoci = nil
window:Fire("OnEvent", "GLOBAL_MOUSE_UP", "RightButton")
assert(JobyDB.tab == "home", "a right click goes back")
press(L.VIEW_LEARN)
press("< " .. L.BACK_TO:format(L.TAB_HOME))
assert(JobyDB.tab == "home", "the back button goes back")

-- The home page leads to what still has to be done.
openTab(1)
action(L.HOME_READ):Fire("OnClick")
assert(JobyDB.tab == "professions")
search(recipe.n)
row(recipe.n):Fire("OnClick")
share = row(recipe.n)
share.share:Fire("OnClick")
menuButtons[L.SHARE_RECIPE]()
assert(chat:find("|Hitem:", 1, true) and #chat <= 255, "shared items are clickable")
menuButtons[L.SHARE_SOURCE]()
assert(chat:find("|Hitem:", 1, true) and #chat <= 255)
shift, chat = true, nil
share:Fire("OnClick")
menuButtons[L.SHARE_RECIPE]()
assert(chat)
shift = false
find(function(frame) return frame.entry and frame.entry.right == L.MAP_SHORT end, "source"):Fire("OnClick")
assert(JobyDB.tab == "map", "a source opens the map")
find(function(frame) return frame.title end, "source pin")

openView(L.VIEW_RECIPES)
assert(not findFrame(function(frame) return visible(frame) and frame.text == L.UPDATE_PRICES end),
    "prices are only updated from their tab")
openTab(2)
local updateButton = find(function(frame) return frame.text == L.UPDATE_PRICES end, "update prices")
updateButton:Fire("OnClick")
assert(not JobyDB.prices["Reino-Alliance"], "no scan without the auction house")
AuctionHouseFrame.shown = true
for index = 1, #recipe.re, 2 do
    auctionRows[#auctionRows + 1] = { item = recipe.re[index], count = 2, buyout = 20 }
end
auctionRows[#auctionRows + 1] = { item = recipe.m, count = 1, buyout = 5000000 }
for _ = 1, 1200 do
    auctionRows[#auctionRows + 1] = { item = recipe.m, count = 1, buyout = 6000000 }
end
local noticed, quiet = nil, print
print = function(text)
    noticed = text
end
updateButton:Fire("OnClick")
local scanner = findFrame(function(frame) return frame.events.REPLICATE_ITEM_LIST_UPDATE end)
scanner:Fire("OnEvent", "REPLICATE_ITEM_LIST_UPDATE")
runTimers()
print = quiet
assert(JobyDB.prices["Reino-Alliance"].items[recipe.m] == 5000000, "the cheapest buyout wins")
local saved = 0
for _ in pairs(JobyDB.prices["Reino-Alliance"].items) do
    saved = saved + 1
end
assert(noticed and noticed:find(L.SCAN_THANKS:format(saved), 1, true), "a finished scan says thank you")
assert(not scanner.events.REPLICATE_ITEM_LIST_UPDATE)

-- The prices tab lists every material with its price, and how it moved since the scan before.
local material = catalog:item(recipe.re[1]).n
local function pricedRow(text)
    return find(function(frame)
        return frame.entry and tostring(frame.entry.text):find(text, 1, true) and frame.entry.right
    end, text).entry
end
openTab(2)
find(function(frame) return frame.text == L.UPDATE_PRICES and frame.shown end, "price scan")
search(material)
assert(pricedRow(material).right ~= "" and not pricedRow(material).sub, "nothing to compare with yet")
for _, auction in ipairs(auctionRows) do
    if auction.item == recipe.re[1] then
        auction.buyout = 30
    end
end
find(function(frame) return frame.text == L.UPDATE_PRICES and frame.shown end, "price scan"):Fire("OnClick")
scanner:Fire("OnEvent", "REPLICATE_ITEM_LIST_UPDATE")
runTimers()
assert(JobyDB.prices["Reino-Alliance"].previous[recipe.re[1]] == 10, "the last prices are kept")
assert(pricedRow(material).sub:find(L.PRICE_UP:format(50), 1, true), "a price that rose says so")
assert(pricedRow(material).right:find("PriceUp", 1, true), "with a green arrow by the price")
row(L.PRICE_USED_IN)
-- The types group the list, and one of them can be shown alone.
search("")
local function listed(text)
    return findFrame(function(frame) return visible(frame) and frame.entry and tostring(frame.entry.text):find(text, 1, true) end)
end
search(material)
local kind = L["MATERIAL_" .. catalog:materialKind(recipe.re[1]):upper()]
assert(row(kind).entry.header, "the list is grouped by type")
choose(L.PRICES_ANY_TYPE, L.MATERIAL_HERB)
assert(not listed(material), "another type is not listed")
choose(L.MATERIAL_HERB, kind)
assert(listed(material))
choose(kind, L.PRICES_ANY_TYPE)
-- What the professions make and the patterns are listed too, with their prices.
choose(L.PRICES_ANY_TYPE, L.PRICES_CRAFTED)
search(catalog:item(recipe.m).n)
assert(pricedRow(catalog:item(recipe.m).n).id, "a crafted item is listed")
choose(L.PRICES_CRAFTED, L.PRICES_RECIPES)
local pattern = catalog:recipeItems({ [197] = true })[1]
search(catalog:item(pattern).n)
row(catalog:item(pattern).n):Fire("OnClick")
row(L.PRICE_TEACHES)
choose(L.PRICES_RECIPES, L.PRICES_ANY_TYPE)
search("")
openView(L.VIEW_RECIPES)

search(recipe.n)
choose(L.SORT_LEVEL, L.SORT_PROFIT)
row(recipe.n):Fire("OnClick")
row(L.VERDICT_PROFIT)
choose(L.SORT_PROFIT, L.SORT_LEVEL)
search("")
choose(L.FILTER_MISSING, L.FILTER_FUTURE)
choose(L.FILTER_FUTURE, L.FILTER_MISSING)
search(recipe.n)
choose(L.SORT_LEVEL, L.SORT_SAVING)
choose(L.SORT_SAVING, L.SORT_SKILLUP)
choose(L.SORT_SKILLUP, L.SORT_LEVEL)
row(catalog:item(recipe.re[1]).n):Fire("OnClick")
assert(JobyDB.tab == "map", "a material opens the map")
press(L.BACK)
assert(JobyDB.tab == "professions" and row(recipe.n).entry.selected, "the map's back returns to the recipe")
row(catalog:item(recipe.re[1]).n):Fire("OnClick")
choose(L.MATERIALS, L.FILTER_FUTURE)
choose(L.FILTER_FUTURE, L.MATERIALS)

-- Known recipes are detected without opening any profession window.
assert(not JobyCharDB.known[recipeId] and not JobyCharDB.read[197])
spellbook[recipeId] = true
loader:Fire("OnEvent", "SPELLS_CHANGED")
assert(JobyCharDB.known[recipeId] and JobyCharDB.read[197] and not JobyCharDB.read[186])
JobyCharDB.known[recipeId], JobyCharDB.read[197] = nil, nil

-- Learn: the next rank is preselected, with its trainers one click away from the map.
openView(L.VIEW_LEARN)
row(L.RANK_TITLE:format(L.RANK_4, 300))
row(L.TRAINERS .. " (")
find(function(frame) return frame.entry and frame.entry.right == L.MAP_SHORT end, "trainer"):Fire("OnClick")
assert(JobyDB.tab == "map", "a trainer opens the map")
window:Fire("OnEvent", "GLOBAL_MOUSE_UP", "RightButton")
assert(JobyDB.tab == "professions", "back from the map")
for skill in pairs(ns.Data.get("ranks")) do
    for step = 1, 4 do
        local rank = catalog:ranks(skill)[step]
        assert(rank and ((rank.t and #rank.t > 0) or rank.i or rank.q), skill .. " rank " .. step)
    end
end

-- Guide: a recipe for every stretch of tailoring, and its current rank in the list at once.
JobyCharDB.list = JobyCharDB.list or {}
openView(L.VIEW_GUIDE)
assert(row(L.GUIDE_PRICES).entry.title, "the guide leads to the prices tab")
row(L.GUIDE_PRICES):Fire("OnClick")
assert(JobyDB.tab == "prices")
openView(L.VIEW_GUIDE)
find(function(frame)
    local right = frame.entry and frame.entry.right or ""
    return right:find(L.GUIDE_WIN, 1, true) or right:find(L.GUIDE_LOSE, 1, true)
end, "advice says whether it pays")
assert(row(L.RANK_TITLE:format(L.RANK_1, 75)))
row(L.GUIDE_ADD_RANK):Fire("OnClick")
local added = 0
for id, count in pairs(JobyCharDB.list) do
    added = added + count
    assert(catalog:recipe(id).s == 197 and not catalog:recipe(id).cd)
end
assert(added >= 75 - 10, "the stretch needs at least a craft per point: " .. added)
row(L.LIST_ADD):Fire("OnClick")
for id in pairs(JobyCharDB.list) do
    JobyCharDB.list[id] = nil
end

-- A zone of the gathering guide opens on the map, with the other zones and the way back beside it.
openView(L.VIEW_GUIDE)
find(function(frame) return frame.profession and frame.profession.skillLine == 186 end, "mining"):Fire("OnClick")
local ore = find(function(frame)
    return frame.entry and frame.entry.right == L.GUIDE_SPOTS:format(tonumber((frame.entry.right or ""):match("%d+")) or -1)
end, "guide zone")
local zoneName = ore.entry.text
ore:Fire("OnClick")
assert(JobyDB.tab == "map", "a guide zone opens the map")
assert(row(zoneName).entry.selected, "on the zone that was tapped")
row(L.GUIDE_WHERE)
press(L.BACK)
assert(JobyDB.tab == "professions" and row(zoneName), "back to the guide")
find(function(frame) return frame.profession and frame.profession.skillLine == 197 end, "tailoring"):Fire("OnClick")

-- Camping: the objects of the character's professions, with the effect and what they take.
openTab(6)
row(L.SKILL_197)
row(L.CAMP_EFFECT)
row(L.LIST_ADD):Fire("OnClick")
assert(next(JobyCharDB.list), "a camp object goes to the shopping list")
row(L.LIST_ADD).button:Fire("OnClick")
assert(not next(JobyCharDB.list))

-- Recipes list every material on its own row, with what is owned.
openView(L.VIEW_RECIPES)
search(recipe.n)
row(recipe.n):Fire("OnClick")
local material = row(catalog:item(recipe.re[1]).n)
assert(material.entry.right:find("1/" .. recipe.re[2], 1, true) and material.entry.item == recipe.re[1])
material:Fire("OnEnter")
material:Fire("OnClick")
assert(JobyDB.tab == "map")

window.ThanksButton:Fire("OnClick")
JobyCharDB.list[recipeId] = 1
local function isSecure(frame)
    return tostring(frame.template):match("SecureActionButtonTemplate") ~= nil
end
local repairButton = find(function(frame) return frame.text == L.REFRESH end, "repair")
repairButton:Fire("OnClick")
local reload = find(isSecure, "reload")
assert(reload.attributes.type == "macro" and reload.attributes.macrotext == "/reload")
local popup = reload.parent
assert(popup.parent == UIParent and popup:IsShown() and not JobyDB.repaired, "the repair asks first")
popup:Fire("OnEvent", "PLAYER_REGEN_DISABLED")
assert(not popup:IsShown(), "combat closes the dialog")
inCombat = true
repairButton:Fire("OnClick")
assert(not popup:IsShown(), "no repair in combat")
inCombat = false
repairButton:Fire("OnClick")
reload:Fire("PreClick")
assert(JobyDB.repaired and JobyCharDB.list[recipeId] == 1)
JobyDB.repaired, JobyCharDB.list[recipeId] = nil, nil
popup:Hide()

-- Accessibility: larger text, clearer greys and bigger map markers, applied at once.
menuButtons[L.OPTIONS]()
local function option(text)
    return find(function(frame) return frame.Text and frame.Text.text == text end, text)
end
local function check(text, checked)
    option(text):SetChecked(checked)
    option(text):Fire("OnClick")
end
check(L.OPTION_CONTRAST, true)
find(function(frame) return frame.text == L.OPTIONS_MAP end, "map options"):Fire("OnClick")
check(L.OPTION_PINS, true)
assert(JobyDB.contrast and JobyDB.bigPins and ns.Widgets.bigPins)
ns.Widgets.accessibility({ textScale = 1.3, contrast = true })
assert(_G[ns.Widgets.font("GameFontHighlight")].size == 12 * 1.3, "Joby's own fonts grow")
assert(_G.GameFontHighlight.size == nil, "the game's fonts are left alone")
ns.Widgets.accessibility(JobyDB)
find(function(frame) return frame.template == "UIPanelCloseButton" end, "close options"):Fire("OnClick")

-- With the largest text the whole window is laid out again: every tab, and both views.
JobyDB.textScale = 1.3
menuButtons[L.VIEW_EXPANDED]()
for index = 1, #window.Tabs do
    openTab(index)
end
assert(ns.Widgets.textScale() == 1.3 and window:GetWidth() >= 700 * 1.3 and window:GetHeight() >= 440 * 1.3,
    "the window grows with the text")
menuButtons[L.VIEW_COMPACT]()
assert(window:GetWidth() >= 280 * 1.3)
menuButtons[L.VIEW_EXPANDED]()
JobyDB.textScale = 1
openTab(1)

UIParent:SetSize(800, 600)
window:Fire("OnEvent", "DISPLAY_SIZE_CHANGED")
assert(window:GetWidth() <= 800 and window:GetHeight() <= 600, "a smaller screen shrinks the window")
UIParent:SetSize(1920, 1080)
window:Fire("OnEvent", "UI_SCALE_CHANGED")

-- Resetting puts every option back, keeps what the player collected, and needs a reload.
local spotsBefore, pricesBefore = JobyDB.spots, JobyDB.prices
JobyDB.opacity, JobyDB.locked, JobyDB.showSpots, JobyDB.language = 0.5, true, false, "en"
JobyCharDB.list[recipeId] = 2
menuButtons[L.OPTIONS]()
find(function(frame) return frame.text == L.OPTION_RESET end, "reset"):Fire("OnClick")
find(isSecure, "reset reload"):Fire("PreClick")
assert(JobyDB.opacity == 1 and not JobyDB.locked and JobyDB.showSpots and JobyDB.language == nil)
assert(JobyDB.spots == spotsBefore and JobyDB.prices == pricesBefore and JobyCharDB.list[recipeId] == 2)
find(isSecure, "reset reload").parent:Hide()
JobyCharDB.list[recipeId] = nil
find(function(frame) return frame.template == "UIPanelCloseButton" end, "close options"):Fire("OnClick")

-- Zones are marked with who they belong to.
local factions = ns.Data.get("factions")
assert(factions[1453] == "A" and factions[1454] == "H" and factions[1434] == "C")

-- A new text or language must be complete, and a profession in the data must have a name.
local function slots(text)
    local found = {}
    for slot in text:gmatch("%%[-+#0-9.]*[sdif]") do
        found[#found + 1] = slot
    end
    return table.concat(found, " ")
end
for code, texts in pairs(ns.Locales) do
    for key, text in pairs(ns.Locales.es) do
        assert(texts[key], code .. " lacks " .. key)
        assert(slots(texts[key]) == slots(text), code .. " changes the placeholders of " .. key)
    end
    for key in pairs(texts) do
        assert(ns.Locales.es[key], code .. " has a text nobody else has: " .. key)
    end
    for _, section in ipairs({ "recipes", "quests" }) do
        for _, entry in pairs(ns.Data.get(section)) do
            assert(not entry.s or texts["SKILL_" .. entry.s], code .. " lacks the name of skill " .. tostring(entry.s))
        end
    end
end

-- Another language asks for a reload and is saved by the same secure click.
assert(ns.language == (SMOKE_LOCALE and "en" or "es"), "the game's language is the default")
local current, other = L.LANGUAGE_ES, L.LANGUAGE_EN
if ns.language == "en" then
    current, other = other, current
end
-- In combat the interface cannot be reloaded, so the language waits for the next /reload.
local said
inCombat, print = true, function(text) said = text end
choose(current, other)
inCombat, print = false, realPrint
assert(said:find(L.LANGUAGE_PENDING, 1, true) and JobyDB.language ~= ns.language)
choose(other, current)
choose(current, other)
find(isSecure, "language reload"):Fire("PreClick")
assert(JobyDB.language == (SMOKE_LOCALE and "es" or "en"))

-- Opening the profession window teaches Joby which recipes are known.
known = { recipeId, 990000 }
loader:Fire("OnEvent", "TRADE_SKILL_LIST_UPDATE")
local learnt = JobyDB.discovered.recipes[990000]
assert(learnt and learnt.s == 197 and learnt.m == 990001 and learnt.c == 2, "a recipe added by a patch")
assert(learnt.re[1] == 990002 and learnt.re[2] == 3 and JobyCharDB.known[990000])
assert(catalog:recipe(990000) and ns.Data.get("items")[990002].n == "Objeto 990002")
assert(not JobyDB.discovered.recipes[recipeId], "shipped recipes are not learnt again")
assert(ns.Config.sanitizeDiscovered(JobyDB.discovered).recipes[990000].re[2] == 3, "survives a reload")
assert(JobyCharDB.known[recipeId] and JobyCharDB.read[197] and JobyCharDB.yields[recipeId] == 2)
assert(JobyCharDB.sources[recipeId] == "Vendedor: Ana · Precio: 5", "game text without markup")
loader:Fire("OnEvent", "BAG_UPDATE_DELAYED")
openView(L.VIEW_RECIPES)
choose(L.FILTER_MISSING, L.FILTER_KNOWN)
search(recipe.n)
row(recipe.n)

find(function(frame) return frame.scripts.OnMouseWheel end, "list"):Fire("OnMouseWheel", -1)

-- Long texts make their row taller, and rows stack without overlapping.
local list = ns.List.new(window)
list.frame:SetSize(200, 300)
list:set({ { text = "short" }, { text = "after" } })
-- The game reports heights with rounding errors: rows that fit must not bring a scroll bar.
list.frame:SetSize(200, 59.999)
list:draw()
assert(not list.bar:IsShown() and list.rows[2].shown, "a list that just fits has no scroll bar")
list.frame:SetSize(200, 300)
list:set({ { text = "short" }, { text = "long", sub = string.rep("x", 200) }, { text = "after" } })
assert(list.rows[1].height == 30 and list.rows[2].height > 60)
assert(list.rows[3].points[3] == -(list.rows[1].height + list.rows[2].height))
list.frame:SetSize(200, 40)
list:draw()
assert(list:maxOffset() == 2 and not list.rows[2].shown, "rows that do not fit are scrolled to")
list.bar:SetScrollPercentage(1)
assert(list.offset == 2 and list.rows[1].entry.text == "after", "the scroll bar moves the list")
list:set({ { text = "long", sub = string.rep("x", 300) } })
assert(list.bar:IsShown(), "an oversized single row can be scrolled")
list.bar:SetScrollPercentage(1)
assert(list.rows[1].points[3] > 0
    and list.rows[1].height - list.rows[1].points[3] <= list.frame:GetHeight(),
    "scrolling reaches the bottom of an oversized row")
list.frame:Fire("OnMouseWheel", 1)
assert(list.rows[1].points[3] < list.rows[1].height - list.frame:GetHeight(),
    "the mouse wheel also moves within an oversized row")
list:set({ { text = "long", sub = string.rep("x", 300) }, { text = "after" } })
for _ = 1, 100 do
    list.frame:Fire("OnMouseWheel", -1)
end
assert(list.rows[1].entry.text == "after", "the wheel reaches the row after an oversized one")
list.frame:Fire("OnMouseWheel", 1)
assert(list.rows[1].entry.text == "long" and list.rows[1].points[3] > 0,
    "scrolling back reaches the end of the oversized row")

-- Long chat messages are cut between letters, and the search ignores the case of accents.
ns.Game.writeChat(string.rep("a", 254) .. "é")
assert(chat == string.rep("a", 254))
local box = ns.Controls.search(window, 100, function() end)
box.text = "ópalo"
assert(box.matches("Ópalo negro") and not box.matches("Perla"))
box.text = "cuero de nucleo"
assert(box.matches("Cuero del Núcleo") and not box.matches("Cuero basto"))
-- Names carry the game's rarity colour: that of the product, or of the teaching item.
local made = ns.Catalog.new({ get = function()
    return { [1] = { n = "Blade", q = 4 }, [2] = { n = "Formula", q = 3 } }
end })
assert(ns.Format.recipeName(made, { n = "R", m = 1 }) == "|cffa335eeR|r")
assert(ns.Format.recipeName(made, { n = "E", i = { 2 } }) == "|cff0070ddE|r")
assert(ns.Format.recipeName(made, { n = "Plain" }) == "Plain")
assert(ns.Format.recipeInfo(made, { n = "R", m = 1, l = 0 }) == "|cffa335ee" .. ns.L.RARITY_4 .. "|r")
-- Materials without a place of their own say how they are got.
local lotus = catalog:itemSources(248822)
assert(lotus[1].kind == "note" and ns.Format.source(catalog, lotus[1]).text:find(ns.L.HOW_LOTUS, 1, true))
for _, source in ipairs(lotus) do assert(source.kind ~= "node") end
-- What only a closed raid gives, and what was never finished, is not listed.
for _, id in ipairs({ 17010, 18562, 19726, 23567, 239016 }) do assert(not catalog:item(id), id) end

-- Herb seeds come from herb nodes: listed under Herbalism, with their use explained first.
for id = 268415, 268418 do
    local seedSources, listed = catalog:itemSources(id), false
    for _, material in ipairs(catalog:materials(182)) do
        listed = listed or material == id
    end
    local note = id == 268418 and "SEED_SCARCE" or "SEED"
    assert(listed and seedSources[1].note == note and seedSources[2].kind == "node", id)
end
for id, boss in pairs({ [266138] = "c247207", [266141] = "c261809" }) do
    local found = catalog:itemSources(id)[1]
    assert(found.kind == "dungeon" and found.key == boss and found.chance < 1, id)
end

-- Open water fish belong to Fishing and lead to their zones, which have no single point.
local bass = 13756
local fished = false
for _, id in ipairs(catalog:materials(356)) do
    fished = fished or id == bass
end
assert(fished, "open water fish are listed under Fishing")
local water = ns.Format.source(catalog, catalog:itemSources(bass)[1])
assert(water.location.map and not water.location.x and water.text:find(catalog:mapName(water.location.map), 1, true))
-- Loot lines say that the enemy is not an ordinary one (6109 is Azuregos, a world boss).
assert(ns.Format.source(catalog, { kind = "drop", key = "c6109" }).sub:find(ns.L.ENEMY_RANK_3, 1, true))
assert(ns.Format.source(catalog, { kind = "drop", key = "c6109" }).portrait(CreateFrame("Frame")),
    "a hunted creature shows its face")
assert(not ns.Format.source(catalog, { kind = "vendor", key = "c6109" }).portrait)
assert(not ns.Format.source(catalog, { kind = "vendor", key = "c6109" }).sub:find(ns.L.ENEMY_RANK_3, 1, true))
openTab(4)
menuButtons[L.MATERIALS]()
-- The search only finds what the player's professions use: the bass needs Fishing.
search(catalog:item(bass).n)
assert(not pcall(row, catalog:item(bass).n), "another profession's material is not listed")
local professions, professionInfo = GetProfessions, GetProfessionInfo
function GetProfessions() return 1, nil, 3, 4, nil end
function GetProfessionInfo(index)
    if index == 4 then
        return "Pesca", 134400, 10, 75, 0, 0, 356, 0
    end
    return professionInfo(index)
end
loader:Fire("OnEvent", "SKILL_LINES_CHANGED")
runTimers()
find(function(frame) return frame.profession and frame.profession.skillLine == 356 end, "fishing"):Fire("OnClick")
search(catalog:item(bass).n)
row(catalog:item(bass).n):Fire("OnClick")
runTimers()
row(water.text):Fire("OnClick")
runTimers()
find(function(frame) return frame.text == L.BACK end, "back"):Fire("OnClick")
search("")
GetProfessions, GetProfessionInfo = professions, professionInfo
loader:Fire("OnEvent", "SKILL_LINES_CHANGED")
runTimers()

-- Gathering: a looted vein is noted, listed and drawn on the map unless turned off.
function GetNumLootItems() return 1 end
function GetLootSourceInfo() return "GameObject-0-1-0-1-1731-000001" end
function GetLootSlotLink() return "|cffffffff|Hitem:2770|h[Mena]|h|r" end
assert(loader.events.LOOT_READY)
loader:Fire("OnEvent", "LOOT_READY")
assert(JobyDB.spots[1453][1].o == 1731 and JobyDB.spots[1453][1].i == 2770)
find(function(frame) return frame.profession and frame.profession.skillLine == 186 end, "mining"):Fire("OnClick")
local vein = catalog:section("objects")[1731].n
local function pinned()
    return findFrame(function(frame) return visible(frame) and frame.title == vein end) ~= nil
end
choose(L.MATERIALS, L.MY_SPOTS)
assert(pinned(), "my spots are on the map")
row(vein):Fire("OnClick")
row(catalog:mapName(1453)):Fire("OnClick")
assert(pinned())
find(function(frame) return frame.text == L.BACK end, "back"):Fire("OnClick")
choose(L.MY_SPOTS, L.MATERIALS)
assert(pinned(), "they also show while browsing")
-- Elites and rares: the enemy leads to where it is and to the recipes it gives.
find(function(frame) return frame.profession and frame.profession.skillLine == 197 end, "tailoring"):Fire("OnClick")
local hunted = catalog:rares(197, {})[1]
assert(hunted, "some world enemy drops a tailoring recipe")
choose(L.MATERIALS, L.MAP_RARES)
-- Resting on a hunted creature shows it whole, in the list and on the map, and leaving hides it.
local function model()
    -- The off-screen models that learn faces hang from UIParent; the preview's does not.
    return findFrame(function(frame) return frame.modelShown and frame.parent ~= UIParent and visible(frame) end)
end
row(hunted.npc.n):Fire("OnEnter")
assert(model() and model().modelShown > 0, "a creature in the list shows its model")
row(hunted.npc.n):Fire("OnLeave")
assert(not model())
row(hunted.npc.n):Fire("OnClick")
local creaturePin = find(function(frame) return frame.creature and frame.creature.name == hunted.npc.n end,
    "creature pin")
creaturePin:Fire("OnEnter")
local shownModel = assert(model(), "a creature pin shows its model")
shownModel.parent.parent:Fire("OnUpdate")
assert(model(), "it stays while the pointer is on the pin")
creaturePin:Fire("OnLeave")
assert(not model())
-- Near the right edge of the screen it opens to the left, not over what is being looked at.
creaturePin.GetCenter = function() return 1900, 500 end
creaturePin:Fire("OnEnter")
assert(model().parent.parent.points[1] == "TOPRIGHT")
creaturePin:Fire("OnLeave")
creaturePin.GetCenter = nil
row(ns.Format.recipeName(catalog, hunted.recipes[1].recipe)):Fire("OnClick")
find(function(frame) return frame.text == L.BACK end, "back"):Fire("OnClick")
choose(L.MAP_RARES, L.MATERIALS)
find(function(frame) return frame.profession and frame.profession.skillLine == 186 end, "mining"):Fire("OnClick")
menuButtons[L.OPTIONS]()
find(function(frame) return frame.text == L.OPTIONS_MAP end, "map options"):Fire("OnClick")
check(L.OPTION_SPOTS, false)
assert(not JobyDB.showSpots and not pinned(), "and can be hidden")
check(L.OPTION_SPOTS, true)
find(function(frame) return frame.template == "UIPanelCloseButton" end, "close options"):Fire("OnClick")
find(function(frame) return frame.profession and frame.profession.skillLine == 197 end, "tailoring"):Fire("OnClick")

-- Every dungeon opens with its bosses and loot, and its items lead to the map.
openTab(5)
local function press(text)
    find(function(frame) return frame.text == text end, text):Fire("OnClick")
    runTimers()
end
-- The page keeps the dungeon it was left on.
pcall(press, L.BACK)
for _, found in ipairs(catalog:dungeons()) do
    search(found.dungeon.n)
    local tip = rawget(L, "DUNGEON_TIP_" .. found.id)
    assert(tip and row(found.dungeon.n).entry.note == tip, "advice under " .. found.dungeon.n)
    row(found.dungeon.n):Fire("OnClick")
    runTimers()
    row(L.ALL_BOSSES)
    press(L.MAP_BUTTON)
    press(L.LOOT_BUTTON)
    press(">")
    press("<")
    press(L.BACK)
end
local deadmines = ns.Data.get("dungeons")[36].n
assert(deadmines == (SMOKE_LOCALE and "Deadmines" or "Minas de la Muerte"), deadmines)
search(deadmines)
row(deadmines).button:Fire("OnClick")
find(function(frame) return frame.title end, "entrance pin")
-- The list only draws what fits, so the whole of it is read as it is set.
local setList, headers = ns.List.set, {}
ns.List.set = function(self, entries, ...)
    for _, entry in ipairs(entries) do
        if entry.header then
            headers[entry.text] = true
        end
    end
    return setList(self, entries, ...)
end
press(L.LOOT_BUTTON)
ns.List.set = setList
assert(headers[L.TRASH], "all the loot includes the other enemies'")
choose(L.FILTER_MINE, L.FILTER_RECIPES)
local loot = find(function(frame) return frame.entry and frame.entry.share end, "dungeon item")
chat = nil
loot.share:Fire("OnClick")
menuButtons[L.SHARE_RECIPE]()
assert(chat and #chat <= 255)
choose(L.FILTER_RECIPES, L.FILTER_TO_LEARN)
choose(L.FILTER_TO_LEARN, L.FILTER_MINE)
local boss = find(function(frame)
    return frame.entry and frame.entry.portrait and frame.entry.onClick
end, "boss")
boss:Fire("OnClick")
assert(portraits > 0, "bosses show their faces")
find(function(frame) return frame.entry and frame.entry.share end, "dungeon item"):Fire("OnClick")
assert(JobyDB.tab == "map", "a dungeon item opens the map")
runTimers()
local way = find(function(frame) return frame.entry and frame.entry.spots end, "way into the dungeon").entry
assert(way.location.x and way.location.y, "the entrance has coordinates")
find(function(frame) return frame.title end, "entrance pin")
-- Everything that says it is inside a dungeon has a way in.
for _, section in ipairs({ "npcs", "objects" }) do
    for _, entity in pairs(ns.Data.get(section)) do
        assert(not entity.dg or catalog:dungeonNamed(entity.dg), entity.dg)
    end
end
openTab(5)
assert(not findFrame(function(frame) return visible(frame) and frame.text == L.BACK end), "the tab starts on the list")
-- The profession icons narrow a dungeon down to one profession, or show all of them again.
search(deadmines)
row(deadmines):Fire("OnClick")
local function professionsListed()
    local seen, original = {}, ns.List.set
    ns.List.set = function(self, entries, ...)
        for _, entry in ipairs(entries) do
            for _, skill in ipairs({ 197, 186 }) do
                if entry.sub and entry.sub:find(L["SKILL_" .. skill], 1, true) then
                    seen[skill] = true
                end
            end
        end
        return original(self, entries, ...)
    end
    window:Fire("OnEvent", "UI_SCALE_CHANGED")
    ns.List.set = original
    return seen
end
assert(professionsListed()[197], "every profession counts to begin with")
find(function(frame) return frame.profession and frame.profession.skillLine == 186 end, "mining"):Fire("OnClick")
assert(not professionsListed()[197], "only the chosen profession is listed")
find(function(frame) return frame.icon and frame.icon.texture == "Interface\\Icons\\INV_Misc_Book_09" end,
    "all professions"):Fire("OnClick")
assert(professionsListed()[197])
press(L.BACK)
search("")
choose(L.FILTER_ANY_KIND, L.FILTER_RAIDS)
choose(L.FILTER_ANY_LEVEL, L.LEVEL_BAND:format(55, 60))
row(ns.Data.get("dungeons")[249].n)
window.CloseButton:Fire("OnClick")
assert(not window:IsShown() and icon:IsShown() and loader.events.SKILL_LINES_CHANGED, "X keeps the button")
assert(not window:IsShown())

-- All the shipped data goes through the same code the pages use: no recipe, material, quest or
-- dungeon may raise an error or show a line without a text.
local function readable(list, what)
    for _, source in ipairs(list) do
        local line = ns.Format.source(catalog, source)
        assert(type(line.text) == "string" and line.text ~= "", what .. " " .. source.kind)
    end
end
local skills = {}
for id, shipped in pairs(ns.Data.get("recipes")) do
    skills[shipped.s] = true
    assert(ns.Format.recipeName(catalog, shipped) ~= "", "recipe " .. id)
    readable(catalog:recipeSources(id), "recipe " .. id)
    for index = 1, #(shipped.re or {}), 2 do
        assert(catalog:item(shipped.re[index]), "recipe " .. id .. " uses a missing item " .. shipped.re[index])
    end
end
for id in pairs(ns.Data.get("items")) do
    readable(catalog:itemSources(id), "item " .. id)
    catalog:disenchant(id)
end
for id, quest in pairs(ns.Data.get("quests")) do
    assert(quest.n and quest.n ~= "", "quest " .. id)
    readable({ { kind = "quest", quest = id } }, "quest " .. id)
end

-- Every profession in turn, every tab and view of it, pressing everything that shows.
local function onScreen()
    local found = {}
    for _, frame in ipairs(frames) do
        if frame.entry and visible(frame) then
            found[#found + 1] = frame
        end
    end
    return found
end
local rowsPressed = 0
local function pressAll(reopen)
    reopen()
    local total = math.min(#onScreen(), 12)
    rowsPressed = rowsPressed + total
    for index = 1, total do
        reopen()
        local target = onScreen()[index]
        if target then
            target:Fire("OnEnter")
            target:Fire("OnClick")
            runTimers()
            if target.share and target.entry and target.entry.share then
                target.share:Fire("OnClick")
            end
            if target.button and target.entry and target.entry.button then
                target.button:Fire("OnClick")
            end
        end
    end
end
local skillList = {}
for skill in pairs(skills) do
    skillList[#skillList + 1] = skill
end
for _, skill in ipairs({ 182, 393, 356 }) do
    if not skills[skill] then
        skillList[#skillList + 1] = skill
    end
end
table.sort(skillList)
local pressed = 0
for _, skill in ipairs(skillList) do
    function GetProfessions() return 1, nil, nil, nil, nil end
    function GetProfessionInfo()
        return "Oficio", 134400, 75, 75, 0, 0, skill, 0
    end
    window:Show()
    icon:Fire("OnClick", "LeftButton")
    if not window:IsShown() then
        icon:Fire("OnClick", "LeftButton")
    end
    loader:Fire("OnEvent", "SKILL_LINES_CHANGED")
    runTimers()
    openTab(1)
    for _, frame in ipairs(frames) do
        if frame.run and visible(frame) then
            local run = frame.run
            openTab(1)
            run()
            runTimers()
            pressed = pressed + 1
        end
    end
    for _, label in ipairs({ L.VIEW_LEARN, L.VIEW_GUIDE, L.VIEW_RECIPES }) do
        pressAll(function() openView(label) end)
    end
    for _, tab in ipairs({ 2, 4, 5, 6, 7 }) do
        pressAll(function() openTab(tab) end)
    end
    window:Fire("OnEvent", "GLOBAL_MOUSE_UP", "RightButton")
end
assert(pressed >= #skillList, "the home page offers something to do for the professions")
assert(rowsPressed >= #skillList * 10, "the walk found rows to press: " .. rowsPressed)
for index = 1, #window.Tabs do
    openTab(index)
    window:Fire("OnEvent", "GLOBAL_MOUSE_UP", "RightButton")
end

-- The auction house closing, or staying silent, ends a price update without prices.
local results = {}
local function scan()
    ns.Game.scanAuctions(function() return true end, function() end, function(prices, failure)
        results[#results + 1] = failure or (prices and "ok")
    end)
end
scan()
local listener = findFrame(function(frame) return frame.events.REPLICATE_ITEM_LIST_UPDATE end)
listener:Fire("OnEvent", "AUCTION_HOUSE_CLOSED")
assert(results[#results] == "closed" and not listener.events.AUCTION_HOUSE_CLOSED)
scan()
runTimers()
assert(results[#results] == "throttled", "a silent server is not waited for for ever")
local rows = auctionRows
auctionRows = {}
scan()
listener:Fire("OnEvent", "REPLICATE_ITEM_LIST_UPDATE")
runTimers()
assert(results[#results] == "throttled", "an empty answer must not replace the saved prices")
auctionRows = rows
scan()
ns.Game.cancelScan()
local count = #results
listener:Fire("OnEvent", "REPLICATE_ITEM_LIST_UPDATE")
runTimers()
assert(#results == count, "a cancelled scan reports nothing")

-- The game missing a function must not break the adapter.
local spells = C_Spell
C_Spell = nil
assert(ns.Game.spellLink(1) == nil)
C_Spell = spells

-- The window is dragged by hand unless locked, and closing it mid-drag lets go of it.
window:Show()
icon:Fire("OnClick", "LeftButton")
if not window:IsShown() then
    icon:Fire("OnClick", "LeftButton")
end
JobyDB.locked = true
window.busy = nil
window:Fire("OnDragStart")
assert(not window.busy, "a locked window stays put")
JobyDB.locked = false
window:Fire("OnDragStart")
assert(window.busy)
window:Fire("OnDragStop")
assert(not window.busy)
window:Fire("OnDragStart")
window:Hide()
window:Fire("OnHide")
assert(not window.busy)

-- After a repair the player is told whether every data file loaded.
local function loadAfterRepair()
    local said = {}
    print = function(text) said[#said + 1] = text end
    JobyDB.repaired = true
    loader:Fire("OnEvent", "ADDON_LOADED", "Joby")
    loader:Fire("OnEvent", "PLAYER_LOGIN")
    runTimers()
    print = realPrint
    return table.concat(said, " ")
end
assert(loadAfterRepair():find(L.REPAIR_DONE, 1, true))
local get = ns.Data.get
ns.Data.get = function(section)
    return section == "dungeons" and {} or get(section)
end
assert(loadAfterRepair():find(ns.L.REPAIR_BROKEN, 1, true))
ns.Data.get = get
