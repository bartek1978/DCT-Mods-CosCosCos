-- modUpgradeAll/console.lua: zakładka moda w konsoli Agent Ops (ekran TV; jedna konsola HUD
-- obsługuje wszystkie telewizory). Silnik przeniesiony z UpgradeAll 0.3.0 (sprawdzony na żywo):
-- wejście przez Hud.AgentConsoleWidget, zakładka jako dziecko VerticalBoxu raila (DCTStyledButton,
-- fallback Border), strona obok Console.Pages, stand-iny nagłówka (gra przepisuje tytuł co klatkę),
-- polling Ensure z odbudową i sprzątaniem sierot po prefiksie UpgradeConsole_, klik globalnym
-- klawiszem lewego przycisku myszy + IsHovered w ticku. Strony: lista szaf (view_list), menu szafy
-- (view_rack), panel zbiorczy (view_bulk). Ulepszenia szaf: runner poniżej (Game:begin/check),
-- części: montaż prowadzony (Parts.mount + Parts.check w ticku). Nowa mapa niszczy widgety:
-- przy map_loaded/game_ready porzucamy referencje, nie dotykamy starych.

local Game = require("game")
local Parts = require("parts")
local Plan = require("plan")
local View = require("view_list")
local VR = require("view_rack")
local VB = require("view_bulk")

local K = {}

local Prefix = "UpgradeConsole_"
local RefreshSeconds = 2
local EnsureSeconds = 0.25
local S = {}
local Counter = 0
local HudRef = nil
local Texts = nil

local function valid(o)
  local ok, r = pcall(function() return o ~= nil and DCT.valid(o) == true end)
  return ok and r == true
end

local function Try(fn) local ok, r = pcall(fn) if ok then return r end return nil end
local function Hovered(w) return valid(w) and Try(function() return w:IsHovered() end) == true end
local function Now() return os.clock() end
local function Log(fmt, ...) DCT.log(fmt, ...) end

-- Powód odmowy (klucz z parts/game.lua) jako tekst interfejsu. TYLKO napisy: tablice tekstów
-- mieszają napisy z funkcjami (guide_timeout itd.), sklejenie funkcji z napisem wywala tick.
local function Why(reason)
  local r = tostring(reason)
  local n = r:match("^level_locked:(%d+)$")   -- blokada poziomu: pełny napis z numerem
  if n then return Texts.rack.needs_level(tonumber(n)) end
  n = r:match("^storage_tier:(%d+)$")
  if n then return Texts.rack.storage_tier(tonumber(n)) end
  n = r:match("^rack_tier:(%d+)$")
  if n then return Texts.rack.rack_tier(tonumber(n)) end
  local v = Texts and Texts.rack and Texts.rack[r]
  if type(v) ~= "string" then v = Texts and Texts.reason and Texts.reason[r] end
  return type(v) == "string" and v or r
end

-- Napis trwającego zapytania do gry: krecik + faza + część + slot + liczba sekund od wysłania.
local function PendingText(p)
  local spin = Texts.rack.spin or {}
  local frame = spin[(math.floor(p.elapsed) % math.max(#spin, 1)) + 1] or ""
  return frame .. " " .. Texts.rack.waiting(p.phase, p.name, p.slot, math.floor(p.elapsed))
end

local Trace = true   -- tymczasowo: przy kraszu natywnym log pokazuje ostatni etap
local stage_n = {}
local function Stage(name, detail)
  if not Trace then return end
  local n = (stage_n[name] or 0) + 1
  stage_n[name] = n
  if n <= 2 or detail ~= nil then
    Log("ślad %s #%d%s", name, n, detail ~= nil and (": " .. tostring(detail)) or "")
  end
end

-- Deklaracje PRZED funkcjami, które je czytają (pułapka: local po funkcji = czyta globalną nil).
local Refresh, SetMode, locked, Deactivate

local function Reset()
  stage_n = {}
  if S.Guide then S.Guide = nil; Parts.abort() end
  S = { Console = nil, Item = nil, Page = nil, Active = false, Saved = nil,
        Refresh = -1000, BuildFailedAt = -1000, Shown = false, HeaderSwap = nil,
        Mode = "list", Entry = nil, Entries = nil, Status = nil,
        RackUpg = nil, Guide = nil, Pages = {} }   -- Pages: cache stron czyszczony przy zmianie mapy
end
Reset()

local function Unique(tag)
  Counter = Counter + 1
  return string.format("%s%s%d_%d", Prefix, tag, os.time() % 100000, Counter)
end

local function new(class, outer, tag)
  local o = StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer, FName(Unique(tag)))
  if o == nil or not valid(o) then error("could not create " .. class, 0) end
  return o
end

local function List(array)
  local out = {}
  if array == nil then return out end
  pcall(function() array:ForEach(function(_, e) out[#out + 1] = e:get() end) end)
  return out
end

local function class_name(w)
  return Try(function() return w:GetClass():GetFName():ToString() end)
end

local function describe(o)
  if not valid(o) then return "none" end
  return Try(function() return o:GetFullName() end) or "?"
end

local function GetHud()
  if valid(HudRef) then return HudRef end
  HudRef = nil
  local pc = DCT.player()
  if not valid(pc) then return nil end
  local hud = Try(function() return pc:GetHUD() end)
  if not valid(hud) then hud = Try(function() return pc.MyHUD end) end
  if valid(hud) then HudRef = hud end
  return HudRef
end

local function FindConsole()
  local hud = GetHud()
  if hud == nil then return nil, nil end
  local console = Try(function() return hud.AgentConsoleWidget end)
  if not valid(console) then return nil, nil end
  local open = Try(function() return hud:IsAgentConsoleOpen() end)
  if type(open) ~= "boolean" then open = Try(function() return console:IsInViewport() end) end
  if open == true then return console, console end
  return nil, console
end

local function RailInfo(console)
  local rail = Try(function() return console.Rail end)
  if not valid(rail) then return nil, "the console has no nav rail" end
  local info = { Rail = rail, Items = List(Try(function() return rail.Items end)) }
  for i = #info.Items, 1, -1 do
    local item = info.Items[i]
    if valid(item) and Try(function() return item:GetVisibility() end) ~= 1 then
      info.Last = info.Last or item
      local selected = Try(function() return item.Button:IsSelected() end)
      if selected == true then info.Selected = info.Selected or item
      elseif selected == false then info.Plain = info.Plain or item end
    end
  end
  if info.Last == nil then return nil, "the nav rail has no items" end
  info.Plain = info.Plain or info.Last
  info.Group = Try(function() return info.Last:GetParent() end)
  if not (valid(info.Group) and class_name(info.Group) == "VerticalBox") then
    return nil, "the nav rail's items are not in a vertical box (" .. describe(info.Group) .. ")"
  end
  return info
end

local function Prefixed(panel, tag)
  local found = {}
  local n = Try(function() return panel:GetChildrenCount() end) or 0
  for i = 0, n - 1 do
    local child = Try(function() return panel:GetChildAt(i) end)
    if valid(child) and Try(function() return child:GetFName():ToString() end)
      :find(Prefix .. tag, 1, true) == 1 then
      found[#found + 1] = child
    end
  end
  return found
end

-- Zakładka w railu: DCTStyledButton z kopią stylu wzorcowego; bez niego Border. ----------------------

local StyledClass, NoGameButtons = nil, false
local function NewGameButton(like)
  if NoGameButtons then return nil end
  if not valid(StyledClass) then StyledClass = StaticFindObject("/Script/AITycoon.DCTStyledButton") end
  if not valid(StyledClass) then NoGameButtons = true return nil end
  local ok, button = pcall(function()
    local b = StaticConstructObject(StyledClass, Try(function() return S.GroupOuter end) or like,
      FName(Unique("Tab_")))
    if valid(like) then
      pcall(function() b.SelectedKind = like.SelectedKind end)
      pcall(function() b:SetKind(like:GetKind()) end)
      pcall(function() b:SetStyle(like.WidgetStyle) end)
    else
      pcall(function() b:SetKind(1) end)
    end
    return b
  end)
  if ok and valid(button) then return button end
  NoGameButtons = true
  Log("zakładka: przyciski gry niedostępne (%s); zwykły Border", tostring(button))
  return nil
end

local function BuildItem(info)
  local like = info.Plain
  local style = DCT.ui.style()
  local item = { Selected = false }
  local outer = Try(function() return info.Group:GetOuter() end)
  S.GroupOuter = outer
  item.Root = new("SizeBox", outer, "Item_")
  local height = Try(function() return info.Last:GetDesiredSize().Y end) or 0
  if height > 4 then pcall(function() item.Root:SetHeightOverride(height) end) end
  local stack = new("Overlay", outer, "Stack_")

  local button = NewGameButton(Try(function() return like.Button end))
  item.GameButton = button ~= nil
  if button == nil then
    button = new("Border", outer, "Tab_")
    pcall(function() button:SetBrushColor({ R = style.Text.R, G = style.Text.G, B = style.Text.B, A = 0.08 }) end)
  end
  item.Button = button

  local row = new("HorizontalBox", outer, "TabRow_")
  local glyph = new("TextBlock", outer, "Glyph_")
  pcall(function()
    -- glif z fontu ikon gry (tekst „⬆” w foncie tekstu daje pusty kwadrat; wzorzec: ShowOurHeader)
    glyph.Font.FontObject = StaticFindObject("/Game/DCT/UI/Fonts/F_DCT_Icons.F_DCT_Icons")
    glyph.Font.TypefaceFontName = FName("Regular")
    -- rozmiar przez ui.font_scale, jak robi to D.ui.text (fast_widgets.lua:41)
    glyph.Font.Size = 22 * (DCT.ui.font_scale or 1)
    glyph:SetText(FText(utf8.char(0xE5D8)))
    glyph:SetColorAndOpacity({ SpecifiedColor = style.TextSubtle, ColorUseRule = 0 })
  end)
  local gs = row:AddChildToHorizontalBox(glyph)
  pcall(function()
    gs:SetPadding({ Left = 10, Top = 8, Right = 4, Bottom = 8 })
    gs:SetVerticalAlignment(2) -- środek wiersza, jak U.hrow (ui.lua)
  end)
  local label = new("TextBlock", outer, "Label_")
  pcall(function()
    label.Font.FontObject = style.font
    label.Font.TypefaceFontName = FName("SemiBold")
    label.Font.Size = (style.SmallSize or 15) * (DCT.ui.font_scale or 1) -- element raila: SemiBold 15 (rack-menu-spec.md)
    label:SetText(FText(Texts.console.label))
    label:SetColorAndOpacity({ SpecifiedColor = style.Text, ColorUseRule = 0 })
  end)
  local ls = row:AddChildToHorizontalBox(label)
  pcall(function() ls:SetVerticalAlignment(2) end)
  pcall(function() button:SetContent(row) end)

  local button_slot = stack:AddChildToOverlay(button)
  pcall(function() button_slot:SetHorizontalAlignment(0) button_slot:SetVerticalAlignment(0) end)

  item.Root:SetContent(stack)
  item.Glyph = glyph
  item.Label = label
  local slot = info.Group:AddChildToVerticalBox(item.Root)
  local pad = Try(function() return info.Last.Slot.Padding end)
  if pad then pcall(function() slot:SetPadding({ Left = pad.Left, Top = pad.Top, Right = pad.Right, Bottom = pad.Bottom }) end) end
  item.Address = Try(function() return item.Root:GetAddress() end)
  return item
end

local function SetItemSelected(on)
  local item = S.Item
  if item == nil then return end
  item.Selected = on
  if item.GameButton then pcall(function() item.Button:SetSelected(on) end) end
  local style = DCT.ui.style()
  -- stan zaznaczenia treści: aktywne — glif AccentBright, etykieta Text; nieaktywne — oba TextSubtle
  if item.Glyph then
    pcall(function()
      item.Glyph:SetColorAndOpacity({ SpecifiedColor = on and style.AccentBright or style.TextSubtle, ColorUseRule = 0 })
    end)
  end
  if item.Label then
    pcall(function()
      item.Label:SetColorAndOpacity({ SpecifiedColor = on and style.Text or style.TextSubtle, ColorUseRule = 0 })
    end)
  end
end

-- Strony -------------------------------------------------------------------------------------------

local function ReadBoxSlot(slot)
  return {
    Size = Try(function() return { SizeRule = slot.Size.SizeRule, Value = slot.Size.Value } end)
      or { SizeRule = 1, Value = 1.0 },
    Padding = Try(function()
      local p = slot.Padding
      return { Left = p.Left, Top = p.Top, Right = p.Right, Bottom = p.Bottom }
    end),
  }
end

local function ApplyBoxSlot(slot, layout)
  pcall(function() slot:SetSize(layout.Size) end)
  if layout.Padding then pcall(function() slot:SetPadding(layout.Padding) end) end
end

local function PlacePage(pages, holder, root)
  if class_name(holder) == "Overlay" then
    local slot = holder:AddChildToOverlay(root)
    pcall(function() slot:SetHorizontalAlignment(0) slot:SetVerticalAlignment(0) end)
    return
  end
  local index = Try(function() return holder:GetChildIndex(pages) end)
  if index == nil then index = 0 end
  local after = {}
  for i = index + 1, (Try(function() return holder:GetChildrenCount() end) or 0) - 1 do
    local child = Try(function() return holder:GetChildAt(i) end)
    if valid(child) then after[#after + 1] = { Widget = child, Layout = ReadBoxSlot(child.Slot) } end
  end
  for _, e in ipairs(after) do pcall(function() holder:RemoveChild(e.Widget) end) end
  ApplyBoxSlot(holder:AddChildToVerticalBox(root), ReadBoxSlot(pages.Slot))
  for _, e in ipairs(after) do ApplyBoxSlot(holder:AddChildToVerticalBox(e.Widget), e.Layout) end
end

local function scaffold(console)
  local holder = Try(function() return console.Pages:GetParent() end)
  if not (valid(holder) and (class_name(holder) == "Overlay" or class_name(holder) == "VerticalBox")) then
    error("strony konsoli nie leżą w Overlay ani VerticalBox (" .. describe(holder) .. ")")
  end
  local style = DCT.ui.style()
  local outer = Try(function() return holder:GetOuter() end)
  local w = new("UserWidget", outer, "Page_")
  local tree = new("WidgetTree", w, "Tree_")
  w.WidgetTree = tree
  local canvas = new("CanvasPanel", tree, "Canvas_")
  tree.RootWidget = canvas
  return holder, w, tree, canvas, style
end

local function finish_page(console, holder, w, tree, canvas, content)
  local root = new("Border", tree, "PageRoot_")
  root:SetBrushColor({ R = 0, G = 0, B = 0, A = 0 })
  root:SetPadding({ Left = 24, Top = 12, Right = 16, Bottom = 12 })
  root:SetContent(content)
  local slot = canvas:AddChildToCanvas(root)
  pcall(function() slot:SetAnchors({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 1, Y = 1 } }) end)
  pcall(function() slot:SetAlignment({ X = 0, Y = 0 }) end)
  pcall(function() slot:SetAutoSize(false) end)
  root:SetVisibility(1)
  PlacePage(console.Pages, holder, w)
  return root
end

-- Ulepszenia szaf: runner kolejki { ref, next, cost, tier } przez Game:begin + Game:check. -----------

local function rack_upg_step()
  local r = S.RackUpg
  if r == nil then return end
  local now = Now()
  if r.current then
    -- trwające zapytanie: widać w panelu, którą szafę i od ilu sekund
    local item_now = r.queue[r.i]
    r.report = { done = r.done, total = r.total, spent = r.spent,
      report = PendingText({ phase = "sent", name = item_now and item_now.name or "?", slot = nil,
        elapsed = now - r.current.started }) }
    if r.current.next_check and now < r.current.next_check then return end
    r.current.next_check = now + 0.25
    local result = Game:check(r.current.token)
    if result == nil then
      if now < r.deadline then return end
      DCT.toast(Texts.rack.not_upgraded(item_now and item_now.name or "?", Why("timeout")), "warning")
      r.report = { done = r.done, total = r.total, spent = r.spent, report = Why("timeout") }
      r.current = nil
      r.i = r.i + 1
    elseif result.ok then
      Game.invalidate_placed()
      r.done, r.spent = r.done + 1, r.spent + (result.cost or r.queue[r.i].cost or 0)
      r.report = { done = r.done, total = r.total, spent = r.spent }
      r.current = nil
      r.i = r.i + 1
    else
      DCT.toast(Texts.rack.not_upgraded(item_now and item_now.name or "?", Why(result.reason)), "warning")
      r.report = { done = r.done, total = r.total, spent = r.spent,
        report = (Texts.reason and Texts.reason[result.reason]) or tostring(result.reason) }
      r.current = nil
      r.i = r.i + 1
    end
  end
  -- Następna pozycja albo koniec przebiegu.
  local item = r.queue[r.i]
  if item == nil then
    local nxt = r.then_items
    if r.done > 0 then DCT.toast(Texts.bulk.done(r.done, Texts.money(r.spent)), "success") end
    S.RackUpg = nil
    -- po ulepszeniach szaf dopiero wymiany części (nie równolegle: jedno zapytanie do gry naraz)
    if nxt then start_guided(nxt) end
  else
    local token, why = Game:begin(item.ref, item.next, { tier = item.tier })
    if token then
      r.current = { token = token, started = now }
      r.deadline = now + 5
    else
      DCT.toast(Texts.rack.not_upgraded(item.name or "?", Why(why or "error")), "warning")
      r.report = { done = r.done, total = r.total, spent = r.spent,
        report = (Texts.reason and Texts.reason[why or "error"]) or Why(why) }
      r.i = r.i + 1
    end
  end
  S.Refresh = -1000
end

local function start_rack_upgrades(queue)
  if S.RackUpg or #queue == 0 then return end
  S.RackUpg = { queue = queue, i = 1, done = 0, spent = 0, total = #queue, current = nil, report = nil }
  rack_upg_step()
end

-- Montaż prowadzony: kolejka { entry, part, target } wymian albo { entry, part } dokupień. ----------

local function guide_step_result(r, why)
  if why == nil then
    r.done, r.spent = r.done + 1, r.spent + (r.items[r.i].cost or 0)
  else
    r.fail = why
  end
  r.i = r.i + 1
  local it = r.items[r.i]
  if it == nil or r.fail ~= nil then
    if r.fail ~= nil then
      DCT.toast(tostring(r.fail), "warning")
    elseif r.done > 0 then
      DCT.toast(Texts.bulk.guide_done(r.done, Texts.money(r.spent)), "success")
    end
    S.Guide = nil
    return
  end
  -- Następna pozycja przebiegu: slot z wymienianej części albo pierwszy wolny (dokupienie).
  local def = it.target and it.target.def or it.part and it.part.def
  local ok, reason = Parts.mount(it.entry.ref, def, Parts.slot_for(it.entry.ref, it.part, def),
    it.target and it.part and it.part.actor or nil)
    if not ok then
    S.Guide = nil
    DCT.toast(Texts.bulk.guide_open_fail(Why(reason)), "warning")
  end
end

-- Polling potwierdzenia nie musi działać z częstotliwością kursora.
local function check_part()
  local pending = Parts.pending()
  if pending == nil then S.NextPartCheck = nil; return nil end
  if pending.phase == "swap" and pending.elapsed <= 4 then return nil end
  local now = Now()
  if S.NextPartCheck and now < S.NextPartCheck then return nil end
  S.NextPartCheck = now + 0.25
  return Parts.check()
end

local function step_guide()
  if S.Guide == nil then return end
  local r = check_part()
  if r == "ok" then
    guide_step_result(nil)
    S.Refresh = -1000
  elseif r == "timeout" then
    S.Guide = nil
    DCT.toast(Texts.bulk.guide_timeout(S.LastMount or "?") .. " (" .. Why(Parts.last_error or "timeout") .. ")", "warning")
    S.Refresh = -1000
  end
end

-- Zakładki stron ------------------------------------------------------------------------------------

local function upgrade_info(entry)
  local chains = Game.chains()
  local level = Parts.company_level()
  for _, u in ipairs(Plan.rack_upgrades({ entry }, chains, Game.info)) do
    local info = Game.info(u.next)
    local unlock = info and info.unlock or nil
    return { tier = u.tier, cost = u.cost, next = u.next, name = info and info.name or nil,
      locked = (unlock ~= nil and level ~= nil and level < unlock) and unlock or nil }
  end
  return nil
end

local function wire_rack_page(page, entry)
  page.Entry = entry
  page.OnBack = function() SetMode("list", nil) end
  -- Akcje natywnego menu szafy przez RPC gry (game.lua).
  page.OnPower = function()
    local st = Game.rack_state(entry.ref, entry)
    local ok, why = Game.set_power(entry.ref, not (st.power == true))
    S.Status = ok and Texts.rack.action_sent(Texts.rack.power_on(not (st.power == true))) or Why(why)
    S.Refresh = -1000
  end
  page.OnMode = function(dir)
    local st = Game.rack_state(entry.ref, entry)
    local current = tonumber(st.pending_mode) or tonumber(st.mode) or 0
    local max_mode = 2
    local manager = DCT.import("AIPlatformManager")
    if manager and manager.stats then
      local ok, stats = pcall(manager.stats)
      if ok and stats.ready then max_mode = 3 end
    elseif DCT.is_loaded("PlatformProbe") or current == 3 then
      max_mode = 3
    end
    local want = (current + (dir or 1)) % (max_mode + 1)
    local ok, why = Game.set_mode(entry.ref, want)
    S.Status = ok and Texts.rack.action_sent(Texts.rack.mode_name(want)) or Why(why)
    S.Refresh = -1000
  end
  page.OnGroup = function(dir)
    local st = Game.rack_state(entry.ref, entry)
    local want = math.max(0, math.min(6, (tonumber(st.group) or 0) + (dir or 1)))
    local ok, why = Game.set_group(entry.ref, want)
    S.Status = ok and Texts.rack.action_sent(Texts.rack.group(want)) or Why(why)
    S.Refresh = -1000
  end
  page.OnSell = function()
    if not S.SellArmed then
      -- sprzedaż nieodwracalna: pierwsze kliknięcie tylko uzbraja (potwierdzenie drugim klikem)
      S.SellArmed = true
      S.Refresh = -1000
      return
    end
    S.SellArmed = nil
    local ok, why = Game.sell_rack(entry.ref)
    if ok then
      DCT.toast(Texts.rack.sell_done(entry.name), "success")
      DCT.after(1200, function() SetMode("list", nil) end)
    else
      S.Status = Texts.rack.sell_refused(tostring(why))
    end
    S.Refresh = -1000
  end
  page.OnBuyPart = function(part, target, rack_tbl, slot)
    -- target != nil: ulepszenie zajętego slotu (wymiana: zwrot starej + nowa w ten slot);
    -- nil: dokupienie do pustego slotu. Montaż BEZPOŚREDNI (Parts.place) — bez natywnego menu.
    local def = (target and target.def) or part.def
    local name = (target and (target.name or target.id)) or (part.name or part.id) or "?"
    local old = target and part and part.actor or nil
    local ok, reason = Parts.mount(rack_tbl and rack_tbl.ref, def, slot and slot.point or nil, old)
    S.Status = ok and Texts.rack.mount_sent(name) or Why(reason)
    if ok then S.LastMount, S.LastSlot = name, slot and slot.label or nil end
    S.Refresh = -1000
  end
  page.OnBuyNew = function(part, rack_tbl, slot)
    -- karta części w prawej kolumnie: montaż w wybrany slot (zajęty: wymiana ze zwrotem starej)
    local ok, reason = Parts.mount(rack_tbl and rack_tbl.ref, part.def, slot and slot.point or nil,
      slot and slot.part and slot.part.actor or nil)
    S.Status = ok and Texts.rack.mount_sent(part.name or part.id or "?") or Why(reason)
    if ok then S.LastMount, S.LastSlot = part.name or part.id or "?", slot and slot.label or nil end
    S.Refresh = -1000
  end
  page.OnSellPart = function(pick)
    -- Sprzedaż zamontowanej części z wybranego slotu: ServerRequestRemove, pełny zwrot PaidCost.
    if locked() then S.Status = Texts.rack.busy; S.Refresh = -1000; return end
    if pick == nil or pick.part == nil or not valid(pick.part.actor) then
      S.Status = Texts.rack.sell_pick_error(pick and pick.part == nil and Texts.rack.sell_no_part or Texts.rack.sell_bad_ref)
      S.Refresh = -1000
      return
    end
    Log("sprzedaż części: %s", tostring(pick.part.name or pick.part.id))
    local ok, why = Parts.remove(pick.part.actor)
    if ok then
      Parts.abort()   -- przerwij oczekujący swap na tym slocie: nie dokupuj sprzedanej części
      Game.invalidate_placed()
      S.Status = Texts.rack.sold_part(pick.part.name or "?", pick.part.paid)
      DCT.toast(S.Status, "success")
      DCT.after(2500, function() S.Status = nil; S.Refresh = -1000 end)
    else
      S.Status = Why(why)
    end
    S.Refresh = -1000
  end
  page.OnUpgradeRack = function()
    if locked() then S.Status = Texts.rack.busy; S.Refresh = -1000; return end
    local upg = upgrade_info(entry)
    if not upg or upg.locked ~= nil then
      S.Status = upg and Texts.rack.needs_level(upg.locked) or Texts.rack.upgrade_none
      S.Refresh = -1000
      return
    end
    start_rack_upgrades({ { ref = entry.ref, name = entry.name, next = upg.next, cost = upg.cost, tier = upg.tier } })
  end
end

local function wire_bulk_page(page, entries)
  page.Entries = entries
  page.OnBack = function() SetMode("list", nil) end
  page.OnBuyAll = function()
    if locked() then S.Status = Texts.rack.busy; S.Refresh = -1000; return end
    if not page.Plan then return end
    if not page.BuyAll.Enabled then
      -- zamiast milczącego kliku: dlaczego nie kupuje (za mało pieniędzy albo pusty plan)
      local total = page.Plan.total_all or 0
      DCT.toast(Texts.bulk.need_more(total, DCT.money()), "warning")
      return
    end
    -- Wszystko: najpierw automatyczne ulepszenia szaf, po ich końcu wymiany części.
    local upg_queue = {}
    for _, u in ipairs(page.Plan.upgrades or {}) do
      upg_queue[#upg_queue + 1] = { ref = u.entry.ref, name = u.entry.name, next = u.next, cost = u.cost, tier = u.tier }
    end
    local items = {}
    for _, e in ipairs(page.Plan.ranked or {}) do
      items[#items + 1] = { entry = e.entry, part = e.part, target = e.target, cost = e.cost, point = e.point }
    end
    if #upg_queue > 0 then
      start_rack_upgrades(upg_queue)
      if S.RackUpg then S.RackUpg.then_items = items end
    elseif #items > 0 then start_guided(items) end
  end
  page.OnBuyFit = function()
    if locked() then S.Status = Texts.rack.busy; S.Refresh = -1000; return end
    if not page.Plan then return end
    local money = DCT.money()
    local n = Plan.afford(page.Plan.ranked, money)
    if n == 0 then
      DCT.toast(Texts.bulk.fit_none(money), "warning")
      return
    end
    local items = {}
    for i = 1, n do
      local e = page.Plan.ranked[i]
      items[#items + 1] = { entry = e.entry, part = e.part, target = e.target, cost = e.cost, point = e.point }
    end
    if #items > 0 then start_guided(items) end
  end
end

-- Deklaracja przed wire_bulk_page (pułapka kolejności local).
function start_guided(items)
  if S.Guide or #(items or {}) == 0 then return end
  S.Guide = { items = items, i = 1, done = 0, spent = 0, fail = nil }
  local it = items[1]
  local def = it.target and it.target.def or it.part and it.part.def
  -- Dokupienie z planu niesie własny pusty slot (point); wymiana szuka slotu starej części.
  local ok, why = Parts.mount(it.entry.ref, def, it.point or Parts.slot_for(it.entry.ref, it.part, def),
    it.target and it.part and it.part.actor or nil)
  if not ok then
    S.Guide = nil
    DCT.toast(Texts.bulk.guide_open_fail(Why(why)), "warning")
    return
  end
  S.LastMount = it.target and (it.target.name or it.target.id) or (it.part and it.part.name) or "?"
  S.Refresh = -1000
end

local function BuildPage(console)
  local holder, w, tree, canvas, style = scaffold(console)
  local page
  if S.Mode == "rack" and S.Entry then
    page = VR.build(tree, Texts.rack, style)
    wire_rack_page(page, S.Entry)
  elseif S.Mode == "bulk" then
    page = VB.build(tree, Texts.bulk, Texts.rack, style)
    wire_bulk_page(page, S.Entries)
  else
    page = View.build(tree, Texts.console, style)
    page.OpenRack = function(entry) SetMode("rack", entry) end
    page.OnBulk = function(sel) SetMode("bulk", nil, sel) end
  end
  page.Widget, page.Address = w, Try(function() return w:GetAddress() end)
  page.RootWidget = finish_page(console, holder, w, tree, canvas, page.Root)
  return page
end

-- UWAGA: cache stron per tryb (1.3.0v–y) był podejrzany o 2 awarie AV (22:50, 22:55) tuż po
-- przełączeniu trybów — ukryte strony mogą być niszczone przez grę, a dotknięcie zniszczonego
-- widgetu to AV, którego pcall nie łapie. Wycofane: każde przejście przebudowuje stronę
-- (znów krótkie zawieszenie, ale stabilnie).

function SetMode(mode, entry, entries)
  if S.Page then pcall(function() S.Page.Widget:RemoveFromParent() end) end
  S.Page, S.Mode, S.Entry, S.Status = nil, mode, entry, nil
  S.SellArmed = nil
  if mode == "bulk" then S.Entries = entries end
  if not S.Active then return end
  local console = FindConsole()
  if console == nil then return end
  local ok, page = pcall(BuildPage, console)
  if not ok then
    Log("zakładka: strona (%s) się nie zbudowała: %s", tostring(mode), tostring(page))
    S.BuildFailedAt = Now()
    -- Strona nie wyszła: wracamy na listę; gdy i lista pada, oddajemy konsolę grze (pusty ekran nie zostaje).
    if mode ~= "list" then SetMode("list", nil) return end
    if S.Active then Deactivate(console, false) end
    return
  end
  S.Page = page
  Log("strona %s zbudowana: %d celów", tostring(mode), #(page.Targets or {}))
  pcall(function() page.RootWidget:SetVisibility(0) end)
  Refresh()
end

-- Nagłówek konsoli -----------------------------------------------------------------------------------

local HeaderFields = { "TitleText", "SubtitleText", "TileGlyph" }

local function PutText(block, value)
  if not valid(block) or value == nil then return end
  pcall(function() block:SetText(type(value) == "string" and FText(value) or value) end)
end

local function SwapHeader(header)
  local swap = {}
  for _, field in ipairs(HeaderFields) do
    local real = Try(function() return header[field] end)
    if valid(real) then
      local ok = pcall(function()
        local stand = new("TextBlock", Try(function() return header:GetOuter() end), "Head_")
        pcall(function() stand:SetText(real:GetText()) end)
        header[field] = stand
        if Try(function() return header[field]:GetAddress() end) == Try(function() return stand:GetAddress() end) then
          swap[field] = { Real = real, Stand = stand, StandAddress = stand:GetAddress() }
        end
      end)
      if not ok or not swap[field] then pcall(function() header[field] = real end) end
    end
  end
  return swap
end

local function UnswapHeader(header, swap)
  for field, pair in pairs(swap or {}) do
    local current = valid(header) and Try(function() return header[field]:GetAddress() end)
    if current == pair.StandAddress and valid(pair.Real) then
      pcall(function() header[field] = pair.Real end)
      local text = valid(pair.Stand) and Try(function() return pair.Stand:GetText():ToString() end) or nil
      if text then pcall(function() pair.Real:SetText(FText(text)) end) end
    end
  end
end

local function RepairHeader(header)
  if not valid(header) then return end
  local function stale(field)
    local block = Try(function() return header[field] end)
    return valid(block) and Try(function() return block:GetFName():ToString() end):find(Prefix, 1, true) ~= nil
  end
  local fixed = 0
  local title = Try(function() return header.TitleBox:GetContent() end)
  if stale("TitleText") and valid(title) then header.TitleText = title fixed = fixed + 1 end
  if stale("SubtitleText") then
    local column = Try(function() return header.TitleBox:GetParent() end)
    for i = 0, (Try(function() return column:GetChildrenCount() end) or 0) - 1 do
      local content = Try(function() return column:GetChildAt(i):GetContent() end)
      if valid(content) and not (valid(title) and Try(function() return content:GetAddress() end)
        == Try(function() return title:GetAddress() end)) then
        header.SubtitleText = content
        fixed = fixed + 1
        break
      end
    end
  end
  local icon = Try(function() return header.TileBox:GetContent() end)
  if stale("TileGlyph") and valid(icon) then header.TileGlyph = icon fixed = fixed + 1 end
  if fixed > 0 then Log("zakładka: naprawiono %d pól nagłówka po poprzednim skrypcie", fixed) end
end

local function ShowOurHeader(header)
  local c = Texts.console
  local values = { TitleText = c.label, SubtitleText = c.subtitle, TileGlyph = nil }
  for _, field in ipairs(HeaderFields) do
    local pair = S.HeaderSwap and S.HeaderSwap[field]
    local block = pair and pair.Real or Try(function() return header[field] end)
    if field == "TileGlyph" and valid(block) then
      -- ikona zakładki z fontu ikon gry (tekst „⬆” w foncie tekstu daje pusty kwadrat)
      pcall(function()
        block:SetText(FText(utf8.char(0xE5D8)))
        block.Font.FontObject = StaticFindObject("/Game/DCT/UI/Fonts/F_DCT_Icons.F_DCT_Icons")
        block.Font.TypefaceFontName = FName("Regular")
        block.Font.Size = 22 * (DCT.ui.font_scale or 1) -- jak U.text: rozmiar * font_scale (fast_widgets.lua:41)
        block:SetColorAndOpacity({ SpecifiedColor = DCT.ui.style().AccentBright, ColorUseRule = 0 })
      end)
    else
      PutText(block, values[field])
    end
  end
end

-- Only the tab that currently owns the header may touch its saved widgets.
local function HeaderOwned(console)
  local header = Try(function() return console.Header end)
  if not valid(header) then return false end
  for field, pair in pairs(S.HeaderSwap or {}) do
    if Try(function() return header[field]:GetAddress() end) ~= pair.StandAddress then return false end
  end
  return true
end

local function ForeignHeader(console)
  local header = Try(function() return console.Header end)
  if not valid(header) then return false end
  local current = Try(function() return header.TitleText:GetAddress() end)
  local real = Try(function() return header.TitleBox:GetContent():GetAddress() end)
  local ours = S.HeaderSwap and S.HeaderSwap.TitleText and S.HeaderSwap.TitleText.StandAddress
  return current ~= nil and real ~= nil and current ~= real and current ~= ours
end

-- Resolve the currently attached widget by address from live UI, not from stale Lua references.
local function AttachedPage(console, page)
  if not page or not valid(console) then return nil end
  local holder = Try(function() return console.Pages:GetParent() end)
  if not valid(holder) then return nil end
  for i = 0, (Try(function() return holder:GetChildrenCount() end) or 0) - 1 do
    local child = Try(function() return holder:GetChildAt(i) end)
    if valid(child) and Try(function() return child:GetAddress() end) == page.Address then return child end
  end
  return nil
end

local function KeepHeader(console)
  local header = Try(function() return console.Header end)
  if not valid(header) then return end
  local pair = S.HeaderSwap and S.HeaderSwap.TitleText
  local title = Try(function()
    local b = pair and pair.Real or header.TitleText
    return b:GetText():ToString()
  end)
  if title == nil or title == Texts.console.label then return end
  if S.HeaderFights == nil then
    Log("zakładka: gra przepisała nagłówek na '%s'; przywracam własny", title)
  end
  S.HeaderFights = (S.HeaderFights or 0) + 1
  ShowOurHeader(header)
end

-- Odświeżanie i aktywność ---------------------------------------------------------------------------

function Refresh()
  local page = S.Page
  if page == nil then return end
  S.Refresh = Now()
  local money_text = Texts.console.yours(DCT.money())
  if S.Mode == "rack" and S.Entry then
    Stage("odświeżenie szafa:start")
    if not valid(S.Entry.ref) then   -- referencja martwa: natywne wołanie na niej = wywałka gry
      SetMode("list", nil)
      return
    end
    local ok, e = pcall(function()
      local slots, rack = Parts.slots(S.Entry.ref)
      if rack == nil then   -- szafa nieczytelna (zniszczona/wczytywanie): wracamy na listę
        SetMode("list", nil)
        return
      end
      Stage("odświeżenie szafa:dane", #slots)
      local upg = upgrade_info(S.Entry)
      VR.fill(page, rack, slots, S.Entry, Parts, upg and
        { tier = upg.tier, cost = upg.cost, name = upg.name, locked = upg.locked } or nil,
        money_text, S.Status, Game.rack_state(S.Entry.ref, S.Entry), S.SellArmed == true, true)
    end)
    if not ok then Log("zakładka: odświeżenie menu szafy nie wyszło: %s", tostring(e)) end
    Stage("odświeżenie szafa:koniec")
  elseif S.Mode == "bulk" then
    local ok, e = pcall(function()
      local flow = S.Guide and { done = S.Guide.done, total = #S.Guide.items, spent = S.Guide.spent,
        report = (S.Waiting or Texts.bulk.guide_progress(S.Guide.done, #S.Guide.items, Texts.money(S.Guide.spent))) }
        or (S.RackUpg and S.RackUpg.report)
      if flow == nil and S.RackUpg then
        local r = S.RackUpg
        flow = { done = r.done, total = r.total, spent = r.spent }
      end
      if flow and page.Plan then
        VB.progress(page, money_text, flow)
      else
        Parts.with_snapshot(function()
          VB.fill(page, S.Entries, Parts, Game.chains(), Game.info, DCT.money(), money_text, Texts.rack, flow)
        end)
      end
    end)
    if not ok then Log("zakładka: odświeżenie panelu zbiorczego nie wyszło: %s", tostring(e)) end
  else
    Stage("odświeżenie lista:start")
    local ok, e = pcall(function()
      Parts.with_snapshot(function()
        local rows = Plan.rows(Game.placed(), Game.chains(), Game.info, Parts.tokens)
        for _, r in ipairs(rows) do
          r.state = Game.rack_state(r.ref, r)   -- tryb, grupa i chipy problemów wiersza
          -- licznik części do chipa „Brak części” (rejestr i tak jest skanowany dla tok/s)
          pcall(function()
            local rack = Parts.rack(r.ref)
            r.parts_n = #(rack.parts or {})
            if r.mode == "array" then r.storage = Parts.storage_capacity(rack) end
          end)
        end
        Stage("odświeżenie lista:wiersze", #rows)
        View.fill(page, rows, DCT.money(), Texts.rack)
      end)
    end)
    if not ok then Log("zakładka: odświeżenie listy nie wyszło: %s", tostring(e)) end
    Stage("odświeżenie lista:koniec")
  end
end

-- Pasek opisu: element pod kursorem (po krótkiej chwili, żeby nie migał przy ruchu), inaczej opis strony.
local TIP_DELAY = 0.12
local tip_hot, tip_since = nil, -1000
local last_hover_err = nil   -- dławienie logu hovera (jeden wpis na rodzaj błędu)
local function Paint(page)
  local hot = nil
  for _, target in ipairs(page.Targets or {}) do
    local over = target.Shown ~= false and Hovered(target.Widget or target.Root)
    if target.Paint then pcall(target.Paint, target, over) end
    if over and hot == nil and target.Tip ~= nil and target.Shown ~= false then hot = target end
  end
  -- Karta Zasilanie chwilowo pokazuje różnicę poboru najechanej części (jak w menu gry).
  -- Źródło = hot (ten sam cel, co podpowiedzi — dowodnie działa); card.Buy ma alias Part.
  if page.SetPowerHover then
    local okh, errh = pcall(page.SetPowerHover, hot and hot.Part and tonumber(hot.Part.watts) or nil)
    if not okh and errh ~= last_hover_err then
      last_hover_err = errh
      Log("hover mocy: %s", tostring(errh))
    end
  end
  local bar = page.TipBar
  if bar == nil then return end
  local now = Now()
  if hot ~= tip_hot then tip_hot, tip_since = hot, now end
  if hot ~= nil and now - tip_since >= TIP_DELAY then
    local tip = hot.Tip
    if type(tip) == "function" then
      local ok, r = pcall(tip, hot)
      tip = ok and r or nil
    end
    if type(tip) == "table" then bar:Show(tip.title or "", tip.body or "") return end
  end
  bar:Show("", page.T and page.T.desc or "")
end

local function Activate(console)
  if S.Active then return end
  -- Standard ModKit event bus: other participating tabs release their own UI
  -- before this tab takes the header, even without the optional ModKit patch.
  if type(DCT.emit) == "function" then
    DCT.emit("agent_ops:release", DCT.mod.id)
  end
  if type(DCT.release_agent_ops_others) == "function" then
    local ok, released = pcall(DCT.release_agent_ops_others)
    if not ok or released == false then return end
  end
  if ForeignHeader(console) then
    Log("zakładka: inny mod nadal posiada nagłówek Agent Ops")
    return
  end
  Stage("aktywacja:start")
  -- Entering this tab always starts at the rack list, including after a handoff.
  local attached = AttachedPage(console, S.Page)
  if attached then pcall(function() attached:RemoveFromParent() end) end
  S.Page, S.Mode, S.Entry, S.Entries, S.Status = nil, "list", nil, nil, nil
  S.SellArmed, S.LastPaint = nil, nil
  local ok, page = pcall(BuildPage, console)
  if not ok then
    Log("zakładka: strona się nie zbudowała: %s", tostring(page))
    S.BuildFailedAt = Now()
    return
  end
  S.Page = page
  Stage("aktywacja:strona zbudowana")
  local info = RailInfo(console)
  Stage("aktywacja:rail przeczytany", info and #info.Items or 0)
  local header = Try(function() return console.Header end)
  local saved = {
    Page = Try(function() return console:GetPage() end),
    PagesVisibility = Try(function() return console.Pages:GetVisibility() end),
    Selected = {}, Opacity = {},
  }
  for _, item in ipairs(info and info.Items or {}) do
    if valid(item) then
      local address = Try(function() return item:GetAddress() end)
      if Try(function() return item.Button:IsSelected() end) == true then
        saved.Selected[address] = true
        pcall(function() item.Button:SetSelected(false) end)
      end
      local opacity = Try(function() return item.SelectedBar:GetRenderOpacity() end)
      if opacity then
        saved.Opacity[address] = opacity
        pcall(function() item.SelectedBar:SetRenderOpacity(0.0) end)
      end
    end
  end
  S.Saved, S.Active = saved, true
  Stage("aktywacja:stan zapisany")
  pcall(function() console.Pages:SetVisibility(1) end)
  pcall(function() S.Page.RootWidget:SetVisibility(0) end)
  Stage("aktywacja:strony podmienione")
  S.HeaderSwap = valid(header) and SwapHeader(header) or {}
  Stage("aktywacja:nagłówek podmieniony")
  ShowOurHeader(header)
  Stage("aktywacja:nagłówek ustawiony")
  SetItemSelected(true)
  Stage("aktywacja:zakładka zaznaczona")
  Refresh()
end

Deactivate = function(console, game_moved)
  local saved = S.Saved
  S.Active, S.Saved = false, nil
  local foreign = ForeignHeader(console) or not HeaderOwned(console)
  local attached = AttachedPage(console, S.Page)
  S.Page = nil
  if attached then pcall(function() attached:RemoveFromParent() end) end
  SetItemSelected(false)
  if foreign then
    -- Another tab has already taken over. Its header and native-page visibility are its responsibility.
    S.HeaderSwap = nil
    Log("zakładka: oddano konsolę po przejęciu nagłówka")
    return
  end
  if saved == nil or not valid(console) then return end
  pcall(function() console.Pages:SetVisibility(saved.PagesVisibility) end)
  local moved = game_moved or Try(function() return console:GetPage() end) ~= saved.Page
  local info = RailInfo(console)
  for _, item in ipairs(info and info.Items or {}) do
    if valid(item) then
      local address = Try(function() return item:GetAddress() end)
      if saved.Opacity[address] then pcall(function() item.SelectedBar:SetRenderOpacity(saved.Opacity[address]) end) end
      if saved.Selected[address] and not moved then pcall(function() item.Button:SetSelected(true) end) end
    end
  end
  UnswapHeader(Try(function() return console.Header end), S.HeaderSwap)
  S.HeaderSwap = nil
end

-- Polling Ensure -------------------------------------------------------------------------------------

local function Ensure(console)
  local address = Try(function() return console:GetAddress() end)
  if S.Console ~= address then
    Reset()
    S.Console = address
    pcall(RepairHeader, Try(function() return console.Header end))
  end
  if not S.Active and not ForeignHeader(console) then
    pcall(RepairHeader, Try(function() return console.Header end))
  end
  local info, why = RailInfo(console)
  if info == nil then error(why) end
  local ours = nil
  for _, child in ipairs(Prefixed(info.Group, "Item_")) do
    if S.Item and Try(function() return child:GetAddress() end) == S.Item.Address then ours = child
    else pcall(function() child:RemoveFromParent() end) end
  end
  if ours == nil and S.Item then
    Log("zakładka: konsola przepisała rail; dodaję zakładkę ponownie")
    S.Item = nil
  end
  local holder = Try(function() return console.Pages:GetParent() end)
  if valid(holder) then
    for _, child in ipairs(Prefixed(holder, "Page_")) do
      if not (S.Page and Try(function() return child:GetAddress() end) == S.Page.Address) then
        pcall(function() child:RemoveFromParent() end)
      end
    end
    if S.Page and not AttachedPage(console, S.Page) then
      if S.Active then Deactivate(console, true) end
      S.Page = nil
    end
  end
  if S.Item == nil then
    if Now() - S.BuildFailedAt < 10 then return end
    local ok, item = pcall(BuildItem, info)
    if not ok then
      S.BuildFailedAt = Now()
      error("zakładka się nie dodała: " .. tostring(item))
    end
    S.Item = item
    Log("zakładka Upgrade All dodana do konsoli Agent Ops")
    if S.Active then SetItemSelected(true) end
  end
end

-- Tick -----------------------------------------------------------------------------------------------

local click_requested = false

function K.request()
  click_requested = true
end

local function step_statuses()
  -- Ulepszenia szaf i montaż części chodzą też przy zamkniętej konsoli.
  rack_upg_step()
  step_guide()
  -- Trwające zapytanie do gry: napis z licznikiem w linii statusu (odświeżanie co pełną sekundę).
  local p = Parts.pending and Parts.pending() or nil
  local waiting = p and PendingText(p) or nil
  if waiting then S.Status = waiting end
  if waiting ~= S.Waiting then
    S.Waiting, S.Refresh = waiting, -1000
  end
  -- Pojedynczy montaż (bez przebiegu): wynik jako powiadomienie i status w menu szafy.
  if S.Guide == nil then
    local r = check_part()
    if r == "ok" then
      Game.invalidate_placed()
      S.Status = Texts.rack.mount_done(S.LastMount or "?", S.LastSlot)
      S.Waiting, S.Refresh = nil, -1000
      DCT.toast(S.Status, "success")
      DCT.after(2500, function() S.Status = nil; S.Refresh = -1000 end)
    elseif r == "timeout" then
      Parts.retry("timeout")
      S.Status = Texts.rack.not_done(S.LastMount or "?", S.LastSlot)
      S.Waiting, S.Refresh = nil, -1000
      DCT.toast(S.Status .. " (" .. Why(Parts.last_error or "timeout") .. ")", "warning")
    end
  end
end

-- True, gdy gra obsługuje już jakieś nasze zapytanie (nowe przyciski nie reagują).
locked = function()
  return (Parts.pending and Parts.pending() ~= nil) or S.RackUpg ~= nil or S.Guide ~= nil
end

local function ClickTargets()
  local page = S.Page
  if page == nil then return false end
  for index, target in ipairs(page.Targets or {}) do
    if target.BoxAction and target.Box and Hovered(target.Box) then
      local ok, e = pcall(target.BoxAction, target)
      if not ok then Log("zakładka: klik pola nie wyszedł: %s", tostring(e)) end
      if S.Page == page then View.redraw(page) end
      return true
    end
  end
  for index, target in ipairs(page.Targets or {}) do
    if target.Action and (target.Shown ~= false) and (target.Enabled ~= false)
      and target.Widget and Hovered(target.Widget) then
      local ok, e = pcall(target.Action, target)
      if not ok then Log("zakładka: klik nie wyszedł: %s", tostring(e)) end
      if S.Page == page and target.LocalAction then
        if S.Mode == "list" then View.redraw(page)
        elseif S.Mode == "rack" then VR.redraw_slot(page, true) end
      end
      return true
    end
  end
  return false
end

function K.Click()
  if not S.Shown or S.Item == nil then return false end
  local console = FindConsole()
  if console == nil then return false end
  if Hovered(S.Item.Button) or Hovered(S.Item.Root) then
    Stage("klik:nasza zakładka")
    if not S.Active then
      Activate(console)
    elseif S.Mode ~= "list" then
      SetMode("list", nil)
    end
    return true
  end
  if not S.Active then return false end
  if not HeaderOwned(console) or ForeignHeader(console) or not AttachedPage(console, S.Page) then
    Deactivate(console, true)
    return false
  end
  -- Inna zakładka raila: oddajemy konsolę grze.
  local info = RailInfo(console)
  for _, item in ipairs(info and info.Items or {}) do
    if valid(item) and (Hovered(Try(function() return item.Button end)) or Hovered(item)) then
      Deactivate(console, false)
      return false
    end
  end
  if info and valid(info.Group) then
    -- Custom tabs are children of the rail, but do not occur in rail.Items.
    local native = {}
    for _, item in ipairs(info.Items or {}) do
      local address = Try(function() return item:GetAddress() end)
      if address then native[address] = true end
    end
    for i = 0, (Try(function() return info.Group:GetChildrenCount() end) or 0) - 1 do
      local child = Try(function() return info.Group:GetChildAt(i) end)
      local address = valid(child) and Try(function() return child:GetAddress() end)
      local visibility = address and Try(function() return child:GetVisibility() end)
      if address and address ~= S.Item.Address and not native[address] and (visibility == 0 or visibility == 4) and Hovered(child) then
        Deactivate(console, false)
        return false
      end
    end
  end
  if ClickTargets() then return true end
  -- Pułapka 21:04: klik w puste miejsce naszej strony przeciekał do natywnego menu pod spodem
  -- (grze kliknęło „Platforma AI”). Nasza strona zakrywa strony gry — taki klik połykamy.
  local page = S.Page
  if page and valid(page.RootWidget) and Hovered(page.RootWidget) then return true end
  return false
end

function K.Tick()
  if Texts == nil then return end
  step_statuses()
  local console, any = FindConsole()
  if console == nil then
    S.Shown = false
    click_requested = false
    if S.Active then
      if valid(any) and Try(function() return any:GetAddress() end) == S.Console then Deactivate(any, false)
      else S.Active, S.Saved, S.Page, S.HeaderSwap = false, nil, nil, nil end
    end
    return
  end
  if S.Active and (not HeaderOwned(console) or ForeignHeader(console) or not AttachedPage(console, S.Page)) then
    Deactivate(console, true)
    return
  end
  local now = Now()
  local address = Try(function() return console:GetAddress() end)
  if S.Console ~= address or not S.LastEnsure or now - S.LastEnsure >= EnsureSeconds then
    local ok, e = pcall(Ensure, console)
    if not ok then
      S.Shown = false
      Log("zakładka: %s", tostring(e))
      return
    end
    S.LastEnsure = now
  end
  Stage("tick:ensure")
  S.Shown = S.Item ~= nil
  if click_requested then
    click_requested = false
    if S.Shown then
      local okc, ec = pcall(K.Click)
      if not okc then Log("zakładka: klik nie wyszedł: %s", tostring(ec)) end
    end
    Stage("tick:klik")
    return
  end
  if not S.Active then return end
  -- Gra sama zmieniła stronę: oddajemy konsolę.
  local page = Try(function() return console:GetPage() end)
  if page ~= nil and S.Saved and S.Saved.Page ~= nil and page ~= S.Saved.Page then
    Deactivate(console, true)
    return
  end
  Stage("tick:strona gry")
  pcall(function()
    if console.Pages:GetVisibility() ~= 1 then console.Pages:SetVisibility(1) end
  end)
  Stage("tick:pages widoczne")
  KeepHeader(console)
  Stage("tick:nagłówek")
  if S.Page and (not S.LastPaint or now - S.LastPaint >= 0.075) then
    S.LastPaint = now
    Paint(S.Page)
  end
  Stage("tick:malowanie")
  if Now() - S.Refresh >= RefreshSeconds then
    Refresh()
  elseif S.Mode == "rack" and S.Page then
    local ok, err = pcall(VR.step_checks, S.Page)
    if not ok then Log("sprawdzenie części: %s", tostring(err)) end
  end
  Stage("tick:odświeżenie")
end

function K.release_agent_ops()
  if not S.Active then return true end
  local console = FindConsole()
  if not valid(console) or Try(function() return console:GetAddress() end) ~= S.Console then return false end
  Deactivate(console, false)
  Log("zakładka: przekazano Agent Ops do innego moda")
  return true
end

function K.IsShowing() return S.Active end

function K.set_trace(on)
  Trace = on == true
  stage_n = {}
  Log("tracer etapów: %s", Trace and "włączony" or "wyłączony")
end

function K.init(texts)
  Texts = texts
  if S.Page then
    if S.Active then
      local console = FindConsole()
      if console then Deactivate(console, false) else S.Active, S.Saved = false, nil end
    end
    S.Page = nil
  end
end

function K.reset()
  HudRef = nil
  Reset()
end

return K
