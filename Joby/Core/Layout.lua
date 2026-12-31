local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.COMPACT = { width = 320, height = 420 }
local EXPANDED_DEFAULT = { width = 780, height = 540 }
local EXPANDED_MIN = { width = 640, height = 440 }
local EXPANDED_MAX = { width = 1200, height = 800 }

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

-- Size limits of the expanded window, in its own (scaled) units, so it always fits the screen.
function Layout.bounds(screenWidth, screenHeight, scale)
    local maxWidth = math.min(EXPANDED_MAX.width, math.floor(screenWidth / scale))
    local maxHeight = math.min(EXPANDED_MAX.height, math.floor(screenHeight / scale))
    return math.min(EXPANDED_MIN.width, maxWidth), math.min(EXPANDED_MIN.height, maxHeight),
        maxWidth, maxHeight
end

function Layout.expandedSize(saved, screenWidth, screenHeight, scale)
    local wanted = saved or EXPANDED_DEFAULT
    local minWidth, minHeight, maxWidth, maxHeight = Layout.bounds(screenWidth, screenHeight, scale)
    return clamp(wanted.width, minWidth, maxWidth), clamp(wanted.height, minHeight, maxHeight)
end
