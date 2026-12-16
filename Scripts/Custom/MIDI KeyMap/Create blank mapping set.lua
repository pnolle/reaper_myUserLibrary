-- @description MIDI KeyMap: Create blank mapping set
-- @version 1.0
-- @author koeHnik

local accepted, input = reaper.GetUserInputs(
  "Create blank MIDI KeyMap set",
  1,
  "Set name (without .txt):",
  "New Mapping"
)
if not accepted then
  return
end

local name = input:gsub("^%s+", ""):gsub("%s+$", "")
name = name:gsub("%.[Tt][Xx][Tt]$", "")
if name == "" or name == "." or name == ".."
  or name:find("/", 1, true)
  or name:find("\\", 1, true)
  or name:find(":", 1, true) then
  reaper.ShowMessageBox("Enter a non-empty set name without path separators.", "MIDI KeyMap", 0)
  return
end

local directory = reaper.GetResourcePath() .. "/Data/ix_keymaps"
local path = directory .. "/" .. name .. ".txt"
local existing = io.open(path, "rb")
if existing then
  existing:close()
  reaper.ShowMessageBox("A mapping set with that name already exists:\n" .. path, "MIDI KeyMap", 0)
  return
end

local file, err = io.open(path, "wb")
if not file then
  reaper.ShowMessageBox("Could not create the mapping set:\n" .. (err or path), "MIDI KeyMap", 0)
  return
end

local written, write_error = file:write(
  "// Note and CC Mapping file\n",
  "//\n",
  "// Note mappings: input_note = output_note\n",
  "//\n",
  "// CC mappings: cc input_channel input_cc = output_channel output_cc\n"
)
local closed, close_error = file:close()
if not written or not closed then
  os.remove(path)
  reaper.ShowMessageBox("Could not finish creating the mapping set:\n" .. (write_error or close_error or path), "MIDI KeyMap", 0)
  return
end

reaper.ShowMessageBox(
  "Created blank set:\n" .. path .. "\n\nSelect it in the FX Mapping File menu, then reload the mapping. If it is not listed yet, close and reopen the FX.",
  "MIDI KeyMap",
  0
)
