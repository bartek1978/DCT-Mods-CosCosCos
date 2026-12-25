-- DistributorGroups/panel.lua: linia pod promptem gry i wybór grupy klawiaturą.
-- Przy celowaniu w rozdzielacz albo szafę linia pod promptem gry podpowiada klawisz moda. Po jego naciśnięciu
-- w tej samej linii wybiera się grupę strzałkami i potwierdza Enterem. Mysz zostaje przy grze: tryb wejścia się
-- nie zmienia i Esc nie jest używane, bo gra dostaje je równocześnie i otwiera własne menu pauzy.
-- Kabla jest jeden na tick: gra odmawia interakcji wykonanych w tej samej klatce.
local Panel = {}

local STATE = { Ok = 1, Warn = 2, Info = 6 }     -- DCT.UIState gry
local COLLAPSED, NO_MOUSE = 1, 3

local deps                                      -- { connect, game, groups, aim, texts, adapter, cfg }
local count = 0                                 -- nazwy widgetów muszą być unikalne, też po innych modach
local widget, key_box, key_text, main_text, sub_text, shown
local chooser = nil                             -- otwarty wybór: { actor, is_dist, group }
local pending = nil                             -- trwające łączenie: { a, group, jobs, next, dists, report }

local function try(fn, ...)
  local ok, r = pcall(fn, ...)
  if ok then return r end
  return nil
end

local function valid(o) return deps.game.valid(o) end

-- Klawisz wybierania grupy, o ile UE4SS go udostępnia; inaczej nil — hint go nie reklamuje.
local function menu_key()
  return deps.key_ok ~= false and deps.cfg.menu_key or nil
end

local function toast(text, state)
  local pc = DCT.player()
  if not pc or type(text) ~= "string" then return end
  pcall(function() pc:ClientShowToast(state or STATE.Info, NAME_None, FText(text), 0, 0.0) end)
end

-- Linia pod promptem gry ---------------------------------------------------------------

local function new(class, outer, tag)
  count = count + 1
  local o = StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer, FName("DistributorGroups_" .. tag .. count))
  if o == nil or not valid(o) then error("could not create " .. class, 0) end
  return o
end

local function add(row, child, left)
  local slot = row:AddChildToHorizontalBox(child)
  slot:SetPadding({ Left = left, Top = 0, Right = 0, Bottom = 0 })
  slot:SetVerticalAlignment(2)                   -- wyśrodkowane w pionie
end

local function build(pc)
  local style = DCT.ui.style()
  local hud = style.panels and style.panels[8]   -- panel HUD ze stylu gry
    or { fill = { R = 0.0015, G = 0.005, B = 0.016, A = 0.96 }, outline = { R = 0.012, G = 0.035, B = 0.09, A = 1 } }
  local w = new("UserWidget", pc, "prompt")
  local tree = new("WidgetTree", w, "tree")
  w.WidgetTree = tree
  local canvas = new("CanvasPanel", tree, "canvas")
  tree.RootWidget = canvas
  local panel = DCT.ui.box(tree, hud.fill, hud.outline, 8, 1, { Left = 10, Top = 8, Right = 10, Bottom = 8 })
  local slot = canvas:AddChildToCanvas(panel)
  slot:SetAnchors({ Minimum = { X = 0.5, Y = 0.9 }, Maximum = { X = 0.5, Y = 0.9 } })
  slot:SetAlignment({ X = 0.5, Y = 0.5 })
  slot:SetAutoSize(true)
  local row = new("HorizontalBox", tree, "row")
  panel:SetContent(row)
  key_box = DCT.ui.box(tree, { R = 0, G = 0, B = 0, A = 0 }, style.TextSubtle, 5, 1.5, { Left = 8, Top = 2, Right = 8, Bottom = 2 })
  key_text = DCT.ui.text(tree, "", math.floor((style.SmallSize or 15) * 0.85 + 0.5), style.Text)
  key_box:SetContent(key_text)
  main_text = DCT.ui.text(tree, "", style.BodySize or 17, style.Text)
  sub_text = DCT.ui.text(tree, "", math.floor((style.SmallSize or 15) * 0.9 + 0.5), style.TextSubtle)
  add(row, key_box, 0)
  add(row, main_text, 12)
  add(row, sub_text, 10)
  w:AddToViewport(900)
  widget = w
end

local function hide()
  shown = nil
  if valid(widget) then pcall(function() widget:SetVisibility(COLLAPSED) end) end
end

-- msg: { key, text, sub }; key i sub są opcjonalne.
local function show(msg)
  local id = table.concat({ msg.key or "", msg.text, msg.sub or "" }, "\n")
  if id == shown then return end
  if not valid(widget) or not valid(main_text) then
    local pc = DCT.player()
    if not pc then return end
    local ok, e = pcall(build, pc)
    if not ok then
      DCT.warn("linia pod promptem: %s", tostring(e))
      return
    end
  end
  key_text:SetText(FText(msg.key or ""))
  main_text:SetText(FText(msg.text))
  sub_text:SetText(FText(msg.sub or ""))
  key_box:SetVisibility(msg.key and NO_MOUSE or COLLAPSED)
  sub_text:SetVisibility(msg.sub and NO_MOUSE or COLLAPSED)
  widget:SetVisibility(NO_MOUSE)
  shown = id
end

-- Łączenie ---------------------------------------------------------------------------

local function racks_in_group(group)
  local out = {}
  for _, rack in ipairs(deps.game.racks()) do
    if deps.game.rack_group(rack) == group then out[#out + 1] = rack end
  end
  return out
end

local function finish(report)
  local C, T = deps.connect, deps.texts.get()
  local line = deps.texts.report(T, report, C)
  DCT.log("%s", line)
  for _, e in ipairs(report.entries) do
    local rack = valid(e.rack) and deps.game.rack_name(e.rack) or "?"
    local kind = T.kind[e.kind] or tostring(e.kind)
    if e.reason then
      DCT.log("  %s, %s: NIE (%s)", rack, kind, T.reason[e.reason] or e.reason)
    elseif not e.had then
      DCT.log("  %s, %s: %s", rack, kind, valid(e.dist) and deps.game.distributor_name(e.dist) or "?")
    end
  end
  toast(line, C.all_done(report) and STATE.Ok or STATE.Warn)
end

-- only: numer medium, gdy łączony jest tylko jeden rodzaj (gracz celował w gniazdo szafy).
-- dists i adapter: wąski zakres, gdy kabel ma wyjść z jednego konkretnego gniazda.
local function start(racks, group, only, dists, adapter)
  local C, T, a = deps.connect, deps.texts.get(), adapter or deps.adapter()
  local jobs, had = C.jobs(a, racks, only)
  if #jobs == 0 then
    toast(#had > 0 and T.nothing_to_do or T.no_racks, STATE.Info)
    return
  end
  pending = { a = a, group = group, jobs = jobs, next = 1, dists = dists or a.distributors(), report = C.new_report(group), task = nil,
    ready_at = os.clock() + deps.game.JOB_GAP }          -- chwilę po naciśnięciu: gra może jeszcze „trzymać” poprzednią interakcję
  for _, entry in ipairs(had) do C.add(pending.report, { rack = entry.rack, kind = entry.kind, had = true }) end
  DCT.log("łączenie: %d kabli do grupy %s", #jobs, deps.texts.letter(group) or "?")
end

local function advance(entry)
  local C = deps.connect
  -- A failed job is reported once, never appended to the queue again.
  C.add(pending.report, entry)
  pending.task, pending.next = nil, pending.next + 1
  pending.ready_at = os.clock() + deps.game.JOB_GAP     -- gra nie przyjmuje interakcji zaraz po sobie
  if pending.next > #pending.jobs then
    local report = pending.report
    pending = nil
    finish(report)
  end
end

-- Jeden krok: zaczyna medium albo czeka, aż gra dokończy wpięcie. Kabel w rękach gra wpina czasem kilka klatek.
local function step()
  if os.clock() < pending.ready_at then return end
  local C, a = deps.connect, pending.a
  local job = pending.jobs[pending.next]
  if not pending.task then
    if not valid(job.rack) then
      advance({ rack = job.rack, kind = job.kind, reason = "error" })
      return
    end
    local ok, task = pcall(C.begin, a, job, pending.group, pending.dists)
    if not ok then
      DCT.warn("łączenie %s: %s", deps.game.KIND_NAME[job.kind] or "?", tostring(task))
      advance({ rack = job.rack, kind = job.kind, reason = "error" })
      return
    end
    pending.task = task
  end
  local ok, entry = pcall(C.step, a, pending.task)
  if not ok then
    DCT.warn("łączenie %s: %s", deps.game.KIND_NAME[job.kind] or "?", tostring(entry))
    if pending.task.op ~= nil then pcall(a.cancel, pending.task.op) end
    entry = { rack = job.rack, kind = job.kind, reason = "error" }
  end
  if entry ~= nil then advance(entry) end
end

-- Wybór grupy -------------------------------------------------------------------------

local function close_chooser()
  chooser = nil
  hide()
end

local function draw_chooser()
  local T = deps.texts.get()
  local letter = deps.texts.letter(chooser.group) or T.none
  local help = chooser.is_dist and (chooser.outlet ~= nil and T.choose_help_socket or T.choose_help_distributor) or T.choose_help_rack
  local text
  if chooser.is_dist and chooser.outlet ~= nil then
    text = string.format(T.choose_socket, chooser.outlet + 1, letter)        -- gniazda numerowane od 1
  elseif chooser.is_dist then text = string.format(T.choose_distributor, letter)
  elseif chooser.only ~= nil then text = string.format(T.choose_rack_kind, T.kind[chooser.only] or "?", letter)
  else text = string.format(T.choose_rack, letter) end
  local key = menu_key()
  show({ key = key, text = text, sub = key and string.format(help, tostring(key)) or nil })
end

local function open_chooser()
  local T = deps.texts.get()
  if pending or not DCT.game_state() or not deps.aim.mouse_free() then return end
  if not DCT.has_authority() then toast(T.host_only, STATE.Warn); return end
  local target = deps.aim.target()
  if not target or not valid(target.actor) then toast(T.no_target, STATE.Warn); return end
  chooser = { actor = target.actor, is_dist = target.kind == "distributor" }
  chooser.group = chooser.is_dist and deps.groups.of(target.actor) or deps.game.rack_group(target.actor)
  if chooser.is_dist then
    -- Gracz patrzy na konkretne gniazdo wyjściowe: kabel wyjdzie z niego do najbliższej szafy grupy.
    chooser.outlet = deps.game.aimed_outlet(target.actor)
  else
    -- Gracz patrzy na konkretne gniazdo szafy: łączone jest tylko to medium.
    chooser.only = deps.game.aimed_kind(target.actor)
  end
  shown = nil
  draw_chooser()
end

-- Jedno gniazdo rozdzielacza: jeden kabel do najbliższej szafy grupy bez tego medium.
local function connect_from_socket(c)
  local T, G = deps.texts.get(), deps.game
  local kind = G.outlet_kind(c.actor)
  local nearest, nearest_d = nil, math.huge
  for _, rack in ipairs(racks_in_group(c.group)) do
    if G.source(rack, kind) == nil then
      local d = G.distance(rack, c.actor)
      if d < nearest_d then nearest, nearest_d = rack, d end
    end
  end
  if not nearest then
    toast(string.format(T.no_rack_needs, deps.texts.letter(c.group) or "?", T.kind[kind] or "?"), STATE.Info)
    return
  end
  local a = {}
  for k, v in pairs(deps.adapter()) do a[k] = v end
  a.begin = function(rack, d, k) return G.begin(rack, d, k, c.outlet) end
  start({ nearest }, c.group, kind, { c.actor }, a)
end

local function still_aimed(c)
  if not valid(c.actor) or not deps.aim.mouse_free() then return false end
  local target = deps.aim.target()
  return target and deps.game.same(target.actor, c.actor)
end

local function change(dir)
  if not chooser or pending then return end
  if not still_aimed(chooser) then close_chooser(); return end
  local size = deps.groups.COUNT + 1
  chooser.group = ((chooser.group + dir) % size + size) % size
  if chooser.is_dist and valid(chooser.actor) then
    local ok, saved = pcall(deps.groups.set, chooser.actor, chooser.group)
    if not ok or not saved then
      DCT.warn("zapis grupy: %s", tostring(saved))
      chooser.group = deps.groups.of(chooser.actor)
    end
  end
  shown = nil
  draw_chooser()
end

local function confirm(all)
  if not chooser or pending then return end
  local c, T = chooser, deps.texts.get()
  if all and c.is_dist then return end
  if not still_aimed(c) then close_chooser(); return end
  if c.group == 0 then toast(T.no_group, STATE.Warn); return end
  local racks = c.is_dist and racks_in_group(c.group) or { c.actor }
  close_chooser()
  if c.is_dist and c.outlet ~= nil then connect_from_socket(c); return end
  local only = c.only
  if all then only = nil end
  start(racks, c.group, only)
end

-- Interfejs ---------------------------------------------------------------------------

function Panel.init(d) deps = d end

-- Nowa mapa niszczy widgety: zapomnij je, nie dotykaj starych.
function Panel.reset()
  widget, key_box, key_text, main_text, sub_text, shown, pending, chooser = nil, nil, nil, nil, nil, nil, nil, nil
end

function Panel.busy() return pending ~= nil end

function Panel.toggle()
  if pending then
    local current = pending
    pending = nil
    if current.task and current.task.op then
      pcall(current.a.cancel, current.task.op)
    end
    chooser = nil
    hide()
    DCT.log("Connection cancelled by 1")
    return
  end
  if chooser then close_chooser(); return end
  local ok, e = pcall(open_chooser)
  if not ok then
    DCT.warn("wybór grupy: %s", tostring(e))
    chooser = nil
  end
end

function Panel.change(dir)
  local ok, e = pcall(change, dir)
  if not ok then
    DCT.warn("wybór grupy: %s", tostring(e))
    close_chooser()
  end
end

function Panel.confirm(all)
  local ok, e = pcall(confirm, all)
  if not ok then
    DCT.warn("potwierdzenie: %s", tostring(e))
    close_chooser()
  end
end

function Panel.tick()
  if pending then
    local ok, e = pcall(step)
    if not ok then
      DCT.warn("łączenie: %s", tostring(e))
      pending = nil
    end
    hide()
    return
  end
  if not DCT.game_state() or not deps.aim.mouse_free() then
    if chooser then chooser = nil end              -- gra pokazuje kursor albo mapa się zmieniła: wybór przepada
    hide()
    return
  end
  if chooser then
    if not still_aimed(chooser) then close_chooser(); return end
    draw_chooser()
    return
  end
  if not deps.cfg.show_hint then hide(); return end
  local target = deps.aim.target()
  if not target or not valid(target.actor) then hide(); return end
  local T = deps.texts.get()
  if target.kind == "distributor" then
    local letter = deps.texts.letter(deps.groups.of(target.actor)) or T.none
    local outlet = deps.game.aimed_outlet(target.actor)
    local text = outlet ~= nil and string.format(T.hint_distributor_socket, outlet + 1, letter) or string.format(T.hint_distributor, letter)
    show({ key = menu_key(), text = text, sub = T.hint_distributor_sub })
  else
    local only = deps.game.aimed_kind(target.actor)
    local letter = deps.texts.letter(deps.game.rack_group(target.actor))
    local sub = letter and string.format(T.hint_rack_sub, letter) or T.hint_rack_none
    local text = only ~= nil and string.format(T.hint_rack_kind, T.kind[only] or "?") or T.hint_rack
    show({ key = menu_key(), text = text, sub = sub })
  end
end

return Panel
