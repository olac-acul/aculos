--!nonstrict
-- Which Firefox profiles to open: opened by "aculos-firefox" with no arguments (the Firefox entry of the launcher).
-- The profiles come from "aculos-firefox profiles"; the ones already open are shown as such. "Open" hands the
-- choice to "aculos-firefox open", which opens the missing ones and remembers it for the next time; their windows
-- end up as tabs of one niri column (aculos-firefox watch).
-- Keys: Up/Down move, Space (or the number of a profile) ticks it, Enter opens, Escape closes.

local profiles = {}   -- { name, path, colour, open }
local chosen = {}     -- name -> true
local current = 1     -- the highlighted row
local loaded = false
local loadError = nil

local function tr(key, args)
  return noctalia.tr("firefox." .. key, args)
end

local function render()
  local rows = {}
  if loadError then
    table.insert(rows, ui.label({ text = loadError, color = "error" }))
  elseif not loaded then
    table.insert(rows, ui.label({ text = tr("loading"), color = "on_surface_variant" }))
  elseif #profiles == 0 then
    table.insert(rows, ui.label({ text = tr("none"), color = "on_surface_variant" }))
  end
  for i, p in ipairs(profiles) do
    local on = chosen[p.name] == true
    local here = i == current
    table.insert(rows, ui.row({
      key = "profile-" .. p.name, gap = 12, align = "center", paddingH = 12, paddingV = 8,
      fill = here and "primary/0.14" or nil, border = here and "primary" or nil, borderWidth = here and 1 or nil,
      onClick = function()
        current = i
        chosen[p.name] = not on or nil
        render()
      end,
    }, {
      ui.label({ text = tostring(i), color = "on_surface_variant", fontSize = 12 }),
      ui.box({ width = 12, height = 12, fill = p.colour or "on_surface_variant" }),
      ui.label({ text = p.name, color = "on_surface", maxLines = 1, flexGrow = 1 }),
      ui.label({ text = p.open and tr("open_already") or "", color = "primary", fontSize = 12 }),
      ui.toggle({ key = "toggle-" .. p.name, checked = on, onChange = function(value)
        chosen[p.name] = (value == "true") or nil
        render()
      end }),
    }))
  end
  panel.render(ui.column({ flexGrow = 1, gap = 12, align = "stretch" }, {
    ui.row({ align = "center", gap = 10 }, {
      ui.glyph({ name = "brand-firefox", size = 22, color = "primary" }),
      ui.label({ text = tr("title"), fontSize = 16, fontWeight = "semibold", flexGrow = 1 }),
    }),
    ui.label({ text = tr("subtitle"), color = "on_surface_variant", fontSize = 12 }),
    ui.column({ gap = 4, flexGrow = 1 }, rows),
    ui.row({ gap = 8, justify = "end" }, {
      ui.button({ key = "cancel", text = tr("cancel"), variant = "ghost", onClick = function() panel.close() end }),
      ui.button({ key = "open", text = tr("open"), variant = "primary", enabled = loaded and next(chosen) ~= nil,
        onClick = "onOpenChosen" }),
    }),
    ui.label({ text = tr("footer"), fontSize = 11, color = "on_surface_variant" }),
  }))
end

function onOpenChosen()
  local argv = { "aculos-firefox", "open" }
  for _, p in ipairs(profiles) do   -- in the order of the list: the column keeps it
    if chosen[p.name] then
      table.insert(argv, p.name)
    end
  end
  if #argv > 2 then
    noctalia.runAsync(argv)
    panel.close()
  end
end

function onOpen()
  loaded, loadError, current = false, nil, 1
  render()
  noctalia.runAsync({ "aculos-firefox", "profiles" }, function(r)
    local data = r and r.exitCode == 0 and noctalia.json.decode(r.stdout or "") or nil
    loaded = true
    if type(data) ~= "table" then
      loadError = tr("error")
      render()
      return
    end
    profiles = data.profiles or {}
    chosen = {}
    local last = data.last or {}
    for _, name in ipairs(last) do
      chosen[name] = true
    end
    for _, p in ipairs(profiles) do
      if p.open or #last == 0 then   -- the open ones, and every profile the first time
        chosen[p.name] = true
      end
    end
    render()
  end)
end

function onKey(chord, pressed)
  if not pressed or not loaded then
    return
  end
  local p = profiles[current]
  if chord == "up" then
    current = math.max(1, current - 1)
  elseif chord == "down" then
    current = math.min(#profiles, current + 1)
  elseif chord == "space" and p then
    chosen[p.name] = not chosen[p.name] or nil
  elseif chord == "Return" or chord == "KP_Enter" then
    onOpenChosen()
    return
  else
    local n = tonumber(chord)
    if n and profiles[n] then
      current = n
      chosen[profiles[n].name] = not chosen[profiles[n].name] or nil
    end
  end
  render()
end
