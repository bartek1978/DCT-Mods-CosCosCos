-- modUpgradeAll/view_list.lua: strona zakładki — lista szaf i macierzy dyskowych w wyglądzie gry
-- (wiersze jak karty menu szafy: pole zaznaczenia, ikona, nazwa, druga linia opisu, plakietka szczebla,
-- chip tok/s). Klik wiersza otwiera menu tej szafy (view_rack); pole przy wierszu zaznacza szafę
-- do zbiorczego ulepszenia; przycisk otwiera panel zbiorczy (view_bulk).

local U = require("ui")(DCT)
local Infrastructure = require("infrastructure")

local View = {}

View.ROWS = 10            -- wierszy na stronę listy

-- Buduje stronę listy. tree: WidgetTree strony; t: sekcja console z texts.lua; style: DCT.ui.style().
-- Hooki ustawia console.lua: page.OpenRack(entry), page.OnBulk(entries).
function View.build(tree, t, style)
  local page = { Targets = {}, Rows = {}, Checked = {}, Selected = nil, T = t,
    Style = style or U.style(), First = 1, Count = 0, Cache = {} }
  local text, hrow, vrow = U.text, U.hrow, U.vrow

  local main = U.new("VerticalBox", tree, "ls")

  -- Chip stanu (wybrane szafy) i karty statystyk.
  local chips = U.new("HorizontalBox", tree, "lsc")
  page.StateChip = U.chip(tree, { variant = "status", label = "", icon = U.glyph("info"), color = U.color("Warning") })
  hrow(chips, page.StateChip.Root)
  vrow(main, chips, 0)
  local stats = U.new("HorizontalBox", tree, "lss")
  page.StatMoney = U.stat(tree, { label = t.stat_money, icon = U.glyph("money"), unit = "$", color = U.color("Money") })
  page.StatCount = U.stat(tree, { label = t.stat_count, icon = U.glyph("rack"), unit = "", color = U.color("Text") })
  page.StatPerf = U.stat(tree, { label = t.stat_perf, icon = U.glyph("chart"), unit = "tok/s", color = U.color("AccentBright") })
  for i, st in ipairs({ page.StatMoney, page.StatCount, page.StatPerf }) do
    local slot = hrow(stats, st.Root, i > 1 and 8 or 0)
    pcall(function() slot:SetSize({ SizeRule = 1, Value = 1 }) end)
  end
  vrow(main, stats, 8)

  -- Wiersze listy: karta z polem zaznaczenia, ikoną, nazwą, opisem i chipem tok/s.
  local inset = U.panel("Inset")
  for i = 1, View.ROWS do
    local row = { Cache = {}, Shown = true, Enabled = true }

    -- Pole zaznaczenia wielokrotnego: kwadrat 28×28; zaznaczone = akcent z ptaszkiem.
    local mark = U.icon(tree, U.glyph("check"), 16, U.color("TextOnBright"))
    pcall(function() mark:SetVisibility(1) end)
    local box = U.box(tree, inset.fill, inset.outline, U.size("ChipRadius"), 1, { Left = 0, Top = 0, Right = 0, Bottom = 0 })
    pcall(function()
      box:SetContent(mark)
      box:SetHorizontalAlignment(2)
      box:SetVerticalAlignment(2)
      box:SetVisibility(0)
    end)
    local check_holder = U.sized(tree, box, 28, 28)

    local line = U.new("HorizontalBox", tree, "lrow")
    hrow(line, check_holder, 0, false, 12)
    local col = U.new("VerticalBox", tree, "lcol")
    local top = U.new("HorizontalBox", tree, "ltop")
    row.Icon = U.icon(tree, U.glyph("rack"), 20, U.color("AccentBright"))
    hrow(top, row.Icon, 0, false, 8)
    row.Name = text(tree, "", 15, U.color("Text"), "SemiBold")
    hrow(top, row.Name, 0, true)
    row.Tier = U.chip(tree, { variant = "tier", label = "" })
    hrow(top, row.Tier.Root, 8)
    row.Group = U.chip(tree, { variant = "value", label = "" })   -- litera grupy albo „—”
    hrow(top, row.Group.Root, 6)
    row.Mode = U.chip(tree, { variant = "tier", label = "" })     -- Projekty / Kopanie
    hrow(top, row.Mode.Root, 6)
    vrow(col, top)
    row.Detail = text(tree, "", 15, U.color("TextSubtle"), "Regular")
    vrow(col, row.Detail, 2)
    -- Chipy problemów jak w menu szafy (Zasilanie/Powietrze/Sieć, Zasilacz przeciążony, Brak projektu):
    -- puste środkowe pole wiersza = miejsce na te same komunikaty, co w szczegółach (zgłoszenie 22:50).
    row.Chips = {}
    local chl = U.new("HorizontalBox", tree, "lch")
    for j, spec in ipairs({ { "bolt", "Danger" }, { "air", "Danger" }, { "net", "Danger" },
      { "bolt", "Warning" }, { "warn", "Warning" }, { "project", "TextSubtle" },
      { "water", "Danger" }, { "drain", "Danger" } }) do
      local c = U.chip(tree, { variant = "status", label = "", icon = U.glyph(spec[1]),
        color = U.color(spec[2]) })
      row.Chips[j] = c
      hrow(chl, c.Root, j > 1 and 6 or 0)
    end
    vrow(col, chl, 4)
    hrow(line, col, 0, true)
    row.Tokens = U.chip(tree, { variant = "value", label = "" })   -- bez ikony: „~-” myliło się z wyborem grupy
    hrow(line, row.Tokens.Root, 12)

    local surf = U.surface(tree, "Inset", { over_kind = "Window", padding = { Left = 10, Top = 8, Right = 10, Bottom = 8 } })
    pcall(function() surf.Widget:SetContent(line) end)
    row.Root, row.Box, row.Mark, row.Widget = surf.Root, box, mark, surf.Widget
    row.Action = function(self)
      if self.Entry == nil or self.Entry.id == nil then return end
      page.Selected, page.SelectedEntry = self.Entry.id, self.Entry
      if page.OpenRack then page.OpenRack(self.Entry) end
    end
    row.LocalAction = true
    row.BoxAction = function(self)
      if self.Entry and self.Entry.id ~= nil then
        page.Checked[self.Entry.id] = not page.Checked[self.Entry.id]
      end
    end
    row.Paint = function(self, hovered)
      surf:SetOver(hovered == true)
      surf:SetFill(hovered and U.M.hover_fill or inset.fill)
      local checked = self.Entry ~= nil and self.Entry.id ~= nil and page.Checked[self.Entry.id] == true
      local fill = checked and U.color("Accent") or (hovered and U.button_style("Ghost").hover or inset.fill)
      if self._fill ~= fill or self._checked ~= checked then
        self._fill, self._checked = fill, checked
        pcall(function() self.Box:SetBrushColor(fill) end)
        U.show(self.Mark, checked)
      end
    end
    row.Tip = function(self)
      if not self.Entry then return nil end
      return { title = self.Entry.name, body = self.TipText or t.hint }
    end
    vrow(main, surf.Root, 6)
    page.Rows[i] = row
    page.Targets[#page.Targets + 1] = row
  end

  -- Pager i przycisk zbiorczy.
  local pager = U.new("HorizontalBox", tree, "lpg")
  page.Prev = U.button(tree, { glyph = U.glyph("left"), kind = "Ghost", width = 34,
    pad = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
    fn = function() page.First = math.max(1, page.First - View.ROWS) end })
  hrow(pager, page.Prev.Root)
  page.PageText = text(tree, "", 15, U.color("TextSubtle"), "Medium")
  hrow(pager, page.PageText, 12, false, 12)
  page.Next = U.button(tree, { glyph = U.glyph("right"), kind = "Ghost", width = 34,
    pad = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
    fn = function()
      if page.First + View.ROWS <= (page.Count or 0) then page.First = page.First + View.ROWS end
    end })
  hrow(pager, page.Next.Root)
  hrow(pager, text(tree, "", 15, U.color("TextSubtle")), 0, true)
  page.Bulk = U.button(tree, { kind = "Secondary", label = t.upgrade_all .. " - " .. (t.coming_soon or "Coming soon"),
    icon = U.glyph("up"), over = false })
  page.Bulk.Enabled = false
  local warning = U.color("Warning")
  page.Bulk.Fill = U.with_a(warning, 0.20)
  page.Bulk:Paint(false)
  U.tint(page.Bulk.Text, warning, page.Bulk.Cache, "coming_soon")
  page.Bulk:SetIconColor(warning)
  page.Bulk.Tip = { title = t.upgrade_all, body = t.coming_soon or "Coming soon" }
  hrow(pager, page.Bulk.Root)
  page.Prev.LocalAction, page.Next.LocalAction = true, true
  for _, c in ipairs({ page.Prev, page.Next, page.Bulk }) do page.Targets[#page.Targets + 1] = c end
  vrow(main, pager, 10)

  page.TipBar = U.tipbar(tree)
  vrow(main, page.TipBar.Root, 10)
  page.Root = main
  return page
end

-- Wypełnia stronę danymi. rows: z Plan.rows; money: liczba; t_rack: sekcja rack (etykiety trybu/grupy).
function View.fill(page, rows, money, t_rack)
  local t, cache = page.T, page.Cache
  local inset = U.panel("Inset")
  page.RowsData, page.Money, page.RackTexts = rows, money, t_rack
  page.Count = #rows
  if page.First > #rows then page.First = math.max(1, (math.ceil(#rows / View.ROWS) - 1) * View.ROWS + 1) end
  local modes = { rack = t.mode_rack, array = t.mode_array }
  local checked_n, tokens = 0, 0
  for _, r in ipairs(rows) do
    if r.id ~= nil and page.Checked[r.id] then checked_n = checked_n + 1 end
    if r.tokens ~= nil then tokens = tokens + (tonumber(r.tokens) or 0) end
  end
  -- Saldo z liczby, gdy ją mamy (parsowanie gotowego napisu gubi znak ujemnego salda).
  local money_value = type(money) == "number" and t.number(money)
    or (tostring(t.yours(money)):match("(%d[%d%s]*)%s*%$") or ""):gsub("%s+$", "")
  U.set(page.StatMoney.Value, page.StatMoney.Cache, "v", money_value)
  U.set(page.StatCount.Value, page.StatCount.Cache, "v", t.number(#rows))
  U.set(page.StatPerf.Value, page.StatPerf.Cache, "v", t.number(tokens))
  for i, row in ipairs(page.Rows) do
    local e = rows[page.First + i - 1]
    row.Entry = e
    if e then
      local kind = modes[e.mode] or tostring(e.mode)
      U.set(row.Name, row.Cache, "n", e.name)
      U.set(U.content(row.Icon), row.Cache, "ic", U.glyph(e.mode == "array" and "array" or "rack"))
      U.set(row.Tier.Text, row.Tier.Cache, "t", t.tier_badge(e.tier or "?", e.mode))
      local group = e.group ~= nil and e.group ~= "" and (" · " .. tostring(e.group)) or ""
      U.set(row.Detail, row.Cache, "d", kind .. group)
      local metric = e.tokens ~= nil and (t.number(e.tokens) .. " tok/s") or t.tokens_none
      if e.mode == "array" and e.storage ~= nil and t_rack then
        metric = t.number(e.storage) .. " " .. t_rack.storage_unit
      end
      U.set(row.Tokens.Text, row.Tokens.Cache, "k", metric)
      if t_rack and row.Group then
        local st = e.state or {}
        U.set(row.Group.Text, row.Group.Cache, "g", t_rack.group_short(st.group))
        local g = tonumber(st.group) or 0
        U.tint(row.Group.Text, g >= 1 and U.color("AccentBright") or U.color("TextMuted"), row.Group.Cache, "gcol")
        U.set(row.Mode.Text, row.Mode.Cache, "m", t_rack.mode_short(st.mode))
      end
      row.TipText = e.name .. " · " .. kind .. group .. (e.tokens ~= nil and (" · " .. t.number(e.tokens) .. " tok/s") or "")
        .. (e.mode == "array" and e.storage ~= nil and t_rack and (" · " .. metric) or "")
        .. " · " .. t.tip_row
      -- Te same problemy, co w szczegółach szafy (stan doklejany w console.Refresh).
      if t_rack and row.Chips then
        local st = e.state or {}
        local tf = st.tf
        local function chip(j, cond, label)
          local c = row.Chips[j]
          U.show(c.Root, cond == true)
          if cond == true then U.set(c.Text, c.Cache, "l", label) else c.Cache.l = nil end
        end
        chip(1, st.power_src == "None" or (tf ~= nil and (tf.power or 1) < 1 and st.power_src == nil),
          t_rack.infra_power)
        local air, water, drain = Infrastructure.cooling_issues(e, st)
        chip(2, air, t_rack.infra_air)
        chip(7, water, t_rack.infra_water)
        chip(8, drain, t_rack.infra_drain)
        chip(3, st.data_src == "None" or st.outage == true or (tf ~= nil and (tf.net or 1) < 1),
          t_rack.infra_net)
        chip(4, st.power_src ~= nil and st.power_src ~= "None" and tf ~= nil and (tf.power or 1) < 1,
          t_rack.power_low)
        chip(5, e.parts_n ~= nil and e.parts_n == 0, t_rack.no_parts)
        chip(6, e.mode ~= "array" and st.mode == 0 and st.project ~= nil and st.project < 0, t_rack.no_project)
      end
      row.Shown = true
      U.show(row.Root, true)
    else
      row.Shown = false
      U.set(row.Name, row.Cache, "n", "")
      U.set(row.Detail, row.Cache, "d", i == 1 and t.empty or "")
      U.set(row.Tier.Text, row.Tier.Cache, "t", "")
      U.set(row.Tokens.Text, row.Tokens.Cache, "k", "")
      row.TipText = nil
      if row.Chips then
        for _, c in ipairs(row.Chips) do U.show(c.Root, false); c.Cache.l = nil end
      end
      U.show(row.Root, i == 1 and #rows == 0)
    end
  end
  local last = math.min(page.First + View.ROWS - 1, #rows)
  U.set(page.PageText, cache, "p", #rows == 0 and "" or t.page(page.First, last, #rows))
  local status = ""
  if checked_n > 0 then status = t.selected_many(checked_n, #rows)
  elseif page.SelectedEntry then status = t.selected_one(page.SelectedEntry.name) end
  U.show(page.StateChip.Root, status ~= "")
  U.set(page.StateChip.Text, page.StateChip.Cache, "s", status)
  page.Prev.Enabled = page.First > 1
  page.Next.Enabled = last < #rows
  page.Bulk.Enabled = false
end

function View.redraw(page)
  if page.RowsData then View.fill(page, page.RowsData, page.Money, page.RackTexts) end
end

-- Zaznaczone wiersze (do panelu zbiorczego).
function View.selection(page)
  local out = {}
  for _, row in ipairs(page.Rows or {}) do
    local e = row.Entry
    if e and e.id ~= nil and page.Checked[e.id] then out[#out + 1] = e end
  end
  return out
end

return View
