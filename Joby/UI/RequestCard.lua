local _, ns = ...

local L, Widgets, Contacts = ns.L, ns.Widgets, ns.Contacts

-- One chat request as a card: who asks, what for, and the buttons to answer. It only draws what
-- it is given; the actions stay at the bottom, in sight however long the card is.
local RequestCard = {}
RequestCard.__index = RequestCard
ns.RequestCard = RequestCard

local PAD, ICON, MARK, STEP, MATERIAL = 10, 40, 26, 20, 34
local MARKS = {
    { mark = Contacts.GOOD, label = "CONTACT_GOOD", icon = "Interface\\RaidFrame\\ReadyCheck-Ready",
        color = { 0.1, 0.6, 0.15, 0.9 } },
    { mark = Contacts.BAD, label = "CONTACT_BAD", icon = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew",
        color = { 0.75, 0.1, 0.05, 0.9 } },
}
local STEPS = { "JOBS_STEP_NEW", "JOBS_STEP_REPLIED", "JOBS_STEP_DONE" }

local function label(parent, font, justify)
    local text = Widgets.text(parent, font)
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(true)
    return text
end

local function fillTexture(owner, layer, r, g, b, a)
    local texture = owner:CreateTexture(nil, layer)
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function hover(owner, show)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        show(self)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- A place at the top left, so that the card is laid out line by line.
local function place(region, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x, -y)
end

function RequestCard.new(page)
    local self = setmetatable({ materials = {} }, RequestCard)
    local frame = CreateFrame("Frame", nil, page)
    frame:SetFrameLevel(page:GetFrameLevel() + 1)
    self.frame = frame
    fillTexture(frame, "BACKGROUND", 0, 0, 0, 0.78):SetAllPoints()
    local line = fillTexture(frame, "BORDER", 1, 0.82, 0, 0.7)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "ScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.content = scroll, content

    self.icon = CreateFrame("Button", nil, content)
    self.icon.texture = self.icon:CreateTexture(nil, "ARTWORK")
    self.icon.texture:SetAllPoints()
    hover(self.icon, function()
        if self.item then
            GameTooltip:SetItemByID(self.item)
        else
            GameTooltip:SetText(self.subjectName, 1, 0.82, 0)
        end
    end)
    self.name = label(content, "GameFontNormalLarge")
    self.info = label(content, "GameFontHighlightSmall")

    self.marks = {}
    for index, style in ipairs(MARKS) do
        local button = CreateFrame("Button", nil, content)
        button.toggles = style.mark
        button.back = fillTexture(button, "BACKGROUND", 0, 0, 0, 0)
        button.back:SetAllPoints()
        button.picture = button:CreateTexture(nil, "ARTWORK")
        button.picture:SetPoint("TOPLEFT", 3, -3)
        button.picture:SetPoint("BOTTOMRIGHT", -3, 3)
        button.picture:SetTexture(style.icon)
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        button:SetScript("OnClick", function()
            self.model.onMark(style.mark)
        end)
        hover(button, function()
            GameTooltip:SetText(self.model.mark == style.mark and L.CONTACT_UNMARK:format(L[style.label])
                or L[style.label], 1, 0.82, 0)
        end)
        self.marks[index] = button
    end

    self.note = label(content, "GameFontHighlightSmall")
    self.note:SetTextColor(0.96, 0.86, 0.6)

    self.steps = {}
    for index, key in ipairs(STEPS) do
        local step = CreateFrame("Button", nil, content)
        step.step = index
        step.back = fillTexture(step, "BACKGROUND", 0, 0, 0, 0)
        step.back:SetAllPoints()
        step.text = label(step, "GameFontHighlightSmall", "CENTER")
        step.text:SetPoint("CENTER")
        step.text:SetText(L[key])
        self.steps[index] = step
    end
    -- Only the last step is the player's to tick.
    local done = self.steps[#STEPS]
    done:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    done:SetScript("OnClick", function()
        ns.Game.playSound("IG_MAINMENU_OPTION_CHECKBOX_ON")
        self.model.onDone()
    end)
    hover(done, function()
        GameTooltip:SetText(L.JOBS_STEP_HINT, 1, 1, 1)
    end)

    self.bubble = fillTexture(content, "BACKGROUND", 0.13, 0.16, 0.27, 0.95)
    self.stripe = fillTexture(content, "BORDER", 1, 0.82, 0, 0.9)
    self.message = label(content, "GameFontHighlight")
    self.dot = content:CreateTexture(nil, "ARTWORK")
    self.status = label(content, "GameFontHighlight")

    self.materialsTitle = label(content, "GameFontNormal")
    self.total = label(content, "GameFontHighlightSmall", "RIGHT")

    self.footer = CreateFrame("Frame", nil, frame)
    self.footer:SetPoint("BOTTOMLEFT")
    self.footer:SetPoint("BOTTOMRIGHT")
    local rule = fillTexture(self.footer, "ARTWORK", 1, 0.82, 0, 0.35)
    rule:SetPoint("TOPLEFT", PAD, 0)
    rule:SetPoint("TOPRIGHT", -PAD, 0)
    rule:SetHeight(1)
    self.quickTitle = label(self.footer, "GameFontNormalSmall")
    self.quickTitle:SetText(L.JOBS_QUICK_TITLE)
    self.quick = {}
    for index = 1, 3 do
        local button = Widgets.button(self.footer, "", 110, nil)
        button:HookScript("OnEnter", function(pressed)
            GameTooltip:SetOwner(pressed, "ANCHOR_TOP")
            GameTooltip:SetText(self.model.quick[index].tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:HookScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        self.quick[index] = button
    end
    self.primary = Widgets.button(self.footer, "", 200, nil, 34, "GameFontNormalLarge")
    Widgets.tooltip(self.primary, function()
        return self.primary:GetText()
    end, function()
        return self.model.primary.tip
    end)
    self.dismiss = Widgets.button(self.footer, L.JOBS_DISMISS, 90, nil)
    Widgets.tooltip(self.dismiss, L.JOBS_DISMISS, L.JOBS_DISMISS_HELP)
    return self
end

-- Buttons stay side by side while their lettering fits, and stack when it does not.
function RequestCard:layoutFooter(width, scale)
    local footer, room = self.footer, width - 2 * PAD
    local height = 24 * scale
    local count = #self.model.quick
    local share = (room - (count - 1) * 4) / count
    local stacked = false
    for index, quick in ipairs(self.model.quick) do
        local button = self.quick[index]
        button:SetText(quick.text)
        button:SetScript("OnClick", quick.onClick)
        local measured = button.GetTextWidth and button:GetTextWidth() or 0
        stacked = stacked or measured + 12 > share
    end

    local y = 6
    place(self.quickTitle, PAD, y)
    y = y + (self.quickTitle:GetStringHeight() or 12) + 4
    for index, button in ipairs(self.quick) do
        button:SetShown(index <= count)
        if index <= count then
            button:SetSize(stacked and room or share, height)
            place(button, stacked and PAD or PAD + (index - 1) * (share + 4), y)
            if stacked then
                y = y + height + 2
            end
        end
    end
    if not stacked then
        y = y + height + 2
    end
    y = y + 4

    local dismissWidth = 90 * scale
    self.primary:SetText(self.model.primary.text)
    self.primary:SetScript("OnClick", self.model.primary.onClick)
    self.primary:SetSize(room - dismissWidth - 6, 34 * scale)
    place(self.primary, PAD, y)
    self.dismiss:SetScript("OnClick", self.model.onDismiss)
    self.dismiss:SetSize(dismissWidth, 34 * scale)
    place(self.dismiss, PAD + room - dismissWidth, y)
    y = y + 34 * scale + 8
    footer:SetHeight(y)
    return y
end

function RequestCard:material(index)
    local button = self.materials[index]
    if button then
        return button
    end
    button = CreateFrame("Button", nil, self.content)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.count = label(button, "GameFontHighlightSmall", "CENTER")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    hover(button, function()
        GameTooltip:SetItemByID(button.entry.item)
        for _, line in ipairs(button.entry.tooltip) do
            GameTooltip:AddLine(line, 1, 1, 1, true)
        end
    end)
    button:SetScript("OnClick", function()
        if button.entry.share and ns.Game.shiftDown() then
            button.entry.share(button)
        else
            button.entry.onClick()
        end
    end)
    self.materials[index] = button
    return button
end

-- model: name, subject, icon, item, info, mark, note, message, status, color, step,
-- materials (reagent rows), total, quick (up to three { text, tip, onClick }),
-- primary ({ text, tip, onClick }), onMark, onDone, onDismiss.
function RequestCard:show(model, width, height)
    local scale = Widgets.textScale()
    local changed = not self.model or self.model.key ~= model.key
    self.model, self.item, self.subjectName = model, model.item, model.subject

    local footer = self:layoutFooter(width, scale)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -2)
    self.scroll:SetPoint("BOTTOMRIGHT", -24, footer)
    local inner = width - 24 - 2 * PAD
    local y = PAD

    local icon, mark = ICON * scale, MARK * scale
    self.icon:SetSize(icon, icon)
    place(self.icon, PAD, y)
    self.icon.texture:SetTexture(model.icon)
    local textLeft = PAD + icon + 8
    local textWidth = inner - icon - 8 - #self.marks * (mark + 4)
    self.name:SetWidth(textWidth)
    self.name:SetText(model.name)
    place(self.name, textLeft, y)
    self.info:SetWidth(textWidth)
    self.info:SetText(model.info)
    place(self.info, textLeft, y + (self.name:GetStringHeight() or 14) + 3)
    for index, button in ipairs(self.marks) do
        local style = MARKS[index]
        local on = model.mark == style.mark
        button:SetSize(mark, mark)
        place(button, PAD + inner - (#self.marks - index + 1) * (mark + 4) + 4, y)
        button.back:SetColorTexture(unpack(on and style.color or { 1, 1, 1, 0.08 }))
        button.picture:SetDesaturated(not on)
    end
    y = y + math.max(icon, (self.name:GetStringHeight() or 14) + 3 + (self.info:GetStringHeight() or 12)) + 8

    self.note:SetShown(model.note ~= nil)
    if model.note then
        self.note:SetWidth(inner)
        self.note:SetText(model.note)
        place(self.note, PAD, y)
        y = y + (self.note:GetStringHeight() or 12) + 6
    end

    local stepWidth, stepHeight = (inner - 2 * 2) / #STEPS, STEP * scale
    for index, step in ipairs(self.steps) do
        step:SetSize(stepWidth, stepHeight)
        place(step, PAD + (index - 1) * (stepWidth + 2), y)
        step.text:SetWidth(stepWidth - 4)
        if index <= model.step then
            step.back:SetColorTexture(0.45, 0.35, 0.02, 0.95)
            step.text:SetTextColor(1, 0.9, 0.4)
        else
            step.back:SetColorTexture(1, 1, 1, 0.08)
            step.text:SetTextColor(0.65, 0.65, 0.65)
        end
    end
    y = y + stepHeight + 10

    self.message:SetWidth(inner - 22)
    self.message:SetText("\"" .. model.message .. "\"")
    place(self.message, PAD + 14, y + 8)
    local bubble = (self.message:GetStringHeight() or 14) + 16
    self.bubble:SetSize(inner, bubble)
    place(self.bubble, PAD, y)
    self.stripe:SetSize(3, bubble)
    place(self.stripe, PAD, y)
    y = y + bubble + 10

    self.status:SetWidth(inner - 16)
    self.status:SetText(model.status)
    place(self.status, PAD + 16, y)
    self.dot:SetSize(8, 8)
    self.dot:SetColorTexture(unpack(model.color))
    place(self.dot, PAD, y + 3)
    y = y + (self.status:GetStringHeight() or 14) + 10

    local materials = model.materials or {}
    self.materialsTitle:SetShown(#materials > 0)
    self.total:SetShown(#materials > 0)
    if #materials > 0 then
        self.materialsTitle:SetWidth(inner / 2)
        self.materialsTitle:SetText(L.MATERIALS)
        place(self.materialsTitle, PAD, y)
        self.total:SetWidth(inner / 2)
        self.total:SetText(model.total)
        place(self.total, PAD + inner / 2, y)
        y = y + math.max(self.materialsTitle:GetStringHeight() or 14, self.total:GetStringHeight() or 12) + 6
    end
    local side = MATERIAL * scale
    local cell = side + 14 * scale
    local perRow = math.max(1, math.floor(inner / cell))
    local rowHeight = side + 20 * scale
    for index, entry in ipairs(materials) do
        local button = self:material(index)
        button.entry = entry
        button:SetSize(cell, rowHeight)
        place(button, PAD + (index - 1) % perRow * cell, y + math.floor((index - 1) / perRow) * rowHeight)
        button.icon:SetSize(side, side)
        button.icon:ClearAllPoints()
        button.icon:SetPoint("TOP")
        button.icon:SetTexture(entry.icon)
        button.count:SetWidth(cell)
        button.count:ClearAllPoints()
        button.count:SetPoint("TOP", button.icon, "BOTTOM", 0, -2)
        button.count:SetText(entry.right)
        button:Show()
    end
    for index = #materials + 1, #self.materials do
        self.materials[index]:Hide()
    end
    y = y + math.ceil(#materials / perRow) * rowHeight

    self.content:SetSize(width - 24, y)
    if self.scroll.ScrollBar then
        self.scroll.ScrollBar:SetShown(y > height - footer - 2)
    end
    if changed then
        self.scroll:SetVerticalScroll(0)
    end
    self.frame:Show()
end
