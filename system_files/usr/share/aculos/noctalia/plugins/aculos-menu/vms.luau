--!nonstrict
-- Virtual machines: the disposable Fedora VMs of aculos-vm (opened by "aculos-vm panel", the launcher entry, and
-- from the aculOs menu). The list comes from "aculos-vm list --json" and is read again every two seconds while the
-- panel is open, so a VM shows as off once its window is closed and a base being prepared shows as ready.
-- New and Open start the window through systemd-run: it outlives the panel, and one unit per VM means a second
-- Open of a VM whose window is already there does nothing. Duplicate and Delete run and the list follows; Delete
-- asks first, in place of the buttons. New and Rename ask for the name there too (New suggests the next fedora-N, so
-- Enter right away is enough). Without a base the panel offers to prepare it (aculos-vm base in a terminal, about
-- 15 minutes, once).
-- Keys: Up/Down move, Enter opens (or confirms), F2 renames, Escape closes. No letter keys: captured keys do not
-- reach the name box.

local vms = {}          -- { name, state, running, size }
local hasBase = false
local building = false
local loaded = false
local loadError = nil
local loading = false
local current = 1       -- the highlighted row
local confirming = nil  -- name of the VM waiting for "Delete" to be confirmed
local busy = nil        -- what is running now, shown under the list
local failure = nil     -- the last command that failed, with its message
local naming = nil      -- { mode = "new" | "rename", old = name, value = text }: the name box in place of the buttons
local sinceLoad = 0

local REFRESH_MS = 2000

local render

local function tr(key, args)
  return noctalia.tr("vms." .. key, args)
end

local function selected()
  return vms[current]
end

local function load()
  if loading then
    return
  end
  loading = true
  noctalia.runAsync({ "aculos-vm", "list", "--json" }, function(r)
    loading = false
    sinceLoad = 0
    local data = r and r.exitCode == 0 and noctalia.json.decode(r.stdout or "") or nil
    loaded = true
    if type(data) ~= "table" then
      loadError = tr("error")
      render()
      return
    end
    loadError = nil
    local name = selected() and selected().name or nil
    vms = data.vms or {}
    hasBase = data.base == true
    building = data.building == true
    current = 1
    for i, vm in ipairs(vms) do   -- keep the highlight on the same VM
      if vm.name == name then
        current = i
      end
    end
    if confirming ~= nil and not (selected() and selected().name == confirming) then
      confirming = nil
    end
    render()
  end, 15000)
end

local function output(r)
  return r and noctalia.string.trim((r.stderr or "") .. "\n" .. (r.stdout or "")) or ""
end

-- Runs aculos-vm with these arguments; label: what to show meanwhile; then(r): on success.
local function run(args, label, after)
  busy, failure = label, nil
  render()
  local argv = { "aculos-vm" }
  for _, a in ipairs(args) do
    table.insert(argv, a)
  end
  noctalia.runAsync(argv, function(r)
    busy = nil
    if r and r.exitCode == 0 then
      if after ~= nil then
        after(r)
      end
    else
      failure = output(r)
    end
    load()
  end, 120000)
end

-- The window of a VM, in a unit of its own: closing it shuts the VM down (aculos-vm open).
local function show(name)
  noctalia.runAsync({ "systemd-run", "--user", "--collect", "--quiet", "--unit=aculos-vm-open-" .. name,
    "--setenv=WAYLAND_DISPLAY", "aculos-vm", "open", name })
  panel.close()
end

-- The next free fedora-N among the VMs in the list (aculos-vm refuses a name that is taken anyway).
local function suggestion()
  local taken = {}
  for _, vm in ipairs(vms) do
    taken[vm.name] = true
  end
  local n = 1
  while taken["fedora-" .. n] do
    n = n + 1
  end
  return "fedora-" .. n
end

function onNew()
  if not hasBase or building or busy then
    return
  end
  confirming, failure = nil, nil
  naming = { mode = "new", value = suggestion() }
  render()
end

function onRename()
  local vm = selected()
  if vm and not busy and not vm.running then
    confirming, failure = nil, nil
    naming = { mode = "rename", old = vm.name, value = vm.name }
    render()
  end
end

function onNameChanged(value)
  if naming then
    naming.value = value
  end
end

function onNameCancel()
  naming = nil
  render()
end

function onNameSubmit()
  local n = naming
  if n == nil then
    return
  end
  local name = noctalia.string.trim(n.value or "")
  if name == "" then
    return
  end
  naming = nil
  if n.mode == "new" then
    run({ "new", name, "--no-open" }, tr("making"), function(r)
      local made = string.match(r.stdout or "", "made (%S+)")
      if made then
        show(made)
      end
    end)
  elseif name ~= n.old then
    run({ "rename", n.old, name }, tr("renaming", { name = n.old }), function()
      for i, vm in ipairs(vms) do   -- the highlight follows the VM under its new name
        if vm.name == n.old then
          vm.name = name
          current = i
        end
      end
    end)
  else
    render()
  end
end

function onShow()
  local vm = selected()
  if vm and not busy then
    show(vm.name)
  end
end

function onDuplicate()
  local vm = selected()
  if vm and not busy then
    run({ "duplicate", vm.name }, tr("duplicating", { name = vm.name }))
  end
end

function onAskDelete()
  local vm = selected()
  if vm and not busy then
    confirming = vm.name
    render()
  end
end

function onKeep()
  confirming = nil
  render()
end

function onDelete()
  local name = confirming
  confirming = nil
  if name then
    run({ "delete", name }, tr("deleting", { name = name }))
  end
end

function onBase()
  noctalia.runInTerminal("aculos-vm base; printf '\\n%s ' '" .. noctalia.tr("press_enter"):gsub("'", "'\\''") .. "'; read -r _")
  panel.close()
end

function onFolder()
  noctalia.runAsync({ "sh", "-c", 'mkdir -p "$HOME/VM" && exec xdg-open "$HOME/VM"' })
  panel.close()
end

local function vmRow(i, vm)
  local here = i == current
  return ui.row({
    key = "vm-" .. vm.name, gap = 12, align = "center", paddingH = 12, paddingV = 8,
    fill = here and "primary/0.14" or nil, border = here and "primary" or nil, borderWidth = here and 1 or nil,
    onClick = function()
      current = i
      if confirming ~= vm.name then
        confirming = nil
      end
      if naming and naming.mode == "rename" and naming.old ~= vm.name then
        naming = nil
      end
      render()
    end,
  }, {
    ui.glyph({ name = "device-desktop", size = 18, color = vm.running and "primary" or "on_surface_variant" }),
    ui.label({ text = vm.name, color = "on_surface", maxLines = 1, flexGrow = 1 }),
    ui.label({ text = vm.running and tr("running") or tr("off"), color = vm.running and "primary" or "on_surface_variant",
      fontSize = 12 }),
    ui.label({ text = vm.size or "", color = "on_surface_variant", fontSize = 12 }),
  })
end

local function actions()
  local vm = selected()
  if naming ~= nil then
    return ui.row({ gap = 8, align = "center" }, {
      ui.label({ text = naming.mode == "new" and tr("name_new") or tr("name_rename", { name = naming.old }),
        color = "on_surface_variant" }),
      ui.input({ key = "name-" .. naming.mode, value = naming.value, focus = true, flexGrow = 1,
        onChange = "onNameChanged", onSubmit = "onNameSubmit" }),
      ui.button({ key = "name-cancel", text = tr("cancel"), variant = "ghost", onClick = "onNameCancel" }),
      ui.button({ key = "name-ok", text = naming.mode == "new" and tr("make") or tr("rename"), variant = "primary",
        onClick = "onNameSubmit" }),
    })
  end
  if confirming ~= nil then
    return ui.row({ gap = 8, align = "center" }, {
      ui.label({ text = tr("confirm", { name = confirming }), color = "error", flexGrow = 1 }),
      ui.button({ key = "keep", text = tr("keep"), variant = "ghost", onClick = "onKeep" }),
      ui.button({ key = "delete-yes", text = tr("delete"), variant = "primary", onClick = "onDelete" }),
    })
  end
  if not hasBase then
    return ui.row({ gap = 8, justify = "end" }, {
      ui.button({ key = "base", text = building and tr("building_short") or tr("base"), variant = "primary",
        enabled = loaded and not building, onClick = "onBase" }),
    })
  end
  local idle = busy == nil
  return ui.row({ gap = 8, align = "center" }, {
    ui.button({ key = "new", glyph = "plus", text = tr("new"), variant = "primary", enabled = idle and not building,
      onClick = "onNew" }),
    ui.spacer({ flexGrow = 1 }),
    ui.button({ key = "delete", glyph = "trash", text = tr("delete"), variant = "ghost", enabled = idle and vm ~= nil,
      onClick = "onAskDelete" }),
    ui.button({ key = "rename", glyph = "pencil", text = tr("rename"), variant = "ghost",
      enabled = idle and vm ~= nil and not vm.running, onClick = "onRename" }),
    ui.button({ key = "duplicate", glyph = "copy", text = tr("duplicate"), variant = "ghost",
      enabled = idle and vm ~= nil, onClick = "onDuplicate" }),
    ui.button({ key = "show", glyph = "player-play", text = vm and vm.running and tr("show") or tr("open"),
      variant = "primary", enabled = idle and vm ~= nil, onClick = "onShow" }),
  })
end

render = function()
  local rows = {}
  if loadError then
    table.insert(rows, ui.label({ text = loadError, color = "error" }))
  elseif not loaded then
    table.insert(rows, ui.label({ text = tr("loading"), color = "on_surface_variant" }))
  elseif building then
    table.insert(rows, ui.label({ text = tr("building"), color = "on_surface_variant" }))
  elseif not hasBase then
    table.insert(rows, ui.label({ text = tr("no_base"), color = "on_surface_variant" }))
  elseif #vms == 0 then
    table.insert(rows, ui.label({ text = tr("none"), color = "on_surface_variant" }))
  end
  for i, vm in ipairs(vms) do
    table.insert(rows, vmRow(i, vm))
  end
  local status = {}
  if busy then
    table.insert(status, ui.label({ text = busy, color = "primary", fontSize = 12 }))
  elseif failure then
    table.insert(status, ui.label({ text = failure, color = "error", fontSize = 12, maxLines = 3 }))
  end
  panel.render(ui.column({ flexGrow = 1, gap = 12, align = "stretch" }, {
    ui.row({ align = "center", gap = 10 }, {
      ui.glyph({ name = "device-desktop", size = 22, color = "primary" }),
      ui.label({ text = tr("title"), fontSize = 16, fontWeight = "semibold", flexGrow = 1 }),
      ui.button({ key = "folder", glyph = "folder", text = "~/VM", variant = "ghost", onClick = "onFolder" }),
    }),
    ui.label({ text = tr("subtitle"), color = "on_surface_variant", fontSize = 12 }),
    ui.scroll({ key = "list", flexGrow = 1, gap = 4, revealKey = selected() and ("vm-" .. selected().name) or nil }, rows),
    ui.column({ gap = 4 }, status),
    actions(),
    ui.label({ text = tr("footer"), fontSize = 11, color = "on_surface_variant" }),
  }))
end

function onOpen()
  loaded, loadError, current, confirming, busy, failure, naming, sinceLoad = false, nil, 1, nil, nil, nil, nil, 0
  render()
  load()
  panel.setNeedsFrameTick(true)
end

function onFrameTick(deltaMs)
  sinceLoad = sinceLoad + (tonumber(deltaMs) or 0)
  if sinceLoad >= REFRESH_MS and busy == nil and naming == nil then
    sinceLoad = 0
    load()
  end
end

function onKey(chord, pressed)
  if not pressed or not loaded then
    return
  end
  if naming ~= nil then   -- the name box has the keyboard: only Enter means something here
    if chord == "Return" or chord == "KP_Enter" then
      onNameSubmit()
    end
    return
  end
  if chord == "up" then
    current = math.max(1, current - 1)
    confirming = nil
  elseif chord == "down" then
    current = math.max(1, math.min(#vms, current + 1))
    confirming = nil
  elseif chord == "Return" or chord == "KP_Enter" then
    if confirming then
      onDelete()
    elseif not hasBase then
      if not building then
        onBase()
      end
    elseif selected() then
      onShow()
    end
    return
  elseif chord == "F2" then
    onRename()
    return
  end
  render()
end
