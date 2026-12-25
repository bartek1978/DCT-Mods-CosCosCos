-- DistributorGroups/texts.lua: teksty moda w językach gry.
local Texts = { LETTERS = { "A", "B", "C", "D", "E", "F" } }

local STRINGS = {
  pl = {
    group_label = "Grupa",
    none = "brak",
    kind = { [0] = "zasilanie", [1] = "chłodzenie", [2] = "sieć", [3] = "woda", [4] = "odpływ" },
    reason = {
      cable_too_long = "kabel przekracza limit długości z gry",
      no_distributor = "w grupie nie ma rozdzielacza tego rodzaju",
      no_free_outlet = "brak wolnego gniazda",
      loop = "pętla zasilania",
      refused = "gra odmówiła: za daleko albo rozdzielacz bez zasilania",
      no_port = "szafa nie ma takiego gniazda",
      busy = "gracz trzyma kabel",
      error = "błąd, szczegóły w logu",
      not_connected = "połączenie nie powstało",
      timeout = "przekroczono czas oczekiwania",
      no_player = "brak postaci gracza",
    },
    hint_distributor = "Grupa rozdzielaczy: %s",
    hint_distributor_socket = "Gniazdo %d, grupa rozdzielaczy: %s",
    hint_distributor_sub = "wybierz grupę albo połącz szafy tej grupy",
    hint_rack = "Połącz z grupą rozdzielaczy",
    hint_rack_kind = "Połącz tylko %s z grupą rozdzielaczy",
    hint_rack_sub = "grupa szafy: %s",
    hint_rack_none = "szafa nie ma grupy",
    choose_distributor = "Grupa rozdzielaczy: < %s >",
    choose_socket = "Gniazdo %d: połącz najbliższą szafę grupy < %s >",
    no_rack_needs = "Żadna szafa w grupie %s nie potrzebuje: %s.",
    choose_rack = "Wszystkie wymagane kable do grupy < %s >",
    choose_rack_kind = "Połącz tylko %s z grupą: < %s >",
    choose_help_distributor = "strzałki: zmień   Enter: połącz szafy tej grupy   %s: zamknij",
    choose_help_socket = "strzałki: zmień   Enter: połącz z tego gniazda   %s: zamknij",
    choose_help_rack = "Lewo/prawo: grupa   Enter: połącz   ↑: wszystkie   %s: anuluj",
    nothing_to_do = "Nie ma czego łączyć: wszystko już ma kable.",
    no_racks = "W tej grupie nie ma szaf do połączenia.",
    no_group = "Wybierz grupę.",
    host_only = "Tylko host może łączyć kable.",
    no_target = "Najpierw wyceluj w rozdzielacz albo szafę.",
    report = "Grupa %s",
    report_sep = " – ",
    part = "%s: połączono %d",
    part_had = ", już podłączono %d",
    part_had_only = "%s: już podłączono %d",
    part_failed = "%s: połączono %d z %d",
    part_reasons = " (%s)",
    times = "%s x%d",
    connecting = "Łączenie: %d kabli",
  },
  en = {
    group_label = "Group",
    none = "none",
    kind = { [0] = "power", [1] = "cooling", [2] = "network", [3] = "water", [4] = "drain" },
    reason = {
      cable_too_long = "cable exceeds the game length limit",
      no_distributor = "no distributor of that kind in the group",
      no_free_outlet = "no free outlet",
      loop = "power loop",
      refused = "the game refused: too far away, or the distributor has no supply",
      no_port = "the rack has no such socket",
      busy = "the player is holding a cable",
      error = "error, see the log",
      not_connected = "no connection was made",
      timeout = "timed out",
      no_player = "no player character",
    },
    hint_distributor = "Distributor group: %s",
    hint_distributor_socket = "Socket %d, distributor group: %s",
    hint_distributor_sub = "choose the group or connect the racks of that group",
    hint_rack = "Connect to a distributor group",
    hint_rack_kind = "Connect only %s to a distributor group",
    hint_rack_sub = "rack group: %s",
    hint_rack_none = "the rack has no group",
    choose_distributor = "Distributor group: < %s >",
    choose_socket = "Socket %d: connect the nearest rack of group < %s >",
    no_rack_needs = "No rack in group %s needs %s.",
    choose_rack = "All required cables to group < %s >",
    choose_rack_kind = "Connect only %s to group: < %s >",
    choose_help_distributor = "arrows: change   Enter: connect the racks of this group   %s: close",
    choose_help_socket = "arrows: change   Enter: connect from this socket   %s: close",
    choose_help_rack = "Left/right: group   Enter: connect   ↑: all   %s: cancel",
    nothing_to_do = "Nothing to connect: everything has its cables.",
    no_racks = "There are no racks to connect in this group.",
    no_group = "Choose a group.",
    host_only = "Only the host can connect cables.",
    no_target = "Aim at a distributor or a rack first.",
    report = "Group %s",
    report_sep = ": ",
    part = "%s: %d connected",
    part_had = ", %d already had it",
    part_had_only = "%s: %d already had it",
    part_failed = "%s: %d of %d connected",
    part_reasons = " (%s)",
    times = "%s x%d",
    connecting = "Connecting: %d cables",
  },
}

local setting, current, dct = "auto", "en", nil

-- Język gry jak w OutdoorArea: dwie pierwsze litery nazwy języka silnika.
local function game_language()
  local code = "en"
  pcall(function()
    local lib = dct.object("/Script/Engine.Default__KismetInternationalizationLibrary")
    local s = lib:GetCurrentLanguage():ToString():lower():sub(1, 2)
    if STRINGS[s] then code = s end
  end)
  return code
end

function Texts.init(api, lang)
  dct, setting = api, lang or "auto"
  current = STRINGS[setting] and setting or "en"
end

-- Do wywołania po wczytaniu mapy: język gry jest znany dopiero wtedy.
function Texts.refresh()
  if not STRINGS[setting] and dct then current = game_language() end
end

function Texts.get()
  if not STRINGS[setting] and dct and current == "en" then current = game_language() end
  return STRINGS[current] or STRINGS.en
end

-- Litera grupy (1 = A ... 6 = F) albo nil.
function Texts.letter(group)
  return type(group) == "number" and Texts.LETTERS[group] or nil
end

-- Jedna linia z raportu łączenia.
function Texts.report(t, report, Connect)
  local parts = {}
  for _, kind in ipairs(Connect.kinds(report)) do
    local c = report.counts[kind]
    local name = t.kind[kind] or tostring(kind)
    local part
    if c.failed == 0 then
      if c.done == 0 and c.had > 0 then
        part = string.format(t.part_had_only, name, c.had)   -- nic nie było do łączenia: bez „połączono 0”
      else
        part = string.format(t.part, name, c.done)
        if c.had > 0 then part = part .. string.format(t.part_had, c.had) end
      end
    else
      local total, reasons = c.done + c.had + c.failed, {}
      for reason, n in pairs(c.reasons) do reasons[#reasons + 1] = string.format(t.times, t.reason[reason] or reason, n) end
      table.sort(reasons)
      part = string.format(t.part_failed, name, c.done, total) .. string.format(t.part_reasons, table.concat(reasons, ", "))
    end
    parts[#parts + 1] = part
  end
  return string.format(t.report, Texts.letter(report.group) or t.none) .. (t.report_sep or ": ") .. table.concat(parts, "; ")
end

return Texts
