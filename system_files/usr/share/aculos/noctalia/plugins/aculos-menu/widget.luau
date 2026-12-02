--!nonstrict
-- The aculOs logo in the bar, in place of Noctalia's control center button: a click opens the control center, a
-- right click the aculOs panel (every command and key, Mod+?), a middle click the launcher. The logo is an image in the
-- theme colors (see shared.luau); Noctalia's template sends "logo" when it writes a new one. On a vertical bar only a
-- square O is shown.

local shared = require("./shared.luau")

local PIXEL = 2

local function render()
  if barWidget.isVertical() then
    barWidget.render(ui.box({ width = 7 * PIXEL, height = 7 * PIXEL, border = "primary", borderWidth = PIXEL }))
  else
    barWidget.render(shared.logo(PIXEL))
  end
  barWidget.setTooltip(shared.tr("widget.tooltip"))
end

function onIpc(event)
  if event == "logo" then
    shared.refreshLogo("widget", render)
  end
end

function onClick()
  noctalia.togglePanel("control-center")
end

function onRightClick()
  noctalia.togglePanel(shared.PANEL_ID)
end

function onMiddleClick()
  noctalia.togglePanel("launcher")
end

function update()
  render()
end

render()
shared.refreshLogo("widget", render)
