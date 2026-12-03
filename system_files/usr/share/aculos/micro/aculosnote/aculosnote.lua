VERSION = "1.0.0"

-- aculOs: the note of the drop-down terminal (aculos dropdown --note). It acts only on the file named by ACULOS_NOTE,
-- which aculos dropdown sets for that micro alone. Ctrl+Q saves the note, asks for its name (Enter keeps it, Esc goes
-- back to the note), renames the file and closes micro. A note left empty is not kept.
-- Linked into ~/.config/micro/plug/ by aculos dropdown.

local micro = import("micro")
local os = import("os")
local filepath = import("path/filepath")
local strings = import("strings")
local util = import("micro/util")

local renamed = false

local function isNote(bp)
    local note = os.Getenv("ACULOS_NOTE")
    return note ~= "" and bp.Buf.AbsPath == note
end

local function rename(bp, note, answer)
    local ext = filepath.Ext(note)
    local name = strings.TrimSpace(answer)
    if name == "" or name .. ext == filepath.Base(note) or name == filepath.Base(note) then
        return true
    end
    if strings.Contains(name, "/") then
        micro.InfoBar():Error("A note name cannot contain /")
        return false
    end
    if filepath.Ext(name) ~= ext then
        name = name .. ext
    end
    local target = filepath.Join(filepath.Dir(note), name)
    local _, missing = os.Stat(target)
    if missing == nil then
        micro.InfoBar():Error("There is already a note called " .. name)
        return false
    end
    local err = os.Rename(note, target)
    if err ~= nil then
        micro.InfoBar():Error("Could not rename the note: " .. err:Error())
        return false
    end
    return true
end

function preQuit(bp)
    if renamed or not isNote(bp) then
        return true
    end
    local note = bp.Buf.AbsPath
    if strings.TrimSpace(util.String(bp.Buf:Bytes())) == "" then
        os.Remove(note)   -- nothing written: no note
        renamed = true
        bp:ForceQuit()
        return false
    end
    if bp.Buf:Modified() then
        bp:Save()
    end
    local name = strings.TrimSuffix(filepath.Base(note), filepath.Ext(note))
    micro.InfoBar():Prompt("Note name (Enter keeps it, Esc goes back): ", name, "aculosnote", nil,
        function(answer, canceled)
            if canceled then
                return
            end
            if rename(bp, note, answer) then
                renamed = true
                bp:Quit()
            end
        end)
    return false
end
