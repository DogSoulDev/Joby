local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

-- Virtual list: only the visible rows exist, whatever the number of entries.
-- Entry fields: text, sub, right, icon, header, selected, onClick, tooltip (lines), share.
local List = {}
List.__index = List
ns.List = List

local ROW_HEIGHT = 30
local SHARE_ICON = "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up"

local function createRow(list)
    local row = CreateFrame("Button", nil, list.frame)
    row:SetHeight(ROW_HEIGHT)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.selection = row:CreateTexture(nil, "BACKGROUND")
    row.selection:SetAllPoints()
    row.selection:SetColorTexture(1, 0.82, 0, 0.16)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 2, 0)

    row.share = CreateFrame("Button", nil, row)
    row.share:SetSize(22, 22)
    row.share:SetPoint("RIGHT", -2, 0)
    row.share:SetNormalTexture(SHARE_ICON)
    row.share:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    Widgets.tooltip(row.share, L.SHARE)

    row.right = Widgets.text(row, "GameFontHighlightSmall")
    row.text = Widgets.text(row, "GameFontHighlight")
    row.sub = Widgets.text(row, "GameFontDisableSmall")
    for _, label in ipairs({ row.text, row.sub }) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
    end

    row:SetScript("OnEnter", function(self)
        local entry = self.entry
        if entry and entry.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            for index, line in ipairs(entry.tooltip) do
                if index == 1 then
                    GameTooltip:SetText(line, 1, 0.82, 0)
                else
                    GameTooltip:AddLine(line, 1, 1, 1, true)
                end
            end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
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

local function fill(row, entry)
    row.entry = entry
    row.icon:SetShown(entry.icon ~= nil)
    if entry.icon then
        row.icon:SetTexture(entry.icon)
    end
    row.selection:SetShown(entry.selected == true)
    row.share:SetShown(entry.share ~= nil)
    row.share:SetScript("OnClick", function(self)
        entry.share(self)
    end)

    local left = entry.icon and 28 or 4
    local right = entry.share and -28 or -4
    row.right:ClearAllPoints()
    row.right:SetPoint("RIGHT", right, 0)
    row.right:SetText(entry.right or "")

    local twoLines = entry.sub ~= nil and entry.sub ~= ""
    row.text:ClearAllPoints()
    row.text:SetPoint(twoLines and "TOPLEFT" or "LEFT", left, twoLines and -2 or 0)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
    row.text:SetFontObject(entry.header and "GameFontNormal" or "GameFontHighlight")
    row.text:SetText(entry.text)
    row.sub:ClearAllPoints()
    row.sub:SetPoint("BOTTOMLEFT", left, 2)
    row.sub:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
    row.sub:SetText(entry.sub or "")
    row.sub:SetShown(twoLines)
    row:Show()
end

function List.new(parent)
    local self = setmetatable({ rows = {}, entries = {}, offset = 0 }, List)
    self.frame = CreateFrame("Frame", nil, parent)

    self.empty = Widgets.text(self.frame, "GameFontDisable")
    self.empty:SetPoint("TOPLEFT", 8, -10)
    self.empty:SetPoint("RIGHT", -20, 0)
    self.empty:SetJustifyH("LEFT")

    self.bar = CreateFrame("Slider", nil, self.frame)
    self.bar:SetOrientation("VERTICAL")
    self.bar:SetWidth(14)
    self.bar:SetPoint("TOPRIGHT")
    self.bar:SetPoint("BOTTOMRIGHT")
    self.bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    self.bar:SetValueStep(1)
    local track = self.bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.35)
    self.bar:SetScript("OnValueChanged", function(_, value)
        local offset = math.floor(value + 0.5)
        if not self.drawing and offset ~= self.offset then
            self.offset = offset
            self:draw()
        end
    end)

    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        self.bar:SetValue(self:clamp(self.offset - delta * 3))
    end)
    self.frame:SetScript("OnSizeChanged", function()
        self:draw()
    end)
    return self
end

function List:visibleRows()
    return math.max(1, math.floor((self.frame:GetHeight() or 0) / ROW_HEIGHT))
end

function List:clamp(offset)
    return math.max(0, math.min(offset, #self.entries - self:visibleRows()))
end

function List:draw()
    local visible = self:visibleRows()
    self.offset = self:clamp(self.offset)
    local scrollable = #self.entries > visible
    self.bar:SetShown(scrollable)
    -- The slider clamps its old value while the range changes; that must not move the list.
    self.drawing = true
    self.bar:SetMinMaxValues(0, math.max(0, #self.entries - visible))
    self.bar:SetValue(self.offset)
    self.drawing = false

    for index = 1, math.max(visible, #self.rows) do
        local entry = index <= visible and self.entries[self.offset + index]
        local row = self.rows[index]
        if entry then
            if not row then
                row = createRow(self)
                row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
                row:SetPoint("RIGHT", -16, 0)
                self.rows[index] = row
            end
            fill(row, entry)
        elseif row then
            row:Hide()
        end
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
