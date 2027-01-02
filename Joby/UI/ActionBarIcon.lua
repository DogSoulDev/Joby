local _, ns = ...

local Widgets = ns.Widgets

-- A macro can only wear one of the game's icons, so Joby's art is drawn over it on the bars.
local ActionBarIcon = {}
ns.ActionBarIcon = ActionBarIcon

-- The buttons of the game's own bars; replacement bar addons keep the macro's game icon.
local BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
    "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }
local EVENTS = { "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR", "UPDATE_MACROS" }
local RECOUNT = 1

function ActionBarIcon.create(app)
    local overlays = {}

    -- The bars are not redrawn by the window, so the request count keeps itself up to date.
    local function recount()
        local number = app:requestCount()
        for _, overlay in pairs(overlays) do
            overlay.count(number)
        end
    end

    local function add(button)
        -- Over the icon, under the key binding and the cooldown.
        local art = button:CreateTexture(nil, "ARTWORK", nil, 2)
        art:SetTexture(Widgets.SKILL)
        art:SetAllPoints(button.icon or button)
        local top = CreateFrame("Frame", nil, button)
        top:SetAllPoints()
        top:SetFrameLevel(button:GetFrameLevel() + 5)
        return { art = art, top = top, count = Widgets.countBadge(top) }
    end

    local function refresh()
        for _, bar in ipairs(BARS) do
            for index = 1, 12 do
                local button = _G[bar .. index]
                if button then
                    local ours = button.action ~= nil and ns.Game.isMacroSlot(button.action, "Joby")
                    local overlay = overlays[button]
                    if ours and not overlay then
                        overlay = add(button)
                        overlays[button] = overlay
                    end
                    if overlay then
                        overlay.art:SetShown(ours)
                        overlay.top:SetShown(ours)
                    end
                end
            end
        end
        recount()
    end

    local listener = CreateFrame("Frame")
    for _, event in ipairs(EVENTS) do
        pcall(listener.RegisterEvent, listener, event)
    end
    -- After the game's own buttons have changed their slot.
    listener:SetScript("OnEvent", function()
        ns.Game.later(0.1, refresh)
    end)
    local waited = 0
    listener:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited >= RECOUNT then
            waited = 0
            recount()
        end
    end)

    return { render = refresh }
end
