-- BuildLimit: zmiany danych gry zależne od poziomu firmy, ustawiane tweakami ModKitu.
--
-- ModKit pamięta wartości oryginalne i przy każdym zastosowaniu najpierw je przywraca.
-- Dlatego mod rejestruje tweaki zawsze po Ctrl+F7 (czyli po wyczyszczeniu listy): wtedy
-- odczytane poziomy odblokowania są oryginalne i przesunięcie nie kumuluje się.
--
-- Co mod zmienia:
--   drony w bazie botów        HubDrones            liczba od poziomu (w grze 5)
--   zamówienia materiałów      MaxItemsPerOrder     sztuk w jednym zamówieniu (w grze 24)
--   zapas z botami             MaxRestockTarget     cel uzupełniania zapasu (w grze 24)
--   poziomy odblokowania       UnlockLevel, Level   materiały i obiekty budowy o unlock_shift wyżej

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

local function unlock_shift(shift, top)
  local total = 0
  local supply = DCT.settings("DCTSupplySettings")
  if supply then
    local set, n = shifted(supply, "Items", SUPPLY_FIELD, shift, top)
    if n > 0 then
      DCT.tweak({ target = SUPPLY, set = set })
      total = total + n
    end
  else
    DCT.warn("nie znalazłem ustawień zaopatrzenia; poziomy odblokowania materiałów bez zmian")
  end
  -- Tabela odblokowań obiektów budowy jest w katalogu progresji, który ładuje się z zapisem.
  local progression = DCT.object(PROGRESSION)
  if progression then
    local set, n = shifted(progression, "BuildableUnlocks", BUILD_FIELD, shift, top)
    if n > 0 then
      DCT.tweak({ target = "asset:" .. PROGRESSION, set = set })
      total = total + n
    end
  end
  return total
end

-- Rejestruje tweaki dla poziomu. Wywoływać tylko po wyczyszczeniu tweaków (patrz nagłówek).
function M.register(rule, level, top)
  local function at(base) return rule:setting_limit(base, level, top) end
  DCT.tweak({ target = BOTS, set = { HubDrones = at("drones") } })
  DCT.tweak({ target = SUPPLY, set = { MaxItemsPerOrder = at("orders"), MaxRestockTarget = at("stock") } })
  local moved = rule.settings.unlock_shift > 0 and unlock_shift(rule.settings.unlock_shift, top) or 0
  DCT.log("ustawienia gry (%s): drony w bazie %d, zamówienie do %d sztuk, zapas do %d; poziomy odblokowania "
    .. "przesunięte o %d (%d pozycji)", tostring(level), at("drones"), at("orders"), at("stock"),
    rule.settings.unlock_shift, moved)
end

return M
