local _, ns = ...

local Widgets = ns.Widgets

-- The whole creature in 3D beside the pointer: easier to recognise than its face. The game
-- draws it, so no picture is shipped.
local Preview = {}
ns.Preview = Preview

local WIDTH, MODEL, PAD, GAP = 220, 200, 12, 6
local frame

local function build()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("TOOLTIP")
    frame:SetClampedToScreen(true)
    local border = CreateFrame("Frame", nil, frame, "DialogBorderDarkTemplate")
    border:SetAllPoints()
    -- Above the background of the border.
    local content = CreateFrame("Frame", nil, frame)
    content:SetAllPoints()
    content:SetFrameLevel(border:GetFrameLevel() + 1)
    frame.title = Widgets.text(content, "GameFontNormal")
    frame.model = CreateFrame("PlayerModel", nil, content)
    frame.text = Widgets.text(content, "GameFontHighlightSmall")
    for _, label in ipairs({ frame.title, frame.text }) do
        label:SetJustifyH("CENTER")
        label:SetWordWrap(true)
    end
    -- Nothing tells a hidden or reused row that the pointer has left it.
    frame:SetScript("OnUpdate", function()
        local creature = frame.current()
        if not frame.owner:IsVisible() or not creature or creature.c ~= frame.shownId then
            frame:Hide()
        end
    end)
end

-- `current` returns the creature the owner stands for now; `lines` go under the model.
function Preview.show(owner, current, lines)
    local creature = current()
    if not frame then
        build()
    end
    frame.owner, frame.current, frame.shownId = owner, current, creature.c
    local scale = Widgets.textScale()
    local width, inner = WIDTH * scale, WIDTH * scale - 2 * PAD
    local written = {}
    for _, line in ipairs(lines) do
        if line ~= "" then
            written[#written + 1] = line
        end
    end

    frame.title:SetWidth(inner)
    frame.title:SetText(creature.name)
    frame.title:ClearAllPoints()
    frame.title:SetPoint("TOP", 0, -PAD)
    local top = PAD + (frame.title:GetStringHeight() or 14) + GAP
    frame.model:SetSize(inner, MODEL * scale)
    frame.model:ClearAllPoints()
    frame.model:SetPoint("TOP", 0, -top)
    top = top + MODEL * scale + GAP
    frame.text:SetWidth(inner)
    frame.text:SetText(table.concat(written, "\n"))
    frame.text:ClearAllPoints()
    frame.text:SetPoint("TOP", 0, -top)
    frame:SetSize(width, top + (frame.text:GetStringHeight() or 12) + PAD)
    frame:ClearAllPoints()
    -- Towards the side of the screen with more room, so that it does not cover its owner.
    local x = owner.GetCenter and owner:GetCenter()
    if x and x * owner:GetEffectiveScale() > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2 then
        frame:SetPoint("TOPRIGHT", owner, "TOPLEFT", -8, 0)
    else
        frame:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
    end
    frame:Show()

    -- Set once shown: a hidden model does not load.
    frame.model:ClearModel()
    local display = ns.Game.displayId(creature)
    if display then
        frame.model:SetDisplayInfo(display)
    else
        frame.model:SetCreature(creature.c)
    end
end

function Preview.hide(owner)
    if frame and frame.owner == owner then
        frame:Hide()
    end
end
