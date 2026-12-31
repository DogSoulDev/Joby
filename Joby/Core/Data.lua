local _, ns = ...

-- Registry for the generated data files. Sections are only built when first read.
local Data = {}
ns.Data = Data

local pending, built, extra = {}, {}, {}
-- Grows when an already built section changes, so readers can drop their caches.
Data.revision = 0

function Data.add(section, chunk)
    pending[section] = pending[section] or {}
    table.insert(pending[section], chunk)
end

-- Frees the memory of sections that will not be read.
function Data.release(pattern)
    for section in pairs(pending) do
        if section:find(pattern) then
            pending[section] = nil
        end
    end
end

-- Entries learnt while playing only fill gaps: the shipped data always wins.
local function fill(result, entries)
    for key, value in pairs(entries or {}) do
        if not result[key] or result[key].new then
            result[key] = value
        end
    end
end

function Data.extend(section, entries)
    extra[section] = extra[section] or {}
    for key, value in pairs(entries) do
        extra[section][key] = value
    end
    if built[section] then
        fill(built[section], entries)
        Data.revision = Data.revision + 1
    end
end

-- English names over the Spanish data: a field replaces the entry's, bosses are listed in order.
local function rename(result, names)
    for id, fields in pairs(names) do
        local entry = result[id]
        if type(entry) == "string" then
            result[id] = fields
        elseif entry then
            for field, value in pairs(fields) do
                if field ~= "bosses" then
                    entry[field] = value
                end
            end
            for index, name in ipairs(fields.bosses or {}) do
                if entry.b and entry.b[index] then
                    entry.b[index].n = name
                end
            end
        end
    end
end

function Data.get(section)
    local result = built[section]
    if not result then
        result = {}
        for _, chunk in ipairs(pending[section] or {}) do
            -- A damaged block only loses its own entries, never the whole window.
            local ok, entries = pcall(chunk)
            if ok then
                for key, value in pairs(entries) do
                    result[key] = value
                end
            end
        end
        if ns.language == "en" and not section:find("^en_") then
            rename(result, Data.get("en_" .. section))
        end
        fill(result, extra[section])
        pending[section], built[section] = nil, result
    end
    return result
end
