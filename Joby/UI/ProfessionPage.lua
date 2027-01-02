local _, ns = ...

-- The professions tab: its views share the profession bar and take turns on screen.
local ProfessionPage = {}
ns.ProfessionPage = ProfessionPage

function ProfessionPage.create(parent, app, catalog)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    local views = {
        recipes = ns.RecipesPage.create(page, app, catalog),
        learn = ns.LearnPage.create(page, app, catalog),
        guide = ns.GuidePage.create(page, app, catalog),
    }
    page.views = views
    page.back = function()
        if app.listOpen then
            app:showList(false)
        end
    end
    page.reset = function()
        for _, view in pairs(views) do
            if view.reset then
                view.reset()
            end
        end
    end
    page.update = function(professions)
        for name, view in pairs(views) do
            local active = name == app.professionView
            view:SetShown(active)
            if active then
                view.update(professions)
            end
        end
    end
    return page
end
