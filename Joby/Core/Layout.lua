local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.COMPACT = { width = 320, height = 420 }
-- What the tabs hang below the expanded window.
Layout.TAB_HEIGHT = 32
local COMPACT = { default = Layout.COMPACT, min = { width = 280, height = 400 }, max = { width = 480, height = 640 } }
local EXPANDED = {
    default = { width = 780, height = 540 },
    -- Wide enough for the whole row of tabs.
    min = { width = 700, height = 440 },
    max = { width = 1200, height = 800 },
}

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

-- Angle in degrees (0 to 360) of the point (x, y) seen from the centre (centerX, centerY).
function Layout.angle(centerX, centerY, x, y)
    return math.deg(math.atan2(y - centerY, x - centerX)) % 360
end

-- Offset from the centre of a circle for a given angle.
function Layout.orbit(angle, radius)
    local radians = math.rad(angle)
    return math.cos(radians) * radius, math.sin(radians) * radius
end

-- Larger lettering needs a larger window, so it only grows while that window fits the screen.
function Layout.textScale(wanted, screenWidth, screenHeight, scale)
    local fits = math.min(screenWidth / scale / EXPANDED.min.width,
        screenHeight / scale / (EXPANDED.min.height + Layout.TAB_HEIGHT))
    return clamp(wanted, 1, math.max(1, fits))
end

-- Size limits of a view, in its own (scaled) units, so the window always fits the screen.
function Layout.bounds(screenWidth, screenHeight, scale, compact, text)
    local limits = compact and COMPACT or EXPANDED
    local maxWidth = math.min(limits.max.width, math.floor(screenWidth / scale))
    local hanging = compact and 0 or Layout.TAB_HEIGHT
    local maxHeight = math.min(limits.max.height, math.floor(screenHeight / scale) - hanging)
    return math.min(math.floor(limits.min.width * (text or 1)), maxWidth),
        math.min(math.floor(limits.min.height * (text or 1)), maxHeight),
        maxWidth, maxHeight
end

function Layout.size(saved, screenWidth, screenHeight, scale, compact, text)
    local wanted = saved or (compact and COMPACT or EXPANDED).default
    local minWidth, minHeight, maxWidth, maxHeight =
        Layout.bounds(screenWidth, screenHeight, scale, compact, text)
    return clamp(wanted.width, minWidth, maxWidth), clamp(wanted.height, minHeight, maxHeight)
end

-- Cards of the home page: as many columns as stay readable, never more than three.
function Layout.cards(width, count, text, gap)
    text = text or 1
    local columns = clamp(math.floor((width + gap) / (220 * text + gap)), 1, math.max(1, math.min(count, 3)))
    local cardWidth = math.floor((width - (columns - 1) * gap) / columns)
    return columns, math.min(cardWidth, math.floor(310 * text))
end

-- Texture coordinates that cover an area with a picture of another shape without stretching it:
-- the sides are trimmed evenly, and height is lost mostly from the bottom.
function Layout.fill(width, height, aspect)
    local shape = width / math.max(height, 1)
    if shape > aspect then
        local shown = aspect / shape
        local top = (1 - shown) * 0.25
        return 0, 1, top, top + shown
    end
    local shown = shape / aspect
    local left = (1 - shown) / 2
    return left, left + shown, 0, 1
end

-- The picture of the home page sits above the cards and keeps at least half of the height; cards
-- that do not fit below it scroll. Returns its side and the height left to the cards.
function Layout.cover(width, height, cardsHeight)
    local area = math.min(cardsHeight, math.floor(height / 2) - 16)
    return math.max(1, math.min(width - 24, height - area - 24)), math.max(0, area)
end

-- Width of the list beside the map, growing with the window and the lettering.
function Layout.sidePanel(pageWidth, text)
    text = text or 1
    return clamp(math.floor(pageWidth * 0.32), math.floor(236 * text), math.floor(380 * text))
end
