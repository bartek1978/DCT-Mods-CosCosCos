-- Menu HardMode w menu głównym gry.
-- Po kliknięciu „Nowa gra” albo „Wczytaj grę” gra otwiera jedno okno „Rozpocznij grę”:
-- jego widget DCTSaveGamesWidget zmienia wtedy widoczność z 1 (zwinięty) na 4 (widoczny).
-- Nad tym oknem pokazuję panel ze współczynnikami. Panel znika razem z oknem gry (także
-- po Esc, które zamyka okno gry) albo po „Zastosuj” i „Zamknij”. Poza menu głównym
-- nic się nie pokazuje.
--
-- Panel korzysta z budulców DCT.ui (tekst, zaokrąglone pola, menu, przyciski), ale nie
-- z Menu:open(): to odmawia otwarcia, gdy gra już pokazuje kursor, a przy zamknięciu
-- zabiera grze mysz.
--
-- Kliknięcia biorę z pozycji w zdarzeniu myszy (naciśnięcie, ruch, puszczenie) i położenia
-- kontrolki w geometrii widgetu. Stan „najechania” (IsHovered) bywa w chwili naciśnięcia
-- jeszcze nieaktualny, więc jest tylko drugą drogą, gdy pozycji nie da się odczytać.
--
-- Układ panelu: nagłówek, pasek presetów (podpis, stan „własne ustawienia”, cztery segmenty),
-- przewijana lista sekcji i stopka. Sekcja to nagłówek z numerem i jeden panel z wierszami
-- „etykieta | suwak | wartość”, pod każdym opis. Wymiary wiersza są w GEO: te same liczby
-- budują widgety i liczą położenia do kliknięć (layout), więc suwak dostaje kliknięcie tam,
-- gdzie jest widoczny.
local M = {}
local EN = {
  title = "Difficulty & Earnings",
  preset_heading = "Difficulty preset",
  presets = { "Easy", "Default", "Hard", "Very Hard" },
  subtitle = "1 = the game's own value. Applies to the next game you start or load.",
  sections = { "Breakdowns and repairs", "Costs", "Contracts and reputation", "Loans", "Deliveries and financing", "Experience (XP)", "Income" },
  labels = {
    earnings = "Earnings",
    xp_gain = "XP gain",
    xp_required = "XP required to level up",
    failure_rate = "Breakdown frequency",
    repair_time = "Repair hold time",
    build_cost = "Build cost",
    part_cost = "Hardware cost",
    refund = "Refund when selling",
    delivery_time = "Delivery time",
    late_interest = "Late-payment interest",
    cooling_cost = "Cooling cost",
    power_cost = "Power cost",
    overload_mult = "Overload breakdowns",
    idle_mult = "Idle-device breakdowns",
    sudden_share = "Sudden failures (no warning)",
    warning_time = "Warning time before failure",
    open_incidents = "Max simultaneous incidents",
    startup_time = "Device startup time",
    grace_time = "New-device grace period",
    quiet_time = "Max quiet stretch",
    breakdowns_enabled = "Breakdown system",
    load_scaled = "Load-scaled incidents",
    drive_failures = "Drive failures",
    rack_outages = "Rack power outages",
    rack_air_filters = "Rack air filters",
    penalty_rate = "SLA penalty rate",
    cancel_fee = "Contract cancel fee",
    completion_bonus = "Completion bonus",
    rep_gain = "Reputation gain",
    rep_loss = "Reputation loss",
    competitor_speed = "Competitor take rate",
    offer_frequency = "Offer frequency",
    offer_expiry = "Offer expiry",
    pick_cheapest_racks = "Cheapest rack pick",
    loan_limits = "Credit line limits",
    loan_fee = "Loan fee",
    loan_window = "Loan repayment window",
    early_rebate = "Early repayment rebate",
    revenue_share = "Revenue garnishment cap",
  },
  info = {
    earnings = "Market products, AI platform, mining and cloud rental: %s%% of base earnings",
    xp_gain = "Project and training XP: %s%% of the game defaults",
    xp_required = "Level thresholds: %s%% of the game defaults",
    failure_rate = "Time: a breakdown every %s min on average (game: %s min)",
    repair_time = "Time: repair hold, e.g. rack restart %s s (game: %s s)",
    build_cost = "Money: building costs %s%% of the game's prices",
    part_cost = "Money: hardware costs %s%% of the game's prices",
    refund = "Money: dismantling refunds %s%% of the game's refund",
    delivery_time = "Time: truck delivery %s s, express %s s (game: %s s and %s s)",
    late_interest = "Money: interest on a late payment %s%% of the game's rate",
    cooling_cost = "Money: cooling and maintenance supplies cost %s%% of the game's cost",
    power_cost = "Money: power generation and maintenance supplies cost %s%% of the game's cost",
    overload_mult = "Incident rate above full load: x%s (game: x%s)",
    idle_mult = "Incident rate for idle devices: x%s (game: x%s)",
    sudden_share = "Share of failures with no warning: %s (game: %s)",
    warning_time = "Time: warning before failure %s s (game: %s s)",
    open_incidents = "Max simultaneous incidents: %s (game: %s)",
    startup_time = "Time: device startup and rack boot %s s (game: %s s)",
    grace_time = "Time: grace for new devices %s s (game: %s s)",
    quiet_time = "Time: longest stretch without incidents %s s (game: %s s)",
    breakdowns_enabled = "Turns the whole breakdown system on or off.",
    load_scaled = "Incident rate scales with how loaded the devices are.",
    drive_failures = "Enables or disables drive failures.",
    rack_outages = "Enables or disables rack power outages.",
    rack_air_filters = "Enables or disables clogged rack air filters.",
    penalty_rate = "SLA penalty per point: %s of revenue (game: %s). The pause penalty is scaled by the same slider from its own base.",
    cancel_fee = "Cancel fee: %s of contract value (game: %s)",
    completion_bonus = "Completion bonus: %s of contract value (game: %s). The five-nines bonus is scaled by the same slider from its own base.",
    rep_gain = "Reputation gain per contract: %s (game: %s)",
    rep_loss = "Reputation loss per SLA miss: %s (game: %s). Cancel and terminate losses are scaled by the same slider from their own bases.",
    competitor_speed = "Competitor take: %s of tokens per minute (game: %s)",
    offer_frequency = "Time: a cloud offer every %s min or more (game: %s min)",
    offer_expiry = "Time: offers expire after %s min (game: %s min)",
    pick_cheapest_racks = "Cloud customers pick the cheapest suitable racks.",
    loan_limits = "Money: top credit line $%s (game: $%s)",
    loan_fee = "Loan fee: %s of the amount (game: %s)",
    loan_window = "Time: shortest repayment plan %s min (game: %s min)",
    early_rebate = "Early repayment rebate: %s (game: %s)",
    revenue_share = "Max revenue garnished for repayment: %s (game: %s)",
  },
  toggle_value_on = "ON",
  toggle_value_off = "OFF",
  value = "x%s",
  default = "default x%s",
  decimal = ".",
  apply = "Apply",
  close = "Close",
  custom = "Custom settings",
  defaults = "Defaults",
}

local PL = {
  title = "Trudność i zarobki",
  preset_heading = "Poziom trudności",
  presets = { "Łatwy", "Domyślny", "Trudny", "Bardzo trudny" },
  subtitle = "1 = wartość z gry. Obowiązuje dla nowej albo wczytanej gry.",
  sections = { "Awarie i naprawy", "Koszty", "Kontrakty i reputacja", "Kredyty", "Dostawy i finansowanie", "Doświadczenie (EXP)", "Przychody" },
  labels = {
    earnings = "Zarobki",
    xp_gain = "Zdobywane EXP",
    xp_required = "EXP wymagane do awansu",
    failure_rate = "Częstotliwość awarii",
    repair_time = "Czas napraw",
    build_cost = "Koszt budowy",
    part_cost = "Cena części",
    refund = "Zwrot przy sprzedaży",
    delivery_time = "Czas dostawy",
    late_interest = "Odsetki za spóźnienie",
    cooling_cost = "Koszt chłodzenia",
    power_cost = "Koszt energii",
    overload_mult = "Awarie przy przeciążeniu",
    idle_mult = "Awarie bezczynnych",
    sudden_share = "Awarie bez ostrzeżenia",
    warning_time = "Czas ostrzeżenia",
    open_incidents = "Limit jednoczesnych awarii",
    startup_time = "Czas rozruchu",
    grace_time = "Karencja nowych urządzeń",
    quiet_time = "Maks. cisza między awariami",
    breakdowns_enabled = "System awarii",
    load_scaled = "Awarie zależne od obciążenia",
    drive_failures = "Awarie dysków",
    rack_outages = "Awarie zasilania szaf",
    rack_air_filters = "Filtry powietrza",
    penalty_rate = "Kary za SLA",
    cancel_fee = "Opłata za anulowanie",
    completion_bonus = "Bonus za ukończenie",
    rep_gain = "Zysk reputacji",
    rep_loss = "Utrata reputacji",
    competitor_speed = "Tempo konkurencji",
    offer_frequency = "Częstotliwość ofert",
    offer_expiry = "Ważność ofert",
    pick_cheapest_racks = "Wybór najtańszych szaf",
    loan_limits = "Limity kredytów",
    loan_fee = "Opłata za kredyt",
    loan_window = "Okno spłaty",
    early_rebate = "Rabat za wcześniejszą spłatę",
    revenue_share = "Limit poboru z przychodu",
  },
  -- Co zmienia współczynnik: czas albo pieniądze, z wartością po zmianie i wartością z gry.
  info = {
    earnings = "Produkty, platforma AI, kopanie i chmura: %s%% przychodu bazowego",
    xp_gain = "EXP z projektów i treningu: %s%% wartości z gry",
    xp_required = "Progi awansu: %s%% wartości z gry",
    failure_rate = "Czas: awaria średnio co %s min (w grze %s min)",
    repair_time = "Czas: przytrzymanie naprawy, np. restart szafy %s s (w grze %s s)",
    build_cost = "Pieniądze: budowa kosztuje %s%% cen z gry",
    part_cost = "Pieniądze: części kosztują %s%% cen z gry",
    refund = "Pieniądze: rozbieranie zwraca %s%% zwrotu z gry",
    delivery_time = "Czas: dostawa ciężarówką %s s, ekspres %s s (w grze %s s i %s s)",
    late_interest = "Pieniądze: odsetki od spóźnionej raty %s%% stawki z gry",
    cooling_cost = "Pieniądze: chłodzenie i materiały eksploatacyjne kosztują %s%% wartości z gry",
    power_cost = "Pieniądze: zasilanie i materiały eksploatacyjne kosztują %s%% wartości z gry",
    overload_mult = "Częstotliwość awarii ponad pełne obciążenie: x%s (w grze x%s)",
    idle_mult = "Częstotliwość awarii bezczynnych urządzeń: x%s (w grze x%s)",
    sudden_share = "Udział awarii bez ostrzeżenia: %s (w grze %s)",
    warning_time = "Czas: ostrzeżenie przed awarią %s s (w grze %s s)",
    open_incidents = "Limit jednoczesnych awarii: %s (w grze %s)",
    startup_time = "Czas: uruchomienie urządzeń i szaf po zaniku zasilania %s s (w grze %s s)",
    grace_time = "Czas: karencja nowych urządzeń %s s (w grze %s s)",
    quiet_time = "Czas: najdłuższa przerwa między awariami %s s (w grze %s s)",
    breakdowns_enabled = "Włącza lub wyłącza cały system awarii.",
    load_scaled = "Częstotliwość awarii zależy od obciążenia urządzeń.",
    drive_failures = "Włącza lub wyłącza awarie dysków.",
    rack_outages = "Włącza lub wyłącza awarie zasilania szaf.",
    rack_air_filters = "Włącza lub wyłącza zapchane filtry powietrza szaf.",
    penalty_rate = "Kara za punkt SLA: %s przychodu (w grze %s). Kara za pauzę: ten sam suwak, z własnej wartości bazowej.",
    cancel_fee = "Opłata za anulowanie: %s wartości kontraktu (w grze %s)",
    completion_bonus = "Bonus za ukończenie: %s wartości kontraktu (w grze %s). Bonus za pięć dziewiątek: ten sam suwak, z własnej wartości bazowej.",
    rep_gain = "Zysk reputacji za kontrakt: %s (w grze %s)",
    rep_loss = "Utrata reputacji za SLA: %s (w grze %s). Za anulowanie i zerwanie: ten sam suwak, z własnych wartości bazowych.",
    competitor_speed = "Konkurencja zabiera: %s tokenów na minutę (w grze %s)",
    offer_frequency = "Czas: oferta chmury co %s min lub rzadziej (w grze %s min)",
    offer_expiry = "Czas: oferty wygasają po %s min (w grze %s min)",
    pick_cheapest_racks = "Klienci chmury wybierają najtańsze pasujące szafy.",
    loan_limits = "Pieniądze: najwyższa linia kredytowa $%s (w grze $%s)",
    loan_fee = "Opłata za kredyt: %s kwoty (w grze %s)",
    loan_window = "Czas: najkrótszy plan spłaty %s min (w grze %s min)",
    early_rebate = "Rabat za wcześniejszą spłatę: %s (w grze %s)",
    revenue_share = "Maks. pobór z przychodu na ratę: %s (w grze %s)",
  },
  toggle_value_on = "WŁ.",
  toggle_value_off = "WYŁ.",
  value = "x%s",
  default = "domyślnie x%s",
  decimal = ",",
  apply = "Zastosuj",
  defaults = "Domyślne",
  close = "Zamknij",
  custom = "Własne ustawienia",
}
local T = EN

local ROWS = {
  { "failure_rate", "repair_time", "overload_mult", "idle_mult", "sudden_share",
    "warning_time", "open_incidents", "startup_time", "grace_time", "quiet_time",
    "breakdowns_enabled", "load_scaled", "drive_failures", "rack_outages", "rack_air_filters" },
  { "build_cost", "part_cost", "refund", "cooling_cost", "power_cost" },
  { "penalty_rate", "cancel_fee", "completion_bonus", "rep_gain", "rep_loss",
    "competitor_speed", "offer_frequency", "offer_expiry", "pick_cheapest_racks" },
  { "loan_limits", "loan_fee", "loan_window", "early_rebate", "revenue_share" },
  { "delivery_time", "late_interest" },
  { "xp_gain", "xp_required" },
  { "earnings" },
}
local PRESET_KEYS = {
  "failure_rate", "repair_time", "build_cost", "part_cost", "refund",
  "delivery_time", "late_interest", "xp_gain", "xp_required", "earnings",
  "cooling_cost", "power_cost",
  "overload_mult", "idle_mult", "sudden_share", "warning_time", "open_incidents",
  "startup_time", "grace_time", "quiet_time",
  "breakdowns_enabled", "load_scaled", "drive_failures", "rack_outages", "rack_air_filters",
  "penalty_rate", "cancel_fee", "completion_bonus", "rep_gain", "rep_loss",
  "competitor_speed", "offer_frequency", "offer_expiry", "pick_cheapest_racks",
  "loan_limits", "loan_fee", "loan_window", "early_rebate", "revenue_share",
}
-- Wartości presetów po nazwach kluczy; brak wpisu = wartość domyślna (1 = jak w grze).
local PRESETS = {
  { values = { failure_rate = 0.5, repair_time = 0.75, build_cost = 0.75, part_cost = 0.75,
      refund = 1, delivery_time = 0.75, late_interest = 0.5, xp_gain = 1.5,
      xp_required = 0.75, earnings = 1.5, cooling_cost = 0.85, power_cost = 0.85,
      overload_mult = 0.75, idle_mult = 0.75, sudden_share = 0.5, warning_time = 1.5,
      open_incidents = 0.75, startup_time = 0.75, grace_time = 1.5, quiet_time = 1.5,
      penalty_rate = 0.75, cancel_fee = 0.75, completion_bonus = 1.25, rep_gain = 1.25,
      rep_loss = 0.75, competitor_speed = 0.75, offer_frequency = 0.75, offer_expiry = 1.25,
      loan_limits = 1.25, loan_fee = 0.75, loan_window = 1.5, early_rebate = 1, revenue_share = 0.75 } },
  {},
  { values = { failure_rate = 3, repair_time = 1.5, build_cost = 2, part_cost = 2,
      refund = 0.75, delivery_time = 2, late_interest = 2, xp_gain = 0.75,
      xp_required = 1.5, earnings = 0.75, cooling_cost = 1.10, power_cost = 1.10,
      overload_mult = 1.25, idle_mult = 1.25, sudden_share = 1, warning_time = 0.75,
      open_incidents = 1.25, startup_time = 1.25, grace_time = 0.75, quiet_time = 0.75,
      penalty_rate = 1.25, cancel_fee = 1.25, completion_bonus = 0.75, rep_gain = 0.75,
      rep_loss = 1.25, competitor_speed = 1.25, offer_frequency = 1.25, offer_expiry = 0.75,
      loan_limits = 0.75, loan_fee = 1.25, loan_window = 0.75, early_rebate = 0.75, revenue_share = 1 } },
  { values = { failure_rate = 5, repair_time = 2, build_cost = 3, part_cost = 3,
      refund = 0.5, delivery_time = 3, late_interest = 3, xp_gain = 0.5,
      xp_required = 2, earnings = 0.5, cooling_cost = 1.20, power_cost = 1.20,
      overload_mult = 1.5, idle_mult = 1.5, sudden_share = 1, warning_time = 0.5,
      open_incidents = 1.5, startup_time = 1.5, grace_time = 0.5, quiet_time = 0.5,
      penalty_rate = 1.5, cancel_fee = 1.5, completion_bonus = 0.5, rep_gain = 0.5,
      rep_loss = 1.5, competitor_speed = 1.5, offer_frequency = 1.5, offer_expiry = 0.5,
      loan_limits = 0.5, loan_fee = 1.5, loan_window = 0.5, early_rebate = 0.5, revenue_share = 1 } },
}
-- Krok per klucz: 1 dla przełączników (0/1), 0.25 dla suwaków — jak w mod.json.
local STEPS = setmetatable({
  breakdowns_enabled = 1, load_scaled = 1, drive_failures = 1,
  rack_outages = 1, rack_air_filters = 1, pick_cheapest_racks = 1,
}, { __index = function() return 0.25 end })
local PANEL_WIDTH, PANEL_HEIGHT = 700, 1040 -- jednostki interfejsu gry; okno gry ma ich ok. 1117 w pionie
local COLLAPSED, HIDDEN = 1, 2 -- ESlateVisibility; 3 i 4 są nadal widoczne
local DIALOG = "DCTSaveGamesWidget" -- okno „Rozpocznij grę” gry
local LAYOUT = "/Script/UMG.Default__WidgetLayoutLibrary" -- pozycja kursora, skala i rozmiar viewportu
local UI_STYLE = "/Game/DCT/UI/DA_DCT_UIStyle.DA_DCT_UIStyle" -- kolor pustego toru (ComputeIdle)
local SCROLLBAR = 10 -- jednostki: grubość paska przewijania listy, ustawiana przez mod, żeby szerokość
local SCROLLBAR_PAD = 0 -- suwaka dała się policzyć (pole rozmiaru nie ogranicza szerokości w poziomie)
local HOLD_GAP = 0.25 -- s: tyle czasu bez kolejnego wołania znaczy, że przycisk puszczono
local FIRST_REPEAT = 1.2 -- s: tyle od naciśnięcia czekam na pierwsze powtórzenie
local DRAG_BAND = 40 -- w pionie: tak daleko od suwaka można zejść w trakcie przeciągania
-- Geometria panelu w jednostkach interfejsu: jeden źródło dla budulca i dla layout().
local GEO = {
  slider_w = 280, slider_h = 24, -- pole suwaka (obszar trafienia); tor jest w nim wyśrodkowany
  track_h = 6, thumb = 20, -- tor i suwak: rozmiary SliderTrack i SliderThumb ze stylu gry
  tick_w = 2, tick_h = 12, -- kreska ×1, czyli wartość z gry, na torze
  value_w = 52, gap = 12, -- kolumna wartości i odstępy w wierszu: etykieta | suwak | wartość
  row_pad = 10, info_gap = 4, -- wypełnienie wiersza w pionie i odstęp nad opisem
  info_size = 14, -- rozmiar opisu pod suwakiem
  group_pad = 16, -- wypełnienie panelu sekcji w poziomie
  head_top = 20, head_bottom = 8, -- odstępy nad nagłówkiem sekcji i pod nim
  bar_pad = 16, seg_gap = 8, seg_gap_x = 4, -- pasek presetów: od nagłówka okna, pod podpisem, między segmentami
}

-- Wartości z gry do opisów: klasa ustawień, właściwość, i czy współczynnik dzieli czas (awarie).
local LIVE = {
  failure_rate = { "DCTBreakdownSettings", "MeanMinutesBetweenIncidents", true },
  repair_time = { "DCTBreakdownSettings", "RackRestartHoldSeconds", false },
  delivery_time = { "DCTSupplySettings", "FreightDeliverySeconds", false },
  delivery_time_express = { "DCTSupplySettings", "FreightExpressDeliverySeconds", false },
  -- Nowe w 0.3.16: każdy nowy suwak ma opis z wartością aktualną z gry.
  overload_mult = { "DCTBreakdownSettings", "OverloadIncidentMultiplier", false },
  idle_mult = { "DCTBreakdownSettings", "IdleIncidentMultiplier", false },
  sudden_share = { "DCTBreakdownSettings", "SuddenFailureShare", false },
  warning_time = { "DCTBreakdownSettings", "MinWarningSeconds", false },
  open_incidents = { "DCTBreakdownSettings", "MaxOpenIncidents", false }, -- liczba, nie procent
  startup_time = { "DCTBreakdownSettings", "StartupSeconds", false },
  grace_time = { "DCTBreakdownSettings", "DeviceGraceSeconds", false },
  quiet_time = { "DCTBreakdownSettings", "MaxQuietSeconds", false },
  penalty_rate = { "DCTCloudSettings", "PenaltySharePerPoint", false },
  cancel_fee = { "DCTCloudSettings", "CancelFeeShare", false },
  completion_bonus = { "DCTCloudSettings", "CompletionBonusShare", false },
  rep_gain = { "DCTCloudSettings", "RepGain", false },
  rep_loss = { "DCTCloudSettings", "RepLoss", false },
  competitor_speed = { "DCTCloudSettings", "CompetitorTakePerMinute", false },
  offer_frequency = { "DCTCloudSettings", "OfferEveryMinMinutes", false },
  offer_expiry = { "DCTCloudSettings", "OfferExpiryMinMinutes", false },
  loan_limits = { "DCTLoanSettings", "CreditLines[12]", false }, -- najwyższa linia, liczba
  loan_fee = { "DCTLoanSettings", "Plans[1].FeeShare", false },
  loan_window = { "DCTLoanSettings", "Plans[1].Minutes", false },
  early_rebate = { "DCTLoanSettings", "EarlyRepayRebate", false },
  revenue_share = { "DCTLoanSettings", "MaxRevenueShare", false },
}
-- Suwaki kosztów bez klasy ustawień (OperatingCosts działa na assetach runtime): jawna
-- gałąź procentowa w info_text, nie ogólna ścieżka "%% wartości z gry".
local PERCENT_KEYS = { cooling_cost = true, power_cost = true }
-- main.lua: DEFAULTS, LIMITS, read_config, save_config, next_reason
local deps
local panel, working, offered -- offered: panel pokazany dla bieżącego otwarcia okna gry
local saved -- config.json z chwili otwarcia: wartość różna od niego to zmiana niezastosowana
local cached_panel
local seen_hidden = false
local made = 0 -- licznik nazw widgetów

local function alive(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function close_panel()
  local p = panel
  panel = nil
  if not p then return end
  p.hold, p.drag, p.pressed, p.lay, p.timer = nil, nil, nil, nil, nil
  if alive(p.widget) then p.widget:SetVisibility(COLLAPSED) end
end

local function discard_panel()
  panel = nil
  local p = cached_panel
  cached_panel = nil
  if p and alive(p.widget) then pcall(function() p.widget:RemoveFromParent() end) end
end

local function apply_and_close()
  local ok, err = pcall(deps.apply_config, working)
  if not ok then
    DCT.warn("menu: nie można zastosować ustawień (%s)", tostring(err))
    return
  end
  close_panel()
end

-- Liczby --------------------------------------------------------------------------------

-- Liczba albo wartość opakowanego parametru silnika, albo nil.
local function number(v)
  if v == nil then return nil end
  if type(v) == "number" then return v end
  local ok, n = pcall(function() return v:get() end)
  return ok and type(n) == "number" and n or nil
end

local function num(v)
  v = math.floor(v * 100 + 0.5) / 100
  local s = v == math.floor(v) and string.format("%d", v) or ("%g"):format(v)
  return (s:gsub("%.", T.decimal))
end

local function q(v) return v and num(v) or "?" end

-- Wartość z gry odczytana z ustawień klasy. Po zastosowaniu tweaków jest tam oryginał
-- razy (albo podzielony przez) działający współczynnik.
local function game_value(spec, applied)
  local ok, now = pcall(function() return DCT.get(DCT.settings(spec[1]), spec[2]) end)
  if not ok or type(now) ~= "number" then return nil end
  if applied == 0 then return nil end -- the original is supplied by SET_ORIGINALS
  return spec[3] and now * applied or now / applied
end

-- Klucze liczbowe (IntProperty z SET absolutnym): efekt = floor(podstawa x x + 0.5).
local COUNT_KEYS = { open_incidents = true, loan_limits = true, loan_window = true }

local function info_text(key, f, base)
  local text
  if key == "failure_rate" or key == "repair_time" then
    local b = base[key]
    -- awarie: czas podzielony przez współczynnik; naprawy: czas razy współczynnik
    local now = b and (key == "failure_rate" and b / f or b * f) or nil
    text = T.info[key]:format(q(now), q(b))
  elseif key == "delivery_time" then
    local b, b2 = base.delivery_time, base.delivery_time_express
    text = T.info[key]:format(q(b and b * f), q(b2 and b2 * f), q(b), q(b2))
  elseif STEPS[key] == 1 then
    text = T.info[key] -- przełącznik: opis bez wartości liczbowych
  elseif PERCENT_KEYS[key] then
    text = T.info[key]:format(num(f * 100)) -- koszty: procent kosztu z gry
  elseif COUNT_KEYS[key] then
    local b = base[key]
    text = T.info[key]:format(q(b and math.floor(b * f + 0.5)), q(b))
  elseif LIVE[key] then
    local b = base[key]
    text = T.info[key]:format(q(b and b * f), q(b))
  else
    text = T.info[key]:format(num(f * 100))
  end
  return text .. " · " .. T.default:format(num(deps.DEFAULTS[key]))
end

-- Pozycje -------------------------------------------------------------------------------

-- Pozycja kursora w pikselach viewportu, albo nil. Jedyna droga, która w menu głównym daje
-- liczby, to biblioteka układu: kontroler gracza zwraca tam fałsz i zera. Silnik podaje pozycję
-- w jednostkach przed skalą interfejsu, więc piksele wychodzą dopiero po pomnożeniu przez skalę
-- (sprawdzone w grze: kliknięcia w „Zamknij” i „X” bez tego trafiały 12,5% za daleko).
local mouse_note = false
local function mouse_xy()
  local ok, mx, my = pcall(function()
    local pc, lib = DCT.player(), DCT.object(LAYOUT)
    local pos, scale = lib:GetMousePositionOnViewport(pc), lib:GetViewportScale(pc)
    return number(pos.X) * scale, number(pos.Y) * scale
  end)
  if ok and mx and my then return mx, my end
  if not mouse_note then
    mouse_note = true
    DCT.log("pozycji kursora nie da się odczytać (%s); zostaje stan „najechania”", tostring(ok and "brak liczb" or mx))
  end
  return nil
end

-- Trzymanie lewego przycisku. Podpięcie klawisza woła mod przy naciśnięciu, potem przy trzymaniu
-- wielokrotnie (po ok. 0,45 s, dalej co ok. 0,15 s) i na koniec przy puszczeniu, a tych wołań
-- nie da się od siebie odróżnić. O puszczeniu decydują więc dwa źródła:
--   * stan przycisku w Slate (KismetInputLibrary:IsKeyDown), jeśli silnik go udostępnia;
--   * w przeciwnym razie rytm wołań: dopóki przychodzą, przycisk jest trzymany.
-- Kontrolera gracza (IsInputKeyDown) nie używam: w menu głównym widzi mysz jako puszczoną także
-- przy trzymaniu (sprawdzone w grze 2026-12-15), więc przerywał przeciąganie od razu.
local LEFT_BUTTON = { KeyName = FName("LeftMouseButton") }
local key_note, key_broken = false, false
local function button_down() -- true albo false ze Slate; nil, gdy silnik nie odpowiada
  if key_broken then return nil end
  local ok, down = pcall(function()
    return DCT.object("/Script/Engine.Default__KismetInputLibrary"):IsKeyDown(DCT.player(), LEFT_BUTTON) == true
  end)
  if ok then return down end
  if not key_note then
    key_note = true
    DCT.log("stanu przycisku myszy w Slate nie udało się odczytać (%s); o puszczeniu decyduje rytm wołań", tostring(down))
  end
  return nil
end

-- Początek trzymania: p.hold liczy wołania od naciśnięcia. Przy naciśnięciu przycisk jest na pewno
-- wciśnięty, więc gdy Slate mówi, że nie jest, jego stan jest niewiarygodny i zostaje rytm wołań.
local function start_hold(p)
  local now = os.clock()
  p.pressed = now
  local down = button_down()
  p.hold = down == true and { since = now, last = now, repeats = 0 } or nil
  if down == false then
    key_broken = true
    DCT.log("stan przycisku w Slate mówi „puszczony” przy naciśnięciu; o puszczeniu decyduje rytm wołań")
  end
end

-- Czy przycisk już puszczono.
local function hold_over(p, now)
  local down = button_down()
  if down ~= nil then return not down end
  local h = p.hold
  if now - h.last < HOLD_GAP then return false end
  return not (h.repeats == 0 and now - h.since < FIRST_REPEAT)
end
-- Widgety --------------------------------------------------------------------------------

-- Nazwa musi różnić się od wzorca ModKitu („<id moda>_<klasa><licznik>”), bo przy tej samej
-- nazwie w tym samym właścicielu silnik zwraca już istniejący widget zamiast tworzyć nowy.
local function new(class, tree)
  made = made + 1
  local cls = StaticFindObject("/Script/UMG." .. class)
  if not alive(cls) then error("nie mogę utworzyć " .. class, 0) end -- pusty wskaźnik klasy do konstruktora wywaliłby grę
  local o = StaticConstructObject(cls, tree, FName("HardModePanel_" .. class .. "_" .. made))
  if not alive(o) then error("nie mogę utworzyć " .. class, 0) end
  return o
end

local function pad(l, t, r, b) return { Left = l, Top = t or l, Right = r or l, Bottom = b or t or l } end

-- Wyrównania w UMG: 0 = wypełnij, 1 = do lewej/góry, 2 = środek, 3 = do prawej/dołu.
local FILL, MIDDLE, TO_LEFT = 0, 2, 1
local JUSTIFY_RIGHT = 2 -- ETextJustify::Right
-- ESlateSizeRule: 0 = rozmiar z zawartości, 1 = wypełnia wolne miejsce.
local BY_CONTENT, STRETCH = 0, 1

local function add_to_row(row, child, left, stretch) -- stretch: zajmuje wolną szerokość
  local slot = row:AddChildToHorizontalBox(child)
  slot:SetPadding(pad(left or 0, 0, 0, 0))
  slot:SetVerticalAlignment(MIDDLE)
  if stretch then slot:SetSize({ SizeRule = STRETCH, Value = 1 }) end
  return slot
end

local function hovered(box)
  local ok, h = pcall(function() return box:IsHovered() end)
  return ok and h == true
end

-- Pozycja suwaka (0..steps) dla wartości; set_index ustawia wartość tej pozycji.
local function position(key, value)
  return math.floor((value - deps.LIMITS[key][1]) / STEPS[key] + 0.5)
end
local function set_index(sl, n)
  working[sl.key] = deps.LIMITS[sl.key][1] + math.max(0, math.min(sl.steps, n)) * STEPS[sl.key]
end
local function index_of(sl) return position(sl.key, working[sl.key]) end

-- Compare actual saved multipliers, including presets whose values are off the slider grid.
local function preset_matches(index)
  local preset = PRESETS[index]
  for _, key in ipairs(PRESET_KEYS) do
    local v = preset.values and preset.values[key] or deps.DEFAULTS[key]
    if math.abs(working[key] - v) > 0.000001 then return false end
  end
  return true
end

-- Kolory ---------------------------------------------------------------------------------

local function rgba(r, g, b, a) return { R = r, G = g, B = b, A = a or 1 } end
local function ink(c) return { SpecifiedColor = c, ColorUseRule = 0 } end
-- Kolor ze stylu gry z własną przezroczystością: włosowe linie i ramki.
local function veil(c, alpha) return rgba(c.R, c.G, c.B, alpha) end
local function recolor(widget, color) pcall(function() widget:SetColorAndOpacity(ink(color)) end) end

-- Odcień pustego toru: ComputeIdle ze stylu gry (bezczynny segment na paskach gry).
local idle
local function track_color()
  if idle then return idle end
  local ok, c = pcall(function() return DCT.object(UI_STYLE).ComputeIdle end)
  idle = ok and type(c) == "table" and type(c.R) == "number" and rgba(c.R, c.G, c.B, c.A)
    or rgba(0.117, 0.162, 0.279)
  return idle
end

-- Wielkie litery także dla polskich znaków: upper() Lua zna tylko ASCII („TRUDNOśCI”).
local UPPER = { ["ą"] = "Ą", ["ć"] = "Ć", ["ę"] = "Ę", ["ł"] = "Ł", ["ń"] = "Ń", ["ó"] = "Ó", ["ś"] = "Ś", ["ź"] = "Ź", ["ż"] = "Ż" }
local function caps(s)
  local out = {}
  for _, code in utf8.codes(s) do
    local ch = utf8.char(code)
    out[#out + 1] = UPPER[ch] or ch
  end
  return table.concat(out):upper()
end

-- Podpis: wersaliki z rozstrzeleniem. Rozstrzelenie jest w informacji o foncie i działa tylko,
-- gdy ją ustawię, zanim widget trafi do widoku (w tej kompilacji gry nie ma SetLetterSpacing).
local function caption(tree, value, color)
  local t = DCT.ui.text(tree, caps(value), DCT.ui.style().CaptionSize, color, "SemiBold")
  pcall(function() t.Font.LetterSpacing = 1 end)
  return t
end

-- Pozioma linia grubości 1: bez promienia, bez obrysu.
local function hairline(tree, color)
  local line = new("SizeBox", tree)
  line:SetHeightOverride(1)
  line:SetContent(DCT.ui.box(tree, color, color, 0, 0, pad(0)))
  return line
end

local slider_note = false -- jedno ostrzeżenie na sesję, gdy suwaka nie da się przesunąć

-- Suwak wiersza: tor na całą szerokość, wypełnienie, kreska ×1 i suwak, jedno na drugim.
local function make_slider(tree, key, bg)
  local ui, s = DCT.ui, DCT.ui.style()
  local W, H, T = GEO.slider_w, GEO.slider_h, GEO.thumb
  local lo, hi = deps.LIMITS[key][1], deps.LIMITS[key][2]
  local round = GEO.track_h / 2
  local mark_color = veil(s.TextSubtle, 1)

  local track = ui.box(tree, track_color(), s.InputOutline, round, 1, pad(0))
  local fill = ui.box(tree, s.AccentBright, s.AccentBright, round, 0, pad(0))
  local mark = ui.box(tree, mark_color, mark_color, 1, 0, pad(0))
  local thumb = ui.box(tree, s.Text, bg, T / 2, 2, pad(0)) -- obrys w tle panelu oddziela go od toru

  -- Nakładka: każda warstwa to pole o znanej wysokości, w pionie na środku. Tor wypełnia szerokość;
  -- wypełnienie, kreska i suwak są dosunięte do lewej, a kreska i suwak przesuwane wypełnieniem gniazda.
  local overlay = new("Overlay", tree)
  local function layer(widget, width, height, align, left)
    local box = new("SizeBox", tree)
    if width then box:SetWidthOverride(width) end
    box:SetHeightOverride(height)
    box:SetContent(widget)
    local slot = overlay:AddChildToOverlay(box)
    slot:SetHorizontalAlignment(align)
    slot:SetVerticalAlignment(MIDDLE)
    slot:SetPadding(pad(left or 0, 0, 0, 0))
    return slot, box
  end
  layer(track, nil, GEO.track_h, FILL)
  local _, fill_box = layer(fill, 0, GEO.track_h, TO_LEFT)
  -- Kreska ×1, czyli wartość z gry; dla przełączników leży na końcu „WŁ.”. Środek kciuka dla
  -- ułamka f jest na f*(W-T)+T/2 (droga kciuka jest krótsza od toru o jego szerokość).
  local mark_center = (1 - lo) / (hi - lo) * (W - T) + T / 2
  local mark_left = math.max(0, math.min(W - GEO.tick_w, mark_center - GEO.tick_w / 2))
  layer(mark, GEO.tick_w, GEO.tick_h, TO_LEFT, mark_left)
  local thumb_slot = layer(thumb, T, T, TO_LEFT)

  local frame = new("SizeBox", tree)
  frame:SetWidthOverride(W)
  frame:SetHeightOverride(H)
  frame:SetContent(overlay)

  local sl = { key = key, steps = math.floor((hi - lo) / STEPS[key] + 0.5), frame = frame }
  local shown -- lewa krawędź suwaka na ekranie: bez zmiany nie ruszam widgetów
  function sl:index_at(mx, my, dragging, r)
    if not r then return nil end
    local band = dragging and DRAG_BAND or 0
    local top = dragging and r.y or r.top
    local bottom = dragging and (r.y + r.h) or r.bottom
    if my < top - band or my > bottom + band or mx < r.x - 8 or mx > r.x + r.w + 8 then return nil end
    -- Suwak dochodzi do obu końców toru, więc jego droga jest o jego szerokość krótsza od toru.
    local travel = r.w * (W - T) / W
    local x = mx - r.x - (r.w - travel) / 2
    return math.max(0, math.min(self.steps, math.floor(x / travel * self.steps + 0.5)))
  end

  -- Pasek pokazuje wartość. Pozycja kursora wybiera krok z zakresu ustawienia.
  function sl:update()
    local n = self.steps
    -- Pozycja ułamkowa zamiast indeksu z siatki: wartości spoza siatki kroków (presety 0,85/1,10/1,20)
    -- mają kciuk zgodny z pokazywaną wartością; przy przeciąganiu wartość jest z siatki, więc bez zmian.
    local f = math.max(0, math.min(1, (working[self.key] - deps.LIMITS[self.key][1]) / (STEPS[self.key] * n)))
    local x = f * (W - T) -- lewa krawędź suwaka
    -- Przełącznik (STEPS=1): pusty albo pełny tor, bez 50 % przy wyłączonym. Suwak: wypełnienie
    -- od początku toru do środka suwaka.
    local w = STEPS[self.key] == 1 and f * W or (f == 0 and 0 or x + T / 2)
    if shown == x then return end
    shown = x
    local ok, e = pcall(function()
      fill_box:SetWidthOverride(w)
      thumb_slot:SetPadding(pad(x, 0, 0, 0))
    end)
    if not ok and not slider_note then
      slider_note = true
      DCT.warn("suwak %s: nie mogę go przesunąć (%s)", tostring(self.key), tostring(e))
    end
  end
  return sl
end

-- Wiersz ustawienia: „etykieta | suwak | wartość”, pod tym opis. group: panel sekcji, do którego wiersz trafia.
local function add_setting(m, sliders, group, base, key, first)
  local ui, s, tree = DCT.ui, DCT.ui.style(), m.tree
  local col, head = new("VerticalBox", tree), new("HorizontalBox", tree)
  local label = ui.text(tree, T.labels[key], s.BodySize, s.Text, "Regular")
  pcall(function() label:SetAutoWrapText(true) end) -- długa etykieta łamie się zamiast wychodzić za wiersz
  add_to_row(head, label, 0, true)
  local sl = make_slider(tree, key, group.bg)
  add_to_row(head, sl.frame, GEO.gap)
  local value = ui.text(tree, "", s.BodySize, s.Text, "SemiBold")
  pcall(function() value:SetJustification(JUSTIFY_RIGHT) end)
  local holder = new("SizeBox", tree) -- stała szerokość: wartości w kolumnie
  holder:SetWidthOverride(GEO.value_w)
  holder:SetContent(value)
  add_to_row(head, holder, GEO.gap)
  col:AddChildToVerticalBox(head)
  local info = ui.text(tree, "", GEO.info_size, s.TextSubtle, "Regular")
  pcall(function() info:SetAutoWrapText(true) end) -- długi opis łamie się w wierszu zamiast wychodzić za niego
  local slot = col:AddChildToVerticalBox(info)
  slot:SetPadding(pad(0, GEO.info_gap, 0, 0))
  if not first then group.inner:AddChildToVerticalBox(hairline(tree, group.line)) end -- linia między wierszami
  slot = group.inner:AddChildToVerticalBox(col)
  slot:SetPadding(pad(0, GEO.row_pad))

  sliders[#sliders + 1] = sl
  m.rows[col:GetAddress()] = sl -- UE4SS may return a different Lua wrapper for the same widget
  sl.line, sl.col, sl.info, sl.label = head, col, info, label
  local last_value, last_info, last_multiplier, last_dirty
  m.controls[#m.controls + 1] = { update = function()
    local multiplier = working[key]
    local dirty = multiplier ~= saved[key] -- zmiana niezastosowana
    if multiplier == last_multiplier and dirty == last_dirty then return end
    last_multiplier, last_dirty = multiplier, dirty
    -- Przełącznik pokazuje WŁ./WYŁ. zamiast "x0"/"x1".
    local v = STEPS[key] == 1
      and (multiplier == 1 and T.toggle_value_on or T.toggle_value_off)
      or T.value:format(num(multiplier))
    local i = info_text(key, multiplier, base)
    if v ~= last_value then last_value = v; value:SetText(FText(v)) end
    if i ~= last_info then last_info = i; info:SetText(FText(i)) end
    recolor(value, dirty and s.AccentBright or s.Text)
    sl:update()
  end }
end

-- Sekcja: nagłówek z numerem, nazwą i linią, pod nim jeden panel z wierszami ustawień.
local function add_section(m, sliders, groups, base, number, keys)
  local ui, s, tree = DCT.ui, DCT.ui.style(), m.tree
  local head = new("HorizontalBox", tree)
  add_to_row(head, ui.text(tree, ("%02d"):format(number), s.CaptionSize, s.TextSubtle, "SemiBold"), 0)
  add_to_row(head, caption(tree, T.sections[number], s.Text), 8)
  add_to_row(head, hairline(tree, veil(s.TextSubtle, 0.24)), 12, true)
  local space = new("Border", tree) -- odstępy nad nagłówkiem i pod nim
  space:SetBrushColor(veil(s.Text, 0))
  space:SetPadding(pad(0, GEO.head_top, 0, GEO.head_bottom))
  space:SetContent(head)
  m.list:AddChild(space)
  m.items[#m.items + 1] = space

  local p = s.panels and s.panels[1] -- karta: ten sam styl co wiersze menu ModKitu
    or { fill = { R = 0.0018, G = 0.0056, B = 0.0137, A = 0.96 }, outline = s.InputOutline, width = 1 }
  local group = { inner = new("VerticalBox", tree), bg = p.fill, line = veil(s.TextSubtle, 0.16) }
  local box = ui.box(tree, p.fill, veil(s.TextSubtle, 0.22), s.SmallCornerRadius, 1, pad(GEO.group_pad, 0))
  box:SetContent(group.inner)
  m.list:AddChild(box)
  m.items[#m.items + 1] = box
  m.groups[box] = group
  for i, key in ipairs(keys) do add_setting(m, sliders, group, base, key, i == 1) end
end

local function build_menu(m)
  local sliders, base, items, groups = {}, {}, {}, {}
  for name, spec in pairs(LIVE) do base[name] = game_value(spec, working[name:gsub("_express$", "")]) end
  -- Pola z SET absolutnym: baza z pomiaru sprzed tweaków (dzielenie live/f zniekształcałoby
  -- ją o zaokrąglenie floor). Fallback na stary odczyt, gdy pomiaru brak.
  for name, orig in pairs(deps.SET_ORIGINALS or {}) do
    if type(orig) == "number" then base[name] = orig end
  end
  m.sliders, m.items, m.groups, m.rows = sliders, items, groups, {}
  local ui, s, tree = DCT.ui, DCT.ui.style(), m.tree
  -- Pasek przewijania zawsze ten sam: bez tego szerokość wierszy zależy od tego, czy lista się przewija.
  pcall(function()
    m.list:SetScrollbarThickness(SCROLLBAR)
    m.list:SetScrollbarPadding(SCROLLBAR_PAD)
    m.list:SetAlwaysShowScrollbar(true)
  end)

  -- Pasek presetów nad listą, poza przewijaniem: podpis, stan „własne ustawienia” i segmenty.
  local bar, row, controls = new("VerticalBox", tree), new("HorizontalBox", tree), {}
  local state = caption(tree, "", s.AccentBright)
  local caption_row = new("HorizontalBox", tree)
  add_to_row(caption_row, caption(tree, T.preset_heading, s.TextSubtle), 0, true)
  add_to_row(caption_row, state, 8)
  bar:AddChildToVerticalBox(caption_row)
  local slot = bar:AddChildToVerticalBox(row)
  slot:SetPadding(pad(0, GEO.seg_gap))
  slot = m.top:AddChildToVerticalBox(bar)
  slot:SetPadding(pad(0, GEO.bar_pad))
  m.preset_row, m.preset_controls, m.preset_caption = row, controls, caption_row
  local secondary = s.buttons and s.buttons[1]
  local hover = secondary and secondary.hover or rgba(0.006, 0.03, 0.09) -- jak przycisk „Secondary” ModKitu
  for index, preset in ipairs(PRESETS) do
    local left = index == 1 and 0 or GEO.seg_gap_x
    local control = m:button_at(function(widget) add_to_row(row, widget, left) end,
      T.presets[index], "Secondary", function()
        for i, key in ipairs(PRESET_KEYS) do
          working[key] = preset.values and preset.values[key] or deps.DEFAULTS[key]
        end
      end, s.ControlHeightSmall)
    control.preset, control.index = true, index
    controls[index] = control
    -- Zaznaczony jest segment presetu zgodnego z ustawieniami; reszta jest przygaszona.
    m.controls[#m.controls + 1] = { update = function()
      local on = preset_matches(index)
      if on == control.on then return end
      control.on = on
      control.fill, control.hover, control.state = on and s.Accent or s.InputFill, on and s.AccentBright or hover, nil
      recolor(control.text, on and s.Text or s.TextSubtle)
    end }
  end
  local custom_note
  m.controls[#m.controls + 1] = { update = function()
    local custom = true
    for i = 1, #PRESETS do
      if preset_matches(i) then custom = false; break end
    end
    if custom == custom_note then return end
    custom_note = custom
    local text = custom and caps(T.custom) or ""
    pcall(function() state:SetText(FText(text)) end)
  end }

  for i, keys in ipairs(ROWS) do add_section(m, sliders, groups, base, i, keys) end
  m:button(T.apply, "Primary", apply_and_close)
  m:button(T.close, "Ghost", close_panel)
end
local layout -- zdefiniowane niżej: liczy położenia kontrolek przy naciśnięciu
local scroll_note = false -- jedno wydanie asercji GetScrollOffset na sesję
local function paint_loop(p)
  if panel ~= p then return true end
  if not alive(p.widget) then panel = nil; return true end
  if p.hold and hold_over(p, os.clock()) then p.hold, p.drag = nil, nil end
  if p.drag and button_down() == true then
    local mx, my = mouse_xy()
    local n = mx and p.drag:index_at(mx, my, true, p.lay.sliders[p.drag.key])
    if n and n ~= index_of(p.drag) then set_index(p.drag, n) end
  end
  local ok, e = pcall(p.menu.paint, p.menu)
  if not ok then
    DCT.warn("menu zamknięte: %s", tostring(e))
    discard_panel()
    return true
  end
end

local function open_panel()
  T = deps.language() == "pl" and PL or EN
  if panel then return end -- tylko jeden panel naraz
  local pc, ui = DCT.player(), DCT.ui
  if not pc or type(ui) ~= "table" or type(ui.menu) ~= "function" then
    DCT.warn("menu: brak kontrolera gracza albo DCT.ui w tej wersji ModKitu")
    return
  end
  working = deps.read_config()
  saved = {}
  for key, value in pairs(working) do saved[key] = value end
  local cached = cached_panel
  if cached and cached.language == T and alive(cached.widget) and alive(cached.owner)
    and cached.owner:GetFullName() == pc:GetFullName() then
    cached.moved = os.clock()
    cached.menu:paint()
    cached.widget:SetVisibility(4)
    panel = cached
    local timer = {}
    cached.timer = timer
    DCT.every(50, function()
      if cached.timer ~= timer then return true end
      return paint_loop(cached)
    end)
    return
  end
  discard_panel()
  local ok, m = pcall(ui.menu, { title = T.title, subtitle = T.subtitle, width = PANEL_WIDTH, height = PANEL_HEIGHT, build = build_menu })
  if not ok then DCT.warn("menu: %s", tostring(m)); return end
  local built, w = pcall(m.build, m, pc)
  if not built then DCT.warn("menu: nie mogę zbudować panelu: %s", tostring(w)); return end
  -- Pierwszy przycisk to „X” z nagłówka; bez tego zamykałby menu ModKitu, a nie panel.
  local x = m.controls[1]
  if x and x.fn then x.fn = close_panel end
  w.bIsFocusable = false -- klawiatura zostaje przy oknie gry, więc Esc zamyka oba
  w:SetVisibility(4) -- widoczny, sam nie łapie myszy
  w:AddToViewport(50) -- nad oknem gry
  local p = { menu = m, widget = w, owner = pc, language = T, sliders = m.sliders, moved = os.clock() }
  panel, cached_panel = p, p
  local timer = {}
  p.timer = timer
  DCT.every(50, function()
    if p.timer ~= timer then return true end
    return paint_loop(p)
  end)
  DCT.log("menu otwarte nad oknem „Rozpocznij grę”")
end
-- Położenia kontrolek --------------------------------------------------------------------
-- Silnik nie udostępnia z Luy geometrii widgetów (struktura wychodzi pusta, a funkcji
-- pomocniczych nie ma w tej wersji). Zna za to skalę interfejsu, rozmiar viewportu i pożądane
-- rozmiary widgetów. Okno panelu ma stały rozmiar i jest wyśrodkowane, a listę buduję ja, więc
-- położenie każdej kontrolki w jednostkach układu wychodzi z wypełnień i wysokości nad nią.

-- Wysokość pożądana widgetu (jednostki układu), albo nil.
local function height_of(w)
  local ok, h = pcall(function()
    local v = w:GetDesiredSize()
    return number(v.Y)
  end)
  return ok and h or nil
end

-- Szerokość pożądana widgetu (jednostki układu), albo nil.
local function width_of(w)
  local ok, wd = pcall(function()
    local v = w:GetDesiredSize()
    return number(v.X)
  end)
  return ok and wd or nil
end

-- skala, szerokość i wysokość viewportu w pikselach, albo nil.
local function viewport_of(pc)
  local ok, scale, vw, vh = pcall(function()
    local lib = DCT.object(LAYOUT)
    local v = lib:GetViewportSize(pc)
    return lib:GetViewportScale(pc), number(v.X), number(v.Y)
  end)
  if ok and scale and vw and vh and scale > 0 then return scale, vw, vh end
  return nil
end
local shape_note = false -- jedno wydanie opisu układu na sesję: rzeczywiste wymiary wiersza
-- Położenia w pikselach viewportu, albo nil i powód:
--   sliders[klucz] i buttons[kontrolka z m.controls] = { x, y, w, h }; skala, okno (x, y, w, h).
layout = function(p)
  local m, s = p.menu, DCT.ui.style()
  local pc = DCT.player()
  local scale, vw, vh
  if pc then scale, vw, vh = viewport_of(pc) end
  if not scale then return nil, "brak skali albo rozmiaru viewportu" end
  local ox, oy = (vw - PANEL_WIDTH * scale) / 2, (vh - PANEL_HEIGHT * scale) / 2
  local function rect(x, y, w, h) return { x = ox + x * scale, y = oy + y * scale, w = w * scale, h = h * scale } end
  local out = { sliders = {}, buttons = {}, skala = scale,
    okno = { x = ox, y = oy, w = PANEL_WIDTH * scale, h = PANEL_HEIGHT * scale } }

  -- Kolumna okna (tak buduje ją ModKit): nagłówek, pasek presetów, lista, stopka. ModKit
  -- dokładał już nowe dzieci, więc wysokości przed listą liczę po kolei, a stopkę biorę po nazwie.
  local ok, before, footer_h, bar_h = pcall(function()
    local column, list_name, sum = m.list:GetParent(), m.list:GetFullName(), 0
    for i = 0, 31 do
      local child = column:GetChildAt(i)
      if not alive(child) then break end
      if child:GetFullName() == list_name then return sum, height_of(m.footer), height_of(m.top) end
      local h = height_of(child)
      if not h then return nil end
      sum = sum + h
    end
  end)
  if not ok or not (before and footer_h) or footer_h <= 0 then return nil, "brak wysokości nagłówka i stopki" end

  -- Segmenty presetów: pod nagłówkiem okna i odstępem paska, pod podpisem; od lewej krawędzi treści.
  local caption_h = height_of(m.preset_caption)
  if not bar_h or not caption_h then return nil, "brak wysokości paska presetów" end
  local seg_y = s.SpaceXL + (before - bar_h) + GEO.bar_pad + caption_h + GEO.seg_gap
  local x = s.SpaceXL
  for _, control in ipairs(m.preset_controls) do
    local width = width_of(control.box)
    if not width or width <= 0 then return nil, "brak szerokości segmentu presetu" end
    out.buttons[control] = rect(x, seg_y, width, s.ControlHeightSmall)
    x = x + width + GEO.seg_gap_x
  end

  -- Lista: treść pod paskiem presetów. Gdy jest wyższa od listy, jest przewinięta o „offset” do góry.
  -- Bez odczytu przewinięcia jest ono nieznane, więc dłuższa lista wyklucza liczenie położeń.
  local top = s.SpaceXL + before + s.SpaceL
  local visible = PANEL_HEIGHT - 2 * s.SpaceXL - before - footer_h - 2 * s.SpaceL
  local heights, content = {}, 0
  for i, item in ipairs(m.items) do
    heights[i] = height_of(item)
    if not heights[i] or heights[i] <= 0 then return nil, "brak wysokości elementu listy" end
    content = content + heights[i]
  end
  local ok_off, offset = pcall(function() return m.list:GetScrollOffset() end)
  if not ok_off or type(offset) ~= "number" then
    offset = 0
    if content > visible + 1 then return nil, string.format("lista do przewijania (%.0f z %.0f)", content, visible) end
  elseif content > visible + 1 and not scroll_note then
    -- Asercja runtime z bramy wdrożeniowej: GetScrollOffset zwraca liczbę, więc
    -- suwaki poniżej pierwszego ekranu zostają klikalne po przewinięciu.
    scroll_note = true
    DCT.log("GetScrollOffset działa (offset %.0f, lista %.0f z %.0f); suwaki pod przewinięciem są klikalne", offset, content, visible)
  end

  -- Suwak wiersza: od prawej krawędzi listy w lewo są wypełnienie panelu sekcji, kolumna wartości,
  -- odstęp i pole suwaka (wiersz: etykieta | suwak | wartość).
  local list_w = PANEL_WIDTH - 2 * s.SpaceXL - SCROLLBAR - 2 * SCROLLBAR_PAD
  local slider_x = s.SpaceXL + list_w - GEO.group_pad - GEO.value_w - GEO.gap - GEO.slider_w
  local function place(sl, y) -- y: górna krawędź wiersza w treści listy
    local head_h, frame_h = height_of(sl.line), height_of(sl.frame)
    if not head_h or not frame_h then return end
    -- w wierszu: wypełnienie, potem wiersz z suwakiem wyśrodkowanym w pionie (etykieta może mieć dwie linie)
    local bar_y = y + GEO.row_pad + math.max(0, (head_h - frame_h) / 2)
    if bar_y < visible and bar_y + frame_h > 0 then
      local r = rect(slider_x, top + bar_y, GEO.slider_w, frame_h)
      r.top = oy + (top + math.max(0, bar_y)) * scale
      r.bottom = oy + (top + math.min(visible, bar_y + frame_h)) * scale
      out.sliders[sl.key] = r
    end
  end
  local y = -offset
  for i, item in ipairs(m.items) do
    local group = m.groups[item]
    if group then -- panel sekcji: wiersze i linie pod sobą, każdy o wysokości ze swojego wypełnienia
      local yin, j = 0, 0
      while j <= 200 do
        local child = group.inner:GetChildAt(j)
        if not alive(child) then break end
        local h = height_of(child)
        if not h then return nil, "brak wysokości wiersza sekcji" end
        local sl = m.rows[child:GetAddress()]
        if sl then
          place(sl, y + yin)
          h = h + 2 * GEO.row_pad -- wypełnienie wiersza jest w gnieździe, poza pożądanym rozmiarem
        end
        yin, j = yin + h, j + 1
      end
    end
    y = y + heights[i]
  end

  -- Przyciski: „X” na końcu nagłówka, reszta w stopce wyrównanej do prawej, po 8 jednostek odstępu.
  -- m.controls miesza przyciski z wpisami odświeżania, więc bierze tylko te z przyciskiem.
  local buttons = {}
  for _, c in ipairs(m.controls) do
    if c.fn and not c.preset and alive(c.box) then buttons[#buttons + 1] = c end
  end
  local xw = width_of(buttons[1] and buttons[1].box)
  if not xw or xw <= 0 then return nil, "brak szerokości „X”" end
  -- „X” jest w wierszu nagłówka wyśrodkowany w pionie: nagłówek jest wyższy niż ten przycisk.
  local okH, head_h = pcall(function() return height_of(m.list:GetParent():GetChildAt(0)) end)
  local x_dy = okH and head_h and math.max(0, (head_h - s.ControlHeightSmall) / 2) or 0
  out.buttons[buttons[1]] = rect(PANEL_WIDTH - s.SpaceXL - xw, s.SpaceXL + x_dy, xw, s.ControlHeightSmall)
  local total, widths = 0, {}
  for i = 2, #buttons do
    widths[i] = width_of(buttons[i].box)
    if not widths[i] or widths[i] <= 0 then return nil, "brak szerokości przycisku" end
    total = total + 8 + widths[i]
  end
  local fx = PANEL_WIDTH - s.SpaceXL - total
  for i = 2, #buttons do
    fx = fx + 8
    out.buttons[buttons[i]] = rect(fx, PANEL_HEIGHT - s.SpaceXL - footer_h, widths[i], footer_h)
    fx = fx + widths[i]
  end
  if not shape_note then -- rzeczywiste wymiary wiersza, do porównania z modelem układu (jednorazowo)
    shape_note = true
    local first = p.sliders[1]
    pcall(function()
      local f = function(x) return x and ("%.1f"):format(x) or "?" end
      DCT.log("układ panelu: nad listą %s, lista %s z %s; wiersz „%s”: pole suwaka %s x %s, wiersz z suwakiem %s, "
        .. "opis %s, cały wiersz %s; etykieta %s x %s",
        f(before), f(content), f(visible), tostring(first.key), f(width_of(first.frame)), f(height_of(first.frame)),
        f(height_of(first.line)), f(height_of(first.info)), f(height_of(first.col)),
        f(width_of(first.label)), f(height_of(first.label)))
    end)
  end
  return out
end
-- Kliknięcia ----------------------------------------------------------------------------

local function run_button(p, c, how)
  DCT.log("klik (%s): przycisk", how)
  start_hold(p) -- do puszczenia następne wołania są powtórzeniami
  c.fn()
  if panel == p then p.menu:paint() end
end

local function start_drag(p, sl, n, how)
  start_hold(p)
  p.drag = button_down() == true and sl or nil
  set_index(sl, n)
  DCT.log("klik (%s): suwak %s -> x%s", how, sl.key, num(working[sl.key]))
end

local function handle_press()
  local p = panel
  if not p then return end
  local ok, e = pcall(function()
    local mx, my = mouse_xy()
    local lay, why = nil, "brak pozycji kursora"
    if mx then lay, why = layout(p) end
    if not p.layout_note then -- jedno zdanie na panel: po czym rozpoznaje kliknięcia
      p.layout_note = true
      if lay then
        DCT.log("klik rozpoznawany po pozycji kursora (skala %s, okno x %s, y %s, kursor %s, %s)",
          tostring(lay.skala), tostring(math.floor(lay.okno.x)), tostring(math.floor(lay.okno.y)), tostring(mx), tostring(my))
      else
        DCT.log("klik rozpoznawany po najechaniu (%s; kursor %s, %s)", tostring(why), tostring(mx), tostring(my))
      end
    end
    if lay then
      p.lay = lay
      for _, sl in ipairs(p.sliders) do
        local n = sl:index_at(mx, my, false, lay.sliders[sl.key])
        if n then return start_drag(p, sl, n, "pozycja " .. tostring(mx) .. ", " .. tostring(my)) end
      end
      for _, c in ipairs(p.menu.controls) do
        local r = lay.buttons[c]
        if r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h then return run_button(p, c, "pozycja") end
      end
      DCT.log("klik: poza kontrolkami panelu (kursor %s, %s)", tostring(mx), tostring(my))
      return
    end
    for _, c in ipairs(p.menu.controls) do
      if c.fn and alive(c.box) and hovered(c.box) then return run_button(p, c, "najechanie") end
    end
    DCT.log("klik: poza kontrolkami panelu")
  end)
  if not ok then
    DCT.warn("menu zamknięte: %s", tostring(e))
    if panel == p then close_panel() end
  end
end

local function on_key_press()
  local p = panel
  if not p then return end
  local now, h = os.clock(), p.hold
  if h then -- trwa trzymanie: kolejne wołanie jest powtórzeniem, puszczeniem albo nowym naciśnięciem
    local down, gap = button_down(), now - h.last
    -- Bez stanu przycisku wołanie zgodne z rytmem powtórzeń jest powtórzeniem; poza rytmem to nowe
    -- naciśnięcie, bo poprzedne wołanie było puszczeniem. h.t to odstęp między powtórzeniami.
    local off_rhythm = down == nil and h.t ~= nil and math.abs(gap - h.t) > math.max(0.04, 0.25 * h.t)
    if down ~= false and not off_rhythm then
      if down == nil and h.repeats >= 1 and h.t == nil then h.t = gap end
      h.last, h.repeats = now, h.repeats + 1
      return
    end
    p.hold, p.drag = nil, nil
    if down == false then return end -- przycisk puszczony: to wołanie jest z puszczenia
  end
  handle_press()
end

-- Kiedy pokazywać -----------------------------------------------------------------------

local function is_shown(w)
  local ok, v = pcall(function() return w:GetVisibility() end)
  return ok and v ~= COLLAPSED and v ~= HIDDEN
end

-- exists: okno gry w ogóle jest w pamięci; visible: któreś jego wystąpienie jest widoczne.
local function dialog_state()
  local exists, visible = false, false
  for _, w in ipairs(DCT.find_all(DIALOG)) do
    exists = true
    if is_shown(w) then visible = true end
  end
  return exists, visible
end

local ticks = 0 -- kolejne odczyty z rzędu, w których okno gry jest widoczne

-- Zdarzenie map_loaded nie odpala się przy każdym starcie gry: hook LoadMap bywa zarejestrowany
-- za późno i menu główne ładuje się bez niego. Dlatego przy każdym odczycie sprawdzam bieżący
-- świat gry: tylko w nim panel może się pokazać.
local function in_menu_world()
  local ok, name = pcall(function() return DCT.world():GetFullName() end)
  return ok and type(name) == "string" and name:find("L_MainMenu", 1, true) ~= nil
end

local function watch()
  if not in_menu_world() then
    ticks, offered = 0, false
    if cached_panel then discard_panel() end
    return false
  end
  local exists, visible = dialog_state()
  if visible then
    ticks = ticks + 1
    -- Po starcie widget powstaje widoczny, a gra zwija go dopiero po chwili. Czekam więc, aż
    -- okno było raz schowane i widać je od dwóch odczytów: wtedy to kliknięcie gracza.
    if seen_hidden and ticks >= 2 and not panel and not offered then -- raz na jedno otwarcie
      offered = true
      open_panel()
    end
  else
    ticks, offered = 0, false
    if exists then seen_hidden = true end
    if panel then close_panel() end
  end
  return true
end

-- Poza menu kontrola awaryjna co sekundę. Zdarzenie map_loaded przywraca
-- szybki polling od razu; numer generacji unieważnia stary oczekujący timer.
local watch_generation = 0
local function schedule_watch(delay)
  watch_generation = watch_generation + 1
  local generation = watch_generation
  local function poll()
    if generation ~= watch_generation then return end
    local in_menu = watch()
    if generation == watch_generation then
      DCT.after(in_menu and 150 or 1000, poll)
    end
  end
  DCT.after(delay, poll)
end

function M.start(d)
  deps = d
  -- Zdarzenia przełączają rytm kontroli; rzeczywisty świat nadal decyduje o panelu.
  DCT.on("map_loaded", function(world)
    local name = "?"
    pcall(function() name = world:GetFullName() end)
    if name:find("L_MainMenu", 1, true) then
      schedule_watch(150)
    else
      discard_panel()
      schedule_watch(1000)
    end
  end)
  DCT.on("game_ready", function()
    discard_panel()
    schedule_watch(1000)
  end)
  -- Zdarzenia myszy na widgecie utworzonym z Luy nie odpalają się w tej grze (sprawdzone
  -- w grze 1.0.2), więc lewy przycisk idzie z podpięcia klawisza.
  local ok, e = pcall(DCT.key, "LEFT_MOUSE_BUTTON", on_key_press)
  if not ok then DCT.warn("menu: lewy przycisk myszy niepodpięty: %s", tostring(e)) end
  schedule_watch(150)
  DCT.log("menu: czekam na okno „Rozpocznij grę” w menu głównym")
end

return M
