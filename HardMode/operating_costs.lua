local OperatingCosts = {}

local BUILD_PREFIX = "/Game/DCT/Data/DA_Build_"
local KISMET = "/Script/Engine.Default__KismetSystemLibrary"
local RATE = "CostPerKWSecond"
local DEVICES = {
  cooling_cost = { "CoolingPump", "Chiller", "CoolantDistributionUnit", "CoolingTower" },
  power_cost = { "DieselGenerator", "GasGenerator", "GasTurbine", "MicroReactor", "MiniReactor" },
}
local SUPPLY = "DCTSupplySettings"
local SUPPLY_TARGET = "settings:" .. SUPPLY
local SUPPLY_COST = { Power = "power_cost", Air = "cooling_cost", Liquid = "cooling_cost" }
local MONEY_FIELDS = { "Price", "EmptyPrice", "EmptyReturn", "UsedReturn", "WasteReturn" }
local registered = {}
local supplies_registered = false

function OperatingCosts.reset()
  registered = {}
  supplies_registered = false
end

-- Resolve the catalog at runtime by ID/category, because game updates can reorder
-- rows or add supplies. Bulk packs use the category of the item they contain.
local function register_supplies(config)
  if supplies_registered or (config.power_cost == 1 and config.cooling_cost == 1) then return end
  local supply = DCT.settings(SUPPLY)
  if not supply then return end
  local ok, count = pcall(function() return #supply.Items end)
  if not ok or count == 0 then return end

  local rows, by_id = {}, {}
  for i = 1, count do
    local prefix = "Items[" .. i .. "]."
    local read, id, category, bulk_of = pcall(function()
      return DCT.value(DCT.get(supply, prefix .. "ID")),
        DCT.value(DCT.get(supply, prefix .. "Category")),
        DCT.value(DCT.get(supply, prefix .. "BulkOf"))
    end)
    if not read or type(id) ~= "string" or type(category) ~= "string" or type(bulk_of) ~= "string" then
      DCT.warn("Supply catalog row %d unavailable; will retry on game_ready", i)
      return
    end
    local row = { prefix = prefix, category = category, bulk_of = bulk_of }
    rows[#rows + 1], by_id[id] = row, row
  end

  local ops = {}
  for _, row in ipairs(rows) do
    local bulk = row.bulk_of ~= "" and row.bulk_of ~= "None"
    local source = row
    if bulk then source = by_id[row.bulk_of] end
    local key = source and SUPPLY_COST[source.category]
    local factor = key and config[key]
    if factor and factor ~= 1 then
      -- A freight crate has a shared deposit, independent of the product.
      -- Its catalog price carries the same multiplier as a single item.
      local fields = bulk and { "Price" } or MONEY_FIELDS
      for _, field in ipairs(fields) do
        local path = row.prefix .. field
        local readable, value = pcall(DCT.get, supply, path)
        if not readable or type(value) ~= "number" then
          DCT.warn("Supply catalog price %s unavailable; will retry on game_ready", path)
          return
        end
        if value ~= 0 then ops[path] = factor end
      end
    end
  end
  if next(ops) ~= nil then DCT.tweak({ target = SUPPLY_TARGET, mul = ops }) end
  supplies_registered = true
end

function OperatingCosts.register(config)
  register_supplies(config)
  local kismet = DCT.object(KISMET)
  if not kismet then return end

  for key, devices in pairs(DEVICES) do
    local multiplier = config[key]
    if multiplier ~= 1 then
      for _, device in ipairs(devices) do
        local name = "DA_Build_" .. device
        local definition = DCT.object(BUILD_PREFIX .. device .. "." .. name)
        if definition then
          local ok, class = pcall(function()
            return kismet:Conv_SoftClassReferenceToString(definition.ActorClass):ToString()
          end)
          if ok and class:match("^/Game/.+%.[^%.]+_C$") and not registered[class] then
            local defaults = DCT.settings(class)
            if defaults then
              local readable, rate = pcall(DCT.get, defaults, RATE)
              if readable and type(rate) == "number" then
                DCT.tweak({ target = "all:" .. class, mul = { [RATE] = multiplier } })
              elseif device ~= "CoolantDistributionUnit" and device ~= "CoolingTower" then
                DCT.warn("%s: numeric %s unavailable", device, RATE)
              end
              registered[class] = true
            end
          end
        end
      end
    end
  end
end

return OperatingCosts
