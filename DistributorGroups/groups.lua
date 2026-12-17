-- Membership is persisted through public per-save ModKit storage.
local Groups = { COUNT = 6 }
local game, ready = nil, false
local tracked = {}
local LETTERS = { "A", "B", "C", "D", "E", "F" }
Groups.LETTERS = LETTERS
local function try(fn, ...)
 local ok, value = pcall(fn, ...)
 if ok then return value end
end
-- Import a suffix only when this save has never had a group table.
local function legacy_group(d)
  local name = try(function() return DCT.value(d.CustomName) end)
  local letter = type(name) == "string" and name:match("%[([A-F])%]$")
  return letter and letter:byte() - 64 or nil
end

-- Actor addresses are transient. Include the object path to reject a reused address.
local function identity(d)
  return try(function()
    local name, address = d:GetFullName(), d:GetAddress()
    if type(name) == "string" and address ~= nil then return name .. "|" .. tostring(address) end
  end)
end

local function rounded(value, scale)
  return math.floor(value * scale + 0.5)
end

local function angle(value)
  return rounded(value % 360, 10) % 3600
end

local function key_for(class, x, y, z, pitch, yaw, roll)
  return string.format("%s|%d|%d|%d|%d|%d|%d", class,
    rounded(x, 10), rounded(y, 10), rounded(z, 10), angle(pitch), angle(yaw), angle(roll))
end

local function fingerprint(d)
  return try(function()
    local pos, rot = d:K2_GetActorLocation(), d:K2_GetActorRotation()
    return key_for(d:GetClass():GetFullName(), pos.X, pos.Y, pos.Z, rot.Pitch, rot.Yaw, rot.Roll)
  end)
end

local function migrate_key(key)
  if type(key) ~= "string" then return nil end
  local class, x, y, z, pitch, yaw, roll = key:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
  if not class then return nil end
  return try(key_for, class, tonumber(x), tonumber(y), tonumber(z), tonumber(pitch), tonumber(yaw), tonumber(roll))
end

local function valid_group(g)
  return type(g) == "number" and g % 1 == 0 and g >= 0 and g <= 6
end
local function saved_rows(data)
  if type(data.groups) ~= "table" then return nil end
  if data.version == 2 then return data.groups end
  if data.version ~= 1 then return nil end
  local rows, seen = {}, {}
  for old_key, group in pairs(data.groups) do
    local key = migrate_key(old_key)
    if key and valid_group(group) then
      if seen[key] then rows[key] = nil else rows[key] = group end
      seen[key] = true
    end
  end
  return rows
end

function Groups.of(d)
  local id = identity(d)
  return id and tracked[id] or 0
end

local function snapshot()
  if not ready or not DCT.has_authority() then return end
  local data = DCT.save_data()
  if not data then return end
  local rows, counts = {}, {}
  for _, d in ipairs(game.distributors()) do
    local key = fingerprint(d)
    if key then
      counts[key] = (counts[key] or 0) + 1
      rows[key] = Groups.of(d)
    end
  end
  for key, n in pairs(counts) do
    if n > 1 then rows[key] = nil; DCT.warn("ambiguous distributor identity; group not persisted") end
  end
  data.version, data.groups = 2, rows
end
function Groups.start(adapter)
  game = adapter
  DCT.save_data() -- Start save monitoring before game_ready.
  DCT.on("map_loaded", function() ready, tracked = false, {} end)
  DCT.on("save_loaded", function()
    tracked, ready = {}, false
    if not DCT.has_authority() then return end
    local data = DCT.save_data()
    if not data then return end
    local rows = saved_rows(data)
    local loaded, unmatched = 0, 0
    local devices, counts = game.distributors(), {}
    for _, d in ipairs(devices) do
      local key = fingerprint(d)
      if key then counts[key] = (counts[key] or 0) + 1 end
    end
    for _, d in ipairs(devices) do
      local id, key = identity(d), fingerprint(d)
      local group = rows and key and counts[key] == 1 and rows[key] or nil
      if valid_group(group) then
        loaded = loaded + 1
      elseif rows then
        unmatched = unmatched + 1
      else
        group = legacy_group(d)
      end
      if id then tracked[id] = valid_group(group) and group or 0 end
    end
    ready = true
    DCT.log("DistributorGroups: restored %d bindings, %d unmatched devices", loaded, unmatched)
  end)
  -- ModKit emits this before writing its per-save tables to disk.
  DCT.on("game_saved", snapshot)
end
function Groups.set(d, group)
  if type(group) ~= "number" or group % 1 ~= 0 or group < 0 or group > 6 then return false end
  if not ready or not DCT.has_authority() then return false end
  local id = identity(d)
  if not id then return false end
  if not fingerprint(d) then return false end
  tracked[id] = group
  DCT.log("DistributorGroups: %s -> %s", id, LETTERS[group] or "0")
  return true
end

return Groups
