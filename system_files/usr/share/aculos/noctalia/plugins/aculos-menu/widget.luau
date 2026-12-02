--!nonstrict
-- The aculOs logo in the bar, in place of Noctalia's control center button: a click opens the control center, a
-- right click the aculOs panel (every command and key, Mod+?), a middle click the launcher. On a vertical bar only
-- the square O is shown.

local shared = require("./shared.luau")

local PIXEL = 2

local function render()
  barWidget.render(shared.logo(PIXEL, barWidget.isVertical()))
  barWidget.setTooltip(shared.tr("widget.tooltip"))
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
