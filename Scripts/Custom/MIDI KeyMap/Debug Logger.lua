-- @description MIDI KeyMap: Log mapping table and live note lookups
-- @version 1.0
-- @author koeHnik

local gmemName = "IXix_MIDI_KeyMap_Debug"
local logPath = reaper.GetResourcePath() .. "/Data/ix_keymaps/MIDI_KeyMap_debug.log"
local file, openError = io.open(logPath, "a")
if not file then
  reaper.ShowMessageBox(
    "Could not open the MIDI KeyMap log:\n" .. (openError or logPath),
    "MIDI KeyMap Debug Logger",
    0
  )
  return
end

local MAGIC = 0x4D4B4D50
local VERSION = 1
local HEADER_EVENT_SEQUENCE = 5
local HEADER_LOG_ENABLED = 6
local ROW_BASE = 32
local ROW_WIDTH = 197
local CATEGORY_MAX = 64
local LABEL_MAX = 128
local INPUT_META_BASE = 26000
local INPUT_META_WIDTH = 195
local EVENT_BASE = 52000
local EVENT_COUNT = 256
local EVENT_WIDTH = 6

local function numberAt(index)
  return math.floor(reaper.gmem_read(index) + 0.5)
end

local function readString(base, length)
  length = math.max(0, math.min(length, 128))
  local bytes = {}
  for i = 0, length - 1 do
    local byte = numberAt(base + i) % 256
    if byte == 0 then
      break
    end
    bytes[#bytes + 1] = string.char(byte)
  end
  return table.concat(bytes)
end

local function writeLog(format, ...)
  assert(file:write(string.format(format, ...)))
  assert(file:flush())
end

reaper.gmem_attach(gmemName)
reaper.gmem_write(HEADER_LOG_ENABLED, 1)

writeLog("\n=== MIDI_KeyMap debug session %s ===\n", os.date("%Y-%m-%d %H:%M:%S"))
writeLog("Log path: %s\n", logPath)
writeLog("Waiting for a published mapping snapshot.\n")

local lastGeneration = -1
local lastEventSequence
local rowsByInput = {}

local function dumpSnapshot(generation)
  local mappingCount = math.max(0, math.min(numberAt(3), 128))
  local categoryCount = math.max(0, numberAt(4))
  rowsByInput = {}

  writeLog(
    "\nSNAPSHOT generation=%d mappings=%d categories=%d\n",
    generation,
    mappingCount,
    categoryCount
  )

  for row = 0, mappingCount - 1 do
    local base = ROW_BASE + row * ROW_WIDTH
    local inputNote = numberAt(base)
    local outputNote = numberAt(base + 1)
    local categoryId = numberAt(base + 2)
    local categoryLength = math.min(numberAt(base + 3), CATEGORY_MAX)
    local labelLength = math.min(numberAt(base + 4), LABEL_MAX)
    local category = readString(base + 5, categoryLength)
    local label = readString(base + 69, labelLength)
    local rowData = {
      row = row,
      input = inputNote,
      output = outputNote,
      category_id = categoryId,
      category = category,
      label = label,
    }
    rowsByInput[inputNote] = rowData

    local inputBase = INPUT_META_BASE + inputNote * INPUT_META_WIDTH
    local present = numberAt(inputBase)
    local directCategoryLength = math.min(numberAt(inputBase + 1), CATEGORY_MAX)
    local directLabelLength = math.min(numberAt(inputBase + 66), LABEL_MAX)
    local directCategory = readString(inputBase + 2, directCategoryLength)
    local directLabel = readString(inputBase + 67, directLabelLength)

    writeLog(
      "TABLE row=%d input=%d output=%d category_id=%d category=%q label=%q\n",
      row,
      inputNote,
      outputNote,
      categoryId,
      category,
      label
    )
    writeLog(
      "  DIRECT note=%d present=%d category=%q label=%q matches_row=%s\n",
      inputNote,
      present,
      directCategory,
      directLabel,
      present == 1
        and directCategory == category
        and directLabel == label
        and "yes"
        or "no"
    )
  end

  lastGeneration = generation
end

local function logLookup(sequence, note, outputNote, row, present, categoryId)
  local rowData = row >= 0 and rowsByInput[note] or nil
  local inputBase = INPUT_META_BASE + note * INPUT_META_WIDTH
  local directCategory = ""
  local directLabel = ""
  local directPresent = numberAt(inputBase)

  if directPresent == 1 then
    directCategory = readString(inputBase + 2, math.min(numberAt(inputBase + 1), CATEGORY_MAX))
    directLabel = readString(inputBase + 67, math.min(numberAt(inputBase + 66), LABEL_MAX))
  end

  writeLog(
    "LOOKUP seq=%d caller=@block.note-on function=FindNoteRow(%d) found_row=%d output=%d present=%d category_id=%d\n",
    sequence,
    note,
    row,
    outputNote,
    present,
    categoryId
  )
  if rowData then
    writeLog(
      "  ROW row=%d input=%d output=%d category_id=%d category=%q label=%q\n",
      rowData.row,
      rowData.input,
      rowData.output,
      rowData.category_id,
      rowData.category,
      rowData.label
    )
  else
    writeLog("  ROW not found in noteMapData\n")
  end
  writeLog(
    "  GFX function=LookupInputMetadata(%d) present=%d category=%q label=%q\n",
    note,
    directPresent,
    directCategory,
    directLabel
  )
end

local function poll()
  local magic = numberAt(0)
  if magic == MAGIC and numberAt(1) == VERSION then
    local generation = numberAt(2)
    if generation ~= lastGeneration then
      dumpSnapshot(generation)
      if lastEventSequence == nil then
        lastEventSequence = numberAt(HEADER_EVENT_SEQUENCE)
      end
    end

    local latestSequence = numberAt(HEADER_EVENT_SEQUENCE)
    if lastEventSequence ~= nil and latestSequence > lastEventSequence then
      local firstSequence = lastEventSequence + 1
      if latestSequence - firstSequence + 1 > EVENT_COUNT then
        local dropped = latestSequence - firstSequence + 1 - EVENT_COUNT
        writeLog("WARNING skipped %d note lookup events (ring buffer overflow)\n", dropped)
        firstSequence = latestSequence - EVENT_COUNT + 1
      end

      for sequence = firstSequence, latestSequence do
        local base = EVENT_BASE + ((sequence - 1) % EVENT_COUNT) * EVENT_WIDTH
        if numberAt(base) == sequence then
          logLookup(
            sequence,
            numberAt(base + 1),
            numberAt(base + 2),
            numberAt(base + 3),
            numberAt(base + 4),
            numberAt(base + 5)
          )
        else
          writeLog("WARNING event seq=%d was overwritten before it could be read\n", sequence)
        end
      end

      lastEventSequence = latestSequence
    end
  end

  reaper.defer(poll)
end

atexit(function()
  reaper.gmem_write(HEADER_LOG_ENABLED, 0)
  writeLog("=== MIDI_KeyMap debug logger stopped ===\n")
  file:close()
end)

poll()
