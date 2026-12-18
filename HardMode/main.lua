-- Hard Mode: konfigurowalne współczynniki trudności dla DataCenter Tycoon.
-- Każde ustawienie to mnożnik: 1 = wartość z gry. Wartości gracza są w config.json
-- (launcher pokazuje je na podstawie "settings" w mod.json).
--
-- Tweaki rejestruje Lua przez DCT.tweak(). Ctrl+F7 czyści listę tweaków i czyta
-- ponownie tylko pliki tweaks/*.json, więc po zdarzeniu data_reloaded mod
-- rejestruje je jeszcze raz, czytając przy okazji nowy config.json.
--
-- W menu głównym, po kliknięciu „Nowa gra” albo „Wczytaj grę”, nad oknem gry pokazuje
-- się panel ze współczynnikami (menu.lua). „Zastosuj” zapisuje config.json i robi
-- to samo, co Ctrl+F7.

local DEFAULTS = {
  earnings = 1,
  cooling_cost = 1,
  power_cost = 1,
  xp_gain = 1,
  xp_required = 1,
  failure_rate = 2, -- awarie: czas między nimi podzielony przez tę wartość
  repair_time = 1, -- czas przytrzymania napraw razy ta wartość
  build_cost = 1.5, -- koszt budowy razy ta wartość
  part_cost = 1.5, -- cena części razy ta wartość
  refund = 1, -- zwrot przy sprzedaży razy ta wartość
  delivery_time = 1.5, -- czas dostawy razy ta wartość
  late_interest = 1.5, -- odsetki za spóźnienie raty razy ta wartość
}

-- Te same granice co w mod.json. Launcher pilnuje ich w swoim oknie,
-- ale config.json można też edytować ręcznie.
local LIMITS = {
  earnings = { 0.25, 5 },
  cooling_cost = { 0.25, 5 },
  power_cost = { 0.25, 5 },
  xp_gain = { 0.25, 5 },
  xp_required = { 0.25, 5 },
  failure_rate = { 0.25, 5 },
  repair_time = { 0.25, 3 },
  build_cost = { 0.25, 5 },
  part_cost = { 0.25, 5 },
  refund = { 0, 1 },
  delivery_time = { 0.25, 5 },
  late_interest = { 0, 5 },
}

-- Nazwy właściwości pochodzą z modów FewerRepairs i QuickHands (DCT-Mods) oraz
-- z README ModKitu; ich autorzy sprawdzili je w grze.
local BREAKDOWN_RATES = {
  "MeanMinutesBetweenIncidents", "CableDamageMeanMinutes", "DriveMeanMinutes",
  "RackFilterMeanMinutes", "RackLoopMeanMinutes", "RackMeanMinutesBetweenOutages",
  "MinSecondsBetweenIncidents", "MinSecondsBetweenFailures", "MinSecondsBetweenDriveFailures",
  "MinSecondsBetweenFilterClogs", "MinSecondsBetweenLoopFouls", "MinSecondsBetweenRackOutages",
}

local BLADE_RATES = { "BladeMeanMinutes", "MinSecondsBetweenBladeFailures" }

local REPAIR_HOLDS = {
  "BleedHoldSeconds", "BreakerPullSeconds", "CableCutHoldSeconds", "ConnectHoldSeconds",
  "CoolantDrainSeconds", "CoolantFillSeconds", "CrankHoldSeconds", "ExtractHoldSeconds",
  "LeverPullSeconds", "PourHoldSeconds", "RackRestartHoldSeconds", "RestartHoldSeconds",
  "ServiceHoldSeconds", "ValveTurnSeconds", "WrapTurnSeconds",
}

local CATALOG = "/Game/DCT/Data/DA_DCT_HardwareCatalog.DA_DCT_HardwareCatalog"

local ProjectEarnings = require("project_earnings")
local OperatingCosts = require("operating_costs")

local PROGRESSION = "/Game/DCT/Data/DA_DCT_Progression.DA_DCT_Progression"
local XP_AWARDS = { "NewTypeLaunchXP", "XPPerDollar", "XPPerExpectedDollar", "XPPerTrainingToken" }

local function setting(raw, key)
  local lo, hi = LIMITS[key][1], LIMITS[key][2]
  local v = tonumber(raw[key])
  if v == nil or v ~= v then
    DCT.warn("%s = %s nie jest liczbą, używam %s", key, tostring(raw[key]), DEFAULTS[key])
    v = DEFAULTS[key]
  end
  local clamped = math.max(lo, math.min(hi, v))
  if clamped ~= v then
    DCT.warn("%s = %s jest poza zakresem [%s, %s], używam %s", key, tostring(raw[key]), lo, hi, clamped)
  end
  return clamped
end

local function language()
  return DCT.config({ lang = "en" }).lang == "pl" and "pl" or "en"
end

local function read_config()
  local raw, cfg = DCT.config(DEFAULTS), {}
  for key in pairs(DEFAULTS) do cfg[key] = setting(raw, key) end
  return cfg
end

local ORDER = { "failure_rate", "repair_time", "build_cost", "part_cost", "refund", "delivery_time", "late_interest", "xp_gain", "xp_required", "earnings", "cooling_cost", "power_cost" }

-- Ten sam układ, co plik z launchera: komentarze i kolejność zostają, żeby dało się go edytować ręcznie.
local function save_config(cfg)
  local lines = {
    "{",
    "  // Hard Mode: każdy współczynnik to mnożnik, 1 = wartość z gry.",
    "  // Launcher zapisuje ten plik tylko przy wyłączonej grze.",
    "  // Edycja w trakcie gry: zapisz plik i naciśnij Ctrl+F7.",
  }
  lines[#lines + 1] = ('  "lang": %q,'):format(language())
  for i, key in ipairs(ORDER) do
    lines[#lines + 1] = ("  %q: %s%s"):format(key, ("%g"):format(cfg[key]), i < #ORDER and "," or "")
  end
  lines[#lines + 1] = "}"
  local f, e = io.open(DCT.mod.dir .. "/config.json", "wb")
  if not f then error("nie można zapisać config.json: " .. tostring(e), 0) end
  f:write(table.concat(lines, "\n"), "\n")
  f:close()
end

-- Skąd bierze się najbliższe data_reloaded: "menu" albo Ctrl+F7. Tylko do logu.
local reload_reason = nil
local function next_reason(why) reload_reason = why end

-- Jedna operacja mul dla wielu właściwości o tym samym współczynniku.
local function scaled(keys, factor)
  local ops = {}
  for _, key in ipairs(keys) do ops[key] = factor end
  return ops
end

local catalog_done = false

-- Ceny w wierszach katalogu sprzętu (Parts[i].Price). Liczba wierszy jest znana
-- dopiero w grze, a katalog ładuje się razem z zapisem: bez katalogu spróbujemy
-- ponownie przy game_ready.
local function tweak_catalog_prices(factor)
  if factor == 1 or catalog_done then return end
  local catalog = DCT.object(CATALOG)
  if not catalog then return end
  local ops = {}
  for i = 1, #catalog.Parts do ops["Parts[" .. i .. "].Price"] = factor end
  if next(ops) == nil then return end
  catalog_done = true
  DCT.tweak({ target = "asset:" .. CATALOG, mul = ops })
end

-- Runtime-only experiment. Product amounts and display text are adjusted at
-- their consumers, so a save retains the game's original product rates.
local function register(reason)
  catalog_done = false
  OperatingCosts.reset()
  local cfg = read_config()
  OperatingCosts.register(cfg)
  local ok, changed = pcall(ProjectEarnings.prepare, cfg.earnings, language())
  if not ok then DCT.warn("ProjectManager Earnings: %s", tostring(changed)) end
  if ok and changed and reason ~= "start" and reason ~= "menu" then DCT.reload() end
  local count = 0
  local function add(entry)
    DCT.tweak(entry)
    count = count + 1
  end

  if cfg.failure_rate ~= 1 then
    -- krótszy czas między awariami = częstsze awarie
    add({ target = "settings:DCTBreakdownSettings", mul = scaled(BREAKDOWN_RATES, 1 / cfg.failure_rate) })
    add({ target = "settings:DCTMainframeSettings", mul = scaled(BLADE_RATES, 1 / cfg.failure_rate) })
  end
  if cfg.repair_time ~= 1 then
    add({ target = "settings:DCTBreakdownSettings", mul = scaled(REPAIR_HOLDS, cfg.repair_time) })
  end
  if cfg.build_cost ~= 1 then
    add({ target = "asset:/Game/DCT/Data/DA_Build_*", mul = { Cost = cfg.build_cost } })
  end
  if cfg.refund ~= 1 then
    add({ target = "asset:/Game/DCT/Data/DA_Build_*", mul = { RefundFraction = cfg.refund } })
  end
  if cfg.part_cost ~= 1 then
    add({ target = "asset:/Game/DCT/Hardware/Parts/DA_Part_*", mul = { Cost = cfg.part_cost } })
    tweak_catalog_prices(cfg.part_cost)
  end
  if cfg.delivery_time ~= 1 then
    add({ target = "settings:DCTSupplySettings", mul = {
      FreightDeliverySeconds = cfg.delivery_time,
      FreightExpressDeliverySeconds = cfg.delivery_time,
    } })
  end
  if cfg.late_interest ~= 1 then
    add({ target = "settings:DCTLoanSettings", mul = { LateInterestPerMinute = cfg.late_interest } })
  end

  DCT.log("Earnings multiplier (%s): x%s", reason, cfg.earnings)
  if cfg.earnings ~= 1 then
    local coin_prices = {}
    for i = 1, 3 do coin_prices["Coins[" .. i .. "].BasePrice"] = cfg.earnings end
    add({ target = "settings:DCTMiningSettings", mul = coin_prices })
    add({ target = "settings:DCTPlatformSettings", mul = { BasePrice = cfg.earnings } })
    add({ target = "settings:DCTCloudSettings", mul = { PayMin = cfg.earnings, PayMax = cfg.earnings } })
  end
  if cfg.xp_gain ~= 1 then
    add({ target = "asset:" .. PROGRESSION, mul = scaled(XP_AWARDS, cfg.xp_gain) })
  end
  if cfg.xp_required ~= 1 then
    local thresholds = {}
    for level = 2, 12 do
      thresholds["Levels[" .. level .. "].XPRequired"] = cfg.xp_required
    end
    add({ target = "asset:" .. PROGRESSION, mul = thresholds })
  end

  DCT.log("współczynniki (%s): awarie x%s, naprawy x%s, budowa x%s, części x%s, zwrot x%s, dostawy x%s, "
    .. "odsetki za spóźnienie x%s; XP x%s, próg XP x%s, zarobki x%s; tweaków: %d",
    reason, cfg.failure_rate, cfg.repair_time, cfg.build_cost, cfg.part_cost, cfg.refund,
    cfg.delivery_time, cfg.late_interest, cfg.xp_gain, cfg.xp_required, cfg.earnings, count)
end

local function apply_config(cfg)
  local current = read_config()
  local changed = false
  for _, key in ipairs(ORDER) do
    if cfg[key] ~= current[key] then changed = true; break end
  end
  if not changed then return end

  save_config(cfg)
  if ProjectEarnings.prepare(cfg.earnings, language()) then
    next_reason("menu")
    DCT.reload()
  else
    DCT.untweak()
    register("menu")
  end
end

register("start")

DCT.on("game_ready", function()
  local cfg = read_config()
  tweak_catalog_prices(cfg.part_cost)
  OperatingCosts.register(cfg)
end)

DCT.on("data_reloaded", function()
  register(reload_reason or "Ctrl+F7")
  reload_reason = nil
end)

-- Panel w menu głównym. Jego awaria nie może wyłączyć współczynników.
local ok, e = pcall(function()
  local menu = require("menu")
  menu.start({
    DEFAULTS = DEFAULTS, LIMITS = LIMITS, read_config = read_config,
    apply_config = apply_config, language = language,
  })
end)
if not ok then DCT.warn("panel w menu głównym wyłączony: %s", tostring(e)) end
