-- modUpgradeAll/view_bulk.lua: panel zbiorczy „Ulepsz wszystko" dla szaf zaznaczonych na liście, w wyglądzie
-- gry: pełna lista planowanych ulepszeń (wymiany podzespołów + ulepszenia szaf) jako karty z ceną, karty
-- statystyk i dwa okna cen: (a) „wszystko" — przycisk aktywny tylko, gdy stać; (b) „na ile stać" — ile
-- ulepszeń można kupić teraz (Plan.afford, ranking po zysku na dolara). Ulepszenia szaf jadą automatycznie
-- (ServerUpgradeBuildable), wymiany części montażem bezpośrednim.

local U = require("ui")(DCT)
local Plan = require("plan")

local VB = {}

VB.ROWS = 12            -- wierszy listy planu

-- Buduje panel. tree: WidgetTree; t: sekcja bulk z texts.lua; t_rack: sekcja rack; style: DCT.ui.style().
-- Hooki: page.OnBack(), page.OnBuyAll(), page.OnBuyFit().
function VB.build(tree, t, t_rack, style)
  local page = { Targets = {}, Rows = {}, T = t, TR = t_rack, Style = style or U.style(), Cache = {} }
  local text, hrow, vrow = U.text, U.hrow, U.vrow

  local main = U.new("VerticalBox", tree, "bk")

  -- Nagłówek: wstecz | tytuł | chip liczby pozycji.
  local head = U.new("HorizontalBox", tree, "bkh")
  page.Back = U.button(tree, { glyph = U.glyph("left"), kind = "Ghost", width = 34, over = false,
    fn = function() if page.OnBack then page.OnBack() end end })
  page.Back.Tip = { title = t.back, body = t.desc }
  hrow(head, page.Back.Root)
  hrow(head, text(tree, t.title, 26, U.color("Text"), "Display"), 12)
  page.CountChip = U.chip(tree, { variant = "tier", label = "" })
  hrow(head, page.CountChip.Root, 12)
  vrow(main, head)
  page.Targets[#page.Targets + 1] = page.Back

  -- Karty statystyk i chip stanu przebiegu.
  local stats = U.new("HorizontalBox", tree, "bks")
  page.StatMoney = U.stat(tree, { label = t.stat_money, icon = U.glyph("money"), unit = "$", color = U.color("Money") })
  page.StatTotal = U.stat(tree, { label = t.stat_total, icon = U.glyph("up"), unit = "$", color = U.color("Text") })
  page.StatFit = U.stat(tree, { label = t.stat_fit, icon = U.glyph("check"), unit = "$", color = U.color("Success") })
  for i, st in ipairs({ page.StatMoney, page.StatTotal, page.StatFit }) do
    local slot = hrow(stats, st.Root, i > 1 and 8 or 0)
    pcall(function() slot:SetSize({ SizeRule = 1, Value = 1 }) end)
  end
  vrow(main, stats, 10)
  local chips = U.new("HorizontalBox", tree, "bkc")
  page.StateChip = U.chip(tree, { variant = "status", label = "", icon = U.glyph("clock"), color = U.color("Warning") })
  hrow(chips, page.StateChip.Root)
  vrow(main, chips, 8)

  -- Lista planu (przewijana): karta z ikoną, nazwą szafy, opisem i chipem ceny.
  vrow(main, U.caption(tree, t.list_title), 8)
  local list = U.new("VerticalBox", tree, "bkl")   -- bez przewijania (przewijana lista padała)
  for i = 1, VB.ROWS do
    local row = { Cache = {}, Shown = true }
    local line = U.new("HorizontalBox", tree, "bkrow")
    local col = U.new("VerticalBox", tree, "bkcol")
    local top = U.new("HorizontalBox", tree, "bktop")
    row.Icon = U.icon(tree, U.glyph("up"), 20, U.color("AccentBright"))
    hrow(top, row.Icon, 0, false, 8)
    row.Name = text(tree, "", 15, U.color("Text"), "SemiBold")
    hrow(top, row.Name)
    vrow(col, top)
    row.Detail = text(tree, "", 15, U.color("TextSubtle"), "Regular")
    vrow(col, row.Detail, 2)
    hrow(line, col, 0, true)
    row.Price = U.chip(tree, { variant = "value", label = "" })
    hrow(line, row.Price.Root, 12)
    local surf = U.surface(tree, "Card", { padding = { Left = 12, Top = 8, Right = 12, Bottom = 8 } })
    pcall(function() surf.Widget:SetContent(line) end)
    row.Root = surf.Root
    row.Tip = function(self) return { title = self.Name_text, body = self.TipText } end
    U.vrow(list, surf.Root, i > 1 and 6 or 0)
    page.Rows[i] = row
  end
  vrow(main, list, 0, true)

  -- Pasek opisu i dwa przyciski cen.
  page.TipBar = U.tipbar(tree)
  vrow(main, page.TipBar.Root, 10)
  local foot = U.new("HorizontalBox", tree, "bkf")
  page.WinAll = text(tree, "", 15, U.color("TextSubtle"), "Regular")
  hrow(foot, page.WinAll, 0, true)
  page.BuyFit = U.button(tree, { kind = "Secondary", label = "", icon = U.glyph("check"),
    fn = function() if page.OnBuyFit then page.OnBuyFit() end end })
  page.BuyFit.Tip = { title = t.stat_fit, body = t.tip_fit }
  hrow(foot, page.BuyFit.Root, 8)
  page.BuyAll = U.button(tree, { kind = "Primary", label = "", icon = U.glyph("up"), over = false,
    fn = function() if page.OnBuyAll then page.OnBuyAll() end end })
  page.BuyAll.Tip = { title = t.stat_total, body = t.tip_all }
  hrow(foot, page.BuyAll.Root, 8)
  for _, c in ipairs({ page.BuyFit, page.BuyAll }) do page.Targets[#page.Targets + 1] = c end
  vrow(main, foot, 8)

  page.Root = main
  return page
end

-- W trakcie kolejki plan jest już zatwierdzony. Aktualizujemy tylko stan i saldo.
function VB.progress(page, money_text, flow)
  local t = page.T
  page.BuyAll.Enabled, page.BuyFit.Enabled = false, false
  local money_value = tostring(money_text or ""):match("(%d[%d%s]*)%s*%$") or ""
  U.set(page.StatMoney.Value, page.StatMoney.Cache, "v", (money_value:gsub("%s+$", "")))
  U.show(page.StateChip.Root, true)
  U.set(page.StateChip.Text, page.StateChip.Cache, "s",
    flow.report or t.running(flow.done or 0, flow.total or 0, flow.spent or 0))
end

-- Wypełnia panel. entries: zaznaczone szafy; parts: moduł parts.lua; chains/info: ulepszenia szaf;
-- money: liczba; money_text: gotowy napis; t_rack: sekcja rack; flow: { done, total, spent, report } albo nil.
-- Zwraca plan: { ranked = wymiany po rankingu, upgrades = ulepszenia szaf, total_all }.
function VB.fill(page, entries, parts, chains, info, money, money_text, t_rack, flow)
  local t, cache = page.T, page.Cache
  page.TR = t_rack or page.TR

  local exchanges = Plan.exchanges(entries, parts)
  -- Dokupienia do pustych slotów: przy podstawach w T1 wymian nie ma, a w menu szafy można
  -- kupić część w puste miejsce — plan zbiorczy to uwzględnia (zgłoszenie 2026-12-19).
  local buys = Plan.purchases(entries, parts, parts.company_level and parts.company_level() or nil)
  local ranked = Plan.rank(exchanges)
  for _, b in ipairs(buys) do ranked[#ranked + 1] = b end
  local upgrades = Plan.rack_upgrades(entries, chains, info,
    parts.company_level and parts.company_level() or nil)
  local total_parts = Plan.total(ranked)
  local total_upg = Plan.total(upgrades)
  local total_all = total_parts + total_upg
  local n_all = #ranked + #upgrades
  page.Plan = { ranked = ranked, upgrades = upgrades, total_all = total_all }

  -- Wiersze planu: najpierw wymiany, potem ulepszenia szaf.
  for i, row in ipairs(page.Rows) do
    local e, u = ranked[i], upgrades[i - #ranked]
    local shown = false
    if e then
      U.set(row.Name, row.Cache, "n", e.entry.name)
      -- Wymiana „stara > nowa”; dokupienie czytelnie: slot (puste) > kupowana część.
      U.set(row.Detail, row.Cache, "d", e.target ~= nil
        and (t_rack.cat[e.category] .. ": " .. (e.part.name or "?") .. " > " .. (e.target.name or e.target.id or "?"))
        or (t_rack.cat[e.category] .. ": " .. (e.slot_label or "?") .. " (" .. (t_rack.slot_empty or "puste")
          .. ") > " .. (e.part.name or "?")))
      U.set(row.Price.Text, row.Price.Cache, "p", t_rack.price(e.cost or 0))
      U.set(U.content(row.Icon), row.Cache, "ic", U.glyph(e.category))
      row.Name_text, row.TipText = e.entry.name, t.row_tip
      shown = true
    elseif u then
      U.set(row.Name, row.Cache, "n", u.entry.name)
      U.set(row.Detail, row.Cache, "d", t.to_tier(u.tier))
      U.set(row.Price.Text, row.Price.Cache, "p", t_rack.price(u.cost or 0))
      U.set(U.content(row.Icon), row.Cache, "ic", U.glyph("up"))
      row.Name_text, row.TipText = u.entry.name, t.rack_tip
      shown = true
    end
    if not shown and i == 1 then
      U.set(row.Name, row.Cache, "n", t.empty)
      U.set(row.Detail, row.Cache, "d", "")
      U.set(row.Price.Text, row.Price.Cache, "p", "")
    end
    U.show(row.Root, shown or (i == 1 and n_all == 0))
  end

  -- Karty statystyk i chip liczby pozycji.
  -- Saldo: gdy mamy liczbę, formatujemy bezpośrednio (parsowanie napisu gubi znak ujemnego salda).
  local money_value = type(money) == "number" and t.number(money)
    or (tostring(money_text or ""):match("(%d[%d%s]*)%s*%$") or ""):gsub("%s+$", "")
  U.set(page.StatMoney.Value, page.StatMoney.Cache, "v", money_value)
  U.set(page.StatTotal.Value, page.StatTotal.Cache, "v", t.number(total_all))
  local n_fit, total_fit = Plan.afford(ranked, money)
  U.set(page.StatFit.Value, page.StatFit.Cache, "v", t.number(total_fit))
  -- Lista ma sztywnych VB.ROWS wierszy: przy większym planie chip pokazuje, ile pozycji nie widać.
  U.set(page.CountChip.Text, page.CountChip.Cache, "n", n_all > #page.Rows
    and t.positions_capped(#page.Rows, n_all) or t.positions(n_all))

  -- Okno (a): wszystko, przycisk aktywny tylko gdy stać (i nic nie jedzie).
  U.set(page.WinAll, cache, "wa", t.win_all(total_all, n_all))
  local afford_all = (type(money) ~= "number" or total_all <= money) and n_all > 0
  page.BuyAll.Enabled = afford_all and flow == nil
  U.set(page.BuyAll.Text, page.BuyAll.Cache, "ba", t.buy_all(n_all, money_text or ""))

  -- Okno (b): na ile stać — ile ulepszeń (po rankingu) mieści się w budżecie.
  page.BuyFit.Enabled = n_fit > 0 and flow == nil
  U.set(page.BuyFit.Text, page.BuyFit.Cache, "bf", t.buy_fit(n_fit))

  -- Chip stanu: przebieg, a przy pustym planie — dlaczego (szczebel/poziom), zamiast milczenia.
  local status = ""
  if flow then status = flow.report or t.running(flow.done or 0, flow.total or 0, flow.spent or 0)
  elseif n_all == 0 and #(entries or {}) > 0 then status = t.empty_hint end
  U.show(page.StateChip.Root, status ~= "")
  U.set(page.StateChip.Text, page.StateChip.Cache, "s", status)
  return page.Plan
end

return VB
