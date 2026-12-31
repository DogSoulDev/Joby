local _, ns = ...

local L, Format, Browser = ns.L, ns.Format, ns.Browser

-- Where each profession is learnt and raised to its next rank, and nothing else.
local LearnPage = {}
ns.LearnPage = LearnPage

local LEARNED_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local RANK_CAP = 75

local function rankName(step)
    return L.RANK_TITLE:format(L["RANK_" .. step], step * RANK_CAP)
end
LearnPage.rankName = rankName

-- The rank a profession can be raised to right now, if any.
function LearnPage.nextRank(catalog, profession)
    local step = math.floor((profession.maxRank or 0) / RANK_CAP) + 1
    local rank = profession.skillLine and catalog:ranks(profession.skillLine)[step]
    if rank and rank.req and profession.rank >= rank.req then
        return step
    end
end

local function requirements(rank)
    local parts = {}
    if rank.req then
        parts[#parts + 1] = L.SKILL_NEEDED:format(rank.req)
    end
    if rank.lvl then
        parts[#parts + 1] = L.NEEDS_LEVEL:format(rank.lvl)
    end
    if rank.cost and rank.t then
        parts[#parts + 1] = L.TRAIN_COST:format(Format.money(rank.cost))
    end
    return table.concat(parts, " · ")
end

function LearnPage.create(parent, app, catalog)
    local page = Browser.create(parent, app, 62, "learn")
    local selected, lastSkill, shownDetail, render

    local function trainerLines(rank)
        local here = ns.Game.playerMap()
        local lines = {}
        for index, npcId in ipairs(rank.t or {}) do
            local npc = catalog:entity("c" .. npcId)
            if npc then
                local line = Browser.sourceLine(app, catalog,
                    { kind = "trainer", key = "c" .. npcId, level = rank.tx and rank.tx[index] })
                line.near = line.location ~= nil and line.location.map == here
                line.order = index
                if npc.s then
                    line.sub = npc.s .. (line.sub ~= "" and (" · " .. line.sub) or "")
                end
                if line.near then
                    line.sub = Format.color("ff20ff20", L.IN_YOUR_ZONE) .. " · " .. line.sub
                    line.highlight = true
                end
                line.share = function()
                    ns.Game.writeChat(L.SHARE_SOURCE_TEXT:format(rankName(selected), npc.n
                        .. (line.location and line.location.zone and (" - " .. line.location.zone) or "")))
                end
                lines[#lines + 1] = line
            end
        end
        table.sort(lines, function(a, b)
            if a.near ~= b.near then
                return a.near
            end
            return a.order < b.order
        end)
        return lines
    end

    local function detail(rank)
        if not rank then
            return {}
        end
        local entries = { { text = rankName(selected), sub = requirements(rank), header = true } }
        local function add(line)
            entries[#entries + 1] = line
        end
        local trainers = trainerLines(rank)
        if #trainers > 0 then
            add({ text = L.TRAINERS .. " (" .. #trainers .. ")", header = true })
            for _, line in ipairs(trainers) do
                add(line)
            end
        end
        for _, itemId in ipairs(rank.i or {}) do
            local item = catalog:item(itemId)
            if item then
                add({ text = L.BOOK, header = true })
                add({
                    text = Format.quality(item),
                    sub = L.BOOK_HINT,
                    icon = ns.Game.itemIcon(itemId),
                    item = itemId,
                    onClick = function()
                        app:showOnMap({ item = itemId })
                    end,
                    share = function()
                        Browser.shareItem(itemId, item.n)
                    end,
                })
                local sources = catalog:itemSources(itemId)
                for _, source in ipairs(sources) do
                    add(Browser.sourceLine(app, catalog, source))
                end
                if #sources == 0 then
                    add({ text = L.NO_SOURCES })
                end
            end
        end
        for index, questId in ipairs(rank.q or {}) do
            if index == 1 then
                add({ text = L.SOURCE_QUEST, header = true })
            end
            add(Browser.sourceLine(app, catalog, { kind = "quest", quest = questId }))
        end
        if #entries == 1 then
            add({ text = L.NO_SOURCES })
        end
        return entries
    end

    function render()
        local profession = page.bar.update()
        local skill = profession and profession.skillLine
        if skill ~= lastSkill then
            lastSkill, selected = skill, nil
        end
        local ranks = skill and catalog:ranks(skill) or {}
        local learned = profession and math.floor((profession.maxRank or 0) / RANK_CAP) or 0
        if not selected and skill then
            selected = math.min(learned + 1, #ranks)
        end

        local entries = {}
        for step, rank in ipairs(ranks) do
            local known, following = step <= learned, step == learned + 1
            entries[step] = {
                text = rankName(step),
                sub = requirements(rank),
                right = known and Format.color("ff20ff20", L.RANK_LEARNED)
                    or following and Format.color("ffffd100", L.RANK_NEXT) or "",
                icon = known and LEARNED_ICON or Format.SOURCE_ICONS[rank.q and "quest" or "trainer"],
                dim = step > learned + 1,
                selected = step == selected,
                onClick = function()
                    selected = step
                    render()
                end,
            }
        end

        if not profession then
            page.status:SetText("")
        elseif learned >= #ranks then
            page.status:SetText(L.RANK_STATUS_TOP:format(profession.rank, profession.maxRank))
        else
            page.status:SetText(L.RANK_STATUS:format(profession.rank, profession.maxRank,
                rankName(learned + 1)))
        end
        page.list:set(entries, L.PROFESSIONS_EMPTY, true)
        page.detail:set(detail(ranks[selected]), L.PROFESSIONS_EMPTY, selected == shownDetail)
        shownDetail = selected
    end

    page.update = render
    return page
end
