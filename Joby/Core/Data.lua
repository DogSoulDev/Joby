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
        fill(result, extra[section])
        pending[section], built[section] = nil, result
    end
    return result
end
