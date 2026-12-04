--!nonstrict
-- Shared by the panel (Mod+?), the launcher provider (/aculos) and the bar widget: the command list, matching and
-- running, and the logo.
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

-- The aculOs logo, 35 x 7 pixels, as one image: drawn with boxes it would show seams between the pixels at
-- fractional scales (1.25, 1.7). Noctalia's "aculos-logo" template (~/.config/noctalia/templates.toml) writes it in
-- the theme colors, the letters in the text color and the O in the accent color, to ~/.cache/aculos/logo-bar.svg
-- whenever the palette changes, then sends the event "logo" to the bar widget. ui.image reloads only when its path
-- changes, so each entry shows a copy under a new name (two names in turn). Without the template: the official logo,
-- with its own colors.
local LOGO_DARK = "/usr/share/aculos/logo/aculos-logo.svg"
local LOGO_LIGHT = "/usr/share/aculos/logo/aculos-logo-light.svg"
local LOGO_COPY = [[d="${XDG_CACHE_HOME:-$HOME/.cache}/aculos"; [ -s "$d/logo-bar.svg" ] || exit 1
cp -f "$d/logo-bar.svg" "$d/logo-$1-$2.svg" && printf %s "$d/logo-$1-$2.svg"]]
local logoPath = nil
local logoSlot = 0

-- The logo image, pixel: the size of one of its 35 x 7 pixels; shift: how far down to draw it (optional).
function M.logo(pixel, key, shift)
  return ui.image({ key = key or "logo", path = logoPath or (noctalia.isDarkMode() and LOGO_DARK or LOGO_LIGHT),
    width = 35 * pixel, height = 7 * pixel, fit = "contain", translateY = shift or 0 })
end

-- Takes the latest themed logo; onDone() runs when it is there. who: a name for this entry's copies (widget, panel).
function M.refreshLogo(who, onDone)
  logoSlot = logoSlot % 2 + 1
  noctalia.runAsync({ "sh", "-c", LOGO_COPY, "sh", who, tostring(logoSlot) }, function(r)
    if r and r.exitCode == 0 and (r.stdout or "") ~= "" then
      logoPath = r.stdout
    end
    if onDone ~= nil then
      onDone()
    end
  end, 5000)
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
