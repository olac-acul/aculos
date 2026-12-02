--!nonstrict
-- The aculOs commands in the launcher (Mod+Space), to find one by typing. They show up in the launcher's global
-- search next to the apps, and after the /aculos prefix. Browsing the whole list, with its groups and the keyboard
-- shortcuts, is the job of the aculOs panel (Mod+?): an empty /aculos only offers to open it. The keys are left out
-- of the search (they would flood it; the panel's Keys tab lists them). "try <name>" tries a program,
-- "save <name>" saves the screen layout.

local shared = require("./shared.luau")

local MAX_RESULTS = 15

local index = {}        -- result id -> entry, rebuilt at every query
local lastQuery = nil   -- to show the results again when the list arrives

local function tr(key, args)
  return shared.tr(key, args)
end

local function row(group, entry)
  index[entry.key] = entry
  local subtitle = entry.command
  if entry.shortcut then
    subtitle = subtitle .. "   ·   " .. entry.shortcut
  end
  return { id = entry.key, title = entry.title, subtitle = subtitle, glyph = entry.glyph or group.glyph or "terminal-2" }
end

local function results(query)
  local text = noctalia.string.trim(tostring(query or ""))
  index = {}
  if text == "" then
    return { { id = "panel", title = tr("launcher.open_panel"), subtitle = tr("launcher.open_panel_hint"),
      glyph = "list-search" } }
  end
  local typed = shared.typed(text)
  if typed ~= nil then
    return { row({}, typed) }
  end
  local groups, err, loaded = shared.groups()
  if err ~= nil then
    return { { id = "error", title = tr("title"), subtitle = err, glyph = "alert-triangle" } }
  end
  if not loaded then
    return { { id = "loading", title = tr("loading"), subtitle = "", glyph = "loader" } }
  end
  local matches, order = {}, 0
  for _, g in ipairs(groups) do
    if g.id ~= "keys" then
      for _, entry in ipairs(g.entries) do
        order += 1
        local score = shared.score(text, g, entry)
        if score ~= nil then
          table.insert(matches, { group = g, entry = entry, score = score, order = order })
        end
      end
    end
  end
  table.sort(matches, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return a.order < b.order
  end)
  local rows = {}
  for i = 1, math.min(#matches, MAX_RESULTS) do
    table.insert(rows, row(matches[i].group, matches[i].entry))
  end
  return rows
end

function onQuery(query)
  lastQuery = query
  if noctalia.string.trim(tostring(query or "")) == "" then
    shared.refresh(function()   -- the list may have changed (a theme, a new key): ready for the next keystroke
      if lastQuery ~= nil then
        launcher.setResults(lastQuery, results(lastQuery))
      end
    end)
  end
  launcher.setResults(query, results(query))
end

function onActivate(id)
  if id == "panel" then
    noctalia.togglePanel(shared.PANEL_ID)
    return
  end
  local entry = index[id]
  if entry ~= nil then
    shared.activate(entry)
  end
end

shared.refresh(nil)
