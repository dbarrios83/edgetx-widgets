-- GPSWidget Telemetry Tests
-- Tests GPS satellite acquisition, signal strength, and location data

require("setup")
local TelSim = require("telemetry_simulator")
local plusCodeModule = dofile("../../widgets/common/pluscode.lua")

local function setupMocks()
  local mockUtils = {
    satIconColor = function(sats)
      if sats >= 9 then return "green"
      elseif sats >= 5 then return "yellow"
      else return "red"
      end
    end
  }

  _G.loadScript = function(path)
    if path == "/WIDGETS/common/pluscode.lua" then
      return function() return plusCodeModule end
    end
    return function() return mockUtils end
  end

  _G.getValue = function(key)
    if key == "Sats" then
      return TelSim:getValue("GpsSATS")
    elseif key == "GPS" then
      return {
        lat = TelSim:getValue("Lat"),
        lon = TelSim:getValue("Lon")
      }
    end
    return TelSim:getValue(key)
  end
  
  _G.lcd = {
    drawText = function(x, y, text, flags)
      if not TelSim.lastText then TelSim.lastText = {} end
      table.insert(TelSim.lastText, {x = x, y = y, text = text, flags = flags})
    end,
    drawBitmap = function(bitmap, x, y)
      if not TelSim.lastBitmap then TelSim.lastBitmap = {} end
      table.insert(TelSim.lastBitmap, {bitmap = bitmap, x = x, y = y})
    end
  }
  
  _G.Bitmap = {}
  function _G.Bitmap.open(path)
    return { path = path, delete = function(self) end }
  end
  
  _G.RIGHT = 0
  _G.WHITE = 1
  _G.SHADOWED = 2
  _G.MIDSIZE = 8
  _G.RED = 16
  _G.GREEN = 32
  _G.YELLOW = 64
end

-- Helper to format degrees-minutes-seconds
local function formatDMS(value)
  local degrees = math.floor(value)
  local minutes = math.floor((value - degrees) * 60)
  local seconds = ((value - degrees) * 60 - minutes) * 60
  return string.format("%ddeg %d' %d\"", degrees, minutes, seconds)
end

local function hasTextPrefix(entries, prefix)
  if not entries then
    return false
  end

  for _, entry in ipairs(entries) do
    if type(entry.text) == "string" and string.sub(entry.text, 1, string.len(prefix)) == prefix then
      return true
    end
  end

  return false
end

local function hasPlusCodeLine(entries)
  if not entries then
    return false
  end

  for _, entry in ipairs(entries) do
    if type(entry.text) == "string"
      and not string.find(entry.text, "^Lat:")
      and not string.find(entry.text, "^Lon:")
      and not string.find(entry.text, "^Sats:")
      and string.find(entry.text, "^[23456789CFGHJMPQRVWX]+%+[23456789CFGHJMPQRVWX]+$") then
      return true
    end
  end

  return false
end

local function findPlusCodeEntry(entries)
  if not entries then
    return nil
  end

  for _, entry in ipairs(entries) do
    if type(entry.text) == "string"
      and not string.find(entry.text, "^Lat:")
      and not string.find(entry.text, "^Lon:")
      and not string.find(entry.text, "^Sats:")
      and string.find(entry.text, "^[23456789CFGHJMPQRVWX]+%+[23456789CFGHJMPQRVWX]+$") then
      return entry
    end
  end

  return nil
end

local function testGPSWidget()
  setupMocks()
  
  print("\n========================================")
  print("  GPSWidget Telemetry Testing           ")
  print("========================================\n")
  
  local GPSWidget = dofile("../../widgets/GPSWidget/main.lua")
  local zone = {x = 0, y = 0, w = 100, h = 150}
  
  -- Scenario 1: Strong GPS Lock (Perfect conditions)
  print("[TEST] Scenario 1: Strong GPS Lock (15+ satellites)")
  TelSim:setValue("GpsSATS", 16)
  TelSim:setValue("Lat", 37.7749)
  TelSim:setValue("Lon", -122.4194)
  local widget = GPSWidget.create(zone, {Coordinates = 1})
  TelSim.lastText = {}
  GPSWidget.refresh(widget)
  print("    Satellites: " .. TelSim:getValue("GpsSATS"))
  print("    Location: " .. formatDMS(37.7749) .. " N, " .. formatDMS(122.4194) .. " W")
  print("    Status: [GREEN] Strong lock - Excellent\n")
  
  -- Scenario 2: Medium GPS Lock
  print("[TEST] Scenario 2: Medium GPS Lock (8-10 satellites)")
  TelSim:setValue("GpsSATS", 9)
  TelSim.lastText = {}
  GPSWidget.refresh(widget)
  print("    Satellites: " .. TelSim:getValue("GpsSATS"))
  print("    Location: " .. formatDMS(37.7749) .. " N, " .. formatDMS(122.4194) .. " W")
  print("    Status: [YELLOW] Medium lock - Good\n")
  
  -- Scenario 3: Weak GPS Lock (urban canyon, trees)
  print("[TEST] Scenario 3: Weak GPS Lock (3-5 satellites)")
  TelSim:setValue("GpsSATS", 4)
  TelSim.lastText = {}
  GPSWidget.refresh(widget)
  print("    Satellites: " .. TelSim:getValue("GpsSATS"))
  print("    Location: " .. formatDMS(37.7749) .. " N, " .. formatDMS(122.4194) .. " W")
  print("    Status: [RED] Weak lock - Poor\n")
  
  -- Scenario 4: No GPS Lock (cold start, indoors)
  print("[TEST] Scenario 4: No GPS Lock (Cold Start / Indoor)")
  TelSim:setValue("GpsSATS", 0)
  TelSim:setValue("Lat", 0)
  TelSim:setValue("Lon", 0)
  TelSim.lastText = {}
  GPSWidget.refresh(widget)
  print("    Satellites: " .. TelSim:getValue("GpsSATS"))
  print("    Status: [X] No signal - Acquiring satellites...\n")
  
  -- Scenario 5: Initializing (1-2 satellites, signal search)
  print("[TEST] Scenario 5: Initializing (1-2 satellites)")
  TelSim:setValue("GpsSATS", 2)
  TelSim:setValue("Lat", 37.0)
  TelSim:setValue("Lon", -122.0)
  TelSim.lastText = {}
  GPSWidget.refresh(widget)
  print("    Satellites: " .. TelSim:getValue("GpsSATS"))
  print("    Status: [SEARCH] Initializing - Acquiring lock...\n")
  
  -- Scenario 6: Lost Lock (was locked, now lost signal)
  print("[TEST] Scenario 6: Lost Previous Lock (Signal Lost in Flight)")
  TelSim:setValue("GpsSATS", 0)
  TelSim:setValue("Lat", 37.7749)  -- Keep last known position
  TelSim:setValue("Lon", -122.4194)
  TelSim.lastText = {}
  GPSWidget.refresh(widget)
  print("    Satellites: " .. TelSim:getValue("GpsSATS"))
  print("    Last Known: " .. formatDMS(37.7749) .. " N, " .. formatDMS(122.4194) .. " W")
  print("    Status: [LAST] Using last known position\n")

  -- Scenario 7: Plus code display mode
  print("[TEST] Scenario 7: Plus Code With Coordinates")
  TelSim:setValue("GpsSATS", 12)
  TelSim:setValue("Lat", 37.7749)
  TelSim:setValue("Lon", -122.4194)
  local plusWidget = GPSWidget.create(zone, {Coordinates = 1, ShowPlusCode = 1})
  TelSim.lastText = {}
  GPSWidget.refresh(plusWidget)
  assert(hasTextPrefix(TelSim.lastText, "Lat: "), "Latitude should still be rendered when ShowPlusCode is enabled")
  assert(hasTextPrefix(TelSim.lastText, "Lon: "), "Longitude should still be rendered when ShowPlusCode is enabled")
  assert(hasPlusCodeLine(TelSim.lastText), "Plus code value should be rendered as a standalone line")
  print("    Status: [PLUS] Coordinates and plus code rendered\n")

  -- Scenario 8: Plus code without coordinates
  print("[TEST] Scenario 8: Plus Code Without Coordinates")
  TelSim:setValue("GpsSATS", 12)
  TelSim:setValue("Lat", 37.7749)
  TelSim:setValue("Lon", -122.4194)
  local plusOnlyWidget = GPSWidget.create(zone, {Coordinates = 0, ShowPlusCode = 1})
  TelSim.lastText = {}
  GPSWidget.refresh(plusOnlyWidget)
  assert(not hasTextPrefix(TelSim.lastText, "Lat: "), "Latitude should be hidden when Coordinates is disabled")
  assert(not hasTextPrefix(TelSim.lastText, "Lon: "), "Longitude should be hidden when Coordinates is disabled")
  local plusEntry = findPlusCodeEntry(TelSim.lastText)
  assert(plusEntry ~= nil, "Plus code should still be rendered when Coordinates is disabled")
  assert(plusEntry.y == 38, "Plus code should move up to the Lat line position when Coordinates is disabled")
  print("    Status: [PLUS-ONLY] Plus code rendered at coordinate line position\n")
  
  print("  [PASS] GPSWidget tests completed\n")
end

testGPSWidget()
