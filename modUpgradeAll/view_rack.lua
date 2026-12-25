-- modUpgradeAll/view_rack.lua: menu jednej szafy w wyglądzie NATYWNEGO menu szafy gry (WBP_DCT_RackService):
-- nagłówek z ikoną szafy, nazwą i plakietką szczebla; chip stanu; karty statystyk (Wydajność, Zasilanie,
-- Saldo); steppery TRYB i GRUPA; „SPRZĘT ⓘ n / N”; lewy rail slotów z dwiema liniami; prawa kolumna
-- z nagłówkiem slotu i kartami części (nazwa, chip wartości, plakietka szczebla, przycisk ceny);
-- pasek opisu pod kursorem; szeroki przycisk ulepszenia szafy. Klocki z ui.lua, kolory i fonty z gry.
-- Hooki ustawia console.lua: page.OnBack/OnPower/OnMode/OnGroup/OnSell/OnBuyNew/OnUpgradeRack.

local U = require("ui")(DCT)
local Infrastructure = require("infrastructure")

local VR = {}

local function fmt_w(n)
  n = tonumber(n) or 0
  return tostring(math.floor(n + 0.5))
end

-- Pobór z jawnym znakiem: „+20 W” / „−30 W” (karta Zasilanie przy najechaniu na część).
local function fmt_w_signed(n)
  n = math.floor((tonumber(n) or 0) + 0.5)
  return (n >= 0 and "+" or "") .. tostring(n) .. " W"
end

VR.RAIL = 12       -- wierszy raila slotów (GPU 4 + RAM 4 + CPU + PSU = 10; zapas na macierze)
VR.CARDS = 14      -- kart części w kolumnie szczegółów
VR.RAIL_WIDTH = 172

-- Buduje stronę. tree: WidgetTree; t: sekcja rack z texts.lua; style: DCT.ui.style().
function VR.build(tree, t, style)
  local page = { Targets = {}, SlotRows = {}, Cards = {}, T = t, Style = style or U.style(), Pick = nil, Cache = {} }
  local function target(c, tip)
    if tip ~= nil then c.Tip = tip end
    page.Targets[#page.Targets + 1] = c
    return c
  end
  local text, hrow, vrow = U.text, U.hrow, U.vrow

  local main = U.new("VerticalBox", tree, "rk")

  -- Nagłówek: wstecz | ikona szafy | nazwa | plakietka szczebla … zasilanie, sprzedaż.
  local head = U.new("HorizontalBox", tree, "rkh")
  page.Back = target(U.button(tree, { glyph = U.glyph("left"), kind = "Secondary", label = t.back, over = false,
    fn = function() if page.OnBack then page.OnBack() end end }),
    { title = t.back, body = t.desc })
  hrow(head, page.Back.Root)
  local tile = U.surface(tree, "Highlight", { radius = 8, padding = { Left = 8, Top = 4, Right = 8, Bottom = 4 }, click = false })
  page.KindIcon = text(tree, U.glyph("rack"), 30, U.color("AccentBright"), "Regular")
  pcall(function() page.KindIcon.Font.FontObject = StaticFindObject("/Game/DCT/UI/Fonts/F_DCT_Icons.F_DCT_Icons") end)
  pcall(function() tile.Widget:SetContent(page.KindIcon) end)
  hrow(head, U.sized(tree, tile.Root, 40, 40), 12)
  page.Title = text(tree, "", 26, U.color("Text"), "Display")
  hrow(head, page.Title, 12)
  page.Tier = U.chip(tree, { variant = "tier", label = "" })
  hrow(head, page.Tier.Root, 12)
  hrow(head, text(tree, "", 15, U.color("TextSubtle")), 0, true)
  page.Power = target(U.button(tree, { glyph = U.glyph("power"), kind = "Ghost", width = 34,
    fn = function() if page.OnPower then page.OnPower() end end }), function(self)
    return self.Powered and { title = t.name_power_off, body = t.tip_power_off }
      or { title = t.name_power_on, body = t.tip_power_on }
  end)
  hrow(head, page.Power.Root, 8)
  page.Sell = target(U.button(tree, { kind = "Danger", label = t.sell, icon = U.glyph("close"),
    fn = function() if page.OnSell then page.OnSell() end end }), { title = t.sell, body = t.tip_sell })
  hrow(head, page.Sell.Root, 8)
  vrow(main, head)

  -- Chip stanu: trwające zapytanie do gry, wynik albo odmowa.
  local chips = U.new("HorizontalBox", tree, "rkc")
  page.StateChip = U.chip(tree, { variant = "status", label = "", icon = U.glyph("clock"), color = U.color("Warning") })
  hrow(chips, page.StateChip.Root)
  page.PowerChip = U.chip(tree, { variant = "status", label = "", icon = U.glyph("bolt"), color = U.color("Danger") })
  hrow(chips, page.PowerChip.Root, 8)
  -- Chipy infrastruktury jak w natywnym menu (czerwone, gdy czegoś brakuje) + „Brak części/projektu”.
  page.InfraPower = U.chip(tree, { variant = "status", label = "", icon = U.glyph("bolt"), color = U.color("Danger") })
  target(page.InfraPower, { title = t.infra_power, body = t.tip_infra_power })
  hrow(chips, page.InfraPower.Root, 8)
  page.InfraAir = U.chip(tree, { variant = "status", label = "", icon = U.glyph("air"), color = U.color("Danger") })
  target(page.InfraAir, { title = t.infra_air, body = t.tip_infra_air })
  hrow(chips, page.InfraAir.Root, 8)
  page.InfraWater = U.chip(tree, { variant = "status", label = "", icon = U.glyph("water"), color = U.color("Danger") })
  target(page.InfraWater, { title = t.infra_water, body = t.tip_infra_water })
  hrow(chips, page.InfraWater.Root, 8)
  page.InfraDrain = U.chip(tree, { variant = "status", label = "", icon = U.glyph("drain"), color = U.color("Danger") })
  target(page.InfraDrain, { title = t.infra_drain, body = t.tip_infra_drain })
  hrow(chips, page.InfraDrain.Root, 8)
  page.InfraNet = U.chip(tree, { variant = "status", label = "", icon = U.glyph("net"), color = U.color("Danger") })
  target(page.InfraNet, { title = t.infra_net, body = t.tip_infra_net })
  hrow(chips, page.InfraNet.Root, 8)
  page.NoParts = U.chip(tree, { variant = "status", label = "", icon = U.glyph("warn"), color = U.color("Warning") })
  hrow(chips, page.NoParts.Root, 8)
  page.NoProject = U.chip(tree, { variant = "status", label = "", icon = U.glyph("project"), color = U.color("TextSubtle") })
  hrow(chips, page.NoProject.Root, 8)
  vrow(main, chips, 8)

  -- Karty statystyk jak w grze: Wydajność, Zasilanie, Saldo.
  local stats = U.new("HorizontalBox", tree, "rks")
  page.StatPerf = target(U.stat(tree, { label = t.stat_perf, icon = U.glyph("chart"), unit = "tok/s",
    color = U.color("AccentBright") }), { title = t.stat_perf, body = t.tip_perf })
  page.StatPower = target(U.stat(tree, { label = t.stat_power, icon = U.glyph("bolt"), unit = "W",
    color = U.color("Text"), fn = function() if page.OnPower then page.OnPower() end end }), function(self)
    return self.Powered and { title = t.name_power_off, body = t.tip_power_off }
      or { title = t.name_power_on, body = t.tip_power_on }
  end)
  page.StatMoney = target(U.stat(tree, { label = t.stat_money, icon = U.glyph("money"), unit = "$",
    color = U.color("Money") }), { title = t.stat_money, body = t.tip_money })
  for i, st in ipairs({ page.StatPerf, page.StatPower, page.StatMoney }) do
    local slot = hrow(stats, st.Root, i > 1 and 8 or 0)
    pcall(function() slot:SetSize({ SizeRule = 1, Value = 1 }) end)
  end
  vrow(main, stats, 10)

  -- Steppery: podpis nad wierszem ‹ [wartość] › (środek = następny, jak w grze).
  local function stepper(label, tip, forward)
    local col = U.new("VerticalBox", tree, "st")
    vrow(col, U.caption(tree, label))
    local line = U.new("HorizontalBox", tree, "stl")
    local prev = target(U.button(tree, { glyph = U.glyph("left"), kind = "Ghost", width = 34,
      pad = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
      fn = function() if page[forward] then page[forward](-1) end end }), tip)
    hrow(line, prev.Root)
    local mid = target(U.button(tree, { kind = "Tab", label = "", fn = function() if page[forward] then page[forward](1) end end }), tip)
    hrow(line, mid.Root, 4, true)
    local nxt = target(U.button(tree, { glyph = U.glyph("right"), kind = "Ghost", width = 34,
      pad = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
      fn = function() if page[forward] then page[forward](1) end end }), tip)
    hrow(line, nxt.Root, 4)
    vrow(col, line, 4)
    return col, mid
  end
  local ctrls = U.new("HorizontalBox", tree, "rkt")
  local mode_col, mode_btn = stepper(t.section_mode, function() return { title = t.mode_name(page.ModeValue), body = t.tip_mode } end, "OnMode")
  local ms = hrow(ctrls, mode_col, 0, true)
  local group_col, group_btn = stepper(t.section_group, function() return { title = t.group_name(page.GroupValue), body = t.tip_group } end, "OnGroup")
  local gs = hrow(ctrls, group_col, 16)
  pcall(function() gs:SetSize({ SizeRule = 0, Value = 150 }) end)
  page.ModeButton, page.GroupButton = mode_btn, group_btn
  vrow(main, ctrls, 12)

  -- „SPRZĘT ⓘ  n / N”.
  local hw = U.new("HorizontalBox", tree, "rkw")
  page.HardwareCaption = U.caption(tree, t.hardware, true)
  hrow(hw, page.HardwareCaption, 0, true)
  page.Count = text(tree, "", 13, U.color("TextSubtle"), "Medium")
  hrow(hw, page.Count)
  vrow(main, hw, 12)

  -- Środek: lewy rail slotów i prawa kolumna, obie przewijane (miejsce na resztę strony).
  local mid = U.new("HorizontalBox", tree, "rkm")
  local rail = U.new("ScrollBox", tree, "rail")     -- przewijany jak karty: kolumna ma sztywną wysokość
  pcall(function() rail:SetClippingEnabled(1) end)   -- i nic nie wypływa poza okno
  for i = 1, VR.RAIL do
    local row = target(U.row(tree, { icon = "", chip = true }), function(self)
      if not self.Slot then return nil end
      return { title = self.Slot.label, body = self.DescText or self.TipText or t.slot_hint }
    end)
    row.LocalAction = true
    row.Action = function(self) if self.Slot then page.Pick = { label = self.Slot.label } end end
    local slot = rail:AddChild(row.Root)
    pcall(function() slot:SetPadding({ Left = 0, Top = i > 1 and 4 or 0, Right = 0, Bottom = 0 }) end)
    page.SlotRows[i] = row
  end
  local rail_slot = hrow(mid, rail, 0, false, 12)
  pcall(function() rail_slot:SetSize({ SizeRule = 0, Value = VR.RAIL_WIDTH }) end)

  local right = U.new("VerticalBox", tree, "rkr")
  -- UWAGA: bez click=false — Visibility 3 (HitTestInvisible) rodzica wyłącza hit-test dzieciom,
  -- co martwiło przycisk „Sprzedaj część” w tym nagłówku (zgłoszenie 2026-12-19).
  local slot_head = U.surface(tree, "Window", { padding = { Left = 14, Top = 10, Right = 14, Bottom = 10 } })
  local hl = U.new("HorizontalBox", tree, "rkh2")
  page.SlotIcon = U.icon(tree, "", 20, U.color("TextSubtle"))
  hrow(hl, page.SlotIcon, 0, false, 8)
  page.SlotTitle = text(tree, "", 15, U.color("Text"), "SemiBold")
  hrow(hl, page.SlotTitle, 0, true)
  page.SlotState = U.chip(tree, { variant = "plain", label = "" })
  hrow(hl, page.SlotState.Root, 8)
  -- Sprzedaż części z zajętego slotu (zwrot PaidCost); schowana przy pustym slocie.
  page.SellPart = target(U.button(tree, { kind = "Danger", label = t.sell_part, icon = U.glyph("close"),
    fn = function() if page.OnSellPart then page.OnSellPart(page.Pick) end end }),
    { title = t.sell_part, body = t.tip_sell_part })
  hrow(hl, page.SellPart.Root, 8)
  pcall(function() slot_head.Widget:SetContent(hl) end)
  vrow(right, slot_head.Root)
  local cards = U.new("ScrollBox", tree, "cards")   -- karty przewijane jak w grze; kolumna ma sztywną wysokość,
  pcall(function() cards:SetClippingEnabled(1) end)  -- więc nic nie wypływa poza okno
  vrow(right, cards, 8, true)
  for i = 1, VR.CARDS do
    local card
    card = U.card(tree, { icon = "", fn = function()
      if page.OnBuyNew and card.Part and card.Slot then page.OnBuyNew(card.Part, card.Rack, card.Slot) end
    end })
    local function card_tip(self)
      if not self.Part then return nil end
      return { title = self.Part.name or self.Part.id or "?", body = self.TipText }
    end
    target(card.Buy, card_tip)
    card.Action = card.Buy.Action
    target(card, card_tip)
    local slot = cards:AddChild(card.Root)
    pcall(function() slot:SetPadding({ Left = 0, Top = 6, Right = 0, Bottom = 0 }) end)
    page.Cards[i] = card
  end
  hrow(mid, right, 0, true)
  vrow(main, mid, 8, true)

  -- Pasek opisu pod kursorem i szeroki przycisk ulepszenia szafy.
  page.TipBar = U.tipbar(tree)
  vrow(main, page.TipBar.Root, 12)
  local foot = U.new("HorizontalBox", tree, "rkf")
  page.UpgradeRack = target(U.button(tree, { kind = "Primary", label = "", icon = U.glyph("up"),
    radius = 12, pad = { Left = 14, Top = 10, Right = 14, Bottom = 10 }, h = 44, over = false,
    fn = function() if page.OnUpgradeRack then page.OnUpgradeRack() end end }), function(self)
    return { title = self.TipTitle or t.upgrade_none, body = self.TipText or t.tip_upgrade_top }
  end)
  hrow(foot, page.UpgradeRack.Root, 0, true)
  vrow(main, foot, 8)

  page.Root = main

  -- Delta poboru przy najechaniu na kartę części: „+20 W” obok bilansu; zielona, gdy projekcja
  -- mieści się w zasilaczu, czerwona gdy przekracza — i wtedy zostaje także po zejściu z karty.
  local function apply_power(base_text, color)
    U.set(page.StatPower.Value, page.StatPower.Cache, "vh", base_text)
    U.tint(page.StatPower.Value, color, page.StatPower.Cache, "vhc")
  end

  function page.ApplyPowerOver()
    if page.PowerOver then
      apply_power((page.PowerBase or "-") .. "  " .. fmt_w_signed(page.PowerOver), U.color("Danger"))
    end
  end

  function page.SetPowerHover(watts)
    watts = tonumber(watts)
    local pickw = tonumber(page.PickWatts) or 0   -- pusty slot: delta względem zera (dokupienie)
    if watts == nil or page.PowerCap == nil then
      if page.PowerOver then return end   -- utrwalone przekroczenie: nie gasimy
      page.PowerHover = nil
      apply_power(page.PowerBase or "", page.PowerColorBase or U.color("Text"))
      return
    end
    local d = watts - pickw
    if page.PowerHover == d then return end
    page.PowerHover = d
    local projected = (tonumber(page.PowerUsed) or 0) - pickw + watts
    local over = projected > page.PowerCap
    page.PowerOver = over and d or nil   -- przekroczenie zostaje na karcie na stałe
    apply_power((page.PowerBase or "-") .. "  " .. fmt_w_signed(d),
      over and U.color("Danger") or U.color("Success"))
  end

  return page
end

-- Wybór slotu potrzebuje już odczytanych danych, bez ponownego skanowania hali.
function VR.redraw_slot(page, deferred)
  local rack, slots, parts = page.LastRack, page.LastSlots, page.LastParts
  if not rack or not slots or not parts then return end
  local t, cache, Uset, Ushow = page.T, page.Cache, U.set, U.show
  page.PendingChecks = {}
  -- Domyślny wybór: pierwszy slot; utrzymanie wyboru po nazwie (kolejność slotów stała).
  local pick = nil
  if page.Pick then
    for _, s in ipairs(slots) do if s.label == page.Pick.label then pick = s end end
    if not pick then page.Pick = nil end
  end
  if not pick and slots[1] then page.Pick = { label = slots[1].label }; pick = slots[1] end
  local pk = pick and pick.label or nil
  if page.PickKey ~= pk then
    page.PickKey, page.PowerOver, page.PowerHover = pk, nil, nil
  end
  page.Pick = pick   -- prawdziwy slot (z part/point): OnSellPart czyta pick.part z page.Pick
  page.PickWatts = (pick and pick.part) and tonumber(pick.part.watts) or nil

  -- Lewy rail: ikona kategorii, nazwa, chip wartości zamontowanej części; opis pod spodem.
  for i, row in ipairs(page.SlotRows) do
    local s = slots[i]
    if s then
      row.Slot, row.Shown, row.Enabled = s, true, true
      Uset(row.Title, row.Cache, "title", s.label or "?")
      row:SetIcon(U.glyph(s.category))
      local part = s.part
      row.TipText = part and (t.param(part.size or 0, t.unit[s.category] or "") .. " · " .. t.tip_swap) or t.slot_hint
      if row.Chip then
        Ushow(row.Chip.Root, part ~= nil)
        if part then
          Uset(row.Chip.Text, row.Chip.Cache, "v", s.category == "cpu"
            and (tostring(part.gpu_limit or "?") .. " GPU")
            or t.param(part.size or 0, t.unit[s.category] or ""))
        end
      end
      Ushow(row.Desc, part ~= nil)
      if part then Uset(row.Desc, row.Cache, "desc", part.name or part.id or "?") end
      if (s.label == (pick and pick.label)) ~= row.Selected then
        row.Selected = s.label == (pick and pick.label)
        row:Paint(row, false)
      end
      Ushow(row.Root, true)
    else
      row.Slot, row.Shown, row.Enabled = nil, false, false
      row.Selected = false
      Ushow(row.Root, false)
    end
  end

  -- Nagłówek slotu: ikona, nazwa i chip stanu (Puste albo zamontowana część z parametrem).
  if pick then
    Uset(page.SlotTitle, cache, "stitle", pick.label or "?")
    Uset(U.content(page.SlotIcon), cache, "sicon", U.glyph(pick.category))
    Uset(page.SlotState.Text, page.SlotState.Cache, "sstate",
      pick.part and ((pick.part.name or "?") .. " · " .. t.param(pick.part.size or 0, t.unit[pick.category] or ""))
        or t.slot_empty)
    Ushow(page.SellPart.Root, pick.part ~= nil)   -- sprzedaż części tylko przy zajętymslocie
    if pick.part then
      local paid = tonumber(pick.part.paid) or 0
      Uset(page.SellPart.Text, page.SellPart.Cache, "sp", paid > 0
        and (t.sell_part .. " · +" .. tostring(math.floor(paid)) .. " $") or t.sell_part)
    end
  else
    Uset(page.SlotTitle, cache, "stitle", "")
    Uset(page.SlotState.Text, page.SlotState.Cache, "sstate", "")
    Ushow(page.SellPart.Root, false)
  end

  -- Karty części dla wybranego slotu (zamontowana poza listą); zajęty slot: cena ze zwrotem.
  local items, old = {}, pick and pick.part or nil
  for _, p in ipairs(pick and parts.shop(pick.category) or {}) do
    if not (old and (old.def == p.def or (old.def_id ~= nil and old.def_id == p.id)
        or (old.id ~= nil and old.id == p.id))) then
      items[#items + 1] = p
    end
  end
  for i, row in ipairs(page.Cards) do
    local p = items[i]
    if p and pick then
      local same_choice = row.Part == p and row.Slot and row.Slot.label == pick.label
      row.Shown, row.Buy.Shown = true, true
      row.Part, row.Slot, row.Rack = p, pick, rack
      row.Buy.Part = p
      local raw = (tonumber(p.cost) or 0) - (old and tonumber(old.paid) or 0)
      local price = t.buy(math.max(raw, 0))
      Uset(row.Name, row.Cache, "name", p.name or p.id or "?")
      row:SetIcon(U.glyph(p.category))
      Uset(row.Chip.Text, row.Chip.Cache, "v", p.category == "cpu"
        and (tostring(p.gpu_limit or "?") .. " GPU")
        or t.param(p.size or 0, t.unit[p.category] or ""))
      Uset(row.Tier.Text, row.Tier.Cache, "t", (p.tier or p.rank) and t.tier_badge(p.tier or p.rank) or "")
      -- Hardware specifications remain useful even if installation is locked or rejected.
      local watts = tonumber(p.watts)
      local detail = (p.name or p.id or "?") .. " · " .. t.param(p.size or 0, t.unit[p.category] or "")
        .. (watts and watts > 0 and (" · " .. fmt_w(watts) .. " W") or "")
        .. (p.category == "cpu" and p.gpu_limit ~= nil and (" · " .. t.gpu_limit(p.gpu_limit)) or "")
        .. (p.category == "gpu" and p.ram ~= nil and (" · " .. t.ram_req(p.ram)) or "")
        .. (p.category == "ctrl" and p.rebuild and p.rebuild > 0 and (" · " .. t.rebuild_time(p.rebuild)) or "")
        .. " · " .. price
      local function validate_card()
        local need = parts.level_lock and parts.level_lock(p.def) or nil
        local ok_v, reason = true, nil
        if need == nil then ok_v, reason = parts.veto(rack.ref, p.def, pick.point) end
        row.Buy.Enabled = ok_v ~= false and need == nil
        row.Enabled = row.Buy.Enabled
        Uset(row.Buy.Text, row.Buy.Cache, "buy", need ~= nil and t.lock_chip(need) or price)
        row.Buy:SetIcon(U.glyph(need ~= nil and "lock" or "plus"))
        row.TipText = detail
        if need ~= nil then
          row.Buy:SetIconColor(U.color("Warning"))
          row.TipText = row.TipText .. " · " .. t.needs_level(need)
        else
          if ok_v == false then
            row.Buy:SetIconColor(U.color("Warning"))
            local storage_tier = tostring(reason):match("^storage_tier:(%d+)$")
            local rack_tier = tostring(reason):match("^rack_tier:(%d+)$")
            local explanation = storage_tier and t.storage_tier(storage_tier)
              or (rack_tier and t.rack_tier(rack_tier))
              or (reason == "storage_slot" and t.storage_slot) or tostring(reason)
            row.TipText = row.TipText .. " · " .. explanation
          elseif raw < 0 then
            -- wymiana na tańszą: nie „+0 $”, tylko ile odzyskasz (jak „+$600” w menu gry)
            Uset(row.Buy.Text, row.Buy.Cache, "buy", "+" .. fmt_w(-raw) .. " $")
            row.Buy:SetIcon(U.glyph("down"))
            row.Buy:SetIconColor(U.color("Success"))
            row.TipText = row.TipText .. " · " .. t.refund_hint
          else
            row.Buy:SetIconColor(U.button_style("Secondary").text)
          end
          row.TipText = row.TipText .. " · " .. t.tip_swap
        end
        row.Buy.TipText = row.TipText
      end
      if deferred then
        -- Podczas zmiany slotu od razu pokaż kartę, ale zakup odblokuj po sprawdzeniu.
        -- Przy okresowym odświeżeniu tej samej karty zachowaj poprzedni stan do czasu kontroli.
        if not same_choice then
          row.Enabled, row.Buy.Enabled = false, false
          Uset(row.Buy.Text, row.Buy.Cache, "buy", price)
          row.Buy:SetIcon(U.glyph("plus"))
          row.TipText = detail
          row.Buy.TipText = detail
        end
        page.PendingChecks[#page.PendingChecks + 1] = validate_card
      else
        validate_card()
      end
      Ushow(row.Root, true)
    else
      row.Shown, row.Buy.Shown = false, false
      row.Part, row.Slot, row.Rack = nil, nil, nil
      row.Buy.Part = nil
      row.TipText, row.Buy.TipText = nil, nil
      row.Enabled, row.Buy.Enabled = false, false
      Ushow(row.Root, false)
    end
  end

end

-- Najwyżej jedna kontrola BuildLimit/poziomu na tick, z aktualnego wyboru.
function VR.step_checks(page)
  local pending = page.PendingChecks
  if pending and #pending > 0 then
    local check = table.remove(pending, 1)
    check()
  end
end

-- Wypełnia stronę danymi szafy. rack: Parts.rack(ref); slots: Parts.slots(ref); entry: wiersz
-- listy; parts: moduł parts.lua; upg: { tier, cost, name } następny stopień szafy albo nil;
-- money_text/status_text: napisy; state: { power, mode, group }; sell_armed: bool.
function VR.fill(page, rack, slots, entry, parts, upg, money_text, status_text, state, sell_armed, deferred)
  local t, cache, Uset, Ushow = page.T, page.Cache, U.set, U.show
  rack = rack or { ref = entry and entry.ref or nil, tier = nil, parts = {} }   -- szafa nieczytelna: nie wywalamy ticka

  Uset(page.Title, cache, "title", entry.name)
  Uset(page.Tier.Text, page.Tier.Cache, "tier", t.tier_badge(entry.mode == "array" and entry.tier or (rack.tier ~= nil and rack.tier or entry.tier or "?"), entry.mode))
  page.Powered = state ~= nil and state.power == true
  page.StatPower.Powered = page.Powered
  page.StatPower:SetColor(page.Powered and U.color("Warning") or U.color("TextMuted"))
  page.Power:SetIconColor(page.Powered and U.color("Text") or U.color("TextMuted"))
  -- Bilans mocy z katalogu: pojemność zasilaczy vs suma poboru zamontowanych części (jak w menu gry).
  local cap, used = nil, 0
  for _, part in ipairs(rack.parts or {}) do
    if part.category == "psu" then cap = (cap or 0) + (tonumber(part.size) or 0)
    else used = used + (tonumber(part.watts) or 0) end
  end
  Uset(page.StatPower.Value, page.StatPower.Cache, "v", cap ~= nil and (fmt_w(used) .. " / " .. fmt_w(cap)) or "-")
  -- Najechanie na kartę części: „845 / 650  +20 W” w zielonym, gdy mieści się w zasilaczu,
  -- czerwonym gdy przekracza; czerwona różnica ZOSTAJE też po zejściu z karty.
  page.StatPower.Cache.vh = nil
  page.PowerBase = cap ~= nil and (fmt_w(used) .. " / " .. fmt_w(cap)) or "-"
  page.PowerCap, page.PowerUsed = cap, used
  page.PowerColorBase = cap == nil and U.color("Danger")
    or (used > cap and U.color("Danger") or (page.Powered and U.color("Warning") or U.color("Text")))
  page.StatPower:SetColor(page.PowerColorBase)
  if page.PowerOver then   -- utrwalone przekroczenie: pokaż ponownie po przeładowaniu fill
    page.ApplyPowerOver()
  end
  page.StatPower.Tip = { title = t.stat_power, body = t.tip_power_watts(used, cap) }
  -- Chipy infra: czerwone, gdy brak źródła albo throttling; chipy „Brak części/projektu” jak w grze.
  local infra = state or {}
  local function infra_chip(chip, cond, label, color)
    Ushow(chip.Root, cond == true)
    if cond == true then
      Uset(chip.Text, chip.Cache, "l", label)
      U.tint(chip.Text, color, chip.Cache, "tc")
    else
      chip.Cache.l = nil   -- ukryty: test offline czyta cache, nie widoczność
    end
  end
  local tf = infra.tf
  -- JEDEN chip zasilania jak w natywnym menu: brak źródła > brak PSU > za mało mocy.
  local power_issue = nil
  if infra.power_src == "None" or (tf ~= nil and (tf.power or 1) < 1) then
    power_issue = t.infra_power
  elseif cap == nil then
    power_issue = t.power_missing
  elseif used > cap then
    power_issue = t.power_low
  end
  Ushow(page.PowerChip.Root, power_issue ~= nil)
  if power_issue ~= nil then
    Uset(page.PowerChip.Text, page.PowerChip.Cache, "pw", power_issue)
    page.PowerChip:SetIconColor(U.color("Danger"))
    U.tint(page.PowerChip.Text, U.color("Danger"), page.PowerChip.Cache, "tcol")
  else
    page.PowerChip.Cache.pw = nil   -- ukryty: test offline czyta cache
  end
  infra_chip(page.InfraPower, false, t.infra_power, U.color("Danger"))   -- scalony z chipem zasilania wyżej
  local air, water, drain = Infrastructure.cooling_issues(entry, infra)
  infra_chip(page.InfraAir, air, t.infra_air, U.color("Danger"))
  infra_chip(page.InfraWater, water, t.infra_water, U.color("Danger"))
  infra_chip(page.InfraDrain, drain, t.infra_drain, U.color("Danger"))
  infra_chip(page.InfraNet, infra.data_src == "None" or infra.outage == true
    or (tf ~= nil and (tf.net or 1) < 1), t.infra_net, U.color("Danger"))
  infra_chip(page.NoParts, #(rack.parts or {}) == 0, t.no_parts, U.color("Warning"))
  infra_chip(page.NoProject, entry.mode ~= "array" and infra.mode == 0 and infra.project ~= nil and infra.project < 0, t.no_project, U.color("TextSubtle"))
  Uset(page.Sell.Text, page.Sell.Cache, "sell", sell_armed and t.sell_confirm or t.sell)
  local money_value = tostring(money_text or ""):match("(%d[%d%s]*)%s*%$") or tostring(money_text or "")
  Uset(page.StatMoney.Value, page.StatMoney.Cache, "v", (money_value:gsub("%s+$", "")))

  -- Chip stanu: kolor i ikona wg rodzaju komunikatu.
  local status = status_text and tostring(status_text) or ""
  if parts.degraded ~= nil then status = t.mount_off end
  Ushow(page.StateChip.Root, status ~= "")
  if status ~= "" then
    local kind = t.status_kind(status) or "busy"   -- busy: czekanie na grę, done: wykonane, bad: odmowa
    local color = kind == "bad" and U.color("Danger") or (kind == "done" and U.color("Success") or U.color("Warning"))
    Uset(page.StateChip.Text, page.StateChip.Cache, "s", status)
    page.StateChip:SetIcon(U.glyph(kind == "busy" and "clock" or (kind == "bad" and "alert" or "check")))
    page.StateChip:SetIconColor(color)
    U.tint(page.StateChip.Text, color, page.StateChip.Cache, "tcol")
  end

  -- Tryb i grupa.
  local mode = state ~= nil and tonumber(state.mode) or 0
  local group = state ~= nil and tonumber(state.group) or 0
  page.ModeValue, page.GroupValue = mode, group
  Uset(page.ModeButton.Text, page.ModeButton.Cache, "m", t.mode_name(mode))
  page.ModeButton:SetIcon(t.mode_icon(mode))
  Uset(page.GroupButton.Text, page.GroupButton.Cache, "g", t.group_name(group))
  page.GroupButton:SetIcon(t.group_icon(group))

  -- Wydajność i zajętość slotów.
  local tokens = nil
  if entry and entry.tokens ~= nil then tokens = entry.tokens
  elseif parts.tokens and rack.ref ~= nil then tokens = parts.tokens(rack.ref) end
  if entry.mode == "array" then
    local capacity = parts.storage_capacity and parts.storage_capacity(rack) or 0
    Uset(page.StatPerf.Label, page.StatPerf.Cache, "label", t.storage_capacity)
    Uset(page.StatPerf.Unit, page.StatPerf.Cache, "unit", t.storage_unit)
    Uset(page.StatPerf.Value, page.StatPerf.Cache, "v", t.number(capacity))
    page.StatPerf.Tip = { title = t.storage_capacity, body = t.storage_capacity }
    Uset(page.KindIcon, cache, "kind", U.glyph("array"))
  else
    Uset(page.StatPerf.Label, page.StatPerf.Cache, "label", t.stat_perf)
    Uset(page.StatPerf.Unit, page.StatPerf.Cache, "unit", "tok/s")
    Uset(page.StatPerf.Value, page.StatPerf.Cache, "v", t.number(tokens))
    page.StatPerf.Tip = { title = t.stat_perf, body = t.tip_perf }
    Uset(page.KindIcon, cache, "kind", U.glyph("rack"))
  end
  slots = slots or {}
  local used = 0
  for _, s in ipairs(slots) do if s.part ~= nil then used = used + 1 end end
  Uset(page.Count, cache, "count", used .. " / " .. #slots)

  page.LastRack, page.LastSlots, page.LastParts = rack, slots, parts
  VR.redraw_slot(page, deferred)

  -- Ulepszenie samej szafy: przycisk i opis, co da następny szczebel.
  if upg and upg.locked ~= nil then
    -- ulepszenie szafy zablokowane poziomem firmy (jak „Wymaga poziomu N (Pre-Seed)” w menu gry)
    page.UpgradeRack.Enabled = false
    page.UpgradeRack.TipTitle = t.upgrade(upg.tier, upg.cost, entry.mode)
    page.UpgradeRack.TipText = t.tip_upgrade(upg.tier, upg.name, upg.cost) .. " · " .. t.needs_level(upg.locked)
    Uset(page.UpgradeRack.Text, page.UpgradeRack.Cache, "upg", t.needs_level(upg.locked))
    page.UpgradeRack:SetIcon(U.glyph("lock"))
    page.UpgradeRack:SetIconColor(U.color("Warning"))
  elseif upg then
    page.UpgradeRack.Enabled = true
    page.UpgradeRack.TipTitle = t.upgrade(upg.tier, upg.cost, entry.mode)
    page.UpgradeRack.TipText = t.tip_upgrade(upg.tier, upg.name, upg.cost)
    Uset(page.UpgradeRack.Text, page.UpgradeRack.Cache, "upg", t.upgrade(upg.tier, upg.cost, entry.mode))
    page.UpgradeRack:SetIcon(U.glyph("up"))
    page.UpgradeRack:SetIconColor(U.button_style("Primary").text)
  else
    page.UpgradeRack.Enabled = false
    page.UpgradeRack.TipTitle, page.UpgradeRack.TipText = t.upgrade_none, t.tip_upgrade_top
    Uset(page.UpgradeRack.Text, page.UpgradeRack.Cache, "upg", t.upgrade_none)
  end
end

return VR
