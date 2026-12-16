-- @description MIDI KeyMap: Save selected note mapping
-- @version 1.0
-- @author koeHnik

local function show_error(message)
  reaper.ShowMessageBox(message, "MIDI KeyMap", 0)
end

local focused, track_number, _, fx_number = reaper.GetFocusedFX()
if focused ~= 1 then
  show_error("Focus the MIDI Map To Key v2 FX window before saving.")
  return
end

local track = track_number == 0 and reaper.GetMasterTrack(0)
  or reaper.GetTrack(0, track_number - 1)
if not track then
  show_error("Could not find the track containing the focused FX.")
  return
end

local _, fx_name = reaper.TrackFX_GetFXName(track, fx_number, "")
if not fx_name or not fx_name:find("MIDI Map To Key v2", 1, true) then
  show_error("The focused FX is not MIDI Map To Key v2.")
  return
end

local function find_parameter(name_fragment)
  local parameter_count = reaper.TrackFX_GetNumParams(track, fx_number)
  for parameter = 0, parameter_count - 1 do
    local ok, name = reaper.TrackFX_GetParamName(track, fx_number, parameter, "")
    if ok and name and name:find(name_fragment, 1, true) then
      return parameter
    end
  end
end

local file_parameter = find_parameter("Mapping File")
local input_parameter = find_parameter("Edit input note")
local output_parameter = find_parameter("Edit output note")
if not file_parameter or not input_parameter or not output_parameter then
  show_error("Could not find the Mapping File and note editor parameters.")
  return
end

local ok, file_name = reaper.TrackFX_GetFormattedParamValue(track, fx_number, file_parameter, "")
if not ok or not file_name or file_name == "" or file_name == "none" then
  show_error("Select a mapping file in the FX before saving.")
  return
end

file_name = file_name:gsub("\\", "/"):match("([^/]+)$")
if not file_name:lower():match("%.txt$") then
  file_name = file_name .. ".txt"
end

local path = reaper.GetResourcePath() .. "/Data/ix_keymaps/" .. file_name
local input_value = reaper.TrackFX_GetParam(track, fx_number, input_parameter)
local output_value = reaper.TrackFX_GetParam(track, fx_number, output_parameter)
if type(input_value) ~= "number" or type(output_value) ~= "number" then
  show_error("Could not read the selected note values from the FX.")
  return
end
local input_note = math.floor(input_value + 0.5)
local output_note = math.floor(output_value + 0.5)
if input_note < 0 or input_note > 127 or output_note < 0 or output_note > 127 then
  show_error("The selected note values are outside the MIDI note range.")
  return
end

local source = io.open(path, "rb")
if not source then
  show_error("Could not read the selected mapping file:\n" .. path)
  return
end
local content = source:read("*a")
local source_closed, source_close_error = source:close()
if not content or not source_closed then
  show_error("Could not read the selected mapping file:\n" .. (source_close_error or path))
  return
end

content = content:gsub("\r\n", "\n")
local lines = {}
for line in (content .. "\n"):gmatch("(.-)\n") do
  lines[#lines + 1] = line
end
if content:sub(-1) == "\n" then
  table.remove(lines)
end

local matching_lines = {}
local replacement
for index, line in ipairs(lines) do
  local prefix, suffix = line:match("^(%s*%d+%s*=%s*)%d+(.*)$")
  local mapped_input = prefix and tonumber(prefix:match("^%s*(%d+)"))
  if mapped_input == input_note then
    matching_lines[#matching_lines + 1] = index
    replacement = prefix .. output_note .. suffix
  end
end

if output_note ~= input_note and #matching_lines == 0 then
  lines[#lines + 1] = string.format("%d = %d", input_note, output_note)
elseif output_note ~= input_note then
  local final_match = matching_lines[#matching_lines]
  lines[final_match] = replacement
  for index = #matching_lines - 1, 1, -1 do
    table.remove(lines, matching_lines[index])
  end
else
  for index = #matching_lines, 1, -1 do
    table.remove(lines, matching_lines[index])
  end
end

local temporary_path = path .. ".tmp"
local destination = io.open(temporary_path, "wb")
if not destination then
  show_error("Could not write the mapping file:\n" .. temporary_path)
  return
end

local saved, write_error = destination:write(table.concat(lines, "\n"), "\n")
local closed, close_error = destination:close()
if not saved or not closed then
  os.remove(temporary_path)
  show_error("Could not finish writing the mapping file:\n" .. (write_error or close_error or path))
  return
end

local renamed, rename_error = os.rename(temporary_path, path)
if not renamed then
  os.remove(temporary_path)
  show_error("Could not replace the mapping file:\n" .. (rename_error or path))
  return
end

reaper.ShowMessageBox(
  string.format("Saved note %d → %d to:\n%s", input_note, output_note, file_name),
  "MIDI KeyMap",
  0
)
