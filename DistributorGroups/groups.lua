-- DistributorGroups/groups.lua: grupy rozdzielaczy.
-- Gra przechowuje grupy tylko szaf. Grupa rozdzielacza jest zapisywana w jego nazwie jako końcówka „[A]”…„[F]”,
-- np. „Rozdzielacz zasilania 3 [A]”: gra sama zapisuje nazwę w swoim zapisie, więc grupa przeżywa przeniesienie
-- rozdzielacza i jest widoczna w grze. Własna nazwa nadana w grze zostaje, końcówka jest doklejana do niej.
--
-- Starsze wpisy z pliku groups.txt (slot zapisu + pozycja) są źródłem zapasowym dla rozdzielaczy bez końcówki.
--
-- Nazwa bieżącego slotu do tego pliku: gra trzyma obiekt DCTSaveGame tylko chwilę po wczytaniu, a po otwarciu
-- listy zapisów jest ich w pamięci kilka. Dlatego slot jest rozpoznawany tuż po wczytaniu gry: ten obiekt,
-- którego pieniądze i liczba szaf zgadzają się z żywą grą. Gdy slot nie jest znany, grupa szukana jest po tej
-- samej pozycji w innych zapisach; przypisana grupa wygrywa tam z wpisem „bez grupy”.
local Groups = {}
Groups.COUNT = 6
local LETTERS = { "A", "B", "C", "D", "E", "F" }
Groups.LETTERS = LETTERS

local path, data = nil, {}
local slot_cache = {}          -- [pełna nazwa stanu gry] = nazwa slotu albo false (nieznany)
local tried = {}               -- [pełna nazwa stanu gry] = true: próba rozpoznania już była

local function try(fn, ...)
  local ok, r = pcall(fn, ...)
  if ok then return r end
  return nil
end

function Groups.init(file)
  path, data = file, {}
  local f = path and io.open(path, "r")
  if not f then return end
  for line in f:lines() do
    local slot, key, group = line:match("^(%S+)\t(%S+)\t(%d+)$")
    if slot and key then
      data[slot] = data[slot] or {}
      data[slot][key] = tonumber(group)
    end
  end
  f:close()
end

local function save()
  if not path then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write("# slot zapisu; pozycja rozdzielacza w cm; grupa 1 = A do 6 = F, 0 = bez grupy\n")
  for slot, entries in pairs(data) do
    for key, group in pairs(entries) do
      if type(group) == "number" then f:write(slot .. "\t" .. key .. "\t" .. tostring(group) .. "\n") end
    end
  end
  f:close()
end

-- Nazwa z końcówką grupy: zwraca rdzeń i numer grupy (1 do 6), a bez końcówki całą nazwę i nil.
function Groups.split(name)
  if type(name) ~= "string" then return "", nil end
  local base, letter = name:match("^(.-)%s*%[([A-F])%]$")
  if base then return base, letter:byte() - 64 end
  return name, nil
end

function Groups.join(base, group)
  if type(base) ~= "string" or base == "" then return nil end
  return base .. " [" .. LETTERS[group] .. "]"
end

local function state_id()
  local state = try(function() return DCT.game_state() end)
  if state == nil then return nil end
  return try(function() return state:GetFullName() end) or "?"
end

-- Rozpoznaje bieżący slot po obiektach zapisów w pamięci. Wywoływać zaraz po wczytaniu gry.
-- Zwraca nazwę slotu albo nil.
function Groups.capture()
  local id = state_id()
  if not id then return nil end
  if slot_cache[id] then return slot_cache[id] end
  local gs = DCT.game_state()
  local money = try(function() return gs:GetCompanyMoney() end)
  local live_racks = #DCT.find_all("DCTServerRack")
  local best, best_gap, candidates = nil, math.huge, 0
  for _, sg in ipairs(DCT.find_all("DCTSaveGame")) do
    local slot = try(function() return DCT.value(sg.Info.Slot) end)
    if type(slot) == "string" and slot ~= "" then
      candidates = candidates + 1
      local gap = 0
      if type(money) == "number" then
        local saved = tonumber(try(function() return sg.Money end))
        gap = type(saved) == "number" and math.abs(saved - money) or math.huge
      end
      local saved_racks = try(function() return sg.Racks:GetArrayNum() end)
      if type(saved_racks) == "number" and saved_racks ~= live_racks then gap = gap + 1e9 end
      if gap < best_gap then best, best_gap = slot, gap end
    end
  end
  -- W ciągu pierwszych sekund pieniądze mogą się lekko zmienić (koszty prowadzenia).
  local limit = type(money) == "number" and math.max(1000, math.abs(money) * 0.01) or 0
  if best and best_gap <= limit then
    slot_cache[id] = best
    DCT.log("slot zapisu: %s (%d kandydatów, różnica pieniędzy %.0f)", best, candidates, best_gap < 1e8 and best_gap or -1)
    return best
  end
  DCT.log("slot zapisu nieznany: kandydatów %d%s", candidates, best and string.format(", najlepszy %s różni się o %.0f", best, best_gap < 1e8 and best_gap or -1) or "")
  return nil
end

-- Nazwa bieżącego slotu albo nil. Rozpoznaje raz na wczytaną grę; potem obiekty zapisów znikają z pamięci.
function Groups.slot()
  local id = state_id()
  if not id then return nil end
  if slot_cache[id] then return slot_cache[id] end
  if tried[id] then return nil end
  tried[id] = true
  return Groups.capture()
end

-- Po wczytaniu innej mapy albo zapisu.
function Groups.reset()
  slot_cache, tried = {}, {}
end

local function key_of(d)
  local l = try(function() return d:K2_GetActorLocation() end)
  if not l then return nil end
  return string.format("%.0f;%.0f;%.0f", l.X, l.Y, l.Z)
end

-- Grupa z pliku według pozycji: 1 do 6, 0 (bez grupy) albo nil (brak wpisu).
-- Kolej: bieżący slot, wpisy wspólne (slot nieznany), potem inne zapisy; przypisana grupa wygrywa w nich z „bez grupy”.
local function lookup(slot, key)
  if slot and data[slot] and data[slot][key] ~= nil then return data[slot][key] end
  if data["*wspolne"] and data["*wspolne"][key] ~= nil then return data["*wspolne"][key] end
  local zero = nil
  for name, entries in pairs(data) do
    local group = entries[key]
    if group ~= nil and name ~= "*wspolne" then
      if group ~= 0 then return group end     -- przypisana grupa wygrywa z „bez grupy” z innego zapisu
      zero = 0
    end
  end
  return zero
end

-- Własna nazwa rozdzielacza (bez końcówki) i grupa z niej, albo pusty tekst i nil.
local function own_name(d)
  return Groups.split(try(function() return DCT.value(d.CustomName) end))
end

-- Grupa rozdzielacza: 1 do 6 albo 0 (bez grupy).
-- Najpierw końcówka w nazwie, potem starszy wpis w pliku według pozycji.
function Groups.of(d)
  local _, tag = own_name(d)
  if tag then return tag end
  local key = key_of(d)
  if not key then return 0 end
  local group = lookup(Groups.slot(), key)
  return type(group) == "number" and group or 0
end

-- Ustawia grupę rozdzielacza; 0 to brak grupy. Zapisuje od razu w nazwie i w pliku (dla bieżącego slotu,
-- a gdy nie jest znany, we wpisach wspólnych). Zwraca true, gdy nazwa została zapisana.
function Groups.set(d, group)
  local base = own_name(d)
  local default = Groups.split(try(function() return DCT.value(d:GetDeviceName()) end))
  local text
  if group > 0 then
    text = Groups.join(base ~= "" and base or default, group)
  elseif base == "" or base == default then
    text = ""                                      -- tylko końcówka była doklejona: wraca nazwa domyślna gry
  else
    text = base                                    -- własna nazwa gracza zostaje bez końcówki
  end
  if not text then return false end
  local written = pcall(function()
    d.CustomName = text
    d:OnRep_CustomName()
  end)
  if not written then
    DCT.warn("nazwa rozdzielacza: zapis nie powiódł się")
    return false
  end
  local key = key_of(d)
  if key then
    local slot = Groups.slot() or "*wspolne"
    data[slot] = data[slot] or {}
    data[slot][key] = group
    save()
  end
  DCT.log("grupa rozdzielacza: %s -> %s", text == "" and "(nazwa domyślna)" or text, group > 0 and LETTERS[group] or "brak")
  return true
end

return Groups
