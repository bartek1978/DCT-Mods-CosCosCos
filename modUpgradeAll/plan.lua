-- modUpgradeAll/plan.lua: czysta logika planu ulepszeń — bez widgetów, testowalna offline.
-- Źródło danych o zawartości szafy: Parts.rack(ref).parts (rejestr gry BaquBuildManager.Placed
-- po pozycji, promień Parts.RADIUS = 50 cm) — SlotPoints/Occupant/GetRack zawiodły na żywo, nie używać.

local Core = require("core")

local Plan = {}

-- Rodzina definicji: szafa rack albo macierz dyskowa.
local function family_of(def)
  if type(def) ~= "string" then return nil end
  if def:find("DA_Build_ServerRack", 1, true) == 1 then return "rack" end
  if def:find("DA_Build_StorageRack", 1, true) == 1 then return "array" end
  return nil
end

-- Tier z nazwy definicji: ServerRack -> 1, ServerRackT3 -> 3, StorageRackS2 -> 2.
local function tier_of_def(def)
  local t = def and def:match("T(%d)") or nil
  if t then return tonumber(t) end
  local s = def and def:match("S(%d)") or nil
  if s then return tonumber(s) end
  if family_of(def) then return 1 end
  return nil
end

-- Wiersze listy szaf z rejestru postawionych rzeczy. placed: Game.placed(); chains: Game.chains();
-- info(def): Game.info; tokens_of(ref): Parts.tokens albo nil. Kolejność rejestru, numerowane nazwy.
-- Numery STAŁE: przyklejone do aktora (adres) przy pierwszym ujrzeniu — usunięcie szafy nie
-- przesuwa numerów pozostałych, a zwolnionych numerów nie dostaje nowa szafa (per sesja;
-- Plan.reset przy zmianie mapy).
-- Numeracja zgodna z grą: kolejne numery w kolejności rejestru, osobno dla szaf i macierzy
-- (gra po usunięciu szaf przenumerowuje pozostałe — stare stałe numery z sesji wprowadzały rozjazd).
local counters = {}   -- liczniki numerów w jednym przebiegu rows()

function Plan.reset() counters = {} end   -- zachowana dla zgodności (numeracja i tak liczy się od zera)

function Plan.rows(placed, chains, info, tokens_of)
  local out, group_of = {}, {}
  counters = {}
  for _, chain in ipairs(chains or {}) do
    for _, step in ipairs(chain.steps or {}) do group_of[step] = chain.name end
  end
  for _, p in ipairs(placed or {}) do
    local family = family_of(p.def)
    if family then
      counters[family] = (counters[family] or 0) + 1
      local n = counters[family]
      local here = info and info(p.def) or nil
      out[#out + 1] = {
        id = p.id, ref = p.ref, def = p.def, dist = p.dist,
        name = (here and here.name or p.def) .. " #" .. n,
        tier = tier_of_def(p.def),
        group = group_of[p.def] or "",
        mode = family,
        tokens = tokens_of and tokens_of(p.ref) or nil,
        cost = here and tonumber(here.cost) or nil,
      }
    end
  end
  return out
end

-- Następny szczebel drabinki kategorii ponad część part: najniższy rank > part.rank; nil na szczycie.
function Plan.next_part(parts, category, part)
  local best = nil
  for _, p in ipairs(parts.shop(category) or {}) do
    if part.rank ~= nil and p.rank ~= nil and p.rank > part.rank
      and (best == nil or p.rank < best.rank) then best = p end
  end
  return best
end

-- Wymiany części dla zaznaczonych szaf: każdy zamontowany podzespół z wyższym szczeblem drabinki,
-- o ile ten szczebel mieści się w szczeblu szafy i część nie jest zablokowana poziomem firmy.
-- Cena wymiany = cena nowej minus PaidCost starej (100 % zwrotu), min 0 (Parts.price).
-- PUŁAPKA (2026-12-19): montaż części o wyższym szczeblu niż szafa WYWALA GRĘ (RXT 4069 w T1)
-- — wcześniejsza notatka „serwer pozwala” była błędna; blokada poziomu też kończy się awarią.
function Plan.exchanges(entries, parts)
  local out = {}
  for _, entry in ipairs(entries or {}) do
    local rack = parts.rack(entry.ref)
    local lvl = parts.company_level and parts.company_level() or nil
    for _, part in ipairs(rack.parts or {}) do
      local tgt = Plan.next_part(parts, part.category, part)
      if tgt and tgt.rank ~= nil
        and (entry.tier == nil or ((tgt.category == "drive" or tgt.category == "ctrl") and (tgt.tier or tgt.rank) or tgt.rank) <= entry.tier)
        and (tgt.unlock == nil or lvl == nil or lvl >= tgt.unlock) then
        out[#out + 1] = {
          entry = entry, part = part, target = tgt, category = part.category,
          cost = parts.price(tgt.cost, part.paid),
          gain = (tgt.size or 0) - (part.size or 0),
        }
      end
    end
  end
  return out
end

-- Ulepszenia szaf (następny stopień łańcucha) dla zaznaczonych szaf: { entry, next, tier, cost }.
-- level: poziom firmy; ulepszenia odblokowane wyżej NIE wchodzą do planu (pułapka poziomu 2026-12-19).
function Plan.rack_upgrades(entries, chains, info, level)
  local out = {}
  for _, entry in ipairs(entries or {}) do
    local next = Core.next_of(chains, entry.def)
    if next then
      local there = info and info(next) or nil
      if there and tonumber(there.cost)
        and not (there.unlock ~= nil and level ~= nil and level < there.unlock) then
        local here = info and info(entry.def) or nil
        local cost = tonumber(there.cost) - (here and tonumber(here.cost) or 0)
        local tier = tonumber(next:match("T(%d)")) or tonumber(next:match("S(%d)")) or 1
        out[#out + 1] = { entry = entry, next = next, tier = tier, cost = cost }
      end
    end
  end
  return out
end

-- Dokupienia do pustych slotów zaznaczonych szaf: na każde puste miejsce najtańsza dostępna
-- część kategorii (poziom firmy nieblokująca). To czego brakowało w planie zbiorczym: user
-- widzi w menu szafy dokupienie w pusty slot, a „Ulepsz wszystko” planowało tylko WYMIANY.
function Plan.purchases(entries, parts, level)
  local out = {}
  for _, entry in ipairs(entries or {}) do
    local slots = parts.slots and parts.slots(entry.ref) or nil
    for _, s in ipairs(slots or {}) do
      if s.part == nil then
        local best = nil
        for _, p in ipairs(parts.shop(s.category) or {}) do
          if (p.unlock == nil or level == nil or level >= p.unlock)
            and (best == nil or (p.rank or 0) < (best.rank or 0)) then best = p end
        end
        if best then
          out[#out + 1] = {
            entry = entry, part = best, target = nil, category = s.category,
            cost = parts.price(best.cost, nil), gain = best.size or 0, slot_label = s.label, point = s.point,
          }
        end
      end
    end
  end
  return out
end

-- Ranking "na ile stać": malejąco po zysku na dolara; remisy po cenie rosnąco.
function Plan.rank(list)
  local out = {}
  for _, e in ipairs(list or {}) do out[#out + 1] = e end
  table.sort(out, function(a, b)
    local ra = (a.cost or 0) > 0 and (a.gain or 0) / a.cost or math.huge
    local rb = (b.cost or 0) > 0 and (b.gain or 0) / b.cost or math.huge
    if ra ~= rb then return ra > rb end
    if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) < (b.cost or 0) end
    return tostring(a.entry and a.entry.id) < tostring(b.entry and b.entry.id)
  end)
  return out
end

-- N najlepszych w budżecie: dokłada po rankingu, póki starcza; pierwsza, która się nie mieści, kończy.
function Plan.afford(ranked, money)
  local n, total = 0, 0
  if type(money) ~= "number" then return 0, 0 end
  for _, e in ipairs(ranked or {}) do
    local cost = tonumber(e.cost) or 0
    if total + cost > money then break end
    n, total = n + 1, total + cost
  end
  return n, total
end

-- Suma kosztów listy.
function Plan.total(list)
  local t = 0
  for _, e in ipairs(list or {}) do t = t + (tonumber(e.cost) or 0) end
  return t
end

return Plan
