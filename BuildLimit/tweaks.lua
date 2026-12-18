-- Own entries are replaced through the public ModKit API.
local M = {}

local SUPPLY = "settings:DCTSupplySettings"
local BOTS = "settings:DCTBotSettings"
local PROGRESSION = "/Game/DCT/Data/DA_DCT_Progression.DA_DCT_Progression"
local SUPPLY_FIELD, BUILD_FIELD = "UnlockLevel", "Level"

local function count_of(obj, list)
  local ok, n = pcall(function() return #obj[list] end)
  if ok and type(n) == "number" then return n end
  return 0
end

-- Pozycje listy, które gra odblokowuje od 2. poziomu albo później, przesunięte o shift.
-- Wynik: ścieżki dla jednego tweaku „set” i liczba przesuniętych pozycji.
local function shifted(obj, list, field, shift, top)
  local set, n = {}, 0
  for i = 1, count_of(obj, list) do
    local path = list .. "[" .. i .. "]." .. field
    local ok, lv = pcall(DCT.get, obj, path)
    if ok and type(lv) == "number" and lv >= 2 then
      local new = math.floor(lv + 0.5) + shift
      set[path] = math.min(top or new, new)
      n = n + 1
    end
  end
  return set, n
end

-- Rejestruje przesunięcie poziomów odblokowania dla części, których jeszcze nie ma (done).
-- Zwraca liczbę nowo przesuniętych pozycji.
local function unlock_shift(shift, top, done)
  local total = 0
  if not done.supply then
    local supply = DCT.settings("DCTSupplySettings")
    if supply then
      local set, n = shifted(supply, "Items", SUPPLY_FIELD, shift, top)
      if n > 0 then
        done.supply_entry = { target = SUPPLY, set = set }
        total = total + n
      end
      done.supply = true
    else
      DCT.warn("nie znalazłem ustawień zaopatrzenia; poziomy odblokowania materiałów bez zmian")
    end
  end
  if not done.build then
    -- Tabela odblokowań obiektów budowy jest w katalogu progresji, który ładuje się z zapisem.
    -- Jak go jeszcze nie ma, wrócę do tego przy kolejnym przeliczeniu.
    local progression = DCT.object(PROGRESSION)
    if progression then
      local set, n = shifted(progression, "BuildableUnlocks", BUILD_FIELD, shift, top)
      if n > 0 then
        done.build_entry = { target = "asset:" .. PROGRESSION, set = set }
        total = total + n
      end
      done.build = true
    end
  end
  return total
end

-- Rejestruje tweaki dla poziomu. done mówi, które części przesunięcia poziomów odblokowania
-- są już zarejestrowane (patrz unlock_shift), i jest przez ten wpis uzupełniane.
function M.register(rule, level, top, done)
  DCT.untweak()
  local function at(base) return rule:setting_limit(base, level, top) end
  local drones, orders, stock = at("drones"), at("orders"), at("stock")
  DCT.tweak({ target = BOTS, set = { HubDrones = drones } })
  DCT.tweak({ target = SUPPLY, set = { MaxItemsPerOrder = orders, MaxRestockTarget = stock } })
  local moved = 0
  if rule.settings.unlock_shift > 0 then
    moved = unlock_shift(rule.settings.unlock_shift, top, done)
  else
    done.supply, done.build = true, true
  end
  if done.supply_entry then DCT.tweak(done.supply_entry) end
  if done.build_entry then DCT.tweak(done.build_entry) end
  local waiting = {}
  if not done.supply then waiting[#waiting + 1] = "materiałów" end
  if not done.build then waiting[#waiting + 1] = "obiektów budowy" end
  DCT.log("ustawienia gry (%s): drony w bazie %d, zamówienie do %d sztuk, zapas do %d; poziomy odblokowania "
    .. "przesunięte o %d (nowe wpisy: %d pozycji%s)", tostring(level), drones, orders, stock,
    rule.settings.unlock_shift, moved, #waiting > 0 and "; bez wpisu jeszcze: " .. table.concat(waiting, ", ") or "")
end

return M
