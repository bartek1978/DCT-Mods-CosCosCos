-- DistributorGroups/connect.lua: łączy szafy z rozdzielaczami danej grupy, wedle potrzeb szafy.
-- Czysta logika: gry dotyka wyłącznie przez adapter, więc można ją testować offline.
local Connect = {}

Connect.REASONS = { no_distributor = "no_distributor", no_free_outlet = "no_free_outlet", loop = "loop",
  refused = "refused", no_port = "no_port", busy = "busy", error = "error", not_connected = "not_connected",
  timeout = "timeout" }

-- Adapter (funkcje podaje main.lua):
--   distributors()       -> lista rozdzielaczy
--   group_of(d)          -> grupa rozdzielacza (liczba) albo nil
--   needs(r)             -> rodzaje mediów szafy w kolejności łączenia
--   source(r, kind)      -> źródło szafy dla medium albo nil
--   outlet_kind(d)       -> rodzaj medium wyjść rozdzielacza albo nil
--   free_outlets(d)      -> liczba wolnych gniazd
--   takes_after(d, r)    -> true, gdy rozdzielacz jest zasilany z szafy r (pętla)
--   distance(r, d)       -> odległość
--   begin(r, d, kind)    -> true (połączono od razu) | false, powód | op (połączenie w toku)
--   step(op)             -> true | "wait" | false, powód      (tylko dla op)
--   cancel(op)           -- porzuca połączenie w toku (np. upuszcza kabel)

-- Zadania: po jednym na medium każdej szafy. Szafa, która ma już kabel medium, dostaje wpis „miała”.
function Connect.jobs(a, racks, only)
  local jobs, had = {}, {}
  for _, rack in ipairs(racks or {}) do
    for _, kind in ipairs(a.needs(rack) or {}) do
      if only == nil or only == kind then
        if a.source(rack, kind) ~= nil then had[#had + 1] = { rack = rack, kind = kind }
        else jobs[#jobs + 1] = { rack = rack, kind = kind } end
      end
    end
  end
  return jobs, had
end

-- Kandydaci dla jednej szafy i medium: rozdzielacze grupy o tym rodzaju, z wolnym gniazdem, bez pętli;
-- od najbliższego, przy równej odległości w kolejności listy.
function Connect.candidates(a, rack, kind, dists, group)
  local out, info = {}, {}
  for i, d in ipairs(dists) do
    if a.group_of(d) == group and a.outlet_kind(d) == kind then
      info.in_group = true
      if a.free_outlets(d) > 0 then
        if a.takes_after(d, rack) then info.loop = true
        else
          info.free = true
          out[#out + 1] = { dist = d, distance = a.distance(rack, d), i = i }
        end
      else
        info.full = true
      end
    end
  end
  table.sort(out, function(x, y)
    if x.distance ~= y.distance then return x.distance < y.distance end
    return x.i < y.i
  end)
  return out, info
end

-- Powód, dla którego szafa nie dostała medium, gdy żaden kandydat nie wziął.
function Connect.why(info, last)
  if not info.in_group then return Connect.REASONS.no_distributor end
  if info.loop and not info.full and not info.free then return Connect.REASONS.loop end
  if not info.free then return Connect.REASONS.no_free_outlet end
  return last or Connect.REASONS.refused
end

-- Zadanie łączenia wykonywane krokami: jedno medium jednej szafy, kandydaci próbowani po kolei.
function Connect.begin(a, job, group, dists)
  local list, info = Connect.candidates(a, job.rack, job.kind, dists or a.distributors() or {}, group)
  return { job = job, list = list, info = info, i = 0, op = nil, dist = nil, last = nil, steps = 0 }
end

-- Jeden krok. Zwraca wpis raportu, gdy zadanie się skończyło, albo nil, gdy połączenie jest w toku.
-- Wpis: { rack, kind, dist } po udanym połączeniu albo { rack, kind, reason } po odmowie.
function Connect.step(a, task)
  task.steps = task.steps + 1
  if task.steps > Connect.MAX_STEPS then
    if task.op ~= nil then pcall(a.cancel, task.op) end
    task.op = nil
    return { rack = task.job.rack, kind = task.job.kind, reason = Connect.REASONS.timeout }
  end
  while true do
    if task.op ~= nil then
      local r, reason = a.step(task.op)
      if r == "wait" then return nil end
      local done = r == true
      task.op = nil
      if done then return { rack = task.job.rack, kind = task.job.kind, dist = task.dist } end
      task.last = reason
    end
    task.i = task.i + 1
    local c = task.list[task.i]
    if not c then
      return { rack = task.job.rack, kind = task.job.kind, reason = Connect.why(task.info, task.last) }
    end
    local r, reason = a.begin(task.job.rack, c.dist, task.job.kind)
    if r == true then return { rack = task.job.rack, kind = task.job.kind, dist = c.dist } end
    if r == false then task.last = reason
    else task.op, task.dist = r, c.dist end
  end
end

Connect.MAX_STEPS = 60          -- limit kroków na jedno medium (ok. 12 s w grze), żeby kolejka nigdy nie utknęła

-- Całość naraz: do testów i małych zakresów. Adapter synchroniczny kończy każde zadanie w jednym kroku.
function Connect.run(a, opts)
  local report = Connect.new_report(opts.group)
  local jobs, had = Connect.jobs(a, opts.racks, opts.only)
  local dists = a.distributors() or {}
  for _, entry in ipairs(had) do Connect.add(report, { rack = entry.rack, kind = entry.kind, had = true }) end
  for _, job in ipairs(jobs) do
    local task = Connect.begin(a, job, opts.group, dists)
    local entry = nil
    repeat entry = Connect.step(a, task) until entry ~= nil
    Connect.add(report, entry)
  end
  return report
end

-- Raport -------------------------------------------------------------------------------

function Connect.new_report(group)
  return { group = group, entries = {}, counts = {} }
end

-- entry: { rack, kind, dist } nowe, { rack, kind, had = true } już miała, { rack, kind, reason } nie udało się.
function Connect.add(report, entry)
  report.entries[#report.entries + 1] = entry
  local counts = report.counts[entry.kind]
  if not counts then
    counts = { done = 0, had = 0, failed = 0, reasons = {} }
    report.counts[entry.kind] = counts
  end
  if entry.had then counts.had = counts.had + 1
  elseif entry.reason then
    counts.failed = counts.failed + 1
    counts.reasons[entry.reason] = (counts.reasons[entry.reason] or 0) + 1
  else counts.done = counts.done + 1 end
  return report
end

-- Rodzaje raportu w kolejności ich pierwszego wystąpienia.
function Connect.kinds(report)
  local out, seen = {}, {}
  for _, entry in ipairs(report.entries) do
    if not seen[entry.kind] then
      seen[entry.kind] = true
      out[#out + 1] = entry.kind
    end
  end
  return out
end

-- Czy wszystko poszło: żadnego nieudanego medium.
function Connect.all_done(report)
  for _, counts in pairs(report.counts) do
    if counts.failed > 0 then return false end
  end
  return true
end

return Connect
