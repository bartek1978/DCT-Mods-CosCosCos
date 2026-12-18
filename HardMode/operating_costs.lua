local OperatingCosts = {}

local BUILD_PREFIX = "/Game/DCT/Data/DA_Build_"
local KISMET = "/Script/Engine.Default__KismetSystemLibrary"
local RATE = "CostPerKWSecond"
local DEVICES = {
  cooling_cost = { "CoolingPump", "Chiller", "CoolantDistributionUnit", "CoolingTower" },
  power_cost = { "DieselGenerator", "GasGenerator", "GasTurbine", "MicroReactor", "MiniReactor" },
}
local registered = {}

function OperatingCosts.reset()
  registered = {}
end

function OperatingCosts.register(config)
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
