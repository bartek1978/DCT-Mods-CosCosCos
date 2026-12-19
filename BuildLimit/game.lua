-- BuildLimit: dostęp do silnika. Logika limitów jest w limits.lua, zmiany danych gry w tweaks.lua.
--
-- Gra pyta o możliwość budowy funkcją BaquBuildRules:CanPlace, także w każdej klatce trybu
-- budowy (podgląd). Hook wykonywany po niej przestawia odpowiedź na „nie” z powodem, gdy
-- pula definicji ma zajęty limit. Ten sam hook używa DCT_SecondFloor (floors.lua).
--
-- Postawione rzeczy liczy rejestr gry: BaquBuildManager.Placed. Licznik jest w zapasie
-- i przelicza się dopiero, gdy ktoś o niego pyta, a rejestr od tamtej pory się zmienił.
--
-- Części montowane w szafie (DA_Part_*) idą tą samą drogą: żądanie ma punkt przyczepienia
-- w slocie szafy. Rozmiar części bierze mod z katalogu sprzętu (wiersz z jej definicją).

local limits = require("limits")

local M = {}

local CAN_PLACE = "/Script/BaquBuild.BaquBuildRules:CanPlace"
local BUILD_RESULT = "/Script/BaquBuild.BaquBuilderComponent:ClientBuildResult"
local MANAGER = "BaquBuildManager"
local CATALOG = "/Game/DCT/Data/DA_DCT_HardwareCatalog.DA_DCT_HardwareCatalog"
local RACK_CLASS = "/Script/AITycoon.DCTServerRack"
-- Co mierzy rozmiar części w wierszu katalogu sprzętu i jak gra numeruje ich kategorie.
local PART_METRIC = { gpu = "TokensPerSecond", ram = "RamGB", psu = "PsuCapacityWatts" }
local PART_CATEGORY = { [1] = "psu", [2] = "gpu", [3] = "ram" }
local GAP = 1 -- sekundy między przeliczeniami po zmianie rozmiaru rejestru
local SLOW_MS = 20
local MAX_ERRORS = 50
local LOG_RESULTS = 20 -- tyle wyników budowy trafia do logu na jedno wczytanie gry

local deps -- rule() i lang(), patrz M.start
local known = {} -- adres definicji -> nazwa puli; false = bez limitu; tabela = część { category }
local cache = { counts = nil, size = nil, dirty = true, at = -math.huge }
local catalog = { indexed = false, by_def = {}, ladders = {} } -- definicja części -> { category, size, rank }
local build_classes
local BUILD_CATALOG = "/Game/DCT/Data/DA_DCT_BuildCatalog.DA_DCT_BuildCatalog"
local KSL = "/Script/Engine.Default__KismetSystemLibrary"
local shape -- { answer, request }: pozycje parametrów hooka CanPlace
local hooked = {} -- [ścieżka funkcji] = true
local calls, refusals, errors, results_logged, shape_missing = 0, 0, 0, 0, 0
local warned = {} -- [komunikat] = true, każdy błąd stanu trafia do logu raz
local disabled, authority = false, true
local last_reason = {} -- pula -> ostatni tekst odmowy, żeby nie zalewać logu

-- Tekst z FName, FText albo FString; nil, gdy nie do odczytania.
local function text_of(v)
  if type(v) == "string" then return v end
  if v == nil then return nil end
  local ok, s = pcall(function() return DCT.value(v) end)
  if not ok then return nil end
  if type(s) ~= "string" then -- DCT.value nie zamienił, wołam ToString bezpośrednio
    local ok2, t = pcall(function() return s:ToString() end)
    if not ok2 or type(t) ~= "string" then return nil end
    s = t
  end
  return s
end

local function name_of(obj)
  local ok, fname = pcall(function() return obj:GetFName() end)
  if not ok then return nil end
  return text_of(fname)
end

local function warn_once(key, fmt, ...)
  if warned[key] then return end
  warned[key] = true
  DCT.warn(fmt, ...)
end

local function v(p) -- wartość parametru hooka
  local ok, r = pcall(function() return p:get() end)
  if ok then return r end
  return nil
end

local function field(obj, name)
  local ok, r = pcall(function() return obj[name] end)
  if ok then return r end
  return nil
end

local function address_of(obj)
  local ok, a = pcall(function() return obj:GetAddress() end)
  if ok and type(a) == "number" then return a end
  return nil
end

local function actor_class(ksl, def)
  local ok, path = pcall(function()
    return ksl:Conv_SoftClassReferenceToString(def.ActorClass):ToString()
  end)
  if ok and path ~= "" and path ~= "None" then return path end
end

local function class_groups(ksl, rule)
  local catalog = DCT.object(BUILD_CATALOG)
  if not catalog then return nil end
  local found = {}
  local ok = pcall(function()
    local entries = catalog.Entries
    for i = 1, #entries do
      local def = entries[i]
      local _, group = rule:pool_of(name_of(def))
      local path = group and actor_class(ksl, def)
      if path then
        local previous = found[path]
        if previous == nil then found[path] = group
        elseif previous ~= group then found[path] = false end
      end
    end
  end)
  if ok and next(found) then return found end
end

local function build_pool(def, name)
  local rule = deps.rule()
  local pool, explicit = rule:pool_of(name)
  if explicit or type(name) ~= "string" or name:sub(1, #limits.PREFIX) ~= limits.PREFIX then return pool end
  local ksl = DCT.object(KSL)
  if not ksl then return pool end
  build_classes = build_classes or class_groups(ksl, rule)
  local path = build_classes and actor_class(ksl, def)
  local inherited = path and build_classes[path]
  return rule:pool_of(name, inherited)
end

-- Klasyfikacja definicji (z zapasem po adresie): nazwa puli obiektów budowy z limitem,
-- false = bez limitu, tabela = część z limitem { category }.
local function classify(def)
  local addr = address_of(def)
  if not addr then return nil end
  local k = known[addr]
  if k == nil then
    local name = name_of(def)
    k = false
    local pool = build_pool(def, name)
    if pool then
      k = pool
    elseif name then
      local category = limits.part_category(name)
      if category then k = { category = category } end
    end
    known[addr] = k
  end
  return k
end

function M.pool(def)
  local pool = classify(def)
  if type(pool) == "string" then return pool end
end

-- Rejestr budowli: tablica Placed w BaquBuildManager. Nil bez wczytanej gry.
local function registry()
  local mgr = DCT.find(MANAGER)
  if not mgr then return nil end
  local ok, placed = pcall(function() return mgr.Placed end)
  if ok and placed ~= nil then return placed end
  return nil
end

local function size_of(placed)
  local ok, n = pcall(function() return placed:GetArrayNum() end)
  if ok and type(n) == "number" then return n end
  return nil
end

-- pools: pula -> liczba; parts: kategoria -> liczba posiadanych części; actors: adres aktora części -> kategoria.
local function count_all(placed)
  local out = { pools = {}, parts = {}, actors = {} }
  local complete = true
  local ok = pcall(function()
    placed:ForEach(function(_, elem)
      local counted = pcall(function()
        local entry = elem:get()
        local def = entry.Definition
        local k = def and classify(def)
        if type(k) == "string" then
          out.pools[k] = (out.pools[k] or 0) + 1
        elseif type(k) == "table" then
          out.parts[k.category] = (out.parts[k.category] or 0) + 1
          local addr = entry.Actor and address_of(entry.Actor) or nil
          if addr then out.actors[addr] = k.category end
        end
      end)
      if not counted then complete = false end
    end)
  end)
  return out, ok and complete
end

local function refresh(placed, size)
  local t0 = os.clock()
  local counts, complete = count_all(placed)
  cache.at, cache.dirty = os.clock(), false
  if not complete then
    cache.size = nil -- próba ponowna przy następnym pytaniu
    warn_once("count", "nie mogę przeliczyć rejestru budowli; do tego czasu obowiązują stare liczby")
    return
  end
  cache.counts, cache.size = counts, size
  local ms = (cache.at - t0) * 1000
  if ms > SLOW_MS then DCT.warn("liczenie rejestru (%s wpisów) trwało %.0f ms", tostring(size), ms) end
end

-- Utrzymuje zapas licznika: przelicza, gdy jest nieaktualny (wyjątek: sekunda od poprzedniego
-- przeliczenia po samej zmianie rozmiaru rejestru).
local function ensure_counts()
  local placed = registry()
  if not placed then
    warn_once("registry", "brak rejestru budowli (BaquBuildManager); limity nie działają do wczytania gry")
    return false
  end
  local size = size_of(placed)
  if cache.counts == nil or cache.dirty or (size ~= cache.size and os.clock() - cache.at >= GAP) then
    refresh(placed, size)
  end
  return true
end

-- Ile obiektów puli jest postawionych. force: przelicz teraz.
function M.used(pool, force)
  if force then
    local placed = registry()
    if placed then refresh(placed, size_of(placed)) end
  elseif not ensure_counts() then
    return 0
  end
  return ((cache.counts or {}).pools or {})[pool] or 0
end

-- Migawka wszystkich pul z jednego odczytu rejestru dla panelu menu.
function M.pool_counts()
  if not authority or disabled or not ensure_counts() then return nil end
  if cache.counts and cache.size ~= nil then return cache.counts.pools end
end

-- Przelicza rejestr i zwraca opis do logu.
function M.measure()
  local t0 = os.clock()
  local placed = registry()
  if not placed then return "brak rejestru budowli" end
  local size = size_of(placed)
  refresh(placed, size)
  if not cache.counts then return "rejestr budowli nieprzeliczony" end
  local pools, parts = {}, {}
  for pool, n in pairs(cache.counts.pools) do pools[#pools + 1] = pool .. "=" .. n end
  table.sort(pools)
  for _, category in ipairs({ "gpu", "ram", "psu" }) do
    local n = cache.counts.parts[category]
    if n then parts[#parts + 1] = category .. "=" .. n end
  end
  return ("rejestr budowli: %s wpisów, liczenie %.1f ms, zajęte puli: %s%s"):format(tostring(size),
    (os.clock() - t0) * 1000, #pools > 0 and table.concat(pools, ", ") or "brak",
    #parts > 0 and ("; części: " .. table.concat(parts, ", ")) or "")
end

-- Katalog sprzętu: wiersz części (kategoria, rozmiar) po adresze jej definicji oraz drabinki
-- rozmiarów każdej kategorii, od najmniejszego. Katalog ładuje się razem z zapisem.
local function index_catalog()
  if catalog.indexed then return true end
  local cat = DCT.object(CATALOG)
  if not cat then return false end
  local by_def, sizes = {}, {}
  pcall(function()
    local rows = cat.Parts
    for i = 1, #rows do
      local row = rows[i]
      local id = text_of(field(row, "ID"))
      local category = PART_CATEGORY[field(row, "Category")] or (id and id:lower():match("^(%a+)_") or nil)
      local def = field(row, "BuildDefinition")
      local addr = def and address_of(def) or nil
      if addr and category and PART_METRIC[category] then
        local size = field(row, PART_METRIC[category])
        by_def[addr] = { category = category, size = type(size) == "number" and size or nil, id = id }
        if type(size) == "number" then
          local list = sizes[category] or {}
          local seen = false
          for _, s in ipairs(list) do
            if s == size then seen = true end
          end
          if not seen then list[#list + 1] = size end
          sizes[category] = list
        end
      end
    end
  end)
  local ladders = {}
  for category, list in pairs(sizes) do
    table.sort(list)
    ladders[category] = list
  end
  for _, info in pairs(by_def) do
    local list = ladders[info.category]
    if list and info.size then
      for rank, s in ipairs(list) do
        if s == info.size then info.rank = rank end
      end
    end
  end
  catalog.by_def, catalog.ladders, catalog.indexed = by_def, ladders, true
  local n = 0
  for _, info in pairs(by_def) do
    if info.rank then n = n + 1 end
  end
  DCT.log("katalog sprzętu: %d części z rozmiarem; drabinki: %s", n, limits.describe_ladders(ladders))
  return true
end

function M.ladders()
  return index_catalog() and catalog.ladders or nil
end

-- Poziom firmy i najwyższy poziom; nil bez wczytanej gry.
function M.levels()
  local gs = DCT.game_state()
  if not gs then return nil end
  local ok, level, top = pcall(function()
    local p = gs.Progression
    if p == nil then return nil end
    return p.Level, p:GetMaxLevel()
  end)
  if not ok or type(level) ~= "number" then return nil end
  return level, type(top) == "number" and top or nil
end

-- Pieniądze firmy do logu wyników budowy; nil bez gry.
function M.money()
  local gs = DCT.game_state()
  if not gs then return nil end
  local ok, m = pcall(function() return gs.CompanyMoney end)
  if ok and type(m) == "number" then return m end
  return nil
end

-- Szafa, w której slot leży: aktor, do którego należy komponent slotu.
local function owner_of(obj)
  local ok, o = pcall(function() return obj:GetOwner() end)
  if not ok or o == nil then ok, o = pcall(function() return obj:GetOuter() end) end
  if ok then return o end
  return nil
end

local function is_rack(obj)
  local ok, r = pcall(function() return obj:IsA(RACK_CLASS) == true end)
  return ok and r == true
end

local function occupant_of(slot)
  local o = field(slot, "Occupant")
  if o == nil then
    local ok, r = pcall(function() return slot:GetOccupant() end)
    if ok then o = r end
  end
  -- PUŁAPKA potwierdzona w grze przez UpgradeAll (2026-12-18): pusty slot zwraca Occupant jako
  -- opakowany pusty wskaźnik, nie nil; pierwszy odczyt z niego (GetAddress) wywala grę natywnie.
  if o ~= nil and not DCT.valid(o) then return nil end
  return o
end

local function category_of_actor(actor)
  local addr = address_of(actor)
  if not addr then return nil end
  return ((cache.counts or {}).actors or {})[addr]
end

-- Części kategorii w slotach szafy, bez części exclude (tej, którą wymienia żądanie).
local function rack_count(rack, category, exclude)
  local n, skip = 0, exclude and address_of(exclude) or nil
  pcall(function()
    local slots = rack.SlotPoints
    for i = 1, #slots do
      local occupant = occupant_of(slots[i])
      local addr = occupant and address_of(occupant) or nil
      if addr and addr ~= skip and category_of_actor(occupant) == category then n = n + 1 end
    end
  end)
  return n
end

-- Zdalny montaż (2026-12-19): część montowana w szafie wymaga podchodzenia. Menu szafy da się
-- otworzyć zdalnie (ClientOpenRackService), więc o „bycia przy szafie” decyduje odległość pionka
-- od szafy; menu otwarte obok szafy przechodzi, otwarte zza hali — nie. Ustawienia czyta main.lua
-- z configu moda (block_remote_mount, remote_mount_distance) przez M.set_remote.
local remote = { enabled = true, distance = 600 }

local REMOTE_TEXT = {
  en = "Remote mounting is blocked — walk to the rack (BuildLimit)",
  pl = "Zdalny montaż jest zablokowany — podejdź do szafy (BuildLimit)",
}

function M.set_remote(enabled, distance)
  remote.enabled = enabled ~= false
  if type(distance) == "number" and distance > 0 then remote.distance = distance end
end

local function position_of(obj)
  local ok, l = pcall(function() return obj:K2_GetActorLocation() end)
  if ok and type(l) == "table" and type(l.X) == "number" then return l end
  return nil
end

-- Odległość pionka gracza od szafy w cm; nil, gdy nie da się zmierzyć (wtedy bez weta).
local function player_distance(rack)
  local pc = DCT.player()
  local pawn = pc and pc.Pawn
  if not (pawn and DCT.valid(pawn) and rack and DCT.valid(rack)) then return nil end
  local a, b = position_of(pawn), position_of(rack)
  if not (a and b) then return nil end
  local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
  return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Rdzeń decyzji dla części: snap to punkt przyczepienia (slot szafy albo nil), rack_hint to
-- szafa, gdy wołający zna ją bez snapa (zlecenie z zewnątrz). Nil = dozwolone.
local function decide(snap, def, rack_hint)
  if not index_catalog() then
    warn_once("catalog", "brak katalogu sprzętu; limity części nie działają")
    return nil
  end
  local info = catalog.by_def[address_of(def)]
  if not info or not info.rank then
    warn_once("part-" .. tostring(address_of(def)), "części %s nie ma w katalogu z rozmiarem; bez limitu",
      tostring(name_of(def)))
    return nil
  end
  local level, top = M.levels()
  if not level then return nil end
  local rule, category = deps.rule(), info.category
  local replaced = snap and occupant_of(snap) or nil
  local rack = (snap and owner_of(snap)) or rack_hint

  -- 0. Zdalny montaż: gracz musi stać przy szafie. Odległość nieczytelna = bez weta
  -- (mod nigdy nie blokuje, gdy nie ma pewności — wzór reszty pliku).
  if rack and remote.enabled then
    local d = player_distance(rack)
    if d ~= nil and d > remote.distance then
      refusals = refusals + 1
      local text = REMOTE_TEXT[deps.lang()] or REMOTE_TEXT.en
      if last_reason[text] ~= true then
        last_reason[text] = true
        DCT.log("odmowa (zdalny montaż): %s — odległość %d cm > %d cm", text, d, remote.distance)
      end
      return text
    end
  end

  local fresh = ensure_counts() -- części w szafie mod poznaje po aktorach z rejestru

  -- 1. Szafa: rozmiar części i ich liczba na tym poziomie.
  if rack and is_rack(rack) and fresh then
    local allowed, why = rule:part_decide(category, level, rack_count(rack, category, replaced), info.rank,
      catalog.ladders[category] or {}, top)
    if not allowed then return rule:reason_part(why, deps.lang()) end
  end

  -- 2. Firma: posiadane części kategorii (także na półkach) plus ta, bez części wymienianej.
  local total = rule:part_total(category, level, top)
  if total < math.huge and fresh then
    local owned = (cache.counts.parts or {})[category] or 0
    if replaced and category_of_actor(replaced) == category then owned = owned - 1 end
    if owned + 1 > total then
      return rule:reason_part({ kind = "owned", category = category, total = total,
        racks = rule:limit("racks", level, top), per_rack = rule:part_rule(category, level, top),
        spare = rule.hardware.spare_parts }, deps.lang())
    end
  end
  return nil
end

-- Odmowa dla żądania budowy: decyzja liczona od punktu przyczepienia żądania. Nil = dozwolona.
local function part_reason(req, def)
  return decide(field(req, "SnapPoint"), def)
end

-- API dla innych modów: czy część part_def może trafić do szafy rack. Zwraca true (dozwolone)
-- albo tekst powodu odmowy. snap opcjonalny: punkt przyczepienia w slocie; bez niego decyzja
-- liczona jest bez części wymienianej (pusty slot).
function M.can_mount_part(rack, part_def, snap)
  if not DCT.valid(part_def) then return true end -- bez definicji nie ma podstaw do odmowy
  local ok, reason = pcall(decide, snap, part_def, rack)
  if not ok then
    warn_once("can-mount", "can_mount_part: %s", tostring(reason))
    return true
  end
  if reason then return reason end
  return true
end

-- Wywoływane z hooka po CanPlace. Zwraca true, gdy przestawiło odpowiedź na „nie”.
function M.on_can_place(check, req)
  if disabled or not authority then return false end
  local okm, moving = pcall(function()
    local t = req.MoveTarget
    return t ~= nil and t:IsValid() == true
  end)
  if not okm or moving then return false end -- przenoszenie nie zmienia liczby
  local okd, def = pcall(function() return req.Definition end)
  if not okd or def == nil then return false end
  local name = name_of(def)
  if not name then return false end
  local level, top = M.levels()
  if not level then return false end
  local rule = deps.rule()
  local pool = M.pool(def)
  local reason
  if pool then
    local allowed, info = rule:decide_pool(pool, level, M.used(pool), top)
    if allowed then return false end
    local okn, shown = pcall(function() return def.DisplayName end)
    local label = limits.TEXT[deps.lang()].groups[pool] or (okn and text_of(shown) or nil)
    reason = rule:reason(info, deps.lang(), label)
  else
    if not limits.part_category(name) then return false end -- obiekt bez limitu albo część bez limitu
    reason = part_reason(req, def)
    if not reason then return false end
  end
  DCT.set(check, "bAllowed", false)
  DCT.set(check, "Reason", reason)
  refusals = refusals + 1
  if last_reason[reason] ~= true then
    last_reason[reason] = true
    DCT.log("odmowa: %s", reason)
  end
  return true
end

-- Parametry hooka po kontekście: odpowiedź ma pole bAllowed, żądanie ma Transform.
local function is_answer(x)
  local ok, b = pcall(function() return x.bAllowed end)
  return ok and type(b) == "boolean"
end

local function is_request(x)
  local ok, n = pcall(function() return x.Transform.Translation.X end)
  return ok and type(n) == "number"
end

local function detect(...)
  local answer, request
  for i = 1, select("#", ...) do
    local x = v(select(i, ...))
    if x ~= nil then
      if answer == nil and is_answer(x) then answer = i
      elseif request == nil and is_request(x) then request = i end
    end
  end
  if answer and request then return { answer = answer, request = request } end
  return nil
end

local function after_can_place(_, ...)
  calls = calls + 1
  if disabled then return end
  local n = select("#", ...)
  if not shape or n < math.max(shape.answer, shape.request) then
    local found = detect(...)
    if not found then
      shape_missing = shape_missing + 1
      if shape_missing <= 3 then
        DCT.warn("hook CanPlace: nie poznaję parametrów (%d wartości po kontekście); limity nie działają", n)
      end
      return
    end
    if found.answer ~= (shape and shape.answer) or found.request ~= (shape and shape.request) then
      DCT.log("hook CanPlace działa: odpowiedź to parametr %d, żądanie to parametr %d", found.answer, found.request)
    end
    shape = found
  end
  local args = { ... }
  local ok, e = pcall(function() return M.on_can_place(args[shape.answer]:get(), args[shape.request]:get()) end)
  if ok then return end
  errors = errors + 1
  if errors <= 3 then DCT.warn("hook CanPlace: %s", tostring(e)) end
  if errors >= MAX_ERRORS then
    disabled = true
    DCT.warn("hook CanPlace wyłączony po %d błędach; limity nie działają do ponownego wczytania gry", errors)
  end
end

local function before_build_result(_, success, was_placement, reason)
  cache.dirty = true
  if results_logged >= LOG_RESULTS then return end
  results_logged = results_logged + 1
  local ok, line = pcall(function()
    local text = text_of(v(reason)) or ""
    return ("%s: %s%s"):format(v(was_placement) and "budowa" or "usunięcie albo ruch",
      v(success) and "udana" or "odmowa", text ~= "" and (": " .. text) or "")
  end)
  local cash = M.money()
  DCT.log("wynik budowy #%d: %s%s", results_logged, ok and line or ("nie do odczytania: " .. tostring(line)),
    cash and ("; pieniądze: " .. cash) or "")
end

-- Hooki rejestruje raz; od tego czasu działają w każdej wczytanej grze.
function M.hook()
  for _, path in ipairs({ CAN_PLACE, BUILD_RESULT }) do
    if not hooked[path] then
      local ok, e = pcall(DCT.hook, path, path == BUILD_RESULT and before_build_result or nil,
        path == CAN_PLACE and after_can_place or nil)
      if ok then hooked[path] = true else DCT.warn("nie podpiąłem %s: %s", path, tostring(e)) end
    end
  end
end

function M.start(d) deps = d end

-- Nowa gra albo zapis: zapasy, klasyfikacja definicji i katalog od zera.
function M.begin()
  known, last_reason, warned = {}, {}, {}
  build_classes = nil
  cache.counts, cache.size, cache.dirty = nil, nil, true
  catalog = { indexed = false, by_def = {}, ladders = {} }
  calls, refusals, errors, results_logged, shape_missing = 0, 0, 0, 0, 0
  disabled, authority = false, DCT.has_authority()
end

function M.stats()
  return ("CanPlace: %d wywołań, %d odmów, %d błędów"):format(calls, refusals, errors)
end

return M
