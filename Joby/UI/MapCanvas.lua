local _, ns = ...

local Widgets = ns.Widgets

-- Draws a world map with the game's own art, plus pins and the player position.
local MapCanvas = {}
MapCanvas.__index = MapCanvas
ns.MapCanvas = MapCanvas

local PIN_SIZE, BIG_PIN_SIZE = 16, 26
local FACE_SCALE = 1.4
-- Quest givers are few and easy to miss: larger, with a pulsing gold halo.
local QUEST_SCALE, HALO_SCALE = 1.6, 2.2
-- Who a zone belongs to, drawn with the game's PvP emblems.
local EMBLEMS = {
    A = { texture = "Interface\\TargetingFrame\\UI-PVP-Alliance", color = { 0.45, 0.75, 1 } },
    H = { texture = "Interface\\TargetingFrame\\UI-PVP-Horde", color = { 1, 0.35, 0.3 } },
    C = { texture = "Interface\\TargetingFrame\\UI-PVP-FFA", color = { 1, 0.82, 0 } },
}

local function pool(create)
    local items, used = {}, 0
    return {
        reset = function()
            for index = 1, used do
                items[index]:Hide()
            end
            used = 0
        end,
        next = function()
            used = used + 1
            items[used] = items[used] or create()
            items[used]:Show()
            return items[used]
        end,
    }
end

function MapCanvas.new(parent)
    local self = setmetatable({ pins = {} }, MapCanvas)
    self.frame = CreateFrame("Frame", nil, parent)
    Widgets.inset(parent, self.frame)

    self.sheet = CreateFrame("Frame", nil, self.frame)
    self.sheet:SetPoint("CENTER")
    self.sheet:SetClipsChildren(true)

    self.tiles = pool(function()
        return self.sheet:CreateTexture(nil, "BACKGROUND")
    end)
    self.overlays = pool(function()
        return self.sheet:CreateTexture(nil, "ARTWORK")
    end)
    self.markers = pool(function()
        local pin = CreateFrame("Button", nil, self.sheet)
        pin:SetSize(PIN_SIZE, PIN_SIZE)
        pin:SetFrameLevel(self.sheet:GetFrameLevel() + 2)
        pin.icon = pin:CreateTexture(nil, "OVERLAY")
        pin.icon:SetAllPoints()
        -- A coloured edge, like the quality border of an item.
        pin.edge = pin:CreateTexture(nil, "ARTWORK")
        pin.edge:SetPoint("TOPLEFT", -3, 3)
        pin.edge:SetPoint("BOTTOMRIGHT", 3, -3)
        pin.halo = pin:CreateTexture(nil, "BACKGROUND")
        pin.halo:SetPoint("CENTER")
        pin.halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        pin.halo:SetBlendMode("ADD")
        pin.halo:SetVertexColor(1, 0.82, 0)
        pin.pulse = pin.halo:CreateAnimationGroup()
        pin.pulse:SetLooping("BOUNCE")
        local fade = pin.pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.35)
        fade:SetDuration(0.8)
        pin:SetScript("OnEnter", function(self)
            if self.creature then
                ns.Preview.show(self, function()
                    return self.creature
                end, { self.detail })
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.title, 1, 0.82, 0)
            GameTooltip:AddLine(self.detail, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
            ns.Preview.hide(self)
        end)
        return pin
    end)

    self.player = self.sheet:CreateTexture(nil, "OVERLAY", nil, 7)
    self.player:SetSize(28, 28)
    self.player:SetTexture("Interface\\Minimap\\MinimapArrow")

    -- Zone name and coordinates over the map, lettered like the game's zone banners.
    local banner = CreateFrame("Frame", nil, self.sheet)
    banner:SetFrameLevel(self.sheet:GetFrameLevel() + 4)
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("TOPRIGHT")
    banner:SetHeight(48)
    local shade = banner:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.55)
    self.banner = banner
    local function line(font, anchor, relativePoint, y)
        local label = Widgets.text(banner, font)
        label:SetPoint("TOPLEFT", anchor, relativePoint, 0, y)
        label:SetPoint("TOPRIGHT", anchor, relativePoint == "TOPLEFT" and "TOPRIGHT" or "BOTTOMRIGHT", 0, y)
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(2, -2)
        -- The banner has a fixed height: a second line would spill over the map.
        label:SetWordWrap(false)
        return label
    end
    self.title = line("GameFontNormalHuge", banner, "TOPLEFT", -6)
    self.subtitle = line("GameFontHighlight", self.title, "BOTTOMLEFT", -2)
    self.subtitle:SetTextColor(0.1, 1, 0.1)
    self.territory = line("GameFontHighlight", self.subtitle, "BOTTOMLEFT", -2)
    self.emblem = banner:CreateTexture(nil, "ARTWORK")
    self.emblem:SetSize(40, 40)
    self.emblem:SetPoint("TOPLEFT", 6, -6)
    -- The PvP emblems sit in the top left corner of their files.
    self.emblem:SetTexCoord(0, 0.65, 0, 0.65)

    self.frame:SetScript("OnSizeChanged", function()
        self:draw()
    end)
    return self
end

-- Cursor position over the map in percentages, or nil when outside.
function MapCanvas:cursor()
    local left, top = self.sheet:GetLeft(), self.sheet:GetTop()
    if not left or not top or not self.sheet:IsMouseOver() then
        return nil
    end
    local x, y = GetCursorPosition()
    local scale = self.sheet:GetEffectiveScale()
    local width, height = self.sheet:GetWidth(), self.sheet:GetHeight()
    return (x / scale - left) / width * 100, (top - y / scale) / height * 100
end

function MapCanvas:playerPosition()
    if self.map then
        return ns.Game.playerPosition(self.map)
    end
end

function MapCanvas:movePlayer()
    local x, y = self:playerPosition()
    self.player:SetShown(x ~= nil)
    if x then
        self.player:ClearAllPoints()
        self.player:SetPoint("CENTER", self.sheet, "TOPLEFT",
            x / 100 * self.sheet:GetWidth(), -y / 100 * self.sheet:GetHeight())
        local facing = ns.Game.playerFacing()
        if facing then
            self.player:SetRotation(facing)
        end
    end
end

function MapCanvas:drawArt(scale, layer)
    local textures = ns.Game.mapTiles(self.map)
    local columns = math.ceil(layer.layerWidth / layer.tileWidth)
    for index, texture in ipairs(textures) do
        local column = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        local tile = self.tiles.next()
        tile:SetTexture(texture)
        tile:SetSize(layer.tileWidth * scale, layer.tileHeight * scale)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", column * layer.tileWidth * scale, -row * layer.tileHeight * scale)
    end
end

-- Explored areas are drawn over the parchment, as the game's own map does.
function MapCanvas:drawExplored(scale, layer)
    local explored = ns.Game.exploredTiles(self.map)
    local tileWidth, tileHeight = layer.tileWidth, layer.tileHeight
    local function fileSize(pixels)
        local size = 16
        while size < pixels do
            size = size * 2
        end
        return size
    end
    for _, info in ipairs(explored) do
        local columns = math.ceil(info.textureWidth / tileWidth)
        local rows = math.ceil(info.textureHeight / tileHeight)
        for row = 1, rows do
            local height, fileHeight = tileHeight, tileHeight
            if row == rows and info.textureHeight % tileHeight > 0 then
                height = info.textureHeight % tileHeight
                fileHeight = fileSize(height)
            end
            for column = 1, columns do
                local width, fileWidth = tileWidth, tileWidth
                if column == columns and info.textureWidth % tileWidth > 0 then
                    width = info.textureWidth % tileWidth
                    fileWidth = fileSize(width)
                end
                local texture = self.overlays.next()
                texture:SetTexture(info.fileDataIDs[(row - 1) * columns + column])
                texture:SetSize(width * scale, height * scale)
                texture:SetTexCoord(0, width / fileWidth, 0, height / fileHeight)
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT", (info.offsetX + tileWidth * (column - 1)) * scale,
                    -(info.offsetY + tileHeight * (row - 1)) * scale)
            end
        end
    end
end

function MapCanvas:draw()
    self.tiles.reset()
    self.overlays.reset()
    self.markers.reset()
    local layer = self.map and ns.Game.mapLayer(self.map)
    local width, height = self.frame:GetWidth(), self.frame:GetHeight()
    if not layer or not width or width <= 0 or height <= 0 then
        self.player:Hide()
        return
    end
    local scale = math.min(width / layer.layerWidth, height / layer.layerHeight)
    self.sheet:SetSize(layer.layerWidth * scale, layer.layerHeight * scale)
    self:drawArt(scale, layer)
    self:drawExplored(scale, layer)
    for _, data in ipairs(self.pins) do
        local pin = self.markers.next()
        local size = (Widgets.bigPins and BIG_PIN_SIZE or PIN_SIZE) * (data.quest and QUEST_SCALE or 1)
        -- A face needs more room than an icon to be told apart.
        if data.portrait and data.portrait(pin.icon) then
            size = size * FACE_SCALE
        else
            pin.icon:SetTexture(data.icon)
        end
        pin:SetSize(size, size)
        pin:SetFrameLevel(self.sheet:GetFrameLevel() + (data.quest and 3 or 2))
        pin.halo:SetSize(size * HALO_SCALE, size * HALO_SCALE)
        pin.halo:SetShown(data.quest == true)
        if data.quest then
            pin.pulse:Play()
        end
        pin.title, pin.detail, pin.creature = data.title, data.detail, data.creature
        pin.edge:SetShown(data.color ~= nil)
        if data.color then
            pin.edge:SetColorTexture(unpack(data.color))
        end
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", self.sheet, "TOPLEFT",
            data.x / 100 * layer.layerWidth * scale, -data.y / 100 * layer.layerHeight * scale)
    end
    local arrow = Widgets.bigPins and 40 or 28
    self.player:SetSize(arrow, arrow)
    self:movePlayer()
end

function MapCanvas:show(uiMap, pins, caption)
    self.map, self.pins = uiMap, pins
    self.title:SetText(caption and caption.title or "")
    self.subtitle:SetText(caption and caption.sub or "")
    local side = uiMap and ns.Data.get("factions")[uiMap]
    local emblem = side and EMBLEMS[side]
    self.emblem:SetShown(emblem ~= nil)
    self.territory:SetText(emblem and ns.L["FACTION_" .. side] or "")
    if emblem then
        self.emblem:SetTexture(emblem.texture)
        self.territory:SetTextColor(unpack(emblem.color))
    end
    self.banner:SetHeight((emblem and 66 or 48) * Widgets.textScale())
    self.banner:SetShown(caption ~= nil and caption.title ~= nil or emblem ~= nil)
    self:draw()
end
