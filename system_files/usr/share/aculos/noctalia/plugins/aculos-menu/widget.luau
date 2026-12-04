--!nonstrict
-- The aculOs logo in the bar, in place of Noctalia's control center button: a click opens the control center, a
-- right click the aculOs panel (every command and key, Mod+?), a middle click the launcher. The logo is an image in the
-- theme colors (see shared.luau); Noctalia's template sends "logo" when it writes a new one. It is 14 screen pixels high
-- at scale 1.25 (2 per square), a little taller than the digits of the workspaces: the image is drawn smooth, so at
-- any other size and screen scale its squares stay alike. On a vertical bar only a square O is shown.

local shared = require("./shared.luau")

local HEIGHT = 11.2   -- px of the bar: 14 screen pixels at scale 1.25, 2 per square
local PIXEL = 2     -- the square O of a vertical bar

-- The bar's scale (bar.default.scale) enlarges its widgets, the logo too: divided by it, the logo keeps its height
local function scale()
  local ok, value = pcall(function()
    return noctalia.getSetting("bar.default.scale")
  end)
  return (ok and type(value) == "number" and value > 0) and value or 1
end

local function render()
  local s = scale()
  if barWidget.isVertical() then
    local p = PIXEL / s
    barWidget.render(ui.box({ width = 7 * p, height = 7 * p, border = "primary", borderWidth = p }))
  else
    -- moved down (translateY: the same size, only drawn lower) to line up with the digits of the bar's font
    local offset = tonumber(noctalia.getConfig("logo_offset")) or 0
    barWidget.render(shared.logo(HEIGHT / 7 / s, nil, offset / s))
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
