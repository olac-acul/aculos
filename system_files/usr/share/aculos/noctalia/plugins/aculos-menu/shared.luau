--!nonstrict
-- Shared by the panel (Mod+?) and the launcher provider (/aculos): the command list, matching and running.
-- The list comes from "aculos-commands --json", which puts together the aculOs commands, the user's own groups, the
-- themes and the niri keys; it is loaded again every time the panel or the menu opens, and the last copy is used
-- meanwhile.

local M = {}

M.PANEL_ID = "aculos/menu:panel"

local groups = {}       -- { id, title, glyph, entries = { { key, title, command, action, copy, shortcut } } }
local loadError = nil
local loaded = false
local waiting = {}      -- callbacks to call when the list arrives

function M.tr(key, args)
  return noctalia.tr(key, args)
end

-- The aculOs logo (/usr/share/aculos/logo/aculos-logo.svg), 35 x 7 pixels: "#" the letters, "o" the square O.
-- Drawn with boxes rather than loaded from the SVG, so that it takes the theme colors: the letters in the text
-- color, the O in the accent color. pixel: the size of one pixel; onlyO: just the square O (7 x 7), for a vertical
-- bar.
local LOGO = {
  "                  ##  ooooooo      ",
  "                   #  o     o      ",
  " ###   #### #   #  #  o     o  ####",
  "    # #     #   #  #  o     o #    ",
  " #### #     #   #  #  o     o  ### ",
  "#   # #     #   #  #  o     o     #",
  " ####  ####  #### ### ooooooo #### ",
}
local LOGO_FILL = { ["#"] = "on_surface", o = "primary" }

function M.logo(pixel, onlyO)
  local rows = {}
  for y, full in ipairs(LOGO) do
    local line = onlyO and string.sub(full, 23, 29) or full
    local runs = {}
    local x = 1
    while x <= #line do
      local c = string.sub(line, x, x)
      local n = 1
      while string.sub(line, x + n, x + n) == c do
        n += 1
      end
      table.insert(runs, ui.box({ width = n * pixel, height = pixel, fill = LOGO_FILL[c] }))
      x += n
    end
    table.insert(rows, ui.row({ key = "logo-" .. y, gap = 0 }, runs))
  end
  return ui.column({ key = "logo", gap = 0 }, rows)
end

function M.groups()
  return groups, loadError, loaded
end

-- Loads the list again; onDone() runs when it is there (also when loading failed).
function M.refresh(onDone)
  if onDone ~= nil then
    table.insert(waiting, onDone)
  end
  if #waiting > 1 then
    return -- a load is already running: its end calls everybody
  end
  noctalia.runAsync({ "aculos-commands", "--json" }, function(r)
    local decoded = r and r.exitCode == 0 and noctalia.json.decode(r.stdout or "") or nil
    if type(decoded) == "table" and type(decoded.groups) == "table" then
      groups = decoded.groups
      loadError = nil
    else
      loadError = M.tr("error.load")
    end
    loaded = true
    local callbacks = waiting
    waiting = {}
    for _, f in ipairs(callbacks) do
      f()
    end
  end, 15000)
end

-- Score of an entry for a query (higher is better), nil when it does not match. An empty query matches everything.
function M.score(query, group, entry)
  if query == "" then
    return 0
  end
  local best = nil
  for _, text in ipairs({ entry.title, entry.command or "", entry.shortcut or "", group.title .. " " .. entry.title }) do
    local s = noctalia.fuzzyScore(query, text)
    if s ~= nil and (best == nil or s > best) then
      best = s
    end
  end
  return best
end

-- Entries typed in the search box: "try <name>" tries a program, "save <name>" saves the screen layout.
function M.typed(query)
  local text = noctalia.string.trim(query or "")
  local name = string.match(text, "^[Tt]ry%s+(%S+)$")
  if name then
    return { key = "typed:try", title = M.tr("typed.try", { name = name }), command = "aculos try " .. name,
      action = "hold", glyph = "flask" }
  end
  name = string.match(text, "^[Ss]ave%s+(%S+)$")
  if name then
    return { key = "typed:save", title = M.tr("typed.save", { name = name }),
      command = "aculos display save " .. name, action = "notify", glyph = "device-floppy" }
  end
  return nil
end

-- What happens on Enter or click, as a short word for the rows: open, copy, run…
function M.hint(entry)
  return M.tr("hint." .. (entry.action or "terminal"))
end

local function shellQuote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

function M.activate(entry)
  local action, cmd = entry.action or "terminal", entry.command or ""
  if action == "none" or cmd == "" then
    return
  elseif action == "copy" then
    local text = entry.copy or cmd
    noctalia.copyToClipboard(text, "text/plain;charset=utf-8")
    noctalia.notify(M.tr("title"), M.tr("copied", { command = text }))
  elseif action == "panel" then
    noctalia.togglePanel(cmd)
  elseif action == "spawn" then
    noctalia.runAsync({ "sh", "-c", cmd })
  elseif action == "notify" then
    noctalia.runAsync({ "sh", "-c", cmd }, function(r)
      local out = r and noctalia.string.trim((r.stdout or "") .. "\n" .. (r.stderr or "")) or ""
      if r and r.exitCode == 0 then
        noctalia.notify(entry.title, out)
      else
        noctalia.notifyError(entry.title, out)
      end
    end, 120000)
  elseif action == "hold" then
    noctalia.runInTerminal(cmd .. "; printf '\\n%s ' " .. shellQuote(M.tr("press_enter")) .. "; read -r _")
  else
    noctalia.runInTerminal(cmd)
  end
end

return M
