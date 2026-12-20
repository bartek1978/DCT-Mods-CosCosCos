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
  -- Awarie i naprawy (nowe w 0.3.16): wszystkie to mnożniki, 1 = wartość z gry.
  overload_mult = 1, -- mnożnik awarii przy przeciążeniu
  idle_mult = 1, -- mnożnik awarii bezczynnych urządzeń
  sudden_share = 1, -- udział awarii bez ostrzeżenia
  warning_time = 1, -- czas ostrzeżenia przed awarią
  open_incidents = 1, -- limit jednoczesnych awarii (SET absolutny, IntProperty)
  startup_time = 1, -- czas rozruchu urządzeń i bootowania szaf
  grace_time = 1, -- karencja nowych urządzeń (wszystkie pola *Grace*)
  quiet_time = 1, -- maksymalna cisza między awariami (pola MaxQuiet*)
  breakdowns_enabled = 1, -- 1 = system awarii włączony, 0 = wyłączony
  load_scaled = 1, -- 1 = awarie zależne od obciążenia, 0 = wyłączone
  drive_failures = 1, -- 1 = awarie dysków, 0 = wyłączone
  rack_outages = 1, -- 1 = awarie zasilania szaf, 0 = wyłączone
  rack_air_filters = 1, -- 1 = filtry powietrza szaf, 0 = wyłączone
  -- Kontrakty i reputacja (chmura): mnożniki udziałów/czasów z DCTCloudSettings.
  penalty_rate = 1, -- kary za SLA i pauzę
  cancel_fee = 1, -- opłata za anulowanie kontraktu
  completion_bonus = 1, -- bonus za ukończenie (w tym FiveNines)
  rep_gain = 1, -- zysk reputacji
  rep_loss = 1, -- utrata reputacji (SLA/anulowanie/zakończenie)
  competitor_speed = 1, -- tempo przejmowania TPS przez konkurencję
  offer_frequency = 1, -- częstotliwość ofert (min/max minut)
  offer_expiry = 1, -- ważność ofert (min/max minut)
  pick_cheapest_racks = 1, -- 1 = klienci chmury wybierają najtańsze szafy, 0 = nie
  -- Kredyty: loan_limits/loan_window przez SET absolutny (IntProperty), reszta mul.
  loan_limits = 1, -- limity linii kredytowych CreditLines[1..12]
  loan_fee = 1, -- opłata za kredyt Plans[i].FeeShare
  loan_window = 1, -- okno spłaty Plans[i].Minutes
  early_rebate = 1, -- rabat za wcześniejszą spłatę
  revenue_share = 1, -- limit poboru z przychodu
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
  -- Nowe w 0.3.16; te same granice co w mod.json.
  overload_mult = { 0.25, 5 },
  idle_mult = { 0.25, 5 },
  sudden_share = { 0, 1 },
  warning_time = { 0.25, 3 },
  open_incidents = { 0.25, 5 },
  startup_time = { 0.25, 3 },
  grace_time = { 0.25, 3 },
  quiet_time = { 0.25, 3 },
  breakdowns_enabled = { 0, 1 },
  load_scaled = { 0, 1 },
  drive_failures = { 0, 1 },
  rack_outages = { 0, 1 },
  rack_air_filters = { 0, 1 },
  penalty_rate = { 0.25, 5 },
  cancel_fee = { 0.25, 5 },
  completion_bonus = { 0.25, 5 },
  rep_gain = { 0.25, 5 },
  rep_loss = { 0.25, 5 },
  competitor_speed = { 0.25, 5 },
  offer_frequency = { 0.25, 5 },
  offer_expiry = { 0.25, 5 },
  pick_cheapest_racks = { 0, 1 },
  loan_limits = { 0.25, 5 },
  loan_fee = { 0.25, 5 },
  loan_window = { 0.25, 3 },
  early_rebate = { 0, 1 },
  revenue_share = { 0, 1 },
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

-- Nowe mapowania 0.3.16. Wszystkie pola poniżej to FloatProperty w _dump/settings.json,
-- więc mul jest bezpieczne (nie zostawia ułamków na IntProperty).
local BREAKDOWN_SUB = {
  overload_mult = { "OverloadIncidentMultiplier" },
  idle_mult = { "IdleIncidentMultiplier" },
  sudden_share = { "SuddenFailureShare" },
  warning_time = { "MinWarningSeconds" },
  startup_time = { "StartupSeconds", "RackBootSeconds" },
  grace_time = {
    "DeviceGraceSeconds", "DriveGraceSeconds", "FirstProductGraceSeconds",
    "RackFilterGraceSeconds", "RackGraceSeconds", "RackLoopGraceSeconds",
    "RepairRaceGraceSeconds", "SessionGraceSeconds",
  },
  quiet_time = { "MaxQuietSeconds", "MaxQuietSecondsFewRacks" },
}

-- Przełączniki: 1 = brak tweaka (wartość z gry), 0 = set false. Nigdy set true.
local BREAKDOWN_BOOL = {
  breakdowns_enabled = "bEnabled",
  load_scaled = "bLoadScaledIncidents",
  drive_failures = "bDriveFailures",
  rack_outages = "bRackOutages",
  rack_air_filters = "bRackAirFilters",
}

local CLOUD_BOOL = { pick_cheapest_racks = "bPickCheapestRacks" }

local CLOUD_SUB = {
  penalty_rate = { "PenaltySharePerPoint", "PausePenaltyShare" },
  cancel_fee = { "CancelFeeShare" },
  completion_bonus = { "CompletionBonusShare", "FiveNinesBonus" },
  rep_gain = { "RepGain" },
  rep_loss = { "RepLoss", "CancelRepLoss", "TerminateRepLoss" },
  competitor_speed = { "CompetitorTakePerMinute" },
  offer_frequency = { "OfferEveryMinMinutes", "OfferEveryMaxMinutes" },
  offer_expiry = { "OfferExpiryMinMinutes", "OfferExpiryMaxMinutes" },
}

-- Liczba odczytana runtime z klasy ustawień (np. oryginał IntProperty przed SETem).
local function setting_number(class, prop)
  local ok, v = pcall(function() return DCT.get(DCT.settings(class), prop) end)
  return ok and type(v) == "number" and v or nil
end

local ProjectEarnings = require("project_earnings")
local OperatingCosts = require("operating_costs")

local PROGRESSION = "/Game/DCT/Data/DA_DCT_Progression.DA_DCT_Progression"
local XP_AWARDS = { "NewTypeLaunchXP", "XPPerDollar", "XPPerExpectedDollar", "XPPerTrainingToken" }

-- Original values must be captured before the first registration. Untweak schedules
-- a reapply, so immediately reading a CDO afterwards can still return the old multiplier.
local originals = {}
local function original_number(class, prop)
  local key = class .. "." .. prop
  if originals[key] == nil then originals[key] = setting_number(class, prop) end
  return originals[key]
end

local SET_ORIGINALS = {
  open_incidents = original_number("DCTBreakdownSettings", "MaxOpenIncidents"),
  loan_window = original_number("DCTLoanSettings", "Plans[1].Minutes"),
  loan_limits = original_number("DCTLoanSettings", "CreditLines[12]"),
  sudden_share = original_number("DCTBreakdownSettings", "SuddenFailureShare"),
  early_rebate = original_number("DCTLoanSettings", "EarlyRepayRebate"),
  revenue_share = original_number("DCTLoanSettings", "MaxRevenueShare"),
}
original_number("DCTBreakdownSettings", "MaxOpenIncidentsCap")
for i = 1, 3 do original_number("DCTLoanSettings", "Plans[" .. i .. "].Minutes") end
for i = 1, 12 do original_number("DCTLoanSettings", "CreditLines[" .. i .. "]") end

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

local ORDER = {
  "failure_rate", "repair_time",
  "overload_mult", "idle_mult", "sudden_share", "warning_time", "open_incidents",
  "startup_time", "grace_time", "quiet_time",
  "breakdowns_enabled", "load_scaled", "drive_failures", "rack_outages", "rack_air_filters",
  "build_cost", "part_cost", "refund", "cooling_cost", "power_cost",
  "penalty_rate", "cancel_fee", "completion_bonus", "rep_gain", "rep_loss",
  "competitor_speed", "offer_frequency", "offer_expiry", "pick_cheapest_racks",
  "loan_limits", "loan_fee", "loan_window", "early_rebate", "revenue_share",
  "delivery_time", "late_interest", "xp_gain", "xp_required", "earnings",
}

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
  -- Jeden wildcard = jeden skan wszystkich DataAssetów podczas reapply ModKitu.
  local build_ops = {}
  if cfg.build_cost ~= 1 then build_ops.Cost = cfg.build_cost end
  if cfg.refund ~= 1 then build_ops.RefundFraction = cfg.refund end
  if next(build_ops) ~= nil then
    add({ target = "asset:/Game/DCT/Data/DA_Build_*", mul = build_ops })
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

  -- Awarie: nowe mnożniki (Float, mul) i przełączniki (set false przy 0).
  for key, props in pairs(BREAKDOWN_SUB) do
    local f = cfg[key]
    if f ~= 1 then
      add({ target = "settings:DCTBreakdownSettings", mul = scaled(props, f) })
    end
  end
  for key, prop in pairs(BREAKDOWN_BOOL) do
    if cfg[key] == 0 then
      add({ target = "settings:DCTBreakdownSettings", set = { [prop] = false } })
    end
  end
  -- MaxOpenIncidents/Cap to IntProperty: SET absolutny z runtime-odczytanego oryginału,
  -- bo mul zostawiłby ułamki. Cap po zmianie nie może zejść poniżej Max.
  if cfg.open_incidents ~= 1 then
    local orig = original_number("DCTBreakdownSettings", "MaxOpenIncidents")
    local orig_cap = original_number("DCTBreakdownSettings", "MaxOpenIncidentsCap")
    if orig and orig_cap then
      local max_v = math.floor(orig * cfg.open_incidents + 0.5)
      local cap_v = math.floor(orig_cap * cfg.open_incidents + 0.5)
      add({ target = "settings:DCTBreakdownSettings", set = {
        MaxOpenIncidents = max_v,
        MaxOpenIncidentsCap = math.max(cap_v, max_v),
      } })
    else
      DCT.warn("open_incidents: nie mogę odczytać MaxOpenIncidents/Cap, tweak pominięty")
    end
  end

  -- Kontrakty i reputacja (DCTCloudSettings, wszystkie Float: mul).
  for key, props in pairs(CLOUD_SUB) do
    local f = cfg[key]
    if f ~= 1 then
      add({ target = "settings:DCTCloudSettings", mul = scaled(props, f) })
    end
  end
  if cfg.pick_cheapest_racks == 0 then
    add({ target = "settings:DCTCloudSettings", set = { [CLOUD_BOOL.pick_cheapest_racks] = false } })
  end

  -- Kredyty (DCTLoanSettings). FeeShare/Rebate/RevenueShare to Float: mul.
  if cfg.loan_fee ~= 1 then
    local ops = {}
    for i = 1, 3 do ops["Plans[" .. i .. "].FeeShare"] = cfg.loan_fee end
    add({ target = "settings:DCTLoanSettings", mul = ops })
  end
  if cfg.early_rebate ~= 1 then
    add({ target = "settings:DCTLoanSettings", mul = { EarlyRepayRebate = cfg.early_rebate } })
  end
  if cfg.revenue_share ~= 1 then
    add({ target = "settings:DCTLoanSettings", mul = { MaxRevenueShare = cfg.revenue_share } })
  end
  -- Minutes/CreditLines to IntProperty: SET absolutny z runtime-odczytanego oryginału.
  if cfg.loan_window ~= 1 then
    local ops, missing = {}, false
    for i = 1, 3 do
      local o = original_number("DCTLoanSettings", "Plans[" .. i .. "].Minutes")
      if o then ops["Plans[" .. i .. "].Minutes"] = math.floor(o * cfg.loan_window + 0.5)
      else missing = true end
    end
    if missing then DCT.warn("loan_window: nie mogę odczytać Plans[i].Minutes, tweak pominięty")
    else add({ target = "settings:DCTLoanSettings", set = ops }) end
  end
  if cfg.loan_limits ~= 1 then
    local ops, missing = {}, false
    for i = 1, 12 do
      local o = original_number("DCTLoanSettings", "CreditLines[" .. i .. "]")
      if o then ops["CreditLines[" .. i .. "]"] = math.floor(o * cfg.loan_limits + 0.5)
      else missing = true end
    end
    if missing then DCT.warn("loan_limits: nie mogę odczytać CreditLines[i], tweak pominięty")
    else add({ target = "settings:DCTLoanSettings", set = ops }) end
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
  require("fast_widgets").install(DCT, "HardMode")
  local menu = require("menu")
  menu.start({
    DEFAULTS = DEFAULTS, LIMITS = LIMITS, read_config = read_config,
    apply_config = apply_config, language = language,
    SET_ORIGINALS = SET_ORIGINALS,
  })
end)
if not ok then DCT.warn("panel w menu głównym wyłączony: %s", tostring(e)) end
