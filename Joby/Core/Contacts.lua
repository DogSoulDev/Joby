local _, ns = ...

-- The player's private record of who was good or bad to work with. Pure.
-- Saved as { ["Name"] = "+note" }: the first character is the mark, to take as little room as possible.
local Contacts = {}
ns.Contacts = Contacts

Contacts.GOOD, Contacts.BAD = "+", "-"
Contacts.NAME_LETTERS, Contacts.NOTE_LETTERS = 60, 60

-- Four bytes are the most a letter takes.
local NAME_BYTES, NOTE_BYTES = Contacts.NAME_LETTERS * 4, Contacts.NOTE_LETTERS * 4
local MARKS = { [Contacts.GOOD] = true, [Contacts.BAD] = true }

-- The same person must give the same key, whether typed by hand or read from the chat.
function Contacts.name(value)
    local name = ns.Config.plainText(value)
    if not name or #name > NAME_BYTES then
        return nil
    end
    local character, realm = name:gsub("%s+", " "):match("^([^-]+)(.*)$")
    if not character then
        return nil
    end
    character = character:lower():gsub("%f[^%z%s]%l", string.upper)
    return character .. realm
end

local function note(value)
    local text = ns.Config.plainText(value)
    return text and #text <= NOTE_BYTES and text or ""
end

-- Mark, note and key of a person; nothing if they are not recorded.
-- A name written down without a realm stands for that name on any realm.
function Contacts.get(book, name)
    local key = Contacts.name(name)
    if not key then
        return nil
    end
    if not book[key] then
        key = key:match("^[^-]+")
    end
    local value = book[key]
    if value then
        return value:sub(1, 1), value:sub(2), key
    end
end

-- A nil text keeps the note already written. Returns false if the name or the mark are not valid.
function Contacts.set(book, name, mark, text)
    local _, previous, key = Contacts.get(book, name)
    key = key or Contacts.name(name)
    if not (key and MARKS[mark]) then
        return false
    end
    book[key] = mark .. (text == nil and previous or note(text))
    return true
end

function Contacts.remove(book, name)
    local _, _, key = Contacts.get(book, name)
    if key then
        book[key] = nil
    end
end

-- Alphabetical, only the names containing the query.
function Contacts.list(book, query)
    local wanted, found = (query or ""):lower(), {}
    for name, value in pairs(book) do
        if name:lower():find(wanted, 1, true) then
            found[#found + 1] = { name = name, mark = value:sub(1, 1), note = value:sub(2) }
        end
    end
    table.sort(found, function(a, b)
        return a.name < b.name
    end)
    return found
end

function Contacts.sanitize(raw)
    local clean = {}
    if type(raw) == "table" then
        for name, value in pairs(raw) do
            local key = type(value) == "string" and MARKS[value:sub(1, 1)] and Contacts.name(name)
            if key then
                clean[key] = value:sub(1, 1) .. note(value:sub(2))
            end
        end
    end
    return clean
end
