-- BuildLimit: logika limitów. Ten plik nie dotyka silnika, więc działa też w teście offline.
--
-- Definicja budowy (DA_Build_*) trafia do pierwszej grupy, której wzorzec pasuje do jej nazwy
-- bez prefiksu. Grupa liczy wszystkie swoje definicje razem. Definicja bez grupy podlega
-- zasadzie domyślnej i ma własny limit.
--
-- Limit grupy na poziomie L: start + per_level * (L - 1), nie mniej niż 0. Zero oznacza
-- „niedostępne do czasu awansu”. Na maksymalnym poziomie limit przestaje rosnąć.
--
-- Sprzęt w szafie (części DA_Part_gpu_*, DA_Part_ram_*, DA_Part_psu_*): liczba części danej
-- kategorii na szafę i ich rozmiar. Rozmiar to szczebel w drabince rozmiarów z katalogu gry
-- (1 = najmniejszy). Liczba i szczebel rosną co kilka poziomów. Limit części w firmie
-- liczony jest z liczby szaf i limitu na szafę, plus zapas.

local M = {}

M.PREFIX = "DA_Build_"
M.PART_PREFIX = "DA_Part_"

-- Te same wartości co w mod.json. Launcher pilnuje granic, ale config.json da się edytować ręcznie.
M.DEFAULTS = {
  racks_start = 8, -- limit szaf na poziomie 1
  racks_per_level = 2, -- o tyle rośnie z każdym poziomem
  workstations_start = 1,
  workstations_per_level = 1,
  bots_start = 1, -- hub i stacje botów
  bots_per_level = 1,
  drones_start = 1, -- drony w bazie botów (ustawienie gry HubDrones)
  drones_per_level = 1,
  orders_start = 6, -- sztuk w jednym zamówieniu (ustawienie gry MaxItemsPerOrder, w grze 24)
  orders_per_level = 1,
  stock_start = 8, -- zapas materiału z botami (ustawienie gry MaxRestockTarget, w grze 24)
  stock_per_level = 1,
  unlock_shift = 1, -- o tyle poziomów wyżej niż w grze odblokowują się materiały i obiekty budowy
  cooling_start = 1, -- źródła chłodzenia: chiller, wieża, CDU
  cooling_per_level = 1,
  power_start = 2, -- źródła zasilania: rozdzielnie, transformatory, generatory
  power_per_level = 1,
  default_start = 12, -- limit każdego pozostałego obiektu na poziomie 1
  default_per_level = 3,
}

M.LIMITS = {
  racks_start = { 0, 200 },
  racks_per_level = { 0, 50 },
  workstations_start = { 0, 100 },
  workstations_per_level = { 0, 50 },
  bots_start = { 0, 100 },
  bots_per_level = { 0, 50 },
  drones_start = { 0, 20 },
  drones_per_level = { 0, 10 },
  orders_start = { 1, 24 },
  orders_per_level = { 0, 12 },
  stock_start = { 1, 24 },
  stock_per_level = { 0, 12 },
  unlock_shift = { 0, 6 },
  cooling_start = { 0, 100 },
  cooling_per_level = { 0, 50 },
  power_start = { 0, 100 },
  power_per_level = { 0, 50 },
  default_start = { 0, 500 },
  default_per_level = { 0, 100 },
}

-- Sprzęt w szafie: count = liczba części kategorii na szafę, size = najwyższy dozwolony szczebel
-- rozmiaru. Obie wartości rosną co `every` poziomów; 0 = nie rosną.
M.DEFAULT_HARDWARE = {
  gpu = { count_start = 1, count_every = 2, size_start = 1, size_every = 1 },
  ram = { count_start = 1, count_every = 2, size_start = 1, size_every = 1 },
  psu = { count_start = 1, count_every = 0, size_start = 1, size_every = 1 },
  spare_parts = 2, -- zapas części kategorii ponad miejsce w szafach
}

M.HARDWARE_LIMITS = {
  count_start = { 0, 16 },
  count_every = { 0, 20 },
  size_start = { 1, 20 },
  size_every = { 0, 20 },
  spare_parts = { 0, 50 },
}

M.HARDWARE_KEYS = { "count_start", "count_every", "size_start", "size_every" }

M.TEXT = {
  pl = {
    reached = "Limit osiągnięty: %d z %d (%s).",
    unavailable = "Niedostępne na poziomie %d (%s).",
    next = " Poziom %d: %d.",
    groups = {
      racks = "szafy", workstations = "stanowiska pracy", bots = "stacje botów",
      cooling = "chłodzenie", power = "źródła zasilania",
    },
    per_rack = "Limit %s na szafę: %d (poziom %d).",
    per_rack_next = " Poziom %d: %d.",
    too_big = "%s za %s na poziomie %d: do %s %s.",
    too_big_next = " Poziom %d: do %s %s.",
    owned = "Limit %s w firmie: %d (%d szaf × %d + zapas %d).",
    -- [kategoria] = nazwa w zdaniu, nazwa po „Limit”, przymiotnik, jednostka rozmiaru
    parts = {
      gpu = { one = "GPU", many = "GPU", adj = "duży", unit = "tok/s" },
      ram = { one = "RAM", many = "RAM", adj = "duża", unit = "GB" },
      psu = { one = "Zasilacz", many = "zasilaczy", adj = "mocny", unit = "W" },
    },
  },
  en = {
    reached = "Limit reached: %d of %d (%s).",
    unavailable = "Not available at level %d (%s).",
    next = " Level %d: %d.",
    groups = {
      racks = "racks", workstations = "workstations", bots = "bot stations",
      cooling = "cooling", power = "power sources",
    },
    per_rack = "Limit of %s per rack: %d (level %d).",
    per_rack_next = " Level %d: %d.",
    too_big = "%s too %s at level %d: up to %s %s.",
    too_big_next = " Level %d: up to %s %s.",
    owned = "Company limit of %s: %d (%d racks × %d + %d spare).",
    parts = {
      gpu = { one = "GPU", many = "GPUs", adj = "big", unit = "tok/s" },
      ram = { one = "RAM module", many = "RAM modules", adj = "big", unit = "GB" },
      psu = { one = "Power supply", many = "power supplies", adj = "powerful", unit = "W" },
    },
  },
}

-- "ServerRack*" -> "^ServerRack.*$" (ta sama zamiana co dla wildcardów w tweaks.lua ModKitu)
local function pattern(s)
  return "^" .. s:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0"):gsub("%*", ".*") .. "$"
end

local function compile(g)
  local out = { name = g.name, patterns = {}, use = g.use, unlimited = g.unlimited }
  for _, p in ipairs(g.match) do
    if type(p) ~= "string" or p == "" then error("bad pattern", 0) end
    out.patterns[#out.patterns + 1] = pattern(p)
  end
  return out
end

-- Stosowane bez limits.json i przy uszkodzonym pliku.
M.DEFAULT_GROUPS = {}
for _, g in ipairs({
  { name = "racks", match = { "ServerRack*" }, use = "racks" },
  { name = "workstations", match = { "Workstation*" }, use = "workstations" },
  { name = "bots", match = { "BotHub*", "BotStation*" }, use = "bots" },
  { name = "cooling", match = { "CoolingPump*", "Chiller*", "CoolingTower*", "CoolantDistributionUnit*",
    "CryoPlant*", "ImmersionTank*" }, use = "cooling" }, -- centrala klimatyzacyjna, chiller, wieża, CDU…
  { name = "power", match = { "Transformer*", "Substation*", "DieselGenerator*", "GasGenerator*",
    "GasTurbine*", "MicroReactor*", "MiniReactor*" }, use = "power" },
  { name = "cabling", match = { "CableShelf*", "PipeShelf*", "RepeaterCableShelf", "PowerJunction*" }, unlimited = true },
}) do
  M.DEFAULT_GROUPS[#M.DEFAULT_GROUPS + 1] = compile(g)
end

-- Liczba całkowita z zakresu. Brak wartości: wartość zastępcza bez ostrzeżenia.
-- Inna wartość: ostrzeżenie i wartość zastępcza.
local function whole(v, lo, hi, fallback, what, warn)
  if v == nil then return fallback end
  local n = tonumber(v)
  if n == nil or n ~= n then
    warn("%s = %s nie jest liczbą, używam %d", what, tostring(v), fallback)
    n = fallback
  else
    local rounded = math.floor(n + 0.5)
    if rounded ~= n then
      warn("%s = %s nie jest liczbą całkowitą, używam %d", what, tostring(v), rounded)
    end
    n = rounded
  end
  local clamped = math.max(lo, math.min(hi, n))
  if clamped ~= n then
    warn("%s = %s jest poza zakresem [%d, %d], używam %d", what, tostring(v), lo, hi, clamped)
  end
  return clamped
end

local function settings_from(raw, warn)
  local out = {}
  for key in pairs(M.DEFAULTS) do
    out[key] = whole(raw[key], M.LIMITS[key][1], M.LIMITS[key][2], M.DEFAULTS[key], key, warn)
  end
  return out
end

-- Lista liczb całkowitych z zakresu, po jednej na poziom (ostatnia obowiązuje dalej).
-- Nil, gdy jej nie ma albo jest błędna: wtedy działa wzór.
local function level_table(v, lo, hi, what, warn)
  if v == nil then return nil end
  if type(v) ~= "table" or #v == 0 then
    warn("%s: trzeba niepustej listy liczb, używam wzoru", what)
    return nil
  end
  local out = {}
  for i, x in ipairs(v) do
    local n = tonumber(x)
    if n == nil or n ~= n or math.floor(n + 0.5) ~= n or n < lo or n > hi then
      warn("%s: wartość #%d (%s) musi być liczbą całkowitą z zakresu [%d, %d], używam wzoru",
        what, i, tostring(x), lo, hi)
      return nil
    end
    out[i] = n
  end
  return out
end

-- Grupa po sprawdzeniu: { name, patterns, use | start, per_level | unlimited, levels? }.
-- levels: lista limitów na kolejne poziomy; zastępuje liczby z wzoru.
local function make_group(g, warn)
  local what = "limits.json, grupa " .. tostring(g.name)
  if type(g.name) ~= "string" or g.name == "" then
    warn("%s: brak nazwy", what)
    return nil
  end
  if type(g.match) ~= "table" or #g.match == 0 then
    warn("%s: „match” musi być niepustą listą wzorców", what)
    return nil
  end
  local ok, out = pcall(compile, g)
  if not ok then
    warn("%s: każdy wzorzec musi być niepustym tekstem", what)
    return nil
  end
  out.levels = level_table(g.levels, 0, 500, what .. ": levels", warn)
  local own = g.start ~= nil or g.per_level ~= nil
  local kinds = (g.unlimited == true and 1 or 0) + (g.use ~= nil and 1 or 0) + (own and 1 or 0)
    + (out.levels ~= nil and 1 or 0)
  if kinds > 1 then
    warn("%s: „unlimited”, „use”, „start”/„per_level” i „levels” wykluczają się", what)
    return nil
  end
  if g.unlimited == true then
    out.unlimited = true
  elseif g.use ~= nil then
    if type(g.use) ~= "string" or M.DEFAULTS[g.use .. "_start"] == nil then
      warn("%s: nieznane „use” (są: %s)", what, M.USES)
      return nil
    end
    out.use = g.use
  elseif own then
    out.start = whole(g.start, 0, 500, 0, what .. ": start", warn)
    out.per_level = whole(g.per_level, 0, 100, 0, what .. ": per_level", warn)
  elseif not out.levels then
    warn("%s: brak „unlimited”, „use”, „levels” albo „start”/„per_level”, pomijam", what)
    return nil
  end
  return out
end

-- Nazwy ustawień, których może użyć „use” w grupie: racks, workstations, …
do
  local names = {}
  for key in pairs(M.DEFAULTS) do
    local base = key:match("^(%a+)_start$")
    if base and base ~= "default" then names[#names + 1] = base end
  end
  table.sort(names)
  M.USES = table.concat(names, ", ")
end

local function groups_from(data, warn)
  if data == nil then return nil end -- brak pliku: grupy domyślne, bez ostrzeżenia
  if type(data) ~= "table" then
    warn("limits.json pominięty: oczekiwałem obiektu, używam grup domyślnych")
    return nil
  end
  local list = data.groups
  if type(list) ~= "table" or #list == 0 then
    warn("limits.json pominięty: potrzeba niepustej listy „groups”, używam grup domyślnych")
    return nil
  end
  local out, names = {}, {}
  for i, g in ipairs(list) do
    if type(g) ~= "table" then
      warn("limits.json: grupa #%d nie jest obiektem, pomijam", i)
    else
      local parsed = make_group(g, warn)
      if parsed then
        if names[parsed.name] then
          warn("limits.json: druga grupa o nazwie „%s”, pomijam", parsed.name)
        else
          names[parsed.name] = true
          out[#out + 1] = parsed
        end
      end
    end
  end
  if #out == 0 then
    warn("limits.json: żadna grupa nie jest poprawna, używam grup domyślnych")
    return nil
  end
  return out
end

-- limits.json może też wyłączyć zasadę domyślną: "default": { "unlimited": true }.
local function default_unlimited(data, warn)
  local d = type(data) == "table" and data.default or nil
  if d == nil then return false end
  if type(d) == "table" and d.unlimited == true then return true end
  warn("limits.json: „default” może być tylko { \"unlimited\": true }, zasada domyślna zostaje")
  return false
end

-- Sekcja "hardware": { spare_parts, gpu { count_start, count_every, size_start, size_every,
-- count_levels, size_levels }, ram {…}, psu {…} }. Listy *_levels zastępują wzory.
local function hardware_from(data, warn)
  local h = type(data) == "table" and type(data.hardware) == "table" and data.hardware or nil
  local out = { spare_parts = whole(h and h.spare_parts, M.HARDWARE_LIMITS.spare_parts[1],
    M.HARDWARE_LIMITS.spare_parts[2], M.DEFAULT_HARDWARE.spare_parts, "limits.json, sprzęt: spare_parts", warn) }
  for _, category in ipairs({ "gpu", "ram", "psu" }) do
    local d = h and type(h[category]) == "table" and h[category] or nil
    local rule = {}
    for _, key in ipairs(M.HARDWARE_KEYS) do
      local limits = M.HARDWARE_LIMITS[key]
      rule[key] = whole(d and d[key], limits[1], limits[2], M.DEFAULT_HARDWARE[category][key],
        "limits.json, sprzęt " .. category .. ": " .. key, warn)
    end
    local what = "limits.json, sprzęt " .. category
    rule.count_levels = level_table(d and d.count_levels, M.HARDWARE_LIMITS.count_start[1],
      M.HARDWARE_LIMITS.count_start[2], what .. ": count_levels", warn)
    rule.size_levels = level_table(d and d.size_levels, M.HARDWARE_LIMITS.size_start[1],
      M.HARDWARE_LIMITS.size_start[2], what .. ": size_levels", warn)
    out[category] = rule
  end
  return out
end

local Rule = {}
Rule.__index = Rule

function Rule:group_of(pool)
  return self.by_pool[pool] or self.default_group
end

function Rule:numbers(group)
  if group.unlimited then return math.huge, 0 end
  if group == self.default_group then
    return self.settings.default_start, self.settings.default_per_level
  elseif group.use then
    return self.settings[group.use .. "_start"], self.settings[group.use .. "_per_level"]
  end
  return group.start, group.per_level
end

-- Poziom z przedziału 1..max_level.
function Rule:level_in_range(level, max_level)
  local lvl = math.max(1, math.floor((level or 1) + 0.5))
  if type(max_level) == "number" and max_level >= 1 then
    lvl = math.min(lvl, math.floor(max_level + 0.5))
  end
  return lvl
end

-- Limit z ustawień launchera o podstawowej nazwie (np. "orders"): start + per_level * (L - 1).
function Rule:setting_limit(base, level, max_level)
  local lvl = self:level_in_range(level, max_level)
  return math.max(0, self.settings[base .. "_start"] + self.settings[base .. "_per_level"] * (lvl - 1))
end

-- Limit puli na danym poziomie; math.huge dla grup bez limitu. max_level: najwyższy poziom firmy albo nil.
function Rule:limit(pool, level, max_level)
  local group = self:group_of(pool)
  if group.unlimited then return math.huge end
  local lvl = self:level_in_range(level, max_level)
  if group.levels then return group.levels[math.min(lvl, #group.levels)] end
  local start, per = self:numbers(group)
  return math.max(0, start + per * (lvl - 1))
end

-- Pierwszy przyszły poziom z limitem wyższym od obecnego.
function Rule:next_increase(pool, level, max_level)
  local group = self:group_of(pool)
  if group.unlimited then return nil end
  local current = self:level_in_range(level, max_level)
  local cap = self:limit(pool, current, max_level)
  local last = group.levels and #group.levels or current + 1
  if max_level then last = math.min(last, self:level_in_range(max_level, max_level)) end
  for candidate = current + 1, last do
    local next_cap = self:limit(pool, candidate, max_level)
    if next_cap > cap then return candidate, next_cap end
  end
end

-- Nazwa puli limitu dla definicji: grupa albo sama definicja. Nil = bez limitu.
function Rule:pool_of(def_name, inherited_pool)
  if type(def_name) ~= "string" or def_name:sub(1, #M.PREFIX) ~= M.PREFIX then return nil end
  local short = def_name:sub(#M.PREFIX + 1)
  for _, g in ipairs(self.groups) do
    for _, p in ipairs(g.patterns) do
      if short:match(p) then
        if g.unlimited then return nil, g.name end
        return g.name, g.name
      end
    end
  end
  if inherited_pool then
    if not self:group_of(inherited_pool).unlimited then return inherited_pool end
    return nil
  end
  if self.default_unlimited or short == "" then return nil end
  return short
end

-- Kategoria ograniczanej części (gpu, ram, psu) albo nil dla innych nazw i kategorii.
-- Nazwy części bywają wielkimi literami (DA_Part_GPU_1080, DA_Part_RAM_16).
function M.part_category(def_name)
  if type(def_name) ~= "string" or def_name:sub(1, #M.PART_PREFIX) ~= M.PART_PREFIX then return nil end
  local category = def_name:sub(#M.PART_PREFIX + 1):lower():match("^(%l+)_")
  if category and M.DEFAULT_HARDWARE[category] then return category end
  return nil
end

-- Czy można postawić definicję. Zwraca true albo false i dane do tekstu odmowy.
function Rule:decide(def_name, level, used, moving, max_level)
  if moving then return true end
  return self:decide_pool(self:pool_of(def_name), level, used, max_level)
end

function Rule:decide_pool(pool, level, used, max_level)
  if not pool then return true end
  local limit = self:limit(pool, level, max_level)
  if used < limit then return true end
  local next_level, next_limit = self:next_increase(pool, level, max_level)
  return false, {
    pool = pool, used = used, limit = limit, level = level,
    next = next_level, next_limit = next_limit,
  }
end

function Rule:reason(info, lang, label)
  local T = M.TEXT[lang] or M.TEXT.en
  local what = label or T.groups[info.pool] or info.pool
  local s
  if info.limit > 0 then
    s = T.reached:format(info.used, info.limit, what)
  else
    s = T.unavailable:format(math.floor((info.level or 1) + 0.5), what)
  end
  if info.next then s = s .. T.next:format(info.next, info.next_limit) end
  return s
end

-- Sprzęt w szafie ---------------------------------------------------------------------------

-- start + floor((L - 1) / every); every = 0: zawsze start. Lista levels (jeśli jest) zastępuje wzór.
local function at(level, table, start, every)
  if table then return table[math.min(level, #table)] end
  if every <= 0 then return start end
  return start + math.floor((level - 1) / every)
end

-- Pierwszy poziom powyżej level, na którym wartość rośnie; nil, gdy nie rośnie albo to już najwyższy.
local function next_step(level, table, start, every, top)
  local cur = at(level, table, start, every)
  local last = table and math.max(#table, level) or (top or level + 64)
  for l = level + 1, last do
    if at(l, table, start, every) > cur then
      if top and l > top then return nil end
      return l
    end
  end
  return nil
end

-- Limit kategorii na szafę na danym poziomie: liczba części i najwyższy szczebel rozmiaru.
function Rule:part_rule(category, level, max_level)
  local h = self.hardware[category]
  if not h then return math.huge, math.huge end
  local lvl = self:level_in_range(level, max_level)
  return at(lvl, h.count_levels, h.count_start, h.count_every), at(lvl, h.size_levels, h.size_start, h.size_every)
end

-- Czy część kategorii może trafić do szafy. count: części tej kategorii już w szafie,
-- rank: szczebel części w drabince ladder (rozmiary od najmniejszego). Zwraca true albo false i
-- dane do tekstu odmowy. Brak rank (rozmiar nieznany) = dozwolone.
function Rule:part_decide(category, level, count, rank, ladder, max_level)
  local h = self.hardware[category]
  if not h or not rank then return true end
  local lvl = self:level_in_range(level, max_level)
  local top = max_level and math.floor(max_level + 0.5) or nil
  local count_cap = at(lvl, h.count_levels, h.count_start, h.count_every)
  local size_cap = at(lvl, h.size_levels, h.size_start, h.size_every)
  if rank > size_cap then
    local nxt = next_step(lvl, h.size_levels, h.size_start, h.size_every, top)
    return false, {
      kind = "size", category = category, level = lvl,
      max = ladder[math.min(size_cap, #ladder)],
      next = nxt, next_max = nxt and ladder[math.min(at(nxt, h.size_levels, h.size_start, h.size_every), #ladder)] or nil,
    }
  end
  if count >= count_cap then
    local nxt = next_step(lvl, h.count_levels, h.count_start, h.count_every, top)
    return false, {
      kind = "count", category = category, level = lvl, cap = count_cap,
      next = nxt, next_cap = nxt and at(nxt, h.count_levels, h.count_start, h.count_every) or nil,
    }
  end
  return true
end

-- Limit części kategorii w całej firmie: liczba szaf razy limit na szafę, plus zapas.
function Rule:part_total(category, level, max_level)
  local count_cap = self:part_rule(category, level, max_level)
  local racks = self:limit("racks", level, max_level)
  if count_cap == math.huge or racks == math.huge then return math.huge end
  return racks * count_cap + self.hardware.spare_parts
end

local function shown_number(n)
  return math.type(n) == "integer" and string.format("%d", n) or string.format("%g", n)
end

function Rule:reason_part(info, lang)
  local T = M.TEXT[lang] or M.TEXT.en
  local P = T.parts[info.category]
  if info.kind == "size" then
    local s = T.too_big:format(P.one, P.adj, info.level, shown_number(info.max), P.unit)
    if info.next then s = s .. T.too_big_next:format(info.next, shown_number(info.next_max), P.unit) end
    return s
  elseif info.kind == "count" then
    local s = T.per_rack:format(P.many, info.cap, info.level)
    if info.next then s = s .. T.per_rack_next:format(info.next, info.next_cap) end
    return s
  end
  return T.owned:format(P.many, info.total, info.racks, info.per_rack, info.spare)
end

-- Opis reguł sprzętu do logu; ladder: drabinki rozmiarów z katalogu (albo nil).
function Rule:hardware_summary(level, max_level, ladders)
  local parts = {}
  for _, category in ipairs({ "gpu", "ram", "psu" }) do
    local count_cap, size_cap = self:part_rule(category, level, max_level)
    local size
    if size_cap == math.huge then
      size = "bez limitu"
    elseif ladders and ladders[category] and #ladders[category] > 0 then
      size = "do " .. shown_number(ladders[category][math.min(size_cap, #ladders[category])])
        .. " " .. M.TEXT.pl.parts[category].unit
    else
      size = "szczebel " .. size_cap
    end
    parts[#parts + 1] = ("%s: %s na szafę, %s"):format(category,
      count_cap == math.huge and "bez limitu" or count_cap, size)
  end
  return table.concat(parts, "; ")
end

-- Drabinki rozmiarów do logu: "gpu: 3, 6, 14; ram: 16, 32".
function M.describe_ladders(ladders)
  local out = {}
  for _, category in ipairs({ "gpu", "ram", "psu" }) do
    local list = ladders and ladders[category]
    if list and #list > 0 then
      local values = {}
      for i, v in ipairs(list) do values[i] = shown_number(v) end
      out[#out + 1] = category .. ": " .. table.concat(values, ", ")
    end
  end
  return #out > 0 and table.concat(out, "; ") or "brak"
end

-- Opis reguł do logu; poziom dopisuje main.lua.
function Rule:summary(level, max_level)
  local parts = {}
  for _, g in ipairs(self.groups) do
    parts[#parts + 1] = g.name .. ": " .. (g.unlimited and "bez limitu" or self:limit(g.name, level, max_level))
  end
  parts[#parts + 1] = "pozostałe, każda osobno: "
    .. (self.default_unlimited and "bez limitu" or self:limit("", level, max_level))
  return table.concat(parts, ", ")
end

-- raw: config.json (DCT.config), data: limits.json po dekodowaniu albo nil bez pliku.
function M.build(raw, data, warn)
  warn = warn or function() end
  local self = setmetatable({}, Rule)
  self.settings = settings_from(type(raw) == "table" and raw or {}, warn)
  self.groups = groups_from(data, warn) or M.DEFAULT_GROUPS
  self.default_unlimited = default_unlimited(data, warn)
  self.hardware = hardware_from(data, warn)
  self.default_group = { name = "default" }
  self.by_pool = { default = self.default_group }
  for _, g in ipairs(self.groups) do self.by_pool[g.name] = g end
  return self
end

return M
