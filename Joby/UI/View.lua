local _, ns = ...

local View = {}
ns.View = View

-- Creates every UI component lazily bound to the application and exposes a single render port.
function View.new()
    local view = {}
    local components

    function view.render(app)
        if not components then
            ns.Widgets.accessibility(app.settings)
            local window = ns.Window.create(app)
            components = {
                window,
                ns.Options.createPopup(app, window.frame),
                ns.Icon.create(app),
                ns.MiniButton.create(app),
                ns.ActionBarIcon.create(app),
            }
            ns.Options.createGamePanel(app)
            ns.Tooltips.install(app, ns.Catalog.new(ns.Data))
        end
        ns.Widgets.accessibility(app.settings)
        for _, component in ipairs(components) do
            component.render()
        end
    end

    return view
end
