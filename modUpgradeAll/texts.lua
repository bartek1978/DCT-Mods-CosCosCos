-- modUpgradeAll/texts.lua: teksty zakładki (en/pl). Funkcje zwracają gotowe napisy; liczby bez
-- formatowania pieniędzy formatuje Texts.money (separator tysięcy, spacją).

local Texts = {}

local function fmt(n)
  n = tonumber(n)
  if n == nil then return "?" end
  local s = tostring(math.floor(n))
  local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^%s+", "")
  return out
end

function Texts.money(n) return fmt(n) .. " $" end

-- Rodzaj komunikatu o montażu (do koloru chipa stanu): "busy" czeka na grę, "done" wykonane, "bad" odmowa.
function Texts.status_kind(s)
  s = tostring(s or "")
  local first = s:match("^(%S+)") or ""
  -- klatki kręcika spin (ASCII, patrz Texts.en/texts.pl.spin) + napisy rozpoczętego montażu
  local BUSY = { ["|"] = true, ["/"] = true, ["-"] = true, ["\\"] = true, ["Installing:"] = true, ["Montuję:"] = true }
  local DONE = { ["Installed:"] = true, ["Zamontowano:"] = true }
  local BAD = { ["Not"] = true, ["Nie"] = true, ["Refused:"] = true, ["Odmowa:"] = true, ["Timeout"] = true,
    ["Czas"] = true, ["Could"] = true, ["Brak"] = true }
  if BUSY[first] then return "busy" end
  if DONE[first] or s:find("— done", 1, true) or s:find("— wykonane", 1, true) then return "done" end
  if BAD[first] then return "bad" end
  return nil
end

Texts.en = {
  money = Texts.money,
  console = {
    label = "Upgrade All",
    subtitle = "Racks and equipment",
    desc = "Upgrade racks and parts from one place: per-rack menus, bulk plans, native actions.",
    list_title = "Racks",
    hint = "Click a row for the rack menu, tick boxes to pick racks for bulk upgrade.",
    col_name = "NAME", col_tier = "TIER", col_group = "GROUP", col_mode = "KIND", col_tokens = "TOK/S",
    mode_rack = "rack", mode_array = "disk array",
    tokens_none = "-",
    prev = "<", next = ">",
    upgrade_all = "Upgrade all",
    selected_many = function(n, all) return n .. " of " .. all .. " racks picked" end,
    selected_one = function(name) return "Opened: " .. name end,
    empty = "No racks found.",
    yours = function(m) return "Balance: " .. Texts.money(m) end,
    page = function(a, b, c) return a .. "-" .. b .. " / " .. c end,
    stat_money = "Balance", stat_count = "Racks", stat_perf = "Performance",
    tier_badge = function(r, mode) return (mode == "array" and "S" or "T") .. tostring(r) end,
    number = function(v) if v == nil then return "-" end return fmt(v) end,
    tip_row = "Click for the rack menu; the box on the left picks the rack for a bulk upgrade.",
    tip_bulk = "Bulk upgrade of the picked racks: first the racks themselves, then the parts. Shows the full price and what fits the balance.",
    coming_soon = "Coming soon",
  },
  reason = {
    nogame = "Not in the game world yet.",
    host = "Only the host can upgrade.",
    unsupported = "The game's upgrade call is not readable from this build.",
    gone = "This rack no longer exists.",
    error = "The game refused the upgrade (see the log).",
    timeout = "No answer from the game.",
  },
  rack = {
    back = "< Back",
    hardware = "HARDWARE",
    section_mode = "MODE", section_group = "GROUP",
    stat_perf = "Performance", stat_power = "Power", stat_money = "Balance",
    tip_perf = "Tokens per second at full speed. A running rack makes tokens while the token store has room.",
    tip_money = "Company balance.",
    name_power_on = "Switch on", name_power_off = "Switch off",
    tip_power_on = "A switched-on rack makes tokens and costs power.",
    tip_power_off = "A switched-off rack makes no tokens and costs nothing.",
    state_on = "ON", state_off = "OFF",
    power_missing = "No PSU mounted",
    power_low = "PSU overloaded",
    gpu_limit = function(n) return "Supports up to " .. tostring(n) .. (tonumber(n) == 1 and " GPU" or " GPUs") end,
    ram_req = function(n) return "Requires " .. tostring(n) .. " GB RAM" end,
    power_delta = function(d) return string.format("%+d W draw", math.floor((tonumber(d) or 0) + 0.5)) end,
    infra_power = "Power", infra_air = "Air", infra_net = "Network",
    infra_water = "Water", infra_drain = "Drain",
    tip_infra_water = "Water cooling from a CDU is missing or insufficient.",
    tip_infra_drain = "No drain connected.",
    storage_capacity = "Storage capacity", storage_unit = "tokens",
    storage_tier = function(n) return "Requires storage array S" .. tostring(n) end,
    rack_tier = function(n) return "Requires rack tier " .. tostring(n) .. " — mount blocked" end,
    storage_slot = "Requires a matching storage slot.",
    rebuild_time = function(n) return "Rebuild: " .. tostring(n) .. " s" end,
    no_parts = "No parts", no_project = "No project",
    tip_infra_power = "No power source connected.",
    tip_infra_air = "No cooling source connected.",
    tip_infra_net = "No network connection.",
    tip_power_watts = function(used, cap)
      if cap == nil then return "No PSU: the parts draw no power." end
      return "Consumption " .. fmt(used) .. " W of " .. fmt(cap) .. " W (" .. fmt(math.max(cap - used, 0)) .. " W spare)."
    end,
    mode_name = function(m) return ({[0]="Projects",[1]="Mining",[2]="Cloud",[3]="AI Platform"})[tonumber(m)] or "Unknown" end,
    mode_icon = function(m) return ({[0]="project",[1]="chart",[2]="cloud",[3]="platform"})[tonumber(m)] or "info" end,
    tip_mode = "Projects, Mining, Cloud and AI Platform are separate workloads. AI Platform requires a compatible manager mod.",
    group_name = function(g)
      g = tonumber(g) or 0
      return g >= 1 and g <= 6 and ("Group " .. string.char(64 + g)) or "No group"
    end,
    group_short = function(g)
      g = tonumber(g) or 0
      return g >= 1 and g <= 6 and string.char(64 + g) or "—"
    end,
    mode_short = function(m) return ({[0]="Projects",[1]="Mining",[2]="Cloud",[3]="AI Platform"})[tonumber(m)] or "Unknown" end,
    group_icon = function(g) return (tonumber(g) or 0) >= 1 and "list" or "" end,
    tip_group = "Racks of a group switch mode together on the Compute board (Agent Ops → Compute).",
    slot_hint = "Empty: pick a part on the right.",
    tip_swap = "Click to mount it in this slot. A swap costs the new part's price minus the refund for the old one.",
    tip_sell = "Sells the rack with everything in it. The second click confirms.",
    sell_part = "Sell part",
    tip_sell_part = "Removes the mounted part and refunds its price.",
    refund_hint = "downgrade: you get the difference back",
    sold_part = function(name, paid) return "Sold " .. tostring(name) .. " (+" .. fmt(tonumber(paid) or 0) .. " $)" end,
    sell_pick_error = function(why) return "Sell: " .. tostring(why) end,
    sell_no_part = "no part in the slot",
    sell_bad_ref = "bad reference",
    sell_part_paid = function(paid) return "+" .. Texts.money(paid) end,
    tip_storage = "Total size of all drives mounted in this array.",
    tip_upgrade = function(tier, name, cost)
      return "Upgrades to: " .. tostring(name or ("tier " .. tostring(tier))) .. ". Parts, cables and the project stay. Costs "
        .. Texts.money(cost) .. " — the price of the new rack minus this one."
    end,
    tip_upgrade_top = "This rack is at the top tier.",
    number = function(v) if v == nil then return "-" end return fmt(v) end,
    status_kind = Texts.status_kind,
    level_locked = function(n) return "Requires company level " .. tostring(n) .. " — mount blocked" end,
    lock_chip = function(n) return "Level " .. tostring(n) end,
    desc = "Selected rack: mount parts, power, mode, group, sell, rack upgrade.",
    shop = "PARTS",
    cat = { cpu = "CPU", gpu = "GPU", ram = "RAM", psu = "PSU" },
    slot_empty = "Empty",
    pick_title = function(l) return "PICK A PART FOR " .. tostring(l):upper() end,
    -- ASCII, nie glify ◐◓◑◒: te znaków nie ma w foncie tekstu gry (pusty kwadrat; ten tekst
    -- dostaje style.font, nie F_DCT_Icons — wzorzec jak przy ikonie zakładki w console.lua).
    spin = { "|", "/", "-", "\\" },
    waiting = function(phase, name, slot, secs)
      local where = slot and (" in " .. tostring(slot)) or ""
      if phase == "swap" then return "Removing the old part: " .. tostring(name) .. where .. " · " .. secs .. " s" end
      if phase == "menu" then return "Mount it in the rack menu: " .. tostring(name) .. where end
      return "Waiting for the game: " .. tostring(name) .. where .. " · " .. secs .. " s"
    end,
    not_done = function(name, slot) return "Not installed: " .. tostring(name) .. (slot and (" in " .. slot) or "") .. " — the game did not answer" end,
    not_upgraded = function(name, why) return "Not upgraded: " .. tostring(name) .. " — " .. tostring(why) end,
    param = function(v, unit) return unit ~= "" and (fmt(v) .. " " .. unit) or fmt(v) end,
    unit = { cpu = "tok/s", gpu = "tok/s", ram = "GB", psu = "W", drive = "tokens", ctrl = "drives" },
    tier_badge = function(r, mode) return (mode == "array" and "S" or "T") .. tostring(r) end,
    needs_tier = function(r) return "Rack T" .. tostring(r) end,
    needs_level = function(n) return "Requires level " .. tostring(n) end,
    buy = function(cost) return "+ " .. Texts.money(cost) end,
    price = function(cost) return Texts.money(cost) end,
    upgrade_to = function(name, cost) return "→ " .. tostring(name) .. " · " .. Texts.money(cost) end,
    lock_level = function(n) return "Level " .. tostring(n) end,
    power_on = function(on) return on and "Power: ON" or "Power: OFF" end,
    mode = function(m) return "Mode: " .. tostring(m) end,
    group = function(g) return "Group: " .. tostring(g) end,
    sell = "Sell",
    sell_confirm = "Sell with contents — click again",
    sell_done = function(name, refund) return "Sold: " .. tostring(name) end,
    sell_refused = function(why) return "Sell refused: " .. tostring(why) end,
    action_sent = function(what) return tostring(what) .. " — done" end,
    upgrade = function(tier, cost, mode) return "Upgrade · " .. (mode == "array" and "S" or "T") .. tostring(tier) .. " · " .. Texts.money(cost) end,
    upgrade_none = "Top tier",
    upgraded = function(name, next_def) return name .. " upgraded" end,
    mount_sent = function(name) return "Installing: " .. tostring(name) .. "…" end,
    mount_done = function(name, slot) return "Installed: " .. tostring(name) .. (slot and (" in " .. tostring(slot)) or "") end,
    mount_refused = function(why) return "Refused: " .. tostring(why) end,
    mount_off = "Guided mounting is off (missing catalogs).",
    pick_slot = function(l) return "In the opened menu click: " .. tostring(l) .. "." end,
    guide_timeout = function(name) return "Timeout waiting for: " .. tostring(name) end,
    remote = "Remote mount blocked — walk to the rack (BuildLimit).",
    busy = "The game is still handling the previous order.",
    occupied = "That slot is already taken — pick an empty slot or upgrade the mounted part.",
    remove_refused = "The game refused to remove the old part (see the log).",
  },
  bulk = {
    title = "Upgrade all",
    back = "< Back",
    desc = "Bulk upgrade of the picked racks: the full plan with prices and what the balance covers.",
    empty_hint = "Nothing to plan: higher parts need a higher rack tier, and everything above needs a higher company level — start with rack upgrades.",
    empty = "Nothing to upgrade in the picked racks.",
    to_tier = function(tier) return "Next tier: T" .. tostring(tier) end,
    list_title = "PLANNED UPGRADES",
    part_row = function(rack, cat, old, new, cost)
      return rack .. " · " .. cat .. ": " .. old .. " > " .. new .. " · " .. Texts.money(cost)
    end,
    rack_row = function(rack, tier, cost)
      return rack .. " > T" .. tostring(tier) .. " · " .. Texts.money(cost)
    end,
    win_all = function(total, n) return "Everything (" .. n .. "): " .. Texts.money(total) end,
    buy_all = function(n, total) return "Upgrade everything" end,
    win_fit = function(total, n, all)
      return "Affordable now: " .. n .. " of " .. all .. " · " .. Texts.money(total)
    end,
    buy_fit = function(n) return "Buy " .. n end,
    running = function(done, total, spent)
      return "In progress: " .. done .. "/" .. total .. " · spent " .. Texts.money(spent)
    end,
    done = function(n, spent) return "Done: " .. n .. " upgrades, spent " .. Texts.money(spent) end,
    guide_done = function(n, spent) return "Done: " .. n .. " parts, spent " .. spent end,
    guide_progress = function(done, total, spent)
      return "Guided mount " .. done .. "/" .. total .. " · spent " .. spent
    end,
    guide_open_fail = function(why) return "Could not open the rack menu: " .. tostring(why) end,
    guide_timeout = function(name) return "Timeout waiting for: " .. tostring(name) end,
    none = "-",
    stat_money = "Balance", stat_total = "Whole plan", stat_fit = "Affordable now",
    tip_all = "Buys every upgrade of the plan: first the racks, then the parts. Active only when the balance covers it all.",
    need_more = function(total, money) return "Not enough: the whole plan costs " .. Texts.money(total) .. ", you have " .. Texts.money(money) end,
    fit_none = function(money) return "Nothing fits the balance (" .. Texts.money(money) .. ")" end,
    tip_fit = "Buys as many upgrades as the balance allows, best value first.",
    row_tip = "Planned exchange: the old part comes out, the new one goes into its slot.",
    rack_tip = "Planned rack upgrade to the next tier. Parts, cables and the project stay.",
    positions = function(n) return n .. " items" end,
    positions_capped = function(shown, all) return "First " .. tostring(shown) .. " of " .. tostring(all) .. " items" end,
    number = function(v) if v == nil then return "-" end return fmt(v) end,
  },
}

Texts.pl = {
  money = Texts.money,
  console = {
    label = "Upgrade All",
    subtitle = "Szafy i sprzęt",
    desc = "Ulepszaj szafy i części z jednego miejsca: menu szafy, plan zbiorczy, akcje natywne.",
    list_title = "Szafy",
    hint = "Kliknij wiersz, by otworzyć menu szafy; zaznacz pola, by wybrać szafy do zbiorczego ulepszenia.",
    col_name = "NAZWA", col_tier = "SZCZEBEL", col_group = "GRUPA", col_mode = "RODZAJ", col_tokens = "TOK/S",
    mode_rack = "szafa", mode_array = "macierz",
    tokens_none = "-",
    prev = "<", next = ">",
    upgrade_all = "Ulepsz wszystko",
    selected_many = function(n, all) return "Wybrane: " .. n .. " z " .. all .. " szaf" end,
    selected_one = function(name) return "Otwarto: " .. name end,
    empty = "Nie znaleziono szaf.",
    yours = function(m) return "Stan konta: " .. Texts.money(m) end,
    page = function(a, b, c) return a .. "-" .. b .. " / " .. c end,
    stat_money = "Saldo", stat_count = "Szafy", stat_perf = "Wydajność",
    tier_badge = function(r, mode) return (mode == "array" and "S" or "T") .. tostring(r) end,
    number = function(v) if v == nil then return "-" end return fmt(v) end,
    tip_row = "Klik, by otworzyć menu szafy; pole po lewej wybiera szafę do zbiorczego ulepszenia.",
    tip_bulk = "Zbiorcze ulepszenie wybranych szaf: najpierw same szafy, potem części. Pokazuje pełną cenę i to, na co teraz stać.",
    coming_soon = "wkrótce",
  },
  reason = {
    nogame = "Dostępne dopiero w świecie gry.",
    host = "Ulepszać może tylko host.",
    unsupported = "Wywołanie ulepszeń gry jest nieczytelne w tej wersji gry.",
    gone = "Ta szafa już nie istnieje.",
    error = "Gra odmówiła ulepszenia (szczegóły w logu).",
    timeout = "Brak odpowiedzi gry.",
  },
  rack = {
    back = "< Wstecz",
    hardware = "SPRZĘT",
    section_mode = "TRYB", section_group = "GRUPA",
    stat_perf = "Wydajność", stat_power = "Zasilanie", stat_money = "Saldo",
    tip_perf = "Tokeny na sekundę przy pełnej prędkości. Działająca szafa wytwarza tokeny, dopóki magazyn tokenów ma miejsce.",
    tip_money = "Stan konta firmy.",
    name_power_on = "Włącz", name_power_off = "Wyłącz",
    tip_power_on = "Włączona szafa wytwarza tokeny i pobiera prąd.",
    tip_power_off = "Wyłączony rack nie wytwarza tokenów i nic nie kosztuje.",
    state_on = "ON", state_off = "OFF",
    power_missing = "Brak zasilacza",
    power_low = "Zasilacz przeciążony",
    gpu_limit = function(n) return "Obsługuje do " .. tostring(n) .. " GPU" end,
    ram_req = function(n) return "wymaga " .. tostring(n) .. " GB RAM" end,
    power_delta = function(d) return string.format("pobór %+d W", math.floor((tonumber(d) or 0) + 0.5)) end,
    infra_power = "Zasilanie", infra_air = "Powietrze", infra_net = "Sieć",
    infra_water = "Woda", infra_drain = "Odpływ",
    tip_infra_water = "Brak lub niewystarczające chłodzenie wodą z CDU.",
    tip_infra_drain = "Brak podłączonego odpływu.",
    storage_capacity = "Pojemność", storage_unit = "tokenów",
    storage_tier = function(n) return "Wymaga macierzy S" .. tostring(n) end,
    rack_tier = function(n) return "Wymaga szafy tier " .. tostring(n) .. " — montaż zablokowany" end,
    storage_slot = "Wymaga odpowiedniego slotu macierzy.",
    rebuild_time = function(n) return "Odbudowa: " .. tostring(n) .. " s" end,
    no_parts = "Brak części", no_project = "Brak projektu",
    tip_infra_power = "Nie podłączono źródła zasilania.",
    tip_infra_air = "Nie podłączono źródła chłodzenia.",
    tip_infra_net = "Brak połączenia sieciowego.",
    tip_power_watts = function(used, cap)
      if cap == nil then return "Brak zasilacza — części nie pobiorą prądu." end
      return "Pobór " .. fmt(used) .. " W z " .. fmt(cap) .. " W zasilacza (zapas " .. fmt(math.max(cap - used, 0)) .. " W)."
    end,
    mode_name = function(m) return ({[0]="Projekty",[1]="Kopanie",[2]="Chmura",[3]="Platforma AI"})[tonumber(m)] or "Nieznany" end,
    mode_icon = function(m) return ({[0]="project",[1]="chart",[2]="cloud",[3]="platform"})[tonumber(m)] or "info" end,
    tip_mode = "Projekty, Kopanie, Chmura i Platforma AI to oddzielne tryby. Platforma AI wymaga zgodnego moda.",
    group_name = function(g)
      g = tonumber(g) or 0
      return g >= 1 and g <= 6 and ("Grupa " .. string.char(64 + g)) or "Bez grupy"
    end,
    group_short = function(g)
      g = tonumber(g) or 0
      return g >= 1 and g <= 6 and string.char(64 + g) or "—"
    end,
    mode_short = function(m) return ({[0]="Projekty",[1]="Kopanie",[2]="Chmura",[3]="Platforma AI"})[tonumber(m)] or "Nieznany" end,
    group_icon = function(g) return (tonumber(g) or 0) >= 1 and "list" or "" end,
    tip_group = "Szafy z grupą zmieniają tryb razem na tablicy Obliczenia (Agent Ops → Obliczenia).",
    slot_hint = "Pusty: wybierz część obok.",
    tip_swap = "Klik, by zamontować w tym slocie. Zamiana kosztuje cenę nowej części minus zwrot za starą.",
    tip_sell = "Sprzedaje szafę razem z zawartością. Drugie kliknięcie potwierdza.",
    sell_part = "Sprzedaj część",
    tip_sell_part = "Wyjmuje zamontowaną część i zwraca jej cenę.",
    refund_hint = "zejście na tańszą część: różnica wraca do salda",
    sold_part = function(name, paid) return "Sprzedano " .. tostring(name) .. " (+" .. fmt(tonumber(paid) or 0) .. " $)" end,
    sell_pick_error = function(why) return "Sprzedaż: " .. tostring(why) end,
    sell_no_part = "brak części w slocie",
    sell_bad_ref = "błąd referencji",
    sell_part_paid = function(paid) return "+" .. Texts.money(paid) end,
    tip_storage = "Suma pojemności wszystkich dysków zamontowanych w tej macierzy.",
    tip_upgrade = function(tier, name, cost)
      return "Ulepsz do: " .. tostring(name or ("szczebel " .. tostring(tier))) .. ". Części, kable i projekt zostają. Koszt: "
        .. Texts.money(cost) .. " — cena nowego racka minus wartość tej."
    end,
    tip_upgrade_top = "Ta szafa jest na najwyższym szczeblu.",
    number = function(v) if v == nil then return "-" end return fmt(v) end,
    status_kind = Texts.status_kind,
    level_locked = function(n) return "Wymaga poziomu firmy " .. tostring(n) .. " — montaż zablokowany" end,
    lock_chip = function(n) return "Poziom " .. tostring(n) end,
    desc = "Wybrana szafa: montaż części, zasilanie, tryb, grupa, sprzedaż, ulepszenie szafy.",
    shop = "CZĘŚCI",
    cat = { cpu = "CPU", gpu = "GPU", ram = "RAM", psu = "PSU" },
    slot_empty = "Puste",
    pick_title = function(l) return "WYBIERZ CZĘŚĆ: " .. tostring(l):upper() end,
    -- ASCII zamiast ◐◓◑◒: brak tych znaków w foncie tekstu gry daje pusty kwadrat (jak wyżej, EN).
    spin = { "|", "/", "-", "\\" },
    waiting = function(phase, name, slot, secs)
      local where = slot and (" w " .. tostring(slot)) or ""
      if phase == "swap" then return "Usuwam starą część: " .. tostring(name) .. where .. " · " .. secs .. " s" end
      if phase == "menu" then return "Zamontuj w menu szafy: " .. tostring(name) .. where end
      return "Czekam na grę: " .. tostring(name) .. where .. " · " .. secs .. " s"
    end,
    not_done = function(name, slot) return "Nie zamontowano: " .. tostring(name) .. (slot and (" w " .. slot) or "") .. " — gra nie odpowiedziała" end,
    not_upgraded = function(name, why) return "Nie ulepszono: " .. tostring(name) .. " — " .. tostring(why) end,
    param = function(v, unit) return unit ~= "" and (fmt(v) .. " " .. unit) or fmt(v) end,
    unit = { cpu = "tok/s", gpu = "tok/s", ram = "GB", psu = "W", drive = "tokenów", ctrl = "dysków" },
    tier_badge = function(r, mode) return (mode == "array" and "S" or "T") .. tostring(r) end,
    needs_tier = function(r) return "Szafa T" .. tostring(r) end,
    needs_level = function(n) return "Wymaga poziomu " .. tostring(n) end,
    buy = function(cost) return "+ " .. Texts.money(cost) end,
    price = function(cost) return Texts.money(cost) end,
    upgrade_to = function(name, cost) return "→ " .. tostring(name) .. " · " .. Texts.money(cost) end,
    lock_level = function(n) return "Poziom " .. tostring(n) end,
    power_on = function(on) return on and "Zasilanie: WŁ." or "Zasilanie: WYŁ." end,
    mode = function(m) return "Tryb: " .. tostring(m) end,
    group = function(g) return "Grupa: " .. tostring(g) end,
    sell = "Sprzedaj",
    sell_confirm = "Sprzedaż z zawartością — kliknij ponownie",
    sell_done = function(name, refund) return "Sprzedano: " .. tostring(name) end,
    sell_refused = function(why) return "Odmówiono sprzedaży: " .. tostring(why) end,
    action_sent = function(what) return tostring(what) .. " — wykonane" end,
    upgrade = function(tier, cost, mode) return "Ulepsz · " .. (mode == "array" and "S" or "T") .. tostring(tier) .. " · " .. Texts.money(cost) end,
    upgrade_none = "Najwyższy szczebel",
    upgraded = function(name, next_def) return name .. " ulepszona" end,
    mount_sent = function(name) return "Montuję: " .. tostring(name) .. "…" end,
    mount_done = function(name, slot) return "Zamontowano: " .. tostring(name) .. (slot and (" w " .. tostring(slot)) or "") end,
    mount_refused = function(why) return "Odmowa: " .. tostring(why) end,
    mount_off = "Montaż prowadzony jest wyłączony (brak katalogów).",
    pick_slot = function(l) return "W otwartym menu kliknij: " .. tostring(l) .. "." end,
    guide_timeout = function(name) return "Przekroczono czas oczekiwania na: " .. tostring(name) end,
    remote = "Zdalny montaż zablokowany — podejdź do szafy (BuildLimit).",
    busy = "Gra nadal obsługuje poprzednie zamówienie.",
    occupied = "Ten slot jest już zajęty — wybierz pusty albo ulepsz zamontowaną część.",
    remove_refused = "Gra odmówiła usunięcia starej części (szczegóły w logu).",
  },
  bulk = {
    title = "Ulepsz wszystko",
    back = "< Wstecz",
    desc = "Zbiorcze ulepszenie wybranych szaf: cały plan z cenami i to, na co teraz stać.",
    empty_hint = "Nie ma czego planować: wyższe części wymagają wyższego szczebla szafy, a wszystko powyżej — wyższego poziomu firmy. Zacznij od ulepszenia szaf.",
    empty = "W wybranych szafach nie ma czego ulepszać.",
    to_tier = function(tier) return "Następny szczebel: T" .. tostring(tier) end,
    list_title = "PLAN ULEPSZEŃ",
    part_row = function(rack, cat, old, new, cost)
      return rack .. " · " .. cat .. ": " .. old .. " > " .. new .. " · " .. Texts.money(cost)
    end,
    rack_row = function(rack, tier, cost)
      return rack .. " > T" .. tostring(tier) .. " · " .. Texts.money(cost)
    end,
    win_all = function(total, n) return "Wszystko (" .. n .. "): " .. Texts.money(total) end,
    buy_all = function(n, total) return "Ulepsz wszystko" end,
    win_fit = function(total, n, all)
      return "Na ile stać: " .. n .. " z " .. all .. " · " .. Texts.money(total)
    end,
    buy_fit = function(n) return "Kup " .. n end,
    running = function(done, total, spent)
      return "W toku: " .. done .. "/" .. total .. " · wydano " .. Texts.money(spent)
    end,
    done = function(n, spent) return "Gotowe: " .. n .. " ulepszeń, wydano " .. Texts.money(spent) end,
    guide_done = function(n, spent) return "Gotowe: " .. n .. " części, wydano " .. spent end,
    guide_progress = function(done, total, spent)
      return "Montaż prowadzony " .. done .. "/" .. total .. " · wydano " .. spent
    end,
    guide_open_fail = function(why) return "Nie udało się otworzyć menu szafy: " .. tostring(why) end,
    guide_timeout = function(name) return "Przekroczono czas oczekiwania na: " .. tostring(name) end,
    none = "-",
    stat_money = "Saldo", stat_total = "Cały plan", stat_fit = "Na ile stać",
    tip_all = "Kupuje cały plan: najpierw szafy, potem części. Aktywne tylko, gdy stan konta pokrywa wszystko.",
    need_more = function(total, money) return "Za mało: cały plan kosztuje " .. Texts.money(total) .. ", masz " .. Texts.money(money) end,
    fit_none = function(money) return "Nic nie mieści się w budżecie (" .. Texts.money(money) .. ")" end,
    tip_fit = "Kupuje tyle ulepszeń, na ile pozwala stan konta, od najlepszych według zysku.",
    row_tip = "Planowana wymiana: stara część wychodzi, nowa trafia na jej slot.",
    rack_tip = "Planowane ulepszenie szafy na następny szczebel. Części, kable i projekt zostają.",
    positions = function(n) return n .. " pozycji" end,
    positions_capped = function(shown, all) return "Pierwsze " .. tostring(shown) .. " z " .. tostring(all) .. " pozycji" end,
    number = function(v) if v == nil then return "-" end return fmt(v) end,
  },
}

function Texts.get(lang) return lang == "pl" and Texts.pl or Texts.en end

return Texts
