local _, ns = ...

local L, Widgets, Format, Contacts = ns.L, ns.Widgets, ns.Format, ns.Contacts

-- Who was good or bad to work with: the marked name, its buttons and the window that lists them.
local ContactBook = {}
ns.ContactBook = ContactBook

local WIDTH, HEIGHT = 420, 440
local BUTTON_HEIGHT = 24

local STYLES = {
    [Contacts.GOOD] = { text = "ff20ff20", label = "CONTACT_GOOD", back = { 0.05, 0.45, 0.08 },
        dot = "Interface\\COMMON\\Indicator-Green", tint = { 0.1, 0.8, 0.2, 0.1 } },
    [Contacts.BAD] = { text = "ffff4040", label = "CONTACT_BAD", back = { 0.6, 0.06, 0.04 },
        dot = "Interface\\COMMON\\Indicator-Red", tint = { 1, 0.15, 0.1, 0.12 } },
}

-- The name in green or red, always with words too, so colour is not the only clue.
function ContactBook.mark(name, mark)
    local style = STYLES[mark]
    return style and Format.color(style.text, name .. " · " .. L[style.label]) or name
end

function ContactBook.who(app, name)
    return ContactBook.mark(name, app:contact(name))
end

-- A green or red button; the game's own only come in one colour.
function ContactBook.button(parent, mark, width, onClick)
    local style = STYLES[mark]
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, BUTTON_HEIGHT)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(style.back[1], style.back[2], style.back[3], 0.95)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.label = Widgets.text(button, "GameFontHighlight", L[style.label])
    button.label:SetPoint("CENTER")
    button:SetScript("OnClick", onClick)
    return button
end

local function editBox(popup, form, label, letters, left, top, width)
    local title = Widgets.text(form, "GameFontNormalSmall", label)
    title:SetPoint("TOPLEFT", left, top)
    local box = CreateFrame("EditBox", nil, form, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetPoint("TOPLEFT", left + 6, top - 16)
    box:SetAutoFocus(false)
    box:SetMaxLetters(letters)
    box:SetScript("OnEscapePressed", function()
        popup:Hide()
    end)
    return box
end

function ContactBook.create(parent, app)
    local popup = Widgets.popup(parent, WIDTH, HEIGHT, L.CONTACTS_TITLE)
    popup:SetFrameLevel(parent:GetFrameLevel() + 20)

    Widgets.help(popup, L.CONTACTS_TITLE, L.HELP_CONTACTS):SetPoint("TOPRIGHT", -14, -12)

    -- The list and the form for one contact take turns in the same space.
    local book = CreateFrame("Frame", nil, popup)
    book:SetAllPoints()
    local form = CreateFrame("Frame", nil, popup)
    form:SetAllPoints()

    local search = editBox(popup, book, L.CONTACTS_SEARCH, Contacts.NAME_LETTERS, 22, -36, WIDTH - 216)
    local list = ns.List.new(book)
    list.frame:SetPoint("TOPLEFT", 22, -84)
    list.frame:SetPoint("BOTTOMRIGHT", -22, 50)

    -- The form: a sunken panel with a section bar, a preview of the card, the fields and the verdict.
    local panel = CreateFrame("Frame", nil, form)
    panel:SetPoint("TOPLEFT", 22, -42)
    panel:SetPoint("BOTTOMRIGHT", -22, 50)
    Widgets.inset(form, panel):SetFrameLevel(popup:GetFrameLevel())
    local body = CreateFrame("Frame", nil, form)
    body:SetAllPoints()
    body:SetFrameLevel(popup:GetFrameLevel() + 2)

    local function fill(owner, layer, color, left, top, width, height)
        local texture = owner:CreateTexture(nil, layer)
        texture:SetPoint("TOPLEFT", left, top)
        texture:SetSize(width, height)
        texture:SetColorTexture(unpack(color))
        return texture
    end

    fill(body, "BACKGROUND", { 0.16, 0.11, 0.05, 0.95 }, 26, -46, WIDTH - 52, 24)
    local heading = Widgets.text(body, "GameFontNormal")
    heading:SetPoint("TOP", body, "TOPLEFT", WIDTH / 2, -52)

    local back = fill(body, "BACKGROUND", { 1, 1, 1, 0.05 }, 34, -78, WIDTH - 68, 50)
    local dot = body:CreateTexture(nil, "ARTWORK")
    dot:SetPoint("TOPLEFT", 44, -93)
    dot:SetSize(20, 20)
    local function line(font, top)
        local text = Widgets.text(body, font)
        text:SetPoint("TOPLEFT", 74, top)
        text:SetWidth(WIDTH - 118)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        return text
    end
    local shownName = line("GameFontNormalLarge", -86)
    local shownNote = line("GameFontHighlightSmall", -108)

    local nameBox = editBox(popup, body, L.CONTACTS_NAME, Contacts.NAME_LETTERS, 34, -140, WIDTH - 220)
    local noteBox = editBox(popup, body, L.CONTACTS_NOTE, Contacts.NOTE_LETTERS, 34, -188, WIDTH - 74)

    local verdict = Widgets.text(body, "GameFontNormalSmall", L.CONTACTS_RATING)
    verdict:SetPoint("TOPLEFT", 34, -238)
    local hint = Widgets.text(body, "GameFontDisableSmall", L.CONTACTS_NEEDS)
    hint:SetPoint("TOP", body, "TOPLEFT", WIDTH / 2, -312)
    hint:SetWidth(WIDTH - 68)

    -- What is searched for, whose note is in the box, whom "Add contact" starts with and the verdict.
    local query, loaded, suggested, chosen = "", nil, nil, nil
    local collapsed, choices = {}, {}
    local draw, save, showList, delete

    local function showForm(shown)
        form:SetShown(shown)
        book:SetShown(not shown)
    end

    local function preview()
        local name = Contacts.name(nameBox:GetText() or "")
        local note = noteBox:GetText() or ""
        local style = STYLES[chosen]
        shownName:SetText(name or L.CONTACTS_PREVIEW_NAME)
        shownName:SetAlpha(name and 1 or 0.4)
        shownNote:SetText(note ~= "" and note or L.CONTACTS_NO_NOTE)
        dot:SetTexture(style and style.dot or "Interface\\COMMON\\Indicator-Gray")
        if style then
            back:SetColorTexture(style.tint[1], style.tint[2], style.tint[3], 0.2)
        else
            back:SetColorTexture(1, 1, 1, 0.05)
        end
        for mark, choice in pairs(choices) do
            choice.back:SetAlpha(mark == chosen and 1 or 0.3)
            choice.line:SetShown(mark == chosen)
        end
        local ready = name ~= nil and chosen ~= nil
        save:SetEnabled(ready)
        hint:SetShown(not ready)
    end

    for index, mark in ipairs({ Contacts.GOOD, Contacts.BAD }) do
        local style = STYLES[mark]
        local width = (WIDTH - 76) / 2
        local choice = CreateFrame("Button", nil, body)
        choice:SetSize(width, 44)
        choice:SetPoint("TOPLEFT", 34 + (index - 1) * (width + 8), -256)
        choice:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        choice.back = choice:CreateTexture(nil, "BACKGROUND")
        choice.back:SetAllPoints()
        choice.back:SetColorTexture(style.back[1], style.back[2], style.back[3], 0.95)
        choice.line = choice:CreateTexture(nil, "ARTWORK")
        choice.line:SetPoint("BOTTOMLEFT")
        choice.line:SetPoint("BOTTOMRIGHT")
        choice.line:SetHeight(3)
        choice.line:SetColorTexture(1, 0.82, 0, 1)
        local icon = choice:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("LEFT", 14, 0)
        icon:SetTexture(style.dot)
        Widgets.text(choice, "GameFontHighlight", L[style.label]):SetPoint("CENTER")
        choice.choice = mark
        choice:SetScript("OnClick", function()
            chosen = mark
            preview()
        end)
        choices[mark] = choice
    end

    local function edit(name)
        local mark, note = app:contact(name)
        loaded, chosen = name, mark
        heading:SetText(mark and L.CONTACTS_EDIT or L.CONTACTS_NEW)
        nameBox:SetText(name or "")
        noteBox:SetText(note or "")
        delete:SetShown(mark ~= nil)
        showForm(true)
        preview()
    end

    -- Removing takes the note with it, so it always asks first.
    local ask, doomed
    local function remove(name)
        if not name then
            return
        end
        if not ask then
            ask = Widgets.confirm(parent, "", function()
                app:removeContact(doomed)
                showList()
            end, L.CONTACTS_REMOVE)
            popup:HookScript("OnHide", function()
                ask:Hide()
            end)
        end
        doomed = name
        ask.message:SetText(L.CONTACTS_REMOVE_CONFIRM:format(name))
        ask:SetFrameLevel(popup:GetFrameLevel() + 20)
        ask:Show()
    end

    local function card(contact)
        return {
            text = contact.name,
            title = true,
            sub = contact.note ~= "" and contact.note or L.CONTACTS_NO_NOTE,
            icon = STYLES[contact.mark].dot,
            tint = STYLES[contact.mark].tint,
            onClick = function()
                edit(contact.name)
            end,
            share = function()
                ns.Game.whisper(contact.name, "")
            end,
            shareTip = L.CONTACTS_WHISPER,
            button = { text = "-", width = 24, tip = L.CONTACTS_DELETE, onClick = function()
                remove(contact.name)
            end },
        }
    end

    function draw()
        local contacts = app:contactList(query)
        local entries = {}
        for _, mark in ipairs({ Contacts.GOOD, Contacts.BAD }) do
            local cards = {}
            for _, contact in ipairs(contacts) do
                if contact.mark == mark then
                    cards[#cards + 1] = card(contact)
                end
            end
            if #contacts > 0 then
                -- A search opens both sections, so no match stays hidden.
                local open = query ~= "" or not collapsed[mark]
                local sign = open and "Minus" or "Plus"
                entries[#entries + 1] = {
                    header = true,
                    text = "|TInterface\\Buttons\\UI-" .. sign .. "Button-Up:14|t "
                        .. Format.color(STYLES[mark].text, L[STYLES[mark].label] .. " (" .. #cards .. ")"),
                    onClick = function()
                        collapsed[mark] = not collapsed[mark]
                        draw()
                    end,
                }
                for _, entry in ipairs(open and cards or {}) do
                    entries[#entries + 1] = entry
                end
            end
        end
        list:set(entries, query ~= "" and L.CONTACTS_NO_MATCH or L.CONTACTS_EMPTY, true)
    end

    function showList()
        showForm(false)
        draw()
    end

    search:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        if text ~= query then
            query = text
            showList()
        end
    end)

    local function submit()
        local name, note = nameBox:GetText() or "", noteBox:GetText() or ""
        -- An empty box only erases the note if that note was the one shown in it.
        if note == "" and loaded ~= name then
            note = nil
        end
        if chosen and app:saveContact(name, chosen, note) then
            suggested = nil
            search:SetText("")
            query = ""
            showList()
        end
    end

    for _, box in ipairs({ nameBox, noteBox }) do
        box:SetScript("OnTextChanged", preview)
        box:SetScript("OnEnterPressed", submit)
    end

    local function lastButton(owner, onClick)
        local button = Widgets.button(owner, L.CONTACTS_LAST, 140, function()
            if app.lastWhisper then
                onClick(app.lastWhisper)
            end
        end)
        Widgets.tooltip(button, L.CONTACTS_LAST, function()
            return app.lastWhisper or L.CONTACTS_LAST_NONE
        end)
        return button
    end
    lastButton(book, edit):SetPoint("TOPRIGHT", -22, -50)
    -- Inside the form it only fills in the name; what is already written stays.
    lastButton(body, function(name)
        nameBox:SetText(name)
        preview()
    end):SetPoint("TOPRIGHT", -34, -154)

    local add = Widgets.button(book, L.CONTACTS_ADD, 170, function()
        edit(suggested)
    end)
    add:SetPoint("BOTTOMLEFT", 22, 16)
    local close = Widgets.button(book, L.CLOSE, 110, function()
        popup:Hide()
    end)
    close:SetPoint("BOTTOMRIGHT", -22, 16)

    save = Widgets.button(body, L.CONTACTS_SAVE, 170, submit)
    save:SetPoint("BOTTOMLEFT", 22, 16)
    local cancel = Widgets.button(body, L.CANCEL, 110, showList)
    cancel:SetPoint("BOTTOMRIGHT", -22, 16)
    -- Only for a contact that is already saved, whatever has been typed over its name since.
    delete = Widgets.button(body, L.CONTACTS_DELETE, 150, function()
        remove(loaded)
    end, 22)
    delete:SetPoint("TOP", body, "TOPLEFT", WIDTH / 2, -346)

    function popup.open(name)
        popup:Show()
        suggested = name
        search:SetText("")
        query = ""
        showList()
    end

    return popup
end
