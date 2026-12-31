-- Loads addon files the way the game does: every file receives (addonName, namespace).
local support = {}

function support.tocFiles()
    local files = {}
    for line in io.lines("Joby/Joby.toc") do
        line = line:gsub("%s+$", "")
        if line ~= "" and line:sub(1, 1) ~= "#" then
            files[#files + 1] = "Joby/" .. line:gsub("\\", "/")
        end
    end
    return files
end

function support.load(files)
    local ns = {}
    for _, path in ipairs(files) do
        assert(loadfile(path))("Joby", ns)
    end
    return ns
end

return support
