-- UpgradeAll/parts.lua: katalog części, wykrywanie zawartości szaf po pozycji z rejestru gry,
-- wyceny wymian i prowadzony montaż (otwieranie natywnego menu szafy) — bez RPC montażu.
--
-- ZMIANA 0.3.0 (po testach na żywo 2026-12-18/19): zawartość szafy NIE jest czytana z
-- SlotPoints/Occupant ani z GetRack — na żywo wszystkie trzy zawiodły (Occupant pustego slotu
-- to opakowany pusty wskaźnik; moduły bez czytelnych pozycji). Pewne źródło: REJESTR GRY
-- (BaquBuildManager.Placed: Actor + Definition + PaidCost każdej postawionej rzeczy —
-- części DA_Part_* są w rejestrze, potwierdzone dumpem i logiem "postawione:").
-- Część szafy rozpoznawana po POZYCJI aktora: w promieniu Parts.RADIUS (50 cm) od środka szafy.
--
-- ServerRequestPlace NIE jest wywoływany: serwer odrzuca montaż z Lua poza sesją interfejsu
-- („Wymaga pasującego slotu” / „Brak punktu zaczepu”), a bez ważnego InSource wywala grę
-- natywnie. Montaż prowadzony: mod otwiera natywne menu szafy (ClientOpenRackService) i
-- śledzi pojawienie się części w szafie; gracz montuje w menu (2 kliknięcia).
--
-- Katalog: /Game/DCT/Data/DA_DCT_HardwareCatalog (Parts: ID, Category 0=CPU 1=PSU 2=GPU 3=RAM,
-- BuildDefinition, cena katalogowa Price w katalogu i Cost na definicji); reguła gry: część
-- szczebla N wymaga szafy o tierze co najmniej N. Wymiana zwraca 100 % PaidCost starej
-- (teksty gry), więc cena wymiany = cena nowej − PaidCost starej, min 0.

local Parts = {}

Parts.CATALOG = "/Game/DCT/Data/DA_DCT_HardwareCatalog.DA_DCT_HardwareCatalog"
Parts.MENU_RPC = "/Script/AITycoon.DCTPlayerController:ClientOpenRackService"
Parts.BUILD_SETTINGS = "/Script/BaquBuild.Default__BaquBuildSettings"
Parts.RADIUS = 50             -- cm po XY: część należy do szafy, jej środek w tym promieniu
                              -- (pomiar 2026-12-19: część stoi w środku szafy XY=0 cm; szafy ~79 cm
                              -- od siebie, promień 100 łapał części sąsiada)
Parts.SLOT_RADIUS = 80        -- cm 3D: część w tym promieniu od środka slotu wypełnia jego okienko
Parts.GUIDE_TIMEOUT = 45      -- sekundy na efekt montażu (rejestr gry po pozycji)
Parts.DIRECT_TIMEOUT = 8      -- sekundy na odpowiedź gry na wysłane zapytanie (potem: nie wykonano)
Parts.SWAP_DELAY = 700       -- ms między usunięciem starej części a montażem nowej (replikacja slotu)

Parts.CATEGORY_OF = { [0] = "cpu", [1] = "psu", [2] = "gpu", [3] = "ram", [4] = "drive", [5] = "ctrl" }
Parts.METRIC = { cpu = "MaxGpus", gpu = "TokensPerSecond", ram = "RamGB", psu = "PsuCapacityWatts", drive = "StorageTokens", ctrl = "FaultTolerance" }
Parts.UNIT = { cpu = "GPU", gpu = "tok/s", ram = "GB", psu = "W", drive = "tokens", ctrl = "drives" }
Parts.CATEGORIES = { "cpu", "gpu", "ram", "psu", "drive", "ctrl" }
Parts.SLOT_LABEL = { gpu = "GPU", ram = "RAM", psu = "PSU", cpu = "CPU", drive = "Drive", ctrl = "Controller" }

local snapshot = nil
local guide = nil               -- pozycja prowadzona: { rack, def, def_id, name, count_before, asked, deadline }
local catalog = { indexed = false, by_def = {}, shop = {} }

local function valid(o)
  local ok, r = pcall(function() return o ~= nil and DCT.valid(o) == true end)
  return ok and r == true
end

-- Mikroślady detekcji (Parts.trace_fine ustawia console.lua na pierwsze odświeżenia).
local function tr(name, detail)
  if Parts.trace_fine then
    DCT.log("trace: %s%s", name, detail ~= nil and (": " .. tostring(detail)) or "")
  end
end

local function try(fn) local ok, r = pcall(fn) if ok then return r end return nil end

local function field(obj, name)
  if obj == nil then return nil end
  return try(function() return obj[name] end)
end

local function text_of(v, fallback)
  if type(v) == "string" then return v end
  if v == nil then return fallback end
  local ok, s = pcall(function() return DCT.value(v) end)
  if ok and type(s) == "string" then return s end
  local ok2, t = pcall(function() return v:ToString() end)
  if ok2 and type(t) == "string" then return t end
  return fallback
end

local function address(o)
  local a = try(function() return o:GetAddress() end)
  return tonumber(a) or nil
end

local function same(a, b)
  if a == b then return true end
  local x, y = address(a), address(b)
  return x ~= nil and x == y
end

local function location(o)
  local l = try(function() return o:K2_GetActorLocation() end)
  if not (type(l) == "table" and type(l.X) == "number") then
    l = try(function() return o:K2_GetComponentLocation() end)
  end
  if type(l) == "table" and type(l.X) == "number" then return { x = l.X, y = l.Y, z = l.Z } end
  return nil
end

local function short(o)
  local name = try(function() return o:GetFullName() end)
  return name and name:match("%.([%w_%-]+)$") or nil
end

function Parts.reset()
  catalog.indexed, catalog.by_def, catalog.shop = false, {}, {}
  guide = nil
  snapshot = nil
  Parts.last_status = nil
  Parts.last_error = nil
  Parts.degraded = nil
end
Parts.reset()

-- Katalog ------------------------------------------------------------------------------------------

-- Indeks katalogu raz na wczytanie: definicja części -> { def, id, name, cost, category, size, rank }.
-- rank to szczebel drabinki kategorii (sortowanie po rozmiarze): plakietka tieru części.
-- Poziomy odblokowań z DA_DCT_Progression.BuildableUnlocks (to źródło używa natywne menu
-- „Wymaga poziomu N (Pre-Seed)”): [krótka nazwa definicji] = poziom; brak wpisu = od poziomu 1.
local unlocks = nil
local function unlock_map()
  if unlocks ~= nil then return unlocks end
  local map = {}
  local ksl = DCT.object("/Script/Engine.Default__KismetSystemLibrary")
  local prog = DCT.object("/Game/DCT/Data/DA_DCT_Progression.DA_DCT_Progression")
  if ksl and prog then
    pcall(function()
      local rows = prog.BuildableUnlocks
      for i = 1, #rows do
        pcall(function()
          local o = ksl:Conv_SoftObjectReferenceToObject(rows[i].Definition)
          if valid(o) then
            local nm = short(o)
            local lv = tonumber(rows[i].Level)
            if nm and lv then map[nm] = lv end
          end
        end)
      end
    end)
  end
  unlocks = map
  return map
end

local function index()
  if catalog.indexed then return true end
  local cat = DCT.object(Parts.CATALOG)
  if not valid(cat) then return false end
  local by_def, sizes = {}, {}
  pcall(function()
    local rows = cat.Parts
    for i = 1, #rows do
      local row = rows[i]
      local id = text_of(field(row, "ID"))
      local category = Parts.CATEGORY_OF[tonumber(field(row, "Category"))]
        or (id and id:lower():match("^(%a+)_") or nil)
      local def = field(row, "BuildDefinition")
      if def ~= nil and not valid(def) then def = nil end   -- pusty wrapper = crash przy address()
      local addr = def and address(def) or nil
      local metric = category and Parts.METRIC[category] or nil
      if addr and category and metric then
        local size = tonumber(field(row, metric))
        local cost, name = nil, nil
        pcall(function() cost = tonumber(def.Cost) end)
        pcall(function() name = text_of(def.DisplayName, id) end)
        local watts = tonumber(field(row, "PowerWatts"))
        local gpu_limit = tonumber(field(row, "MaxGpus"))
        -- Wymóg RAM GPU: nie ma osobnego pola, siedzi w opisie definicji („… wymaga 16 GB RAM”).
        local ram = tonumber(field(row, "RamNeedGB"))
        if ram == 0 then ram = nil end
        if ram == nil then pcall(function() ram = tonumber(text_of(def.Description, ""):match("(%d+)%s*GB%s*RAM")) end) end
        by_def[addr] = { def = def, id = id, category = category, size = size, cost = cost, name = name,
          watts = watts, gpu_limit = (category == "cpu") and gpu_limit or nil,
          ram = (category == "gpu") and ram or nil, rank = nil,
          tier = tonumber(field(row, "Tier")), rebuild = tonumber(field(row, "RebuildSeconds")) }
        if type(size) == "number" then
          local list = sizes[category] or {}
          local seen = false
          for _, s in ipairs(list) do if s == size then seen = true end end
          if not seen then list[#list + 1] = size end
          sizes[category] = list
        end
      end
    end
  end)
  for _, info in pairs(by_def) do
    local list = sizes[info.category]
    if list and info.size then
      table.sort(list)
      for rank, s in ipairs(list) do if s == info.size then info.rank = rank end end
    end
  end
  for category, list in pairs(sizes) do table.sort(list) end
  -- sklep: części kategorii od najniższego szczebla
  local um = unlock_map()
  for _, info in pairs(by_def) do
    info.unlock = um[short(info.def)]
  end
  for _, category in ipairs(Parts.CATEGORIES) do
    local list = {}
    for _, info in pairs(by_def) do
      if info.category == category then list[#list + 1] = info end
    end
    table.sort(list, function(a, b) return (a.rank or 0) < (b.rank or 0) end)
    catalog.shop[category] = list
  end
  local n = 0
  for _ in pairs(by_def) do n = n + 1 end
  if n == 0 then return false end
  catalog.by_def = by_def          -- PUB39: bez tego info() patrzyło w pustą tabelę i wykrywanie części było puste
  catalog.indexed = true
  return true
end

-- Informacje o części po jej definicji (obiekt); nil, gdy poza katalogiem.
function Parts.info(def)
  if not index() then return nil end
  return catalog.by_def[address(def)] or nil
end

-- Części kategorii od najniższego szczebla; pusta lista bez katalogu.
function Parts.shop(category)
  if not index() then return {} end
  return catalog.shop[category] or {}
end

-- Identyfikator części z nazwy definicji: "DA_Part_gpu_1066" -> "gpu_1066" (klucz sklepu/katalogu).
function Parts.def_id(name) return name and name:match("^DA_Part_(.+)$") or nil end

-- Sortowanie katalogu gry wg wydajności: natywne menu szafy pokazuje wiersze DA_DCT_HardwareCatalog.Parts
-- w kolejności tablicy, a ModKit dokłada części modów NA KONIEC — mody o różnej cenie i wydajności
-- rozwalają drabinkę. Sortowanie: kategoria (numer gry), TIER (plakietka T = wymagany tier szafy —
-- najpierw wszystko T1 rosnąco, potem T2 itd.), metryka wydajności kategorii, cena, ID;
-- stabilne (indeks początkowy jako ostatni tiebreak), więc waniliowe wiersze już posortowane
-- zostają na miejscach. Wywoływać po parts.ensure wszystkich modów (zdarzenie "tweaks_applied").
--
-- MECHANIKA (lekcje z 1.0.5-dev, zmierzone na żywo): przestawianie WIERZY jest niemożliwe do
-- zrobienia bezpiecznie — odczyt rows[i] zwraca wrapper ALIASUJĄCY slot (po nadpisaniu slotu
-- wrapper czyta nową zawartość), zapis rows[i]=rows[j] kopiuje w chwili przypisania, a dorosły
-- slot pomocniczy (n+1) nie daje się skurczyć (rows[t]=nil milczy, tablica zostaje n+1 → trwały
-- duplikat części w menu). Dlatego sort kopiuje WARTOŚCI PÓL wiersza: wszystkie wartości łapane
-- do Lua PRZED pierwszym zapisem (brak aliasingu), potem zapisywane pole po polu na slot docelowy.
-- Lista pól = komplet pól wiersza, które ModKit sam czyta/zapisuje w create() (dctmk/parts.lua);
-- przed zapisem każdy odczyt jest weryfikowany na WSZYSTKICH wierszach — brak pola = abort bez
-- zmian (katalog na dysku nietknięty, restart gry przywraca stan).
Parts.ROW_FIELDS = {
  "ID", "Category", "Tier", "Price", "BuildDefinition", "DisplayName", "ShortName",
  "CpuMultiplier", "FailWeight", "FaultTolerance", "HashRate", "MaxGpus", "PowerWatts",
  "PsuCapacityWatts", "PsuEfficiency", "RamGB", "RamNeedGB", "RebuildSeconds",
  "StorageTokens", "TokensPerSecond",
}
function Parts.sort_catalog()
  local cat = DCT.object(Parts.CATALOG)
  if not valid(cat) then return false, "nocatalog" end
  local rows = cat.Parts
  local n = #rows
  if n == 0 then return false, "empty" end
  local keyed, values = {}, {}
  for i = 1, n do
    local row = rows[i]
    local cat_n = tonumber(field(row, "Category")) or 99
    local metric = Parts.METRIC[Parts.CATEGORY_OF[cat_n] or ""]
    local def = field(row, "BuildDefinition")
    if def ~= nil and not valid(def) then def = nil end   -- pusty wrapper = crash przy odczycie
    keyed[i] = {
      i = i, cat = cat_n,
      tier = tonumber(field(row, "Tier")) or 0,
      size = tonumber(field(row, metric)) or 0,
      cost = tonumber(field(def, "Cost")) or 0,
      id = text_of(field(row, "ID"), ""),
    }
    -- wartości pól do Lua PRZED jakimkolwiek zapisem; nil pola = abort (nieznany kształt wiersza)
    local v = {}
    for _, f in ipairs(Parts.ROW_FIELDS) do
      local val = field(row, f)
      if val == nil and f ~= "ShortName" and f ~= "Price" then return false, "field missing: " .. f end
      v[f] = val
    end
    values[i] = v
  end
  table.sort(keyed, function(a, b)
    if a.cat ~= b.cat then return a.cat < b.cat end
    if a.tier ~= b.tier then return a.tier < b.tier end
    if a.size ~= b.size then return a.size < b.size end
    if a.cost ~= b.cost then return a.cost < b.cost end
    if a.id ~= b.id then return a.id < b.id end
    return a.i < b.i
  end)
  local function write_row(row, v)
    for _, f in ipairs(Parts.ROW_FIELDS) do
      local val = v[f]
      if val ~= nil then
        local ok = pcall(function() row[f] = val end)
        if not ok then return false, f end
      end
    end
    return true
  end
  for i = 1, n do
    local row = rows[i]
    if not write_row(row, values[keyed[i].i]) then
      -- przywróć ORYGINALNE wartości tego slotu: wiersz w połowie zapisany = mix dwóch części
      write_row(row, values[i])
      return false, "write failed @" .. i .. " (slot przywrócony)"
    end
  end
  return true, n
end

-- Szafa: zawartość z rejestru po pozycji ------------------------------------------------------------

local function rack_entry(ref)
  for _, m in ipairs(try(function() return DCT.find_all("BaquBuildManager") end) or {}) do
    if valid(m) then
      local n = 0
      pcall(function() n = #m.Placed end)
      for i = 1, math.tointeger(n) or 0 do
        local ok, e = pcall(function() return m.Placed[i] end)
        if ok and e and valid(e.Actor) and same(e.Actor, ref) then return e end
      end
    end
  end
  return nil
end

-- Szafa: { ref, tier, pos, name, parts = { { actor, def_id, name, category, size, rank, paid } } }.
-- Części z rejestru gry w promieniu Parts.RADIUS od środka szafy; bez SlotPoints (na żywo
-- zawiodły) — wykrywanie nie zależy od Occupant ani GetRack.
local function scan_parts()
  local items = {}
  local ok, managers = pcall(DCT.find_all, "BaquBuildManager")
  for _, m in ipairs(ok and managers or {}) do
    if valid(m) then
      local n = 0
      pcall(function() n = #m.Placed end)
      for i = 1, math.tointeger(n) or 0 do
        pcall(function()
          local e = m.Placed[i]
          local actor, def = e.Actor, e.Definition
          if not (valid(actor) and valid(def)) then return end
          local name = short(def)
          -- Części waniliowe to DA_Part_*, ale mody rejestrują własne nazwy (Part_mh_*,
          -- Part_ng_*) — ostatecznym kryterium jest klasa aktora modułu (BP_DCT_Module_*).
          local is_part = name and (name:find("^DA_Part_") or name:find("^Part_"))
          if not is_part then
            local cls = try(function() return actor:GetClass():GetFName():ToString() end)
            is_part = cls and cls:find("^BP_DCT_Module_") or nil
          end
          if not is_part then return end
          local p = location(actor)
          if not p then return end
          items[#items + 1] = { actor = actor, def = def, name = name, paid = tonumber(e.PaidCost), pos = p }
        end)
      end
    end
  end
  return items
end

-- Jedna migawka części dla całego odświeżenia listy lub planu. Operacje montażu
-- i potwierdzania wyniku poza odświeżeniem zawsze korzystają z aktualnego rejestru.
function Parts.with_snapshot(fn)
  local previous = snapshot
  snapshot = false
  local ok, result = pcall(fn)
  snapshot = previous
  if not ok then error(result, 0) end
  return result
end

function Parts.rack(ref)
  local out = { ref = ref, tier = nil, pos = valid(ref) and location(ref) or nil, parts = {} }
  tr("rack:start")
  if not valid(ref) then tr("rack:brak szafy") return out end
  pcall(function() out.tier = tonumber(ref:GetRackTier()) end)
  tr("rack:tier", tostring(out.tier))
  if out.pos == nil then tr("rack:bez pozycji") return out end
  local items
  if snapshot ~= nil then
    if snapshot == false then snapshot = scan_parts() end
    items = snapshot
  else
    items = scan_parts()
  end
  for _, part in ipairs(items) do
    local p = part.pos
    local dx, dy = p.x - out.pos.x, p.y - out.pos.y
    if dx * dx + dy * dy <= Parts.RADIUS * Parts.RADIUS then
      local info = Parts.info(part.def)
      if info then
        out.parts[#out.parts + 1] = {
          actor = part.actor, def_id = Parts.def_id(part.name), name = info.name or part.name,
          category = info.category, size = info.size, rank = info.rank, tier = info.tier,
          rebuild = info.rebuild,
          watts = info.watts, gpu_limit = info.gpu_limit, ram = info.ram,
          paid = part.paid, pos = p,
        }
      end
    end
  end
  tr("rack:części", #out.parts)
  return out
end

-- Diagnostyka zawartości po wczytaniu: co wykryto w szafach (raz na wczytanie świata).
function Parts.log_racks()
  local racks = try(function() return DCT.find_all("DCTServerRack") end) or {}
  for ri, rack in ipairs(racks) do
    local data = Parts.rack(rack)
    local names = {}
    for _, p in ipairs(data.parts) do names[#names + 1] = p.name end
    DCT.log("wykryto szafę %d: tier %s, części %d: %s", ri, tostring(data.tier), #data.parts,
      table.concat(names, ", "))
  end
end

-- Punkt slotu, w którym siedzi część part (dla wymiany: nowa część idzie w ten sam slot).
function Parts.slot_of(ref, part)
  if not (valid(ref) and part and part.actor) then return nil end
  local slots = Parts.slots(ref)
  for _, s in ipairs(slots or {}) do
    if s.part and same(s.part.actor, part.actor) then return s.point end
  end
  return nil
end

-- Wycena wymiany: cena katalogowa nowej minus PaidCost starej (100 % zwrotu), min 0;
-- nowe (pusty slot/dokupienie) = pełna cena (wzór specyfikacji: '+ $X').
function Parts.price(cost, paid)
  local c = tonumber(cost)
  if c == nil then return nil end
  return math.max(0, c - (tonumber(paid) or 0))
end

-- Tok/s szafy: suma rozmiarów części o miarze TokensPerSecond. Nil, gdy 0 — lista pokazuje „-”.
function Parts.storage_capacity(rack)
  local capacity = 0
  for _, part in ipairs(rack.parts or {}) do
    if part.category == "drive" then capacity = capacity + (tonumber(part.size) or 0) end
  end
  return capacity
end

function Parts.tokens(ref)
  local sum = 0
  local rack = Parts.rack(ref)
  for _, p in ipairs(rack.parts or {}) do
    if Parts.METRIC[p.category] == "TokensPerSecond" then
      sum = sum + (tonumber(p.size) or 0)
    end
  end
  if sum > 0 then return sum end
  return nil
end

-- Sloty szafy ---------------------------------------------------------------------------------------
-- Punkty przyczepienia mają czytelne nazwy: Slot_CPU, Slot_PSU, Slot_GPU1..4, Slot_RAM1..4
-- (pomiar na żywo 2026-12-19). Kategoria i numer idą z nazwy; etykiety jak w natywnym menu.
-- Zajętość: Occupant czytany Z FILTREM (pusty slot to opakowany pusty wskaźnik — wzór BuildLimit;
-- pcall nie chroni), a części z rejestru trafiają do slotów po POZYCJI (K2_GetComponentLocation).

local CAT_ORDER = { gpu = 1, ram = 2, cpu = 3, psu = 4, drive = 5, ctrl = 6 }

local function slot_category(token)
  local t = token:lower()
  if t:find("controller", 1, true) or t:find("ctrl", 1, true) then return "ctrl" end
  if t:find("drive", 1, true) or t:find("disk", 1, true) or t:find("sled", 1, true)
    or t:find("bay", 1, true) or t:find("storage", 1, true) then return "drive" end
  if t:find("gpu", 1, true) then return "gpu" end
  if t:find("ram", 1, true) then return "ram" end
  if t:find("cpu", 1, true) then return "cpu" end
  if t:find("psu", 1, true) or t:find("power", 1, true) then return "psu" end
  return nil
end

function Parts.slot_label(s)
  if s.category == "gpu" or s.category == "ram" or s.category == "drive" then
    return (Parts.SLOT_LABEL[s.category] or s.category:upper()) .. " " .. tostring(s.index or "?")
  end
  if s.category then return Parts.SLOT_LABEL[s.category] or s.category:upper() end
  return s.label_raw
end

-- Lista slotów w kolejności natywnego menu: GPU 4→1, RAM 4→1, CPU, PSU; reszta na końcu.
-- Każdy slot: { point, label, category, index, part = część z rejestru albo nil }.
function Parts.slots(ref)
  local out = {}
  if not valid(ref) then return out end
  local pts = nil
  pcall(function() pts = ref.SlotPoints end)
  if pts ~= nil then
    local n = 0
    pcall(function() n = #pts end)
    for i = 1, math.tointeger(n) or 0 do
      local sp = pts[i]
      if valid(sp) then
        local nm = nil
        pcall(function() nm = sp:GetFName():ToString() end)
        if nm then
          local token = nm:match("^Slot_(.+)$") or nm
          out[#out + 1] = {
            point = sp, label_raw = token,
            category = slot_category(token),
            index = tonumber(token:match("(%d+)$")),
          }
        end
      end
    end
  end
  table.sort(out, function(a, b)
    local ca, cb = CAT_ORDER[a.category] or 9, CAT_ORDER[b.category] or 9
    if ca ~= cb then return ca < cb end
    local ia, ib = a.index or 0, b.index or 0
    if ca <= 2 then return ia > ib end   -- GPU i RAM malejąco, jak w menu gry
    return ia < ib
  end)
  for _, s in ipairs(out) do s.label = Parts.slot_label(s) end

  -- Zajętość: część trafia do slotu najbliżej jej pozycji (pozycja slotu czytelna
  -- K2_GetComponentLocation; K2_GetActorLocation dla komponentów zwraca 0,0,0).
  local rack = Parts.rack(ref)
  local unassigned = {}
  for _, p in ipairs(rack.parts or {}) do unassigned[#unassigned + 1] = p end
  -- pary (slot, część, odległość), potem zachłannie po najkrótszej
  local pairs3 = {}
  for si, s in ipairs(out) do
    local sl = nil
    pcall(function() sl = s.point:K2_GetComponentLocation() end)
    if type(sl) == "table" and type(sl.X) == "number" then
      s.pos = { x = sl.X, y = sl.Y, z = sl.Z }
      for pi, p in ipairs(unassigned) do
        local d = (p.pos.x - sl.X) * (p.pos.x - sl.X) + (p.pos.y - sl.Y) * (p.pos.y - sl.Y)
          + (p.pos.z - sl.Z) * (p.pos.z - sl.Z)
        pairs3[#pairs3 + 1] = { si = si, pi = pi, d = d }
      end
    end
  end
  table.sort(pairs3, function(a, b) return a.d < b.d end)
  local used_s, used_p = {}, {}
  for _, pr in ipairs(pairs3) do
    if not used_s[pr.si] and not used_p[pr.pi] and pr.d <= Parts.SLOT_RADIUS * Parts.SLOT_RADIUS
      and (out[pr.si].category == nil or out[pr.si].category == unassigned[pr.pi].category) then
      used_s[pr.si], used_p[pr.pi] = true, true
      out[pr.si].part = unassigned[pr.pi]
    end
  end
  return out, rack
end

-- Weto BuildLimit ----------------------------------------------------------------------------------

-- Pyta BuildLimit.can_mount_part (DCT.import, api.lua:250-252). Zwraca true albo false i tekst powodu.
-- Brak BuildLimit albo brak can_mount_part: bez weta, bez błędu.
-- Blokada tieru szafy (wszystkie kategorie): gra cicho odrzuca RPC montażu części o tierze
-- wyższym niż tier szafy (T5 do szafy T2) — menu czeka do timeoutu; bez wysyłania RPC odmawiamy od razu.
function Parts.veto(rack, def, slot)
  local info = Parts.info(def)
  if info then
    local tier = try(function() return tonumber(rack:GetRackTier()) end)
    if not tier or tier < 1 then
      local class = try(function() return rack:GetClass():GetFName():ToString() end)
      tier = class and tonumber(class:match("StorageRackS(%d+)")) or nil
    end
    if not tier or tier < 1 then
      local placed = rack_entry(rack)
      local name = placed and short(placed.Definition)
      tier = name and tonumber(name:match("StorageRackS(%d+)")) or nil
    end
    if info.tier and tier and info.tier > tier then
      local key = (info.category == "drive" or info.category == "ctrl") and "storage_tier" or "rack_tier"
      return false, key .. ":" .. info.tier
    end
    if (info.category == "drive" or info.category == "ctrl") and valid(slot) then
      local name = try(function() return slot:GetFName():ToString() end)
      if name and slot_category(name) ~= info.category then return false, "storage_slot" end
    end
  end
  local ok, bl = pcall(DCT.import, "BuildLimit")
  if not ok or type(bl) ~= "table" then return true end
  local fn = bl.can_mount_part
  if type(fn) ~= "function" then return true end
  local okc, r = pcall(fn, rack, def, slot)
  if not okc then return true end
  if r == true or r == nil then return true end
  return false, tostring(r)
end
-- Montaż bezpośredni (2026-12-19, POTWIERDZONE NA ŻYWO) --------------------------------------------------
-- Serwer przyjmuje ServerRequestPlace z Lua, gdy: definicja z katalogu, PEŁNY transform świata slotu
-- (K2_GetComponentToWorld: rotacja + skala — bez tego RPC jest cicho odrzucany; nil/tabela z samą
-- translacją nie wystarcza), Mode=2, punkt slotu, InSource=nil (gra w ręcznym montażu też przekazuje
-- None — IsValid=false, addr=0), InSourceData=0. Weto BuildLimit działa jak przy ręcznym montażu.
Parts.PLACE_RPC = "/Script/BaquBuild.BaquBuilderComponent:ServerRequestPlace"

-- Transform świata punktu slotu jako tabela UE4SS; nil, gdy nieczytelny.
local function slot_transform(slot_point)
  local t = nil
  pcall(function()
    local w = slot_point:K2_GetComponentToWorld()
    t = {
      Rotation = { Pitch = w.Rotation.Pitch, Yaw = w.Rotation.Yaw, Roll = w.Rotation.Roll },
      Translation = { X = w.Translation.X, Y = w.Translation.Y, Z = w.Translation.Z },
      Scale3D = { X = w.Scale3D.X, Y = w.Scale3D.Y, Z = w.Scale3D.Z },
    }
  end)
  if t == nil then
    -- zapas: sama translacja (K2_GetComponentLocation) i rotacja/skala neutralne
    pcall(function()
      local l = slot_point:K2_GetComponentLocation()
      t = { Rotation = { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 },
        Translation = { X = l.X, Y = l.Y, Z = l.Z }, Scale3D = { X = 1.0, Y = 1.0, Z = 1.0 } }
    end)
  end
  return t
end

local function with_remote_reach(fn)
  local saved = {}
  for _, setting in ipairs({
    { "DCTBuildActionSettings", "LookReach" },
    { "/Script/BaquBuild.Default__BaquBuildSettings", "MaxBuildDistance" },
    { "/Script/BaquBuild.Default__BaquBuildSettings", "ServerDistanceTolerance" },
    { "/Script/BaquBuild.Default__BaquBuildSettings", "MaxTraceDistance" },
  }) do
    local object = setting[1] == "DCTBuildActionSettings" and DCT.settings(setting[1]) or DCT.object(setting[1])
    if valid(object) then
      local value = try(function() return object[setting[2]] end)
      if type(value) == "number" then
        local ok = pcall(function() object[setting[2]] = 10000000 end)
        if ok then saved[#saved + 1] = { object, setting[2], value } end
      end
    end
  end
  local ok, err = pcall(fn)
  for i = #saved, 1, -1 do
    local entry = saved[i]
    pcall(function() entry[1][entry[2]] = entry[3] end)
  end
  return ok, err
end

local function player_builder()
  local pc = DCT.player()
  if not valid(pc) then return nil end
  local b = nil
  pcall(function() b = pc.Builder end)
  if not valid(b) then
    for _, c in ipairs(try(function() return DCT.find_all("BaquBuilderComponent") end) or {}) do
      if valid(c) then b = c break end
    end
  end
  return valid(b) and b or nil
end

-- Zamówienie montażu części def w slocie slot_point szafy rack: bezpośrednie RPC gry.
-- Bez slotu montaż nie rusza (potrzebny transform świata slotu). Zwraca true albo nil i powód.
function Parts.place(rack, def, slot_point)
  if not valid(slot_point) then return nil, "noslot" end
  local builder = player_builder()
  if not builder then return nil, "nogame" end
  local t = slot_transform(slot_point)
  if not t then return nil, "noslot" end
  local ok, e = with_remote_reach(function() builder:ServerRequestPlace(def, t, 2, slot_point, nil, 0) end)
  if not ok then
    DCT.warn("montaż bezpośredni: %s", tostring(e))
    return nil, "error"
  end
  return true
end

-- Otwiera natywne menu szafy dla rack. UWAGA (pomiar 2026-12-19): wybrany slot menu NIE daje się
-- ustawić z Lua — ServerSetAimedItemSlot ignorowane przy otwieraniu (menu ma własny stan
-- zaznaczenia: zapamiętuje kliknięcia gracza, domyślnie wybiera po swojemu). Status w naszej
-- zakładce nazywa slot do kliknięcia (texts: pick_slot).
function Parts.open_rack_menu(rack, slot_point)
  local pc = DCT.player()
  if not valid(pc) then return nil, "nogame" end
  if not valid(rack) then return nil, "gone" end
  local attempts = {
    function() pc:ClientOpenRackService(rack) end,
    function() pc:ClientOpenRackService(rack, pc.PlayerState) end,
    function() pc:ClientOpenRackService(rack, pc) end,
  }
  for i, fn in ipairs(attempts) do
    local ok, e = pcall(fn)
    DCT.log("menu szafy: wariant %d ok=%s e=%s", i, tostring(ok), tostring(e))
    if ok then return true end
  end
  return nil, "openfailed"
end

-- Usunięcie części (aktor) z szafy: pełny zwrot PaidCost (RefundFraction=1.0).
function Parts.remove(actor)
  local builder = player_builder()
  if not builder then return nil, "nogame" end
  if not valid(actor) then return nil, "gone" end
  local ok, e = with_remote_reach(function() builder:ServerRequestRemove(actor) end)
  if not ok then
    DCT.warn("usunięcie części: %s", tostring(e))
    return nil, "error"
  end
  return true
end

-- Zamówienie montażu części def w slocie slot_point szafy rack. Najpierw bezpośrednie RPC
-- (Parts.place); gdy brak punktu slotu albo RPC nie jest dostępny — montaż prowadzony (otwarcie
-- natywnego menu). Weto BuildLimit przed każdym montażem. Zwraca true albo nil i powód.
-- old_part (aktor starej części): wymiana = usunięcie starej (zwrot PaidCost), po SWAP_DELAY
-- montaż nowej w ten sam slot (gra nie przyjmuje place w zajęty slot).
function Parts.mount(rack, def, slot_point, old_part)
  if guide ~= nil then return nil, "busy" end   -- jedno zapytanie naraz (drugi klik nie dubluje zamówienia)
  local need = Parts.level_lock(def)            -- blokada poziomu: gra na nią pada — bez RPC w ogóle
  if need ~= nil then
    Parts.last_error = "level_locked"
    return nil, "level_locked:" .. tostring(math.floor(need))
  end
  -- skąd zawołane: pierwsze 2 ramki stosu (diagnostyka fallbacków)
  local src = "?"
  if debug and debug.traceback then
    src = (debug.traceback("", 2):gsub("\n", " | ")) or "?"
  end
  DCT.log("montaż: def=%s slot=%s stara=%s z %s", tostring(Parts.def_id(type(def) == "string" and def or "")),
    valid(slot_point) and "jest" or "BRAK", valid(old_part) and "jest" or "brak", tostring(src))
  local ok_v, reason = Parts.veto(rack, def, slot_point)
  if not ok_v then return nil, reason end
  local info = Parts.info(def)
  if not info then return nil, "nocatalog" end
  if not DCT.game_state() then return nil, "nogame" end
  if valid(slot_point) then
    -- zajęty slot bez podanej starej części: gra i tak odmówi — odmawiamy od razu
    if not valid(old_part) then
      for _, s in ipairs(Parts.slots(rack) or {}) do
        if same(s.point, slot_point) and s.part then return nil, "occupied" end
      end
    end
    if valid(old_part) then
      local removed, why = Parts.remove(old_part)
      if not removed then return nil, why end
    end
    local delay = valid(old_part) and Parts.SWAP_DELAY or 0
    local token = {
      rack = rack, def = def, def_id = info.id or "?", name = info.name or "?",
      slot = slot_point, direct = true, label = Parts.point_label(slot_point), old = old_part,
      asked = os.clock(), deadline = os.clock() + Parts.GUIDE_TIMEOUT, phase = "swap",
    }
    guide = token
    Parts.last_status = "sent"
    local send = function()
      if guide ~= token then return end   -- pozycja porzucona w międzyczasie
      local placed, why = Parts.place(rack, def, slot_point)
      if not placed then
        guide = nil
        Parts.last_status = "error"
        DCT.warn("montaż bezpośredni nie wyszedł: %s", tostring(why))
        return
      end
      token.phase, token.sent_at = "sent", os.clock()
      token.deadline = token.sent_at + Parts.DIRECT_TIMEOUT
      DCT.log("montaż bezpośredni: zapytanie wysłane (%s)", tostring(token.def_id))
    end
    if delay > 0 then
      DCT.after(delay, function()
        -- Pozycja anulowana/przerwana (Parts.abort, np. sprzedaż części w oknie swap):
        -- NIE wysyłaj — to było źródłem „sprzedana część znów się kupuje” (zgłoszenie 2026-12-19).
        if guide ~= token then return end
        send()
      end)
    else
      send()
    end
    return true
  end
  -- prowadzony: natywne menu, gracz dokańcza ręcznie
  DCT.log("montaż: fallback prowadzony (slot nieczytelny)")
  local ok, why = Parts.open_rack_menu(rack, slot_point)
  if not ok then return nil, why end
  local before = 0
  local rack_data = Parts.rack(rack)
  for _, p in ipairs(rack_data.parts or {}) do
    if p.def_id == info.id then before = before + 1 end
  end
  guide = {
    rack = rack, def = def, def_id = info.id or "?", name = info.name or "?",
    slot = slot_point, label = slot_point and Parts.point_label(slot_point) or nil,
    count_before = before, asked = os.clock(), deadline = os.clock() + Parts.GUIDE_TIMEOUT,
  }
  Parts.last_status = "menu"
  return true
end

-- Przerwanie żądania (przebieg zbiorczy kończy się raportem, nie retry).
function Parts.abort()
  guide = nil
end

-- Sprawdzenie efektu w ticku konsoli. Montaż bezpośredni: gotowe, gdy KONKRETNY slot ma część
-- o zamówionej definicji (sloty z Parts.slots po pozycji). Montaż prowadzony: gdy w szafie
-- przybyło egzemplarzy guide.def_id. Timeout kończy pozycję raz.
function Parts.check()
  local g = guide
  if g == nil then return nil end
  local ok, res = pcall(function()
    if g.direct then
      local slots = Parts.slots(g.rack)
      local want = g.def_id and g.def_id:lower() or nil  -- katalog ID bywa WIELKIMI (RAM_16), rejestr małe (ram_16)
      for _, s in ipairs(slots or {}) do
        if s.point == g.slot or same(s.point, g.slot) then
          if s.part and s.part.def_id and want and s.part.def_id:lower() == want then return "ok" end
        end
      end
    else
      local want = g.def_id and g.def_id:lower() or nil
      local count = 0
      local rack = Parts.rack(g.rack)
      for _, p in ipairs(rack.parts or {}) do
        if p.def_id and want and p.def_id:lower() == want then count = count + 1 end
      end
      if count > g.count_before then return "ok" end
    end
    if os.clock() > g.deadline then return "timeout" end
    -- wymiana: stara część ma zniknąć w ~1 s; po 4 s nadal w szafie = gra odrzuciła usunięcie
    if g.phase == "swap" and os.clock() - g.asked > 4 then return "timeout" end
    return nil
  end)
  if not ok then
    guide = nil
    Parts.last_status = "error"
    Parts.last_error = tostring(res)
    DCT.warn("montaż: błąd sprawdzania: %s — pozycja porzucona", tostring(res))
    return "timeout"
  end
  if res == "ok" then
    guide = nil
    Parts.last_status, Parts.last_error = "ok", nil
    return "ok"
  end
  if res == "timeout" then
    guide = nil
    Parts.last_status = g.direct and "place_timeout" or "guide_timeout"
    Parts.last_error = g.phase == "swap" and "remove_refused" or "timeout"
    DCT.log("montaż: timeout (%s, %s)", g.def_id, g.direct and "bezpośredni" or "prowadzony")
    return "timeout"
  end
  return nil
end

-- Etykieta punktu slotu ("Slot_GPU4" -> "GPU 4"); "?" dla bezrobotnych nazw.
function Parts.point_label(point)
  local nm = nil
  pcall(function() nm = point:GetFName():ToString() end)
  if not nm then return "?" end
  local token = nm:match("^Slot_(.+)$") or nm
  return Parts.slot_label({ category = slot_category(token), index = tonumber(token:match("(%d+)$")), label_raw = token })
end

-- Trwające zapytanie do gry (dla interfejsu): { phase, name, slot, elapsed, def_id } albo nil.
-- phase: "swap" (stara część usunięta, czekamy SWAP_DELAY przed wysłaniem), "sent" (zapytanie
-- wysłane, czekamy na efekt w rejestrze gry), "menu" (montaż prowadzony w natywnym menu).
function Parts.pending()
  local g = guide
  if g == nil then return nil end
  local since = g.sent_at or g.asked
  return {
    phase = g.direct and g.phase or "menu", name = g.name, slot = g.label,
    elapsed = os.clock() - since, def_id = g.def_id,
  }
end

-- Poziom firmy (Progression.Level); nil bez wczytanej gry. Gra nim blokuje części
-- („Wymaga poziomu 2” w natywnym menu) — my pokazujemy to samo.
function Parts.company_level()
  local gs = DCT.game_state()
  if not gs then return nil end
  local lv = nil
  pcall(function() lv = tonumber(gs.Progression.Level) end)
  return lv
end

-- Blokada poziomu („Wymaga poziomu N” z natywnego menu): wymagany poziom firmy dla części
-- albo nil. Montaż zablokowanej części WYWALA GRĘ (GPU_4090 w T1, 2026-12-19) — zawsze odmawiamy
-- zanim cokolwiek pójdzie do serwera.
function Parts.level_lock(def)
  local info = Parts.info(def)
  local need = info and info.unlock
  if need == nil then return nil end
  local lvl = Parts.company_level()
  if lvl == nil or lvl < need then return need end
  return nil
end

-- Kategoria części z definicji: napis "DA_Part_gpu_1066" albo OBIEKT definicji (z katalogu,
-- jak w planie zbiorczym) -> krótka nazwa z pełnej. Najpierw katalog (pewne, obsługuje mody),
-- potem wzorce nazw: waniliowe DA_Part_<kat>_ i modowe Part_<mod>_<kat><cyfry>.
function Parts.category_of_def(def)
  local info = (type(def) ~= "string") and Parts.info(def) or nil
  if info and info.category then return info.category end
  local name = def
  if type(name) ~= "string" then name = short(name) end
  if type(name) ~= "string" then return nil end
  local cat = name:match("^DA_Part_(%a+)_")
  if cat then return cat end
  for _, c in ipairs(Parts.CATEGORIES) do
    if name:match("^Part_%a+_" .. c .. "%f[%d_]") or name:match("^Part_%a+_" .. c .. "$") then return c end
  end
  return nil
end

-- Pierwszy wolny slot kategorii (punkt + etykieta); dla dokupień bez aktora starej części.
function Parts.first_free_slot(ref, category)
  for _, s in ipairs(Parts.slots(ref) or {}) do
    if s.category == category and not s.part then return s.point, s.label end
  end
  return nil
end

-- Punkt slotu dla zamówienia: wymiana w slot starej części, dokupienie w pierwszy wolny.
function Parts.slot_for(ref, part, def)
  if part and part.actor then
    local pt = Parts.slot_of(ref, part)
    if pt then return pt end
  end
  return Parts.first_free_slot(ref, Parts.category_of_def(def))
end

-- Bez drabinki: pozycję prowadzoną kończy Parts.check (ok/timeout); retry tylko sprząta.
function Parts.retry(reason)
  guide = nil
  Parts.last_status = "stopped"
end

return Parts
