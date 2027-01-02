local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

-- Toolbar pieces shared by the tabs.
local Controls = {}
ns.Controls = Controls

local ALL_ICON = "Interface\\Icons\\INV_Misc_Book_09"

-- Row of the player's professions; the chosen one is shared by every tab. With `all`, the row
-- starts with an icon for every profession: { get = function() -> skill or nil, set = function(skill) }.
function Controls.professionBar(parent, app, all)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", 8, -6)
    bar:SetPoint("TOPRIGHT", -8, -6)
    bar:SetHeight(36)

    -- The chosen name over its skill, in whatever room the icons and the sub-tabs leave.
    local text = CreateFrame("Frame", nil, bar)
    text:SetHeight(34)
    text:SetPoint("RIGHT", 0, 0)
    bar.text = text
    local label = Widgets.text(text, "GameFontNormalLarge")
    label:SetPoint("TOPLEFT")
    label:SetPoint("TOPRIGHT")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    local rank = Widgets.text(text, "GameFontHighlight")
    rank:SetPoint("BOTTOMLEFT")
    -- The two lines grow with the lettering, and the pages below already start further down.
    Widgets.responsive(function(scale)
        bar:SetHeight(36 * scale)
        text:SetHeight(34 * scale)
    end)
    local buttons = {}
    local offset = all and 1 or 0

    local function iconButton(position, onClick, name)
        local button = CreateFrame("Button", nil, bar)
        button:SetSize(34, 34)
        button:SetPoint("LEFT", position * 38, 0)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints()
        local slot = button:CreateTexture(nil, "ARTWORK", nil, 1)
        slot:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        slot:SetSize(58, 58)
        slot:SetPoint("CENTER")
        button.glow = button:CreateTexture(nil, "OVERLAY")
        button.glow:SetAllPoints()
        button.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        button.glow:SetBlendMode("ADD")
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        button:SetScript("OnClick", onClick)
        Widgets.tooltip(button, L.PROFESSION, name)
        return button
    end

    local everything
    if all then
        everything = iconButton(0, function()
            all.set(nil)
        end, L.PROFESSIONS_ALL)
        everything.icon:SetTexture(ALL_ICON)
        bar.everything = everything
    end

    function bar.update()
        local selected
        if all then
            local wanted = all.get()
            for _, profession in ipairs(app.professions) do
                if profession.skillLine == wanted then
                    selected = profession
                end
            end
            everything.glow:SetShown(not selected)
        else
            selected = app:selectedProfession()
        end
        for index, profession in ipairs(app.professions) do
            local button = buttons[index]
            if not button then
                button = iconButton(index - 1 + offset, function(self)
                    if all then
                        all.set(self.profession.skillLine)
                    else
                        app:selectProfession(self.profession.skillLine)
                    end
                end, function()
                    return buttons[index].profession.name
                end)
                buttons[index] = button
            end
            button.profession = profession
            button.icon:SetTexture(profession.icon)
            button.glow:SetShown(profession == selected)
            button:Show()
        end
        for index = #app.professions + 1, #buttons do
            buttons[index]:Hide()
        end
        text:SetPoint("LEFT", (#app.professions + offset) * 38 + 8, 0)
        if selected then
            label:SetText(selected.name)
            rank:SetText(("%d/%d"):format(selected.rank, selected.maxRank))
        elseif all and #app.professions > 0 then
            label:SetText(L.PROFESSIONS_ALL)
            rank:SetText("")
        else
            label:SetText(L.PROFESSIONS_EMPTY)
            rank:SetText("")
        end
        return selected
    end
    return bar
end

-- The game's own dropdown, to pick one of several options.
function Controls.choice(parent, width, options, onChange)
    local current = options[1]
    local dropdown = Widgets.dropdown(parent, width, function(_, menu)
        for _, option in ipairs(options) do
            menu:CreateRadio(option.text, function()
                return current == option
            end, function()
                current = option
                onChange()
            end)
        end
    end)
    function dropdown.value()
        return current.key
    end
    function dropdown.select(key)
        for _, option in ipairs(options) do
            if option.key == key then
                current = option
            end
        end
        -- Makes the button show the new choice.
        if dropdown.GenerateMenu then
            dropdown:GenerateMenu()
        end
    end
    return dropdown
end

-- Lower case for plain and accented capitals. string.lower follows the system locale
-- and can damage UTF-8 bytes, so it only ever receives single A-Z letters.
local function fold(text)
    return (text:gsub("[A-Z]", string.lower):gsub("\195[\128-\158]", function(letter)
        return "\195" .. string.char(letter:byte(2) + 32)
    end))
end

-- á é í ó ú ü ñ, so that nobody has to type accents.
local PLAIN = {
    ["\195\161"] = "a", ["\195\169"] = "e", ["\195\173"] = "i", ["\195\179"] = "o",
    ["\195\186"] = "u", ["\195\188"] = "u", ["\195\177"] = "n",
}
local SKIPPED = { de = true, del = true, el = true, la = true, los = true, las = true, of = true, the = true }

local function plain(text)
    return (fold(text):gsub("\195.", PLAIN))
end

-- Every typed word must appear; articles are ignored ("cuero de nucleo" finds "Cuero del Núcleo").
local function found(text, query)
    text, query = plain(text), plain(query)
    for word in query:gmatch("%S+") do
        if not SKIPPED[word] and not text:find(word, 1, true) then
            return false
        end
    end
    return true
end

function Controls.search(parent, width, onChange)
    local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
    box:SetAutoFocus(false)
    box:SetFontObject(Widgets.font("GameFontHighlightSmall"))
    if box.Instructions then
        box.Instructions:SetFontObject(Widgets.font("GameFontDisableSmall"))
    end
    Widgets.responsive(function(scale)
        box:SetSize(width * scale, 20 * scale)
    end)
    box:SetMaxLetters(40)
    box:HookScript("OnTextChanged", function()
        onChange()
    end)
    function box.matches(text)
        return found(text, box:GetText() or "")
    end
    return box
end
