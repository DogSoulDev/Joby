local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.COMPACT = { width = 320, height = 420 }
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

-- Size limits of a view, in its own (scaled) units, so the window always fits the screen.
function Layout.bounds(screenWidth, screenHeight, scale, compact)
    local limits = compact and COMPACT or EXPANDED
    local maxWidth = math.min(limits.max.width, math.floor(screenWidth / scale))
    local maxHeight = math.min(limits.max.height, math.floor(screenHeight / scale))
    return math.min(limits.min.width, maxWidth), math.min(limits.min.height, maxHeight),
        maxWidth, maxHeight
end

function Layout.size(saved, screenWidth, screenHeight, scale, compact)
    local wanted = saved or (compact and COMPACT or EXPANDED).default
    local minWidth, minHeight, maxWidth, maxHeight = Layout.bounds(screenWidth, screenHeight, scale, compact)
    return clamp(wanted.width, minWidth, maxWidth), clamp(wanted.height, minHeight, maxHeight)
end

-- Width of the list beside the map, growing with the window.
function Layout.sidePanel(pageWidth)
    return clamp(math.floor(pageWidth * 0.32), 236, 380)
end
