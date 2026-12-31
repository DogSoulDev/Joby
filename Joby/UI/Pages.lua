local _, ns = ...

local L, Widgets = ns.L, ns.Widgets

local Pages = {}
ns.Pages = Pages

local ROW_HEIGHT = 40

local function createRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_HEIGHT)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(32, 32)
    row.icon:SetPoint("LEFT")

    row.name = Widgets.text(row, "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)

    row.bar = CreateFrame("StatusBar", nil, row)
    -- Same art and colour as the skill bars of the game's character window.
    row.bar:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
    row.bar:SetStatusBarColor(0.25, 0.25, 0.75)
    row.bar:SetHeight(14)
    row.bar:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
    row.bar:SetPoint("BOTTOMRIGHT", -4, 5)

    local background = row.bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.6)

    local function border(left, right)
        local texture = row.bar:CreateTexture(nil, "OVERLAY")
        texture:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder")
        texture:SetTexCoord(left, right, 0.193548, 0.774193)
        texture:SetSize(9, 18)
        return texture
    end
    local first = border(0.007843, 0.043137)
    first:SetPoint("LEFT", -2, 0)
    local last = border(0.043137, 0.007843)
    last:SetPoint("RIGHT", 3, 0)
    local middle = border(0.113726, 0.14902)
    middle:SetPoint("TOPLEFT", first, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT")

    row.value = Widgets.text(row.bar, "GameFontHighlightSmall")
    row.value:SetPoint("CENTER")
    return row
end

-- List of the player's professions; returns a function that redraws it.
local function createProfessionList(parent, top)
    local container = CreateFrame("Frame", nil, parent)
    container:SetPoint("TOPLEFT", 20, top)
    container:SetPoint("BOTTOMRIGHT", -20, 10)

    local header = Widgets.text(container, "GameFontNormalLarge", L.PROFESSIONS_TITLE)
    header:SetPoint("TOPLEFT")

    local empty = Widgets.text(container, "GameFontHighlight", L.PROFESSIONS_EMPTY)
    empty:SetJustifyH("LEFT")

    local rows = {}
    local function arrange(row, index, scale)
        local y = -(28 + (index - 1) * (ROW_HEIGHT + 4)) * scale
        row:SetPoint("TOPLEFT", 0, y)
        row:SetPoint("TOPRIGHT", 0, y)
        row:SetHeight(ROW_HEIGHT * scale)
        row.icon:SetSize(32 * scale, 32 * scale)
        row.bar:SetHeight(14 * scale)
    end
    Widgets.responsive(function(scale)
        empty:SetPoint("TOPLEFT", 0, -28 * scale)
        empty:SetPoint("TOPRIGHT", 0, -28 * scale)
        for index, row in ipairs(rows) do
            arrange(row, index, scale)
        end
    end)
    return function(professions)
        empty:SetShown(#professions == 0)
        for index, profession in ipairs(professions) do
            local row = rows[index]
            if not row then
                row = createRow(container)
                arrange(row, index, Widgets.textScale())
                rows[index] = row
            end
            row.icon:SetTexture(profession.icon)
            row.name:SetText(profession.name)
            row.bar:SetMinMaxValues(0, math.max(profession.maxRank, 1))
            row.bar:SetValue(profession.rank)
            local bonus = profession.bonus > 0 and (" (+" .. profession.bonus .. ")") or ""
            row.value:SetText(profession.rank .. bonus .. " / " .. profession.maxRank)
            row:Show()
        end
        for index = #professions + 1, #rows do
            rows[index]:Hide()
        end
    end
end

-- Scrollable page, so nothing is cut off on small windows.
local function createScrollPage(parent, contentHeight, onWidth)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()

    local scroll = CreateFrame("ScrollFrame", nil, page, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -6)
    scroll:SetPoint("BOTTOMRIGHT", -22, 6)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, contentHeight)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, width, height)
        content:SetWidth(width)
        if onWidth then
            onWidth(width)
        end
        if scroll.ScrollBar then
            scroll.ScrollBar:SetShown(content:GetHeight() > height)
        end
    end)
    return page, content
end

local function stoneBackground(page)
    local stone = page:CreateTexture(nil, "BACKGROUND")
    stone:SetPoint("TOPLEFT", 3, -3)
    stone:SetPoint("BOTTOMRIGHT", -3, 3)
    stone:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    stone:SetHorizTile(true)
    stone:SetVertTile(true)
    stone:SetVertexColor(0.85, 0.7, 0.55)
end

-- The action bar's end caps, facing each other from the bottom corners.
local function gryphonPair(page)
    local pair = {}
    for index, corner in ipairs({ "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local gryphon = page:CreateTexture(nil, "ARTWORK")
        gryphon:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Human")
        gryphon:SetPoint(corner, index == 1 and 4 or -4, 4)
        if index == 2 then
            gryphon:SetTexCoord(1, 0, 0, 1)
        end
        pair[index] = gryphon
    end
    return pair
end

local DEVELOPER_URL = "https://github.com/DogSoulDev"

local function createThanks(parent, app)
    local wrapped = {}
    local body, gryphons
    local page, content = createScrollPage(parent, 576, function(width)
        local bodyWidth = math.max(240, math.min(440, width - 16))
        body:SetWidth(bodyWidth)
        for _, label in ipairs(wrapped) do
            label:SetWidth(bodyWidth - 40)
        end
        local art = math.floor(math.min((width - bodyWidth) / 2, 160))
        for _, gryphon in ipairs(gryphons) do
            gryphon:SetShown(art >= 64)
            gryphon:SetSize(math.max(art, 1), math.max(art, 1))
        end
    end)
    stoneBackground(page)
    gryphons = gryphonPair(page)

    body = CreateFrame("Frame", nil, content)
    body:SetSize(440, 560)
    body:SetPoint("TOP", 0, -8)
    local border = CreateFrame("Frame", nil, body, "DialogBorderDarkTemplate")
    border:SetAllPoints()

    local icon = body:CreateTexture(nil, "ARTWORK")
    icon:SetSize(56, 56)
    icon:SetPoint("TOP", 0, -20)
    icon:SetTexture(Widgets.ICON)

    local previous = icon
    local function add(font, text, gap)
        local label = Widgets.text(body, font, text)
        label:SetPoint("TOP", previous, "BOTTOM", 0, -gap)
        previous = label
        return label
    end

    add("GameFontNormalHuge", L.ADDON_NAME, 8)
    add("GameFontNormal", L.THANKS_CREATOR, 14)
    add("GameFontHighlightLarge", ns.CREATOR, 4)
    add("GameFontNormal", L.THANKS_GUILD, 14)
    local guild = add("GameFontHighlightLarge", ns.GUILD, 18)
    local standard = body:CreateTexture(nil, "ARTWORK")
    standard:SetSize(56, 56)
    standard:SetPoint("RIGHT", guild, "LEFT", -8, 0)
    standard:SetTexture(Widgets.STANDARD)
    add("GameFontNormal", L.THANKS_FACTION, 24)
    add("GameFontHighlightLarge", L.ALLIANCE, 4)

    local emblem = body:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(56, 56)
    emblem:SetPoint("TOP", previous, "BOTTOM", 0, -2)
    emblem:SetTexture("Interface\\Timer\\Alliance-Logo")
    previous = emblem

    local message = add("GameFontNormalLarge", L.THANKS_MESSAGE, 6)
    wrapped[#wrapped + 1] = message

    local confirm, status
    local button = Widgets.button(body, L.REFRESH, 130, function()
        if InCombatLockdown() then
            status:SetText(L.REPAIR_COMBAT)
            return
        end
        status:SetText(L.REFRESH_HINT)
        confirm = confirm or Widgets.reloadConfirm(L.REPAIR_CONFIRM, function()
            app:repair()
        end)
        confirm:Show()
    end)
    button:SetPoint("TOP", message, "BOTTOM", 0, -14)
    previous = button

    status = add("GameFontHighlightSmall", L.REFRESH_HINT, 8)
    wrapped[#wrapped + 1] = status
    wrapped[#wrapped + 1] = add("GameFontWhiteTiny", L.DEDICATION, 12)

    local ask, link
    local developer = Widgets.button(body, L.DEVELOPER, 74, function()
        link = link or Widgets.link(page, L.DEVELOPER, DEVELOPER_URL)
        ask = ask or Widgets.confirm(page, L.DEVELOPER_CONFIRM, function()
            link:Show()
        end, L.YES, L.NO)
        link:Hide()
        ask:Show()
    end, 18, "GameFontNormalSmall")
    developer:SetPoint("BOTTOM", 0, 14)

    local function dismiss()
        if ask then
            ask:Hide()
            link:Hide()
        end
        if confirm and confirm:IsShown() and not InCombatLockdown() then
            confirm:Hide()
        end
    end
    page:SetScript("OnHide", dismiss)
    page.update = function()
        dismiss()
        -- Larger lettering needs a taller card.
        local extra = (Widgets.textScale() - 1) * 300
        body:SetHeight(560 + extra)
        content:SetHeight(576 + extra)
    end
    return page
end

-- Cover picture, as large as the window allows while staying square, framed by the
-- game's own stone, gryphons and Alliance crest.
local function createHome(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    stoneBackground(page)

    local sides = {}
    for index, gryphon in ipairs(gryphonPair(page)) do
        local crest = page:CreateTexture(nil, "ARTWORK")
        crest:SetTexture("Interface\\Timer\\Alliance-Logo")
        sides[index] = { gryphon = gryphon, crest = crest }
    end

    local holder = CreateFrame("Frame", nil, page)
    holder:SetFrameLevel(page:GetFrameLevel() + 1)
    holder:SetPoint("CENTER")
    local cover = holder:CreateTexture(nil, "ARTWORK")
    cover:SetAllPoints()
    cover:SetTexture(Widgets.COVER)

    local function fit()
        local width, height = page:GetWidth(), page:GetHeight()
        if not (width and height and width > 0 and height > 0) then
            return
        end
        local side = math.max(1, math.min(width, height) - 24)
        holder:SetSize(side, side)
        local margin = (width - side) / 2 - 10
        local art = math.floor(math.min(margin, 160, height / 2))
        for index, pieces in ipairs(sides) do
            local direction = index == 1 and -1 or 1
            pieces.gryphon:SetShown(art >= 48)
            pieces.crest:SetShown(art >= 48)
            if art >= 48 then
                pieces.gryphon:SetSize(art, art)
                pieces.crest:SetSize(art * 0.75, art * 0.75)
                pieces.crest:ClearAllPoints()
                -- Centred in the free space beside the picture.
                pieces.crest:SetPoint("CENTER", page, "CENTER", direction * (width + side) / 4, height / 5)
            end
        end
    end
    page:SetScript("OnSizeChanged", fit)
    -- Also on every redraw, so the picture never keeps its file size and spills over the window.
    page.update = fit
    return page
end

local function createCompact(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page.update = createProfessionList(page, -16)
    return page
end

function Pages.create(parent, app)
    local catalog = ns.Catalog.new(ns.Data)
    return {
        compact = createCompact(parent),
        home = createHome(parent),
        map = ns.MapPage.create(parent, app, catalog),
        dungeons = ns.DungeonPage.create(parent, app, catalog),
        info = ns.InfoPage.create(parent, app, catalog),
        recipes = ns.RecipesPage.create(parent, app, catalog),
        learn = ns.LearnPage.create(parent, app, catalog),
        thanks = createThanks(parent, app),
    }
end
