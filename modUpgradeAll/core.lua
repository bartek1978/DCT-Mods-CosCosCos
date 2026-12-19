-- UpgradeAll/core.lua: czysta logika zbiorczego ulepszania. Bez dostępu do gry.
-- Dostaje gotowe dane jako proste wartości i woła adapter, więc testy offline jadą na atrapie.
--
-- Przebieg: wybór rodzaju (strzałki) -> Enter -> pierwsza szafa -> gdy jej mierzony koszt zgadza się z szacunkiem,
-- reszta jedzie sama; gdy się nie zgadza, panel czeka na drugie Enter. Odmowa gry zatrzymuje na pierwszej sztuce.

local Core = {}

Core.GAP_MS = 350        -- przerwa między wywołaniami: gra nie przyjmuje akcji zaraz po sobie
Core.TIMEOUT_MS = 2500   -- ile czekać na efekt jednego ulepszenia
Core.REPORT_MS = 6000    -- jak długo wisi raport
Core.TOLERANCE = 0.2     -- o ile mierzony koszt pierwszej może odstawać od szacunku
Core.MIN_SLACK = 10      -- ...i zawsze co najmniej tyle: pieniądze ruszają się też same

-- Następny stopień w łańcuchu albo nil (najwyższy stopień albo definicja poza łańcuchami).
-- chains: { { name = "Racki", steps = { "DA_Build_ServerRack", "DA_Build_ServerRackT2", ... } }, ... }
function Core.next_of(chains, def)
  for _, chain in ipairs(chains or {}) do
    local steps = chain.steps or {}
    for i, step in ipairs(steps) do
      if step == def then return steps[i + 1] end
    end
  end
  return nil
end

-- Miejsce definicji w spłaszczonych łańcuchach: mniejsze = bliżej początku łańcucha.
local function rank(chains, def)
  local n = 0
  for _, chain in ipairs(chains or {}) do
    for _, step in ipairs(chain.steps or {}) do
      n = n + 1
      if step == def then return n end
    end
  end
  return math.huge
end

-- Rodzaje do ulepszenia: postawione rzeczy pogrupowane według definicji, jeśli mają następny stopień.
-- placed: { { ref = uchwyt, id = tożsamość, def = "DA_Build_ServerRackT2", dist = cm albo nil }, ... }
-- info(def): { name =, cost =, unlock = } albo nil
-- Zwraca { { def, next, name, next_name, unlock, cost, items = { { ref, id, dist, cost }, ... } }, ... }
-- w kolejności łańcuchów i stopni; w każdym rodzaju najbliżej gracza najpierw.
function Core.plan(placed, chains, info)
  local groups, order = {}, {}
  for _, p in ipairs(placed) do
    local next = Core.next_of(chains, p.def)
    if next then
      local g = groups[p.def]
      if not g then
        g = { def = p.def, next = next, items = {} }
        groups[p.def], order[#order + 1] = g, g
      end
      g.items[#g.items + 1] = { ref = p.ref, id = p.id, dist = p.dist }
    end
  end
  table.sort(order, function(a, b) return rank(chains, a.def) < rank(chains, b.def) end)
  local unit_cost = function(def, next)
    local here, there = info(def), info(next)
    if not (here and there) then return nil end
    local a, b = tonumber(here.cost), tonumber(there.cost)
    -- tak liczy gra: „nowa szafa minus to, co kosztowała ta"
    if a and b then return b - a end
    return nil
  end
  for _, g in ipairs(order) do
    local here, there = info(g.def), info(g.next)
    g.name = here and here.name or g.def
    g.next_name = there and there.name or g.next
    g.unlock = there and there.unlock or nil
    g.cost = unit_cost(g.def, g.next)
    for _, item in ipairs(g.items) do item.cost = g.cost end
    table.sort(g.items, function(a, b)
      if a.dist == b.dist then return (a.id or 0) < (b.id or 0) end
      if not a.dist then return false end       -- bez odległości na koniec
      if not b.dist then return true end
      return a.dist < b.dist
    end)
  end
  return order
end

-- Rodzaje, które firma może już ulepszyć. Drugi wynik: ile rodzajów czeka na wyższy poziom firmy.
function Core.visible(plan, level)
  local out, locked = {}, 0
  for _, g in ipairs(plan or {}) do
    local shut = type(level) == "number" and type(g.unlock) == "number" and g.unlock > level
    if shut then locked = locked + 1 else out[#out + 1] = g end
  end
  return out, locked
end

-- Czy mierzony koszt pierwszej sztuki wymaga decyzji gracza przed resztą.
function Core.differs(predicted, measured)
  if type(measured) ~= "number" then return false end
  if type(predicted) ~= "number" then return true end      -- nie było szacunku: pokaż prawdziwą cenę
  local slack = math.max(Core.MIN_SLACK, math.abs(predicted) * Core.TOLERANCE)
  return math.abs(measured - predicted) > slack
end

local Flow = {}
Flow.__index = Flow

-- a: adapter { classes(a) -> lista, ile rodzajów zamkniętych poziomem | nil, powód; aimed(a) -> id | nil; money(a) -> liczba | nil;
--               begin(a, ref, next) -> token | nil, powód; check(a, token) -> nil | { ok = true, cost } | { ok = false, reason } }
-- Adapter dostaje sam siebie jako pierwszy argument, więc jego funkcje mogą być pisane z kropką albo z dwukropkiem.
-- t: teksty w języku moda; key: napis klawisza moda; say(text, kind): toast; log(fmt, ...): log
function Core.new(a, t, key, say, log)
  return setmetatable({ a = a, t = t, key = key or "", say = say or function() end, log = log, state = "closed" }, Flow)
end

function Flow:is_closed() return self.state == "closed" end

function Flow:close()
  self.state, self.token, self.queue, self.classes = "closed", nil, nil, nil
  self.stopping, self.item, self.measured, self.unit, self.predicted = nil, nil, nil, nil, nil
  self.mixed = nil
end

function Flow:note(fmt, ...) if self.log then self.log(fmt, ...) end end

-- Klawisz moda: otwiera wybór, a przy otwartym panelu zamyka go albo przerywa.
function Flow:toggle(now)
  if self.state ~= "closed" then self:cancel(now); return end
  local a = self.a
  local classes, extra = a.classes(a)
  if not classes then self.say(self.t.reason[extra or "error"], "warning"); return end
  if #classes == 0 then
    self.say(type(extra) == "number" and extra > 0 and self.t.locked or self.t.empty, "info")
    return
  end
  self.classes, self.state, self.index = classes, "choose", 1
  self.total, self.done_n, self.spent = 0, 0, 0
  self.first, self.measured, self.unit, self.stopping, self.predicted = true, nil, nil, nil, nil
  -- rodzaj pod celownikiem; bez niego ten z największą liczbą sztuk
  local aimed, best, best_n = self.a.aimed(self.a), nil, 0
  for i, g in ipairs(classes) do
    for _, item in ipairs(g.items) do
      if aimed ~= nil and item.id == aimed and #g.items > best_n then best, best_n = i, #g.items end
    end
  end
  if best then self.index = best
  else
    for i, g in ipairs(classes) do if #g.items > #classes[self.index].items then self.index = i end end
  end
  self:note("panel: %d rodzaje, wybrany %d", #classes, self.index)
end

function Flow:move(dir)
  if self.state ~= "choose" then return end
  local n = #self.classes
  self.index = ((self.index - 1 + dir) % n) + 1
end

function Flow:confirm(now)
  if self.state == "choose" then
    local g = self.classes[self.index]
    self.queue = {}
    for _, item in ipairs(g.items) do self.queue[#self.queue + 1] = item end
    self.total, self.next = #self.queue, g.next
    self.done_n, self.spent = 0, 0
    self.state, self.token, self.ready_at = "run", nil, now
    self:note("start: %s -> %s, %d szt.", g.def, g.next, self.total)
    self:step(now)
  elseif self.state == "review" then
    self.state, self.ready_at = "run", now
    self:step(now)
  elseif self.state == "done" then
    self:close()
  end
end

-- Klawisz moda albo kursor gry: przerwij. Trwająca szafa dokończy się, potem raport.
function Flow:cancel(now)
  if self.state == "choose" then self:close()
  elseif self.state == "run" then
    if self.token then self.stopping = true else self:finish("cancel", now, 0) end
  elseif self.state == "review" then self:finish("cancel", now, 0)
  elseif self.state == "done" then self:close()
  end
end

-- Błąd w adapterze albo w panelu: zamknij bez raportu, log już poszedł.
function Flow:abort()
  self:close()
end

-- Przebieg zbiorczy (mieszany): kolejka elementów { action, cost, next?, ref? }.
-- action: closure zdalnej akcji (montaż części z parts.lua); element bez action to ulepszenie szafy
-- i idzie zwykłą ścieżką adaptera. mixed: bez rewizji kosztu pierwszej sztuki (koszty wymian i ulepszeń
-- są z założenia różne) i nomoney liczone per element (item.cost), nie jednostką przebiegu.
function Flow:start_bulk(queue, now)
  self.queue = {}
  for _, item in ipairs(queue or {}) do self.queue[#self.queue + 1] = item end
  self.total, self.done_n, self.spent = #self.queue, 0, 0
  self.first, self.mixed = false, true
  self.unit, self.measured, self.predicted, self.stopping = nil, nil, nil, nil
  self.state, self.token, self.item, self.ready_at = "run", nil, nil, now or 0
  self:step(now or 0)
end

function Flow:step(now)
  local item = table.remove(self.queue, 1)
  if not item then self:finish(nil, now, 0); return end
  -- jej przewidywany koszt przekracza pieniądze: nie pytaj gry, ta odmówiłaby;
  -- w przebiegu mieszanym każdy element ma własną cenę
  local unit = self.mixed and item.cost or (self.unit or item.cost)
  local money = self.a.money(self.a)
  if type(unit) == "number" and type(money) == "number" and unit > money then
    self:finish("nomoney", now, 1)
    return
  end
  local token, why
  if self.mixed and type(item.action) == "function" then
    token, why = item.action(item)
  else
    token, why = self.a.begin(self.a, item.ref, item.next or self.next, item)
  end
  if not token then
    self:note("wywołanie nieudane: %s", tostring(why))
    self:finish(why or "error", now, 1)
    return
  end
  self.token, self.item, self.deadline = token, item, now + Core.TIMEOUT_MS
end

function Flow:tick(now)
  if self.state == "closed" then return end
  if self.state == "done" then
    if now >= self.hide_at then self:close() end
    return
  end
  if self.token then
    local r = self.a.check(self.a, self.token)
    if r == nil then
      if now < self.deadline then return end
      r = { ok = false, reason = "timeout" }
    end
    self.token = nil
    if not r.ok then
      self:note("odmowa po %d z %d: %s", self.done_n, self.total, tostring(r.reason))
      self:finish(r.reason or "refused", now, 1)
      return
    end
    local item = self.item
    self.done_n, self.item = self.done_n + 1, nil
    self.spent = self.spent + (tonumber(r.cost) or 0)
    self.predicted = item.cost
    self:note("ulepszona (%d/%d): mierzony koszt %s, szacunek %s", self.done_n, self.total,
      tostring(r.cost), tostring(item.cost))
    if self.stopping then self:finish("cancel", now, 0); return end
    if self.first then
      self.first = false
      if Core.differs(item.cost, tonumber(r.cost)) then
        self.measured, self.unit = tonumber(r.cost), tonumber(r.cost)
        self.state = "review"
        return
      end
    end
    self.ready_at = now + Core.GAP_MS
  end
  if self.state == "run" and now >= (self.ready_at or 0) then self:step(now) end
end

-- extra: ile sztuk poza kolejką też nie zostało ulepszone (ta, na której się skończyło).
function Flow:finish(why, now, extra)
  local left = #self.queue + (extra or 0)
  self.queue = {}
  local t = self.t
  local spent = t.money(self.spent)
  local text, kind
  if why == nil then
    text, kind = t.done_all(self.done_n, self.total, spent), "success"
  elseif why == "nomoney" then
    text, kind = t.done_stop(self.done_n, self.total, t.reason.nomoney, spent, left), "warning"
  elseif why == "cancel" then
    text, kind = t.done_stop(self.done_n, self.total, t.reason.cancel, spent, left), "info"
  else
    text, kind = t.done_stop(self.done_n, self.total, t.reason[why] or why, spent, left), "warning"
  end
  self.report_text, self.state, self.hide_at = text, "done", now + Core.REPORT_MS
  self:note("koniec: %s", text)
  self.say(text, kind)
end

-- Co pokazać w panelu: { key, text, sub } albo nil, gdy zamknięty.
function Flow:view()
  local t, key = self.t, self.key
  if self.state == "choose" then
    local g = self.classes[self.index]
    return {
      key = key,
      text = t.choose(g.name, g.next_name, #g.items, g.cost),
      sub = t.choose_sub(self.a.money(self.a), #self.classes, key),
    }
  elseif self.state == "run" then
    return { key = key, text = t.running(self.done_n, self.total, t.money(self.spent)), sub = t.stop_help(key) }
  elseif self.state == "review" then
    return {
      key = key,
      text = t.review(self.measured, self.predicted, self.total - self.done_n),
      sub = t.review_sub(self.a.money(self.a), key),
    }
  elseif self.state == "done" then
    return { key = key, text = self.report_text, sub = t.close_help(key) }
  end
  return nil
end

return Core
