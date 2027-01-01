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
    return page, content, scroll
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

local DEVELOPER_URL = "https://dogsouldev.github.io/Web/"

local function createThanks(parent, app)
    local wrapped = {}
    local stack = {}
    local body, gryphons, content, scroll

    -- The card is only as tall as its contents, so there is no empty black to scroll through.
    local function layout()
        local width = scroll:GetWidth()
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

        local cardHeight = 20 + 20 -- top and bottom padding
        for _, item in ipairs(stack) do
            local region = item.region
            cardHeight = cardHeight + item.gap
                + (region.GetStringHeight and region:GetStringHeight() or region:GetHeight())
        end
        body:SetHeight(cardHeight)
        local height = scroll:GetHeight()
        content:SetHeight(math.max(cardHeight + 16, height))
        if scroll.ScrollBar then
            scroll.ScrollBar:SetShown(cardHeight + 16 > height)
        end
    end

    local page
    page, content, scroll = createScrollPage(parent, 1, function()
        layout()
    end)
    stoneBackground(page)
    gryphons = gryphonPair(page)

    body = CreateFrame("Frame", nil, content)
    body:SetSize(440, 1)
    body:SetPoint("CENTER")
    local border = CreateFrame("Frame", nil, body, "DialogBorderDarkTemplate")
    border:SetAllPoints()

    local icon = body:CreateTexture(nil, "ARTWORK")
    icon:SetSize(56, 56)
    icon:SetPoint("TOP", 0, -20)
    icon:SetTexture(Widgets.ICON)
    stack[1] = { region = icon, gap = 0 }

    local previous = icon
    local function place(region, gap)
        region:SetPoint("TOP", previous, "BOTTOM", 0, -gap)
        previous = region
        stack[#stack + 1] = { region = region, gap = gap }
        return region
    end
    local function add(font, text, gap)
        return place(Widgets.text(body, font, text), gap)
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
    emblem:SetTexture("Interface\\Timer\\Alliance-Logo")
    place(emblem, 2)

    local message = add("GameFontNormalLarge", L.THANKS_MESSAGE, 6)
    wrapped[#wrapped + 1] = message

    local confirm, status
    local button = Widgets.button(body, L.REFRESH, 130, function()
        if ns.Game.inCombat() then
            status:SetText(L.REPAIR_COMBAT)
            return
        end
        status:SetText(L.REFRESH_HINT)
        confirm = confirm or Widgets.reloadConfirm(L.REPAIR_CONFIRM, function()
            app:repair()
        end)
        confirm:Show()
    end)
    place(button, 14)

    status = add("GameFontHighlightSmall", L.REFRESH_HINT, 8)
    wrapped[#wrapped + 1] = status

    local ask, link
    local developer = Widgets.button(body, L.DEVELOPER, 96, function()
        link = link or Widgets.link(page, L.DEVELOPER, DEVELOPER_URL)
        ask = ask or Widgets.confirm(page, L.DEVELOPER_CONFIRM, function()
            link:Show()
        end, L.YES, L.NO)
        link:Hide()
        ask:Show()
    end, 18, "GameFontNormalSmall")
    developer:SetPoint("TOPLEFT", 14, -14)

    local function dismiss()
        if ask then
            ask:Hide()
            link:Hide()
        end
        if confirm and confirm:IsShown() and not ns.Game.inCombat() then
            confirm:Hide()
        end
    end
    page:SetScript("OnHide", dismiss)
    page.update = function()
        dismiss()
        layout()
    end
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
        home = ns.HomePage.create(parent, app, catalog, createRow),
        professions = ns.ProfessionPage.create(parent, app, catalog),
        map = ns.MapPage.create(parent, app, catalog),
        dungeons = ns.DungeonPage.create(parent, app, catalog),
        camp = ns.CampPage.create(parent, app, catalog),
        jobs = ns.JobsPage.create(parent, app, catalog),
        thanks = createThanks(parent, app),
    }
end
