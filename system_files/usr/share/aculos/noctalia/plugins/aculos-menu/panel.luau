--!nonstrict
-- The aculOs panel (Mod+?): every command of this machine, from "aculos-commands --json" (aculOs commands, the
-- user's own groups, themes, niri keys). A search box, one tab per group and the list by group; each command shows
-- its keyboard shortcut when it has one, and the Keys tab lists all the shortcuts. "panel-open aculos/menu:panel
-- keys" opens it on the Keys tab. "try <name>" and "save <name>" in the search box try a program or save the screen
-- layout. The All tab leaves out the keys until something is typed.
--
-- Up and Down move the selection, Left and Right switch tab (capture_keys in plugin.toml: they arrive here while the
-- search box keeps the typing; the price is no cursor movement in the short query). A held arrow repeats (our own
-- timer on frame ticks: the host sends repeats only from plugin_api 57). The list scrolls to keep the selection in
-- view (revealKey), and Enter or a click runs the entry, then closes the panel. The pointer moves the selection
-- too, but not right after a key: the rows scrolling under a still pointer must not steal the selection. The search
-- box keeps the keyboard: a click on a tab gives it back right away, and Tab is captured so that it cannot move the
-- focus to the buttons (it puts the focus back in the search box).

local shared = require("./shared.luau")

local groups = {}
local loadError = nil
local query = ""
local tab = "all"
local selectedKey = nil -- key of the selected entry; nil or gone = the first visible one
local radiusScale = 0.0
local closeButton = true
local revealHeader = nil -- a group heading to scroll into view instead of the selection (see moveSelection)

-- Held arrows: the first repeat after REPEAT_DELAY_MS, then one every REPEAT_INTERVAL_MS.
local REPEAT_DELAY_MS = 400
local REPEAT_INTERVAL_MS = 40
local HOVER_PAUSE_MS = 300 -- pointer hover ignored for this long after a key
local heldChord = nil
local heldMs = 0
local nextRepeatMs = 0
local lastKeyMs = 0
local searchFocus = 0 -- bumped to take the focus back: a fresh key makes a new search box, which grabs it

local render

local function tr(key, args)
  return shared.tr(key, args)
end

-- The groups to show for the current tab and query, each with its matching entries in list order. A typed entry
-- ("try <name>") comes first.
local function visibleGroups()
  local text = noctalia.string.trim(query)
  local out = {}
  local typed = shared.typed(text)
  if typed ~= nil then
    table.insert(out, { group = { id = "typed", title = tr("typed.group") }, entries = { typed } })
    return out
  end
  for _, group in ipairs(groups) do
    local shown = tab == group.id or (tab == "all" and (group.id ~= "keys" or text ~= ""))
    if shown then
      local entries = {}
      for _, entry in ipairs(group.entries) do
        if shared.score(text, group, entry) ~= nil then
          table.insert(entries, entry)
        end
      end
      if #entries > 0 then
        table.insert(out, { group = group, entries = entries })
      end
    end
  end
  return out
end

-- The entries in the order they are shown, for the selection.
local function visibleEntries()
  local out = {}
  for _, vg in ipairs(visibleGroups()) do
    for _, entry in ipairs(vg.entries) do
      table.insert(out, entry)
    end
  end
  return out
end

-- The selected entry and its index; the first visible entry when the selection is not among them.
local function selection()
  local list = visibleEntries()
  for i, entry in ipairs(list) do
    if entry.key == selectedKey then
      return entry, i, list
    end
  end
  return list[1], 1, list
end

local function run(entry)
  panel.close()
  shared.activate(entry)
end

local function tabButton(id, label)
  return ui.button({
    key = "tab-" .. id .. (tab == id and "-on" or ""),
    text = label,
    variant = tab == id and "primary" or "ghost",
    controlSize = "sm",
    onClick = function()
      tab = id
      selectedKey = nil
      revealHeader = nil
      searchFocus = searchFocus + 1 -- the click gave the focus to this button: back to the search box
      render()
    end,
  })
end

-- One row: title, then the command (or, in the Keys tab, the key), then the shortcut and what Enter does.
local function entryRow(entry, isKey, hovered)
  local fg = hovered and "surface" or "on_surface"
  local dim = hovered and "surface" or "on_surface_variant"
  local right = {}
  if not isKey and entry.shortcut then
    table.insert(right, ui.label({ text = entry.shortcut, color = dim, fontSize = 11 }))
  end
  if entry.action ~= "none" then
    table.insert(right, ui.label({ text = shared.hint(entry), color = dim, fontSize = 11 }))
  end
  local middle = isKey and entry.shortcut or entry.command
  local row = {
    -- a fixed-width row: a label alone takes its text width, so the commands would not line up
    ui.row({ width = 330, minWidth = 330 }, {
      ui.label({ text = entry.title, color = fg, maxLines = 1, flexGrow = 1 }),
    }),
    ui.label({ text = middle or "", color = hovered and "surface" or "primary", maxLines = 1, flexGrow = 1 }),
  }
  if #right > 0 then
    table.insert(row, ui.row({ gap = 10, align = "center" }, right))
  end
  return ui.row({
    key = entry.key,
    gap = 12,
    align = "center",
    padding = 5,
    paddingH = 12,
    fill = hovered and "primary" or nil,
    radius = 4 * radiusScale,
    onHover = "onRowHover",
    onClick = function()
      run(entry)
    end,
  }, row)
end

local function listView()
  if loadError ~= nil then
    return ui.column({ flexGrow = 1, gap = 6 }, {
      ui.label({ text = loadError, color = "error" }),
    })
  end
  local rows = {}
  local current = selection()
  local currentKey = current and current.key or nil
  for i, vg in ipairs(visibleGroups()) do
    if i > 1 then
      table.insert(rows, ui.spacer({ key = "space-" .. vg.group.id, height = 8 }))
    end
    table.insert(rows, ui.row({ key = "group-" .. vg.group.id, gap = 8, align = "center", paddingH = 4 }, {
      ui.label({ text = string.upper(vg.group.title), fontSize = 11, color = "on_surface_variant" }),
      ui.box({ height = 1, flexGrow = 1, fill = "outline/0.4" }),
    }))
    for _, entry in ipairs(vg.entries) do
      table.insert(rows, entryRow(entry, vg.group.id == "keys", entry.key == currentKey))
    end
  end
  if #rows == 0 then
    local _, _, loaded = shared.groups()
    table.insert(rows, ui.label({ text = tr(loaded and "empty" or "loading"), color = "on_surface_variant" }))
  end
  return ui.scroll({ key = "list", flexGrow = 1, gap = 2, revealKey = revealHeader or currentKey }, rows)
end

render = function()
  local header = {
    ui.label({ text = string.upper(tr("title")), fontSize = 16, fontWeight = "bold", color = "primary" }),
    ui.input({
      key = "query-" .. searchFocus,
      value = query,
      focus = true,
      flexGrow = 1,
      placeholder = tr("search_placeholder"),
      onChange = "onQueryChanged",
      onSubmit = "onRunSelected",
    }),
  }
  if closeButton then
    table.insert(header, ui.button({ key = "close", glyph = "close", variant = "ghost", onClick = "onClosePanel" }))
  end
  local tabs = { tabButton("all", tr("tab.all")) }
  for _, group in ipairs(groups) do
    table.insert(tabs, tabButton(group.id, group.title))
  end
  panel.render(ui.column({ flexGrow = 1, gap = 10, align = "stretch" }, {
    ui.row({ align = "center", gap = 12 }, header),
    ui.row({ align = "center", gap = 4 }, tabs),
    listView(),
    ui.label({ text = tr("footer"), fontSize = 11, color = "on_surface_variant" }),
  }))
end

-- Takes the list from shared (the last one loaded) and checks that the tab still exists.
local function takeGroups()
  local loaded
  groups, loadError, loaded = shared.groups()
  if not loaded then
    loadError = nil
  end
  local found = tab == "all"
  for _, group in ipairs(groups) do
    if group.id == tab then
      found = true
    end
  end
  if not found then
    tab = "all"
  end
end

function onOpen(context)
  radiusScale = noctalia.getSetting("shell.corner_radius_scale") or 0.0
  closeButton = noctalia.getSetting("shell.show_close_buttons") ~= false
  query = ""
  searchFocus = 0
  tab = (type(context) == "string" and context ~= "") and context or "all"
  selectedKey = nil
  revealHeader = nil
  heldChord = nil
  panel.setNeedsFrameTick(false)
  takeGroups()
  render()
  local wanted = tab
  shared.refresh(function()
    tab = wanted
    takeGroups()
    render()
  end)
end

function onQueryChanged(value)
  query = value
  selectedKey = nil
  revealHeader = nil
  render()
end

function onRunSelected(value)
  query = value
  local entry = selection()
  if entry ~= nil then
    run(entry)
  end
end

-- The tabs in order: "all", then the groups.
local function tabIds()
  local ids = { "all" }
  for _, group in ipairs(groups) do
    table.insert(ids, group.id)
  end
  return ids
end

local function wrap(index, count)
  return (index - 1) % count + 1
end

-- Left and Right: the next or previous tab, wrapping around; the list goes back to its top.
local function moveTab(delta)
  local ids = tabIds()
  local index = 1
  for i, id in ipairs(ids) do
    if id == tab then
      index = i
    end
  end
  tab = ids[wrap(index + delta, #ids)]
  selectedKey = nil
  local first = visibleGroups()[1]
  revealHeader = first and "group-" .. first.group.id or nil
end

-- Up and Down: the next or previous entry, wrapping around. Landing on the first entry of a group while going up,
-- or back on the very first entry, scrolls its group heading into view too.
local function moveSelection(delta)
  local _, index, list = selection()
  if #list == 0 then
    return
  end
  local target = wrap(index + delta, #list)
  selectedKey = list[target].key
  revealHeader = nil
  if delta < 0 or target == 1 then
    for _, vg in ipairs(visibleGroups()) do
      if vg.entries[1].key == selectedKey then
        revealHeader = "group-" .. vg.group.id
      end
    end
  end
end

local function step(chord)
  lastKeyMs = noctalia.nowMs()
  if chord == "left" or chord == "right" then
    moveTab(chord == "right" and 1 or -1)
  else
    moveSelection(chord == "down" and 1 or -1)
  end
end

-- The chords listed under capture_keys. A press moves once and starts the repeat timer, the release stops it.
-- The host's own repeats (repeated = true, plugin_api 57 and later) are ignored: the timer already does them.
function onKey(chord, pressed, repeated)
  if repeated then
    return
  end
  if chord == "tab" then
    if pressed then
      searchFocus = searchFocus + 1
      render()
    end
    return
  end
  if pressed then
    heldChord = chord
    heldMs = 0
    nextRepeatMs = REPEAT_DELAY_MS
    step(chord)
    panel.setNeedsFrameTick(true)
    render()
  elseif chord == heldChord then
    heldChord = nil
    panel.setNeedsFrameTick(false)
  end
end

function onFrameTick(deltaMs)
  if heldChord == nil then
    panel.setNeedsFrameTick(false)
    return
  end
  heldMs = heldMs + (tonumber(deltaMs) or 0)
  local steps = 0
  while heldMs >= nextRepeatMs do
    nextRepeatMs = nextRepeatMs + REPEAT_INTERVAL_MS
    steps = steps + 1
  end
  -- after a stall (a slow frame) move a few steps at most rather than jump far
  for _ = 1, math.min(steps, 3) do
    step(heldChord)
  end
  if steps > 0 then
    render()
  end
end

function onRowHover(state, key)
  if heldChord ~= nil or noctalia.nowMs() - lastKeyMs < HOVER_PAUSE_MS then
    return
  end
  if state == "true" and key ~= selectedKey then
    selectedKey = key
    revealHeader = nil
    render()
  end
end

function onClosePanel()
  panel.close()
end
