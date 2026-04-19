-- Shared Plus Code encoder for EdgeTX widgets
-- Adapted from github.com/kristjanbjarni/opentx-widgets (GPLv3)
-- Source: src/SCRIPTS/UTIL/util.lua
-- Original author: Kristjan Bjarni Gudmundsson

local pluscode = {}

local PLUS_CODE_CHARS = {
  "2", "3", "4", "5", "6", "7", "8", "9", "C", "F",
  "G", "H", "J", "M", "P", "Q", "R", "V", "W", "X"
}

local function plusCodeChar(index)
  local i = tonumber(index) or 0
  i = math.floor(i)
  if i < 0 then
    i = 0
  elseif i > 19 then
    i = 19
  end

  return PLUS_CODE_CHARS[i + 1] or "2"
end

local function clampLat(lat)
  if lat > 90 then
    return 90
  end
  if lat < -90 then
    return -90
  end
  return lat
end

local function normalizeLon(lon)
  while lon < -180 do
    lon = lon + 360
  end
  while lon >= 180 do
    lon = lon - 360
  end
  return lon
end

local function plusCodePair(lat, lon)
  local latDigit = math.floor(lat)
  local lonDigit = math.floor(lon)
  local codePair = plusCodeChar(latDigit) .. plusCodeChar(lonDigit)
  return (lat - latDigit) * 20, (lon - lonDigit) * 20, codePair
end

function pluscode.toPlusCode(lat, lon)
  if type(lat) ~= "number" or type(lon) ~= "number" then
    return ""
  end

  lat = clampLat(lat)
  lon = normalizeLon(lon)
  lat = (lat + 90) / 20
  lon = (lon + 180) / 20

  local code = ""
  local codePair
  for _ = 1, 4 do
    lat, lon, codePair = plusCodePair(lat, lon)
    code = code .. codePair
  end

  code = code .. "+"
  lat, lon, codePair = plusCodePair(lat, lon)
  code = code .. codePair

  local gridIndex = 4 * math.floor(lat / 4) + math.floor(lon / 5)
  if gridIndex < 0 then
    gridIndex = 0
  elseif gridIndex > 19 then
    gridIndex = 19
  end

  return code .. plusCodeChar(gridIndex)
end

return pluscode
