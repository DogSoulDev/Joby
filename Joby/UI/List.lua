local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

-- Virtual list: only the visible rows exist, whatever the number of entries.
-- Entry fields: text, sub, right, icon, header, selected, onClick, tooltip (lines), share,
-- portrait (draws a face, false when it cannot; face is its size),
-- highlight, highlightSelected, button ({ text, onClick, width, tip }), item (id whose game tooltip is shown),
-- title (large gold name and brighter second line), note (third line, parchment coloured),
-- iconSize, accent (edge colour), badge ({ text, color }), bar (0 to 1, drawn in barColor),
-- creature ({ c, m, name }, shown in 3D instead of a tooltip),
-- shareTip (what the share icon does, when it is not sharing), tint (card colour behind the row).
local List = {}
List.__index = List
ns.List = List

local ROW_HEIGHT = 30 -- minimum; rows grow so that no text is ever cut off
local SCROLL_SPACE = 16
local PADDING, LINE_GAP = 8, 2
local SHARE_ICON = "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up"
local BUTTON_WIDTH = 56

local FULL = { 0, 1, 0, 1 }
local PARCHMENT = { 0.9, 0.8, 0.6 }

local function textFont(entry)
    if entry.title then
        return "GameFontNormalLarge"
    end
    return entry.header and "GameFontNormal" or "GameFontHighlight"
end

local function subFont(entry)
    return entry.title and "GameFontHighlightSmall" or "GameFontDisableSmall"
end

-- Pictures are 16:9 and follow the width of the list.
local function iconSize(entry, listWidth)
    if entry.picture then
        local width = math.max(64, math.min(144, math.floor((listWidth or 0) * 0.16)))
        return width, math.floor(width * 9 / 16 + 0.5)
    elseif entry.portrait then
        local side = entry.face or 36
        return side, side
    elseif entry.icon then
        local side = entry.iconSize or 20
        return side, side
    end
    return 0, 0
end

-- A card's icon and lettering step aside for its coloured edge.
local function edge(entry)
    return entry.accent and 5 or 0
end

local function leftSpace(entry, listWidth)
    local width = iconSize(entry, listWidth)
    return (width > 0 and width + 8 or 4) + edge(entry)
end

local function buttonWidth(frame, button)
    return (button.width or BUTTON_WIDTH) * Widgets.scaleFor(frame)
end

local function rightSpace(frame, entry)
    return (entry.share and 28 or 4) + (entry.button and buttonWidth(frame, entry.button) + 4 or 0)
end

local function createRow(list)
    local row = CreateFrame("Button", nil, list.frame)
    row:SetHeight(ROW_HEIGHT)
    if not list.still then
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    end

    row.selection = row:CreateTexture(nil, "BACKGROUND")
    row.selection:SetAllPoints()
    row.selection:SetColorTexture(1, 0.82, 0, 0.16)

    row.divider = row:CreateTexture(nil, "ARTWORK")
    row.divider:SetAtlas("Options_HorizontalDivider")
    row.divider:SetHeight(2)
    row.divider:SetPoint("BOTTOMLEFT")
    row.divider:SetPoint("BOTTOMRIGHT")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 2, 0)

    -- A card's coloured edge, status tag and remaining time.
    row.accent = row:CreateTexture(nil, "BORDER")
    row.accent:SetPoint("TOPLEFT", 0, -1)
    row.accent:SetPoint("BOTTOMLEFT", 0, 1)
    row.accent:SetWidth(3)
    row.badgeBack = row:CreateTexture(nil, "BORDER")
    row.badge = Widgets.text(row, "GameFontHighlightSmall")
    row.track = row:CreateTexture(nil, "BORDER")
    row.track:SetColorTexture(1, 1, 1, 0.12)
    row.track:SetHeight(3)
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetHeight(3)

    row.share = CreateFrame("Button", nil, row)
    row.share:SetSize(22, 22)
    row.share:SetPoint("RIGHT", -2, 0)
    row.share:SetNormalTexture(SHARE_ICON)
    row.share:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    Widgets.tooltip(row.share, function()
        return row.entry and row.entry.shareTip or L.SHARE
    end)

    row.button = Widgets.button(row, "", BUTTON_WIDTH, nil)
    row.button:SetPoint("RIGHT", -4, 0)
    row.button:HookScript("OnEnter", function(self)
        local button = row.entry and row.entry.button
        if button and button.tip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(button.tip, 1, 0.82, 0)
            GameTooltip:Show()
        end
    end)
    row.button:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    row.right = Widgets.text(row, "GameFontHighlightSmall")
    row.text = Widgets.text(row, "GameFontHighlight")
    row.sub = Widgets.text(row, "GameFontDisableSmall")
    row.note = Widgets.text(row, "GameFontHighlightSmall")
    row.note:SetTextColor(unpack(PARCHMENT))
    for _, label in ipairs({ row.text, row.sub, row.note }) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
    end
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(true)

    row:SetScript("OnEnter", function(self)
        local entry = self.entry
        if entry and entry.creature then
            -- A creature shows itself, with what the tooltip says under its name.
            local lines = {}
            for index = 2, entry.tooltip and #entry.tooltip or 0 do
                lines[#lines + 1] = entry.tooltip[index]
            end
            ns.Preview.show(self, function()
                return self.entry and self.entry.creature
            end, entry.tooltip and lines or { entry.sub })
        elseif entry and (entry.tooltip or entry.item) then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            -- An item shows the game's own tooltip, with our lines below it.
            if entry.item then
                GameTooltip:SetItemByID(entry.item)
            end
            for index, line in ipairs(entry.tooltip or {}) do
                if index == 1 and not entry.item then
                    GameTooltip:SetText(line, 1, 0.82, 0)
                else
                    GameTooltip:AddLine(line, 1, 1, 1, true)
                end
            end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        ns.Preview.hide(self)
    end)
    row:SetScript("OnClick", function(self)
        local entry = self.entry
        if entry and entry.share and ns.Game.shiftDown() then
            entry.share(self)
        elseif entry and entry.onClick then
            ns.Game.playSound("IG_MAINMENU_OPTION_CHECKBOX_ON")
            entry.onClick()
        end
    end)
    return row
end

local function fill(row, entry, width, listWidth, rightWidth)
    row.entry = entry
    local iconWidth, iconHeight = iconSize(entry, listWidth)
    row.icon:SetShown(iconWidth > 0)
    if iconWidth > 0 then
        row.icon:SetSize(iconWidth, iconHeight)
        row.icon:SetPoint("LEFT", 2 + edge(entry), 0)
        row.icon:SetTexCoord(unpack(entry.crop or FULL))
        if not (entry.portrait and entry.portrait(row.icon)) then
            row.icon:SetTexture(entry.picture or entry.icon)
        end
    end
    row.selection:SetShown(entry.selected == true or entry.highlight == true or entry.tint ~= nil)
    if entry.tint then
        row.selection:SetColorTexture(unpack(entry.tint))
    elseif entry.selected and entry.highlight and entry.highlightSelected then
        row.selection:SetColorTexture(0.1, 1, 0.1, 0.22)
    elseif entry.selected then
        row.selection:SetColorTexture(1, 0.82, 0, 0.16)
    else
        row.selection:SetColorTexture(0.1, 1, 0.1, 0.1)
    end
    row.divider:SetShown(entry.header == true or entry.title == true)
    row.share:SetShown(entry.share ~= nil)
    row.share:SetScript("OnClick", function(self)
        entry.share(self)
    end)
    row.button:SetShown(entry.button ~= nil)
    if entry.button then
        row.button:SetText(entry.button.text)
        row.button:SetWidth(buttonWidth(row, entry.button))
        row.button:SetPoint("RIGHT", entry.share and -28 or -4, 0)
        row.button:SetScript("OnClick", entry.button.onClick)
    end

    local left = leftSpace(entry, listWidth)
    row.right:ClearAllPoints()
    row.right:SetPoint("RIGHT", -rightSpace(row, entry), 0)
    row.right:SetWidth(rightWidth)
    row.right:SetText(entry.right or "")

    local hasSub = entry.sub ~= nil and entry.sub ~= ""
    local twoLines = hasSub or entry.note ~= nil or entry.badge ~= nil
    row.text:ClearAllPoints()
    row.text:SetPoint(twoLines and "TOPLEFT" or "LEFT", left, twoLines and -PADDING / 2 or 0)
    row.text:SetWidth(width)
    row.text:SetFontObject(Widgets.fontFor(row, textFont(entry)))
    row.text:SetText(entry.text)
    row.sub:ClearAllPoints()
    row.sub:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -LINE_GAP)
    row.sub:SetWidth(width)
    row.sub:SetFontObject(Widgets.fontFor(row, subFont(entry)))
    row.sub:SetText(entry.sub or "")
    row.sub:SetShown(hasSub)
    row.note:ClearAllPoints()
    row.note:SetPoint("TOPLEFT", hasSub and row.sub or row.text, "BOTTOMLEFT", 0, -LINE_GAP)
    row.note:SetWidth(width)
    row.note:SetText(entry.note or "")
    row.note:SetShown(entry.note ~= nil)
    row.accent:SetShown(entry.accent ~= nil)
    if entry.accent then
        row.accent:SetColorTexture(unpack(entry.accent))
    end
    row.badge:SetShown(entry.badge ~= nil)
    row.badgeBack:SetShown(entry.badge ~= nil)
    if entry.badge then
        row.badge:ClearAllPoints()
        row.badge:SetPoint("TOPLEFT", entry.note and row.note or hasSub and row.sub or row.text,
            "BOTTOMLEFT", 5, -LINE_GAP - 2)
        row.badge:SetText(entry.badge.text)
        row.badgeBack:ClearAllPoints()
        row.badgeBack:SetPoint("TOPLEFT", row.badge, "TOPLEFT", -5, 2)
        row.badgeBack:SetPoint("BOTTOMRIGHT", row.badge, "BOTTOMRIGHT", 5, -2)
        local color = entry.badge.color
        row.badgeBack:SetColorTexture(color[1], color[2], color[3], 0.45)
    end
    row.track:SetShown(entry.bar ~= nil)
    row.bar:SetShown(entry.bar ~= nil)
    if entry.bar then
        local room = math.max(1, (listWidth or 0) - SCROLL_SPACE - left - 8)
        row.track:ClearAllPoints()
        row.track:SetPoint("BOTTOMLEFT", left, 3)
        row.track:SetWidth(room)
        row.bar:ClearAllPoints()
        row.bar:SetPoint("BOTTOMLEFT", left, 3)
        row.bar:SetWidth(math.max(1, room * entry.bar))
        row.bar:SetColorTexture(unpack(entry.barColor))
    end
    -- Rows are reused, so dimming is always set both ways.
    row.icon:SetDesaturated(entry.dim == true)
    local boost = Widgets.highContrast() and 0.25 or 0
    row.icon:SetAlpha(entry.dim and 0.5 + boost or 1)
    row.text:SetAlpha(entry.dim and 0.55 + boost or 1)
    row.sub:SetAlpha(entry.dim and 0.7 + boost or 1)
    row:Show()
end

function List.new(parent)
    local self = setmetatable({ rows = {}, entries = {}, offset = 0 }, List)
    self.frame = CreateFrame("Frame", nil, parent)
    self.inset = Widgets.inset(parent, self.frame)
    self.frame:SetClipsChildren(true)
    self.measure = Widgets.text(self.frame, "GameFontHighlight")
    self.measure:Hide()

    self.empty = Widgets.text(self.frame, "GameFontDisable")
    self.empty:SetPoint("TOPLEFT", 8, -10)
    self.empty:SetPoint("TOPRIGHT", -20, -10)
    self.empty:SetJustifyH("LEFT")

    self.bar = CreateFrame("EventFrame", nil, self.frame, "MinimalScrollBar")
    -- Inset enough for the arrows, wider than the bar, not to be clipped.
    self.bar:SetPoint("TOPRIGHT", -6, -2)
    self.bar:SetPoint("BOTTOMRIGHT", -6, 2)
    self.bar:RegisterCallback("OnScroll", function(_, percentage)
        local offset = self:clamp(percentage * self:maxOffset())
        if not self.drawing and offset ~= self.offset then
            self.offset = offset
            self:draw()
        end
    end, self)

    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        self:scroll(delta)
        self:draw()
    end)
    self.frame:SetScript("OnSizeChanged", function()
        self:draw()
    end)
    return self
end

-- Size of a text: its height when wrapped to a width, otherwise its width on one line.
function List:textSize(font, text, width)
    self.measure:SetFontObject(Widgets.fontFor(self.frame, font))
    self.measure:SetWidth(width or 0)
    self.measure:SetText(text)
    if width then
        return self.measure:GetStringHeight()
    end
    return self.measure:GetStringWidth()
end

-- The right column wraps rather than squeezing the name out of the row.
function List:rightWidth(entry)
    if not entry.right or entry.right == "" then
        return 0
    end
    local width = math.ceil(self:textSize("GameFontHighlightSmall", entry.right)) + 1
    -- Half at most: a price with its arrow must stay on one line in the small window.
    return math.min(width, math.max(60, math.floor((self.frame:GetWidth() or 0) * 0.5)))
end

function List:textWidth(entry)
    local right = self:rightWidth(entry)
    local used = SCROLL_SPACE + leftSpace(entry, self.frame:GetWidth()) + rightSpace(self.frame, entry)
        + right + 4
    return math.max(40, (self.frame:GetWidth() or 0) - used)
end

function List:rowHeight(entry)
    local width = self:textWidth(entry)
    local height = self:textSize(textFont(entry), entry.text, width)
    if entry.sub and entry.sub ~= "" then
        height = height + LINE_GAP + self:textSize(subFont(entry), entry.sub, width)
    end
    if entry.note then
        height = height + LINE_GAP + self:textSize("GameFontHighlightSmall", entry.note, width)
    end
    if entry.badge then
        height = height + LINE_GAP + 4 + self:textSize("GameFontHighlightSmall", entry.badge.text, width)
    end
    if entry.bar then
        height = height + 8
    end
    local right = self:rightWidth(entry)
    if right > 0 then
        height = math.max(height, self:textSize("GameFontHighlightSmall", entry.right, right))
    end
    local _, iconHeight = iconSize(entry, self.frame:GetWidth())
    return math.max(ROW_HEIGHT, iconHeight + 4, math.ceil(height) + PADDING)
end

-- First offset from which everything left fits in the list.
function List:maxOffset()
    -- The game reports heights with rounding errors: a row must miss the room by a whole pixel.
    local room = math.max(1, self.frame:GetHeight() or 0) + 1
    local first = #self.entries
    while first > 0 do
        room = room - self:rowHeight(self.entries[first])
        if room < 0 then
            break
        end
        first = first - 1
    end
    local offset = math.max(0, math.min(first, #self.entries - 1))
    local entry = self.entries[offset + 1]
    if entry then
        local height = self:rowHeight(entry)
        local viewport = math.max(1, self.frame:GetHeight() or 0)
        if height - viewport > 1 then
            offset = offset + (height - viewport) / height
        end
    end
    return offset
end

function List:clamp(offset)
    offset = math.max(0, math.min(offset, self:maxOffset()))
    local index = math.floor(offset)
    local entry = self.entries[index + 1]
    if not entry then
        return 0
    end
    local height = self:rowHeight(entry)
    local viewport = math.max(1, self.frame:GetHeight() or 0)
    return index + math.min(offset - index, math.max(0, height - viewport) / height)
end

-- A fractional offset scrolls inside a row taller than the viewport.
function List:scroll(delta)
    local offset = self:clamp(self.offset)
    local index = math.floor(offset)
    local entry = self.entries[index + 1]
    if not entry then
        return
    end
    local viewport = math.max(1, self.frame:GetHeight() or 0)
    local height = self:rowHeight(entry)
    local inside = (offset - index) * height
    local step = math.max(1, viewport * 0.8)
    if delta < 0 then
        local remaining = math.max(0, height - viewport)
        if inside + 0.00001 < remaining then
            offset = index + math.min(remaining, inside + step) / height
        else
            offset = index + 1
        end
    elseif delta > 0 then
        if inside > 0 then
            offset = index + math.max(0, inside - step) / height
        elseif index > 0 then
            local previous = self:rowHeight(self.entries[index])
            offset = index - 1 + math.max(0, previous - viewport) / previous
        end
    end
    self.offset = self:clamp(offset)
end

function List:draw()
    local maximum = self:maxOffset()
    self.offset = self:clamp(self.offset)
    self.bar:SetShown(maximum > 0)
    if maximum > 0 then
        -- The scroll bar reports changes while it is being set up; they must not move the list.
        self.drawing = true
        self.bar:SetVisibleExtentPercentage((#self.entries - maximum) / #self.entries)
        self.bar:SetPanExtentPercentage(math.min(1, 1 / maximum))
        -- Left alone while it already shows this row, so dragging the thumb stays smooth.
        if math.abs(self.bar:GetScrollPercentage() * maximum - self.offset) > 0.00001 then
            self.bar:SetScrollPercentage(self.offset / maximum, true)
        end
        self.drawing = false
    end

    local limit = self.frame:GetHeight() or 0
    local first = math.floor(self.offset)
    local leading = self.entries[first + 1]
    local top = leading and -(self.offset - first) * self:rowHeight(leading) or 0
    local shown = 0
    for index = first + 1, #self.entries do
        local entry = self.entries[index]
        local height = self:rowHeight(entry)
        if shown > 0 and top + height > limit + 1 then
            break
        end
        shown = shown + 1
        local row = self.rows[shown]
        if not row then
            row = createRow(self)
            self.rows[shown] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -top)
        row:SetPoint("TOPRIGHT", -SCROLL_SPACE, -top)
        row:SetHeight(height)
        fill(row, entry, self:textWidth(entry), self.frame:GetWidth(), self:rightWidth(entry))
        top = top + height
    end
    for index = shown + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.empty:SetShown(#self.entries == 0)
end

-- keepPosition: false jumps back to the top, used when the content changes.
function List:set(entries, emptyText, keepPosition)
    self.entries = entries
    if not keepPosition then
        self.offset = 0
    end
    self.empty:SetText(emptyText or "")
    self:draw()
end
