local _, ns = ...

local L, Widgets, Format, Orders = ns.L, ns.Widgets, ns.Format, ns.Orders

-- The order sheet: who brings each material, the language, the money and the whisper to be sent.
local OrderSheet = {}
ns.OrderSheet = OrderSheet

local WIDTH, HEIGHT = 460, 540
local OPTION = 134
-- The payment choices, three to a row.
local MONEY = { "none", "free", "asktip", "tip", "price" }

-- Real links, so that the customer can look at each thing in their own game.
local function linked(catalog, itemId)
    return ns.Game.itemLink(itemId) or catalog:item(itemId).n
end

function OrderSheet.create(parent, app, catalog)
    local popup = Widgets.popup(parent, WIDTH, HEIGHT, L.ORDER_TITLE)
    popup:SetFrameLevel(parent:GetFrameLevel() + 20)

    Widgets.help(popup, L.ORDER_TITLE, L.HELP_ORDER):SetPoint("TOPRIGHT", -14, -12)

    local heading = Widgets.text(popup, "GameFontNormal")
    heading:SetPoint("TOPLEFT", 22, -38)
    heading:SetWidth(WIDTH - 44)
    heading:SetJustifyH("LEFT")

    local materials = ns.List.new(popup)
    materials.frame:SetPoint("TOPLEFT", 22, -60)
    materials.frame:SetPoint("BOTTOMRIGHT", popup, "TOPRIGHT", -22, -200)

    local preview = ns.List.new(popup)
    preview.frame:SetPoint("TOPLEFT", 22, -330)
    preview.frame:SetPoint("BOTTOMRIGHT", -22, 50)

    local request, order, messages, nextMessage
    local draw, send, language, amount
    local payments = {}

    local function words()
        return ns.Locales[order.language]
    end

    function draw(keepMessage)
        local rows = {}
        for index, material in ipairs(order.materials) do
            rows[index] = {
                text = material.count .. "x " .. material.label,
                sub = L.HAVE:format(material.have, material.count),
                button = { text = material.mine and L.ORDER_MINE or L.ORDER_THEIRS, width = 140,
                    onClick = function()
                        material.mine = not material.mine
                        draw()
                    end },
            }
        end
        materials:set(rows, L.ORDER_NO_MATERIALS, true)

        messages = Orders.craft(words(), order)
        if not keepMessage or nextMessage > #messages then
            nextMessage = 1
        end
        local lines = {}
        for index, message in ipairs(messages) do
            lines[index] = { text = message }
        end
        preview:set(lines, "", true)

        language:SetText(L.ORDER_LANGUAGE:format(order.language:upper()))
        for key, option in pairs(payments) do
            local text = L["ORDER_MONEY_" .. key:upper()]
            if key == order.money then
                option:SetText("|cff40ff40" .. text .. "|r")
                option:LockHighlight()
            else
                option:SetText(text)
                option:UnlockHighlight()
            end
        end
        amount:SetShown(order.money == "price")
        send:SetText(#messages > 1 and L.ORDER_SEND_PART:format(nextMessage, #messages) or L.ORDER_SEND)
    end

    -- Nothing to do until a request has been opened.
    local function button(text, width, onClick)
        return Widgets.button(popup, text, width, function()
            if order then
                onClick()
            end
        end)
    end

    local function everything(mine)
        for _, material in ipairs(order.materials) do
            material.mine = mine
        end
        draw()
    end

    local theirs = button(L.ORDER_ALL_THEIRS, 206, function()
        everything(false)
    end)
    theirs:SetPoint("TOPLEFT", 22, -208)
    button(L.ORDER_ALL_OWN, 206, function()
        everything(true)
    end):SetPoint("LEFT", theirs, "RIGHT", 4, 0)

    for index, key in ipairs(MONEY) do
        payments[key] = button(L["ORDER_MONEY_" .. key:upper()], OPTION, function()
            order.money = key
            draw()
        end)
        payments[key]:SetPoint("TOPLEFT", 22 + (index - 1) % 3 * (OPTION + 5),
            -238 - math.floor((index - 1) / 3) * 28)
    end

    amount = CreateFrame("EditBox", nil, popup, "InputBoxTemplate")
    amount:SetSize(70, 20)
    amount:SetPoint("LEFT", payments.price, "RIGHT", 14, 0)
    amount:SetAutoFocus(false)
    amount:SetNumeric(true)
    amount:SetMaxLetters(6)
    amount:SetScript("OnTextChanged", function(self, typed)
        if typed then
            order.gold = self:GetText()
            draw()
        end
    end)
    amount:SetScript("OnEscapePressed", function()
        popup:Hide()
    end)

    local note = Widgets.text(popup, "GameFontNormalSmall", L.ORDER_PREVIEW)
    note:SetPoint("TOPLEFT", 22, -306)
    language = button("", 130, function()
        order.language = order.language == "es" and "en" or "es"
        draw()
    end)
    language:SetPoint("TOPRIGHT", -22, -298)

    send = button("", 170, function()
        app:replyRequest(request, messages[nextMessage])
        nextMessage = nextMessage % #messages + 1
        draw(true)
    end)
    send:SetPoint("BOTTOMLEFT", 22, 16)
    local thanks = button(L.ORDER_THANK, 130, function()
        app:replyRequest(request, words().ORDER_THANKS)
        app:completeRequest(request, true)
    end)
    thanks:SetPoint("LEFT", send, "RIGHT", 8, 0)
    local close = Widgets.button(popup, L.CLOSE, 100, function()
        popup:Hide()
    end)
    close:SetPoint("BOTTOMRIGHT", -22, 16)

    -- A request for a recipe the character knows.
    function popup.open(wanted)
        request = wanted
        local recipe = catalog:recipe(request.recipeId)
        local item
        if recipe.m then
            item = linked(catalog, recipe.m)
        else
            item = ns.Game.spellLink(request.recipeId) or recipe.n
        end
        order = { item = item, materials = {}, money = "none", gold = "",
            language = Orders.language(request.text, ns.language) }
        local reagents = recipe.re or {}
        for index = 1, #reagents, 2 do
            local id, need = reagents[index], reagents[index + 1]
            local have = ns.Game.itemCount(id)
            order.materials[#order.materials + 1] = { name = linked(catalog, id), count = need, have = have,
                label = Format.quality(catalog:item(id)), mine = have >= need }
        end
        heading:SetText(ns.ContactBook.who(app, request.sender) .. " · "
            .. Format.recipeName(catalog, recipe))
        amount:SetText("")
        popup:Show()
        draw()
    end

    return popup
end
