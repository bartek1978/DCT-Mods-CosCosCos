-- modUpgradeAll/ui.lua: klocki interfejsu w wyglądzie gry DataCenter Tycoon.
-- Wszystko zmierzone w natywnym menu szafy (MyFirstMod/rack-menu-spec.md, 2026-12-19): kolory, fonty
-- i rozmiary z DCT.ui.style() (asset DA_DCT_UIStyle: mapy panels/buttons), ikony to znaki fontu gry
-- F_DCT_Icons. Czego w tym buildzie gry nie da się zrobić: tooltipa przy kursorze (brak odczytu
-- pozycji myszy) i zmiany obrysu ramki po pokazaniu widgetu — stan obrysu jest nakładką drugiego
-- Bordera, a opis elementu pod kursorem pokazuje pasek na dole strony (U.tipbar).
-- Moduł jest funkcją DCT, żeby dało się go załadować też w stanie mostka MCP (tam DCT przekazuje się jawnie).

local function make(D)
  local U = {}
  local count = 0
  local visibility = setmetatable({}, { __mode = "k" })
  local icon_content = setmetatable({}, { __mode = "k" })

  local CLEAR = { R = 0, G = 0, B = 0, A = 0 }
  local PANEL_KIND = { Window = 0, Card = 1, Inset = 2, Highlight = 3, Gold = 4, Lab = 5, Success = 6, Bar = 7, Hud = 8 }
  local BUTTON_KIND = { Primary = 0, Secondary = 1, Tab = 2, Lab = 3, Success = 4, Danger = 5, Ghost = 6, Segment = 7 }
  -- Wartości assetu stylu z gry 1.0.2 (zrzut _style_dump.txt), używane gdyby mapa nie była czytelna.
  local FALLBACK_PANEL = {
    [0] = { fill = { R = 0.0030, G = 0.0091, B = 0.0273, A = 0.88 }, outline = { R = 0.0284, G = 0.1981, B = 1, A = 0.59 }, width = 1.5 },
    [1] = { fill = { R = 0.0027, G = 0.0075, B = 0.0212, A = 0.84 }, outline = { R = 0.0232, G = 0.1144, B = 0.3916, A = 0.47 }, width = 1.0 },
    [2] = { fill = { R = 0.0044, G = 0.0137, B = 0.0395, A = 0.86 }, outline = { R = 0.0212, G = 0.0802, B = 0.2623, A = 0.39 }, width = 1.0 },
    [3] = { fill = { R = 0.0037, G = 0.0343, B = 0.1384, A = 0.92 }, outline = { R = 0.0513, G = 0.5149, B = 1, A = 1 }, width = 1.5 },
    [6] = { fill = { R = 0.0024, G = 0.0252, B = 0.0144, A = 0.88 }, outline = { R = 0.0343, G = 0.6514, B = 0.1878, A = 0.82 }, width = 1.5 },
  }
  local FALLBACK_BUTTON = {
    [0] = { fill = { R = 0.0030, G = 0.2307, B = 1, A = 1 }, hover = { R = 0.0052, G = 0.2016, B = 0.9131, A = 1 },
      outline = { R = 0.1559, G = 0.5520, B = 1, A = 1 }, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
    [1] = { fill = { R = 0.0052, G = 0.0160, B = 0.0482, A = 0.94 }, hover = { R = 0.0091, G = 0.0369, B = 0.1221, A = 0.98 },
      outline = { R = 0.0273, G = 0.1070, B = 0.3231, A = 0.78 }, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
    [2] = { fill = { R = 0.0040, G = 0.0123, B = 0.0369, A = 0.92 }, hover = { R = 0.0091, G = 0.0369, B = 0.1221, A = 0.96 },
      outline = { R = 0.0273, G = 0.1070, B = 0.3231, A = 0.67 }, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
    [4] = { fill = { R = 0.0080, G = 0.3050, B = 0.0802, A = 1 }, hover = { R = 0.0130, G = 0.4564, B = 0.1170, A = 1 },
      outline = { R = 0.1022, G = 0.7913, B = 0.3050, A = 1 }, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
    [5] = { fill = { R = 0.4020, G = 0.0343, B = 0.0296, A = 1 }, hover = { R = 0.6105, G = 0.0578, B = 0.0482, A = 1 },
      outline = { R = 1, G = 0.2232, B = 0.1878, A = 1 }, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
    [6] = { fill = CLEAR, hover = { R = 0.0212, G = 0.1559, B = 0.7157, A = 0.20 }, outline = CLEAR, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
    [7] = { fill = { R = 0.0030, G = 0.2307, B = 1, A = 0.28 }, hover = { R = 0.0030, G = 0.2307, B = 1, A = 0.43 },
      outline = { R = 0.1095, G = 0.4508, B = 1, A = 0.84 }, text = { R = 0.95, G = 0.97, B = 1, A = 1 } },
  }
  local FALLBACK_COLOR = {
    Text = { R = 0.888, G = 0.922, B = 1, A = 1 }, TextSubtle = { R = 0.402, G = 0.491, B = 0.644, A = 1 },
    TextMuted = { R = 0.238, G = 0.296, B = 0.413, A = 1 }, Accent = { R = 0.003, G = 0.231, B = 1, A = 1 },
    AccentBright = { R = 0.051, G = 0.515, B = 1, A = 1 }, Success = { R = 0.034, G = 0.651, B = 0.188, A = 1 },
    Warning = { R = 1, G = 0.552, B = 0.047, A = 1 }, Danger = { R = 1, G = 0.156, B = 0.156, A = 1 },
    Money = { R = 0.051, G = 0.831, B = 0.352, A = 1 },
    -- tekst na jasnym akcencie: ciemny #040E1E (rack-menu-spec.md §3); sRGB->liniowe jak wyżej
    TextOnBright = { R = 0.0012, G = 0.0044, B = 0.0130, A = 1 },
  }
  local FALLBACK_SIZE = {
    CornerRadius = 12, SmallCornerRadius = 8, ChipRadius = 6, ControlHeight = 44, ControlHeightSmall = 34,
    SpaceM = 12, SpaceL = 16, SpaceXL = 24, PageTitleSize = 24, BodySize = 17, SmallSize = 15, CaptionSize = 13,
  }

  -- Zmierzone w menu, a nieobecne w asscie stylu (wartości liniowe).
  U.M = {
    fill_dark = { R = 0.003, G = 0.009, B = 0.027, A = 1 },      -- tło paneli: rail, nagłówek slotu, stopka, tooltip
    value_fill = { R = 0.008, G = 0.082, B = 0.200, A = 0.75 },  -- chip wartości („2 GPU”)
    value_outline_a = 0.40,
    tier_fill = { R = 0.004, G = 0.009, B = 0.027, A = 1 },      -- plakietka szczebla („T1”)
    tier_outline = { R = 0.016, G = 0.042, B = 0.122, A = 1 },
    status_fill = { R = 0.160, G = 0.088, B = 0.009, A = 0.75 }, -- chip stanu
    status_outline_a = 0.40,
    hover_fill = { R = 0.0091, G = 0.0369, B = 0.1221, A = 0.96 }, -- jaśniejszy granat po najechaniu (jak przycisk Tab)
  }

  -- Ikony gry: znaki prywatnego obszaru fontu F_DCT_Icons (odczytane z arkusza glifów 2026-12-19).
  U.GLYPH = {
    cpu = 0xE322, gpu = 0xE30D, ram = 0xE8EC, psu = 0xE1A3, drive = 0xE875, ctrl = 0xE322, water = 0xEFD8, drain = 0xEFD8, array = 0xE875, rack = 0xE1A1,
    power = 0xE8AC, bolt = 0xEA0B, money = 0xE850, pencil = 0xE3C9, lock = 0xE897, unlock = 0xE898,
    plus = 0xE145, up = 0xE5D8, down = 0xE5DB, left = 0xE5CB, right = 0xE5CC, close = 0xE5CD, check = 0xE5CA,
    -- air/water/drain celowo jeden glif 0xEFD8 (kropla): arkusz glifów gry 1.0.2 nie ma osobnych
    -- znaków dla powietrza i odpływu; rozróżniają tylko napisy chipów (view_list, view_rack).
    warn = 0xE002, alert = 0xE000, air = 0xEFD8, net = 0xEB2F, project = 0xEB9B, info = 0xE88E,
    cloud = 0xE2BD, platform = 0xE322, clock = 0xE8B5, home = 0xE88A, list = 0xE1DB, chart = 0xE6E1, settings = 0xE031,
  }

  function U.valid(o)
    local ok, r = pcall(function() return o ~= nil and D.valid(o) == true end)
    return ok and r == true
  end

  function U.new(class, outer, tag)
    count = count + 1
    local o = StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer,
      FName("UpgradeConsole_ui" .. tostring(tag or "") .. "_" .. count))
    if not U.valid(o) then error("could not create " .. class, 0) end
    return o
  end

  function U.with_a(c, a) return { R = c.R, G = c.G, B = c.B, A = a } end

  function U.style() return D.ui.style() end

  function U.color(name)
    local s = U.style()
    return s[name] or FALLBACK_COLOR[name] or FALLBACK_COLOR.Text
  end

  function U.size(name)
    local s = U.style()
    local n = s[name]
    if type(n) == "number" then return n end
    return FALLBACK_SIZE[name] or 12
  end

  -- Panel gry wg rodzaju: { fill, outline, width }.
  function U.panel(kind)
    local s = U.style()
    local p = s.panels and s.panels[PANEL_KIND[kind] or 0]
    if type(p) == "table" and type(p.fill) == "table" and type(p.outline) == "table" and type(p.width) == "number" then
      return { fill = p.fill, outline = p.outline, width = p.width }
    end
    return FALLBACK_PANEL[PANEL_KIND[kind] or 0] or FALLBACK_PANEL[0]
  end

  -- Przycisk gry wg rodzaju: { fill, hover, outline, text }.
  function U.button_style(kind)
    local s = U.style()
    local b = s.buttons and s.buttons[BUTTON_KIND[kind] or 0]
    if type(b) == "table" and type(b.fill) == "table" and type(b.hover) == "table" and type(b.outline) == "table" then
      local text = type(b.text) == "table" and b.text or FALLBACK_COLOR.Text
      return { fill = b.fill, hover = b.hover, outline = b.outline, text = text }
    end
    return FALLBACK_BUTTON[BUTTON_KIND[kind] or 0] or FALLBACK_BUTTON[1]
  end

  -- Zaokrąglona ramka gry (Border); fill jest kolorem pędzla, więc SetBrushColor zmienia ją w locie.
  function U.box(tree, fill, outline, radius, width, padding)
    return D.ui.box(tree, fill, outline, radius or 12, width or 1, padding or { Left = 0, Top = 0, Right = 0, Bottom = 0 })
  end

  -- Tekst w foncie gry. wrap = true: zawijanie w szerokość.
  function U.text(tree, value, size, color, face, wrap)
    local t = D.ui.text(tree, tostring(value), size or 15, color, face)
    if wrap then pcall(function() t:SetAutoWrapText(true) end) end
    return t
  end

  -- Ikona gry: glif fontu F_DCT_Icons w kwadracie box × box (rozmiar glifu = 0,75 boku, jak w grze).
  function U.icon(tree, glyph, box, color)
    local t = D.ui.text(tree, glyph or "", math.floor((box or 16) * 0.75 + 0.5), color, "Regular")
    pcall(function() t.Font.FontObject = StaticFindObject("/Game/DCT/UI/Fonts/F_DCT_Icons.F_DCT_Icons") end)
    local w = U.new("SizeBox", tree, "ic")
    pcall(function() w:SetWidthOverride(box or 16) end)
    pcall(function() w:SetHeightOverride(box or 16) end)
    pcall(function() w:SetContent(t) end)
    icon_content[w] = t
    return w
  end

  function U.glyph(name) return utf8.char(U.GLYPH[name] or U.GLYPH.info) end

  function U.sized(tree, child, width, height)
    local b = U.new("SizeBox", tree, "sz")
    if width then pcall(function() b:SetWidthOverride(width) end) end
    if height then pcall(function() b:SetHeightOverride(height) end) end
    pcall(function() b:SetContent(child) end)
    return b
  end

  -- Slot poziomego pudełka: left = odstep z lewej, fill = zajmuje wolną szerokość, right = odstep z prawej.
  function U.hrow(row, child, left, fill, right)
    local slot = row:AddChildToHorizontalBox(child)
    if slot then
      pcall(function()
        slot:SetPadding({ Left = left or 0, Top = 0, Right = right or 0, Bottom = 0 })
        slot:SetVerticalAlignment(2)
        if fill then slot:SetSize({ SizeRule = 1, Value = 1 }) end
      end)
    end
    return slot
  end

  -- Slot pionowego pudełka: top = odstep z góry, fill = zajmuje wolną wysokość.
  function U.vrow(col, child, top, fill)
    local slot = col:AddChildToVerticalBox(child)
    if slot then
      pcall(function()
        slot:SetPadding({ Left = 0, Top = top or 0, Right = 0, Bottom = 0 })
        if fill then slot:SetSize({ SizeRule = 1, Value = 1 }) end
      end)
    end
    return slot
  end

  -- Tekst zmieniany tylko, gdy wartość inna (oszczędza przerysowywanie).
  function U.set(block, cache, key, value)
    value = tostring(value == nil and "" or value)
    if cache[key] == value or not U.valid(block) then return end
    cache[key] = value
    pcall(function() block:SetText(FText(value)) end)
  end

  function U.tint(block, color, cache, key)
    if cache[key or "c"] == color or not U.valid(block) then return end
    cache[key or "c"] = color
    pcall(function()
      block:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    end)
  end

  -- Tekst ikony (U.icon zwraca pudełko; glif jest jego zawartością).
  function U.content(holder)
    local inner = icon_content[holder]
    if inner then return inner end
    local ok, inner = pcall(function() return holder:GetContent() end)
    if ok and U.valid(inner) then return inner end
    return nil
  end

  function U.show(block, on)
    local desired = on and 0 or 1
    if block == nil or visibility[block] == desired or not U.valid(block) then return end
    local ok = pcall(function() block:SetVisibility(desired) end)
    if ok then visibility[block] = desired end
  end

  -- Powierzchnia: panel gry (Border przyjmuje mysz) z nakładką drugiego obrysu, przełączaną widocznością.
  -- opts: kind, over_kind (obrys stanu), radius, padding, click (false: nie bierze myszy).
  function U.surface(tree, kind, opts)
    opts = opts or {}
    local s, p = U.style(), U.panel(kind)
    local radius = opts.radius or s.CornerRadius or 12
    local padding = opts.padding or { Left = 12, Top = 8, Right = 12, Bottom = 8 }
    local base = D.ui.box(tree, p.fill, p.outline, radius, p.width, padding)
    pcall(function() base:SetVisibility(opts.click == false and 3 or 0) end)
    local c = { Widget = base, Root = base, Fill = p.fill, Cache = {} }
    if opts.over_kind then
      local o = U.panel(opts.over_kind)
      local over = D.ui.box(tree, CLEAR, o.outline, radius, o.width, padding)
      pcall(function() over:SetVisibility(1) end)
      local ov = U.new("Overlay", tree, "ov")
      local a, b = ov:AddChildToOverlay(base), ov:AddChildToOverlay(over)
      for _, slot in ipairs({ a, b }) do
        pcall(function() slot:SetHorizontalAlignment(0) slot:SetVerticalAlignment(0) end)
      end
      c.Root, c.Over = ov, over
    end
    function c:SetOver(on)
      if self.Over ~= nil and on ~= self._over then
        self._over = on
        pcall(function() self.Over:SetVisibility(on and 3 or 1) end)
      end
    end
    function c:SetFill(col)
      if col ~= self._fill then
        self._fill = col
        pcall(function() self.Widget:SetBrushColor(col) end)
      end
    end
    return c
  end

  -- Przycisk gry. opts: label, icon (glif), kind (Primary/Secondary/Tab/Ghost/Danger…), fn, h, width,
  -- pad {l,t,r,b}, radius, align (0 lewo, 2 środek), over (true: obrys po najechaniu).
  function U.button(tree, opts)
    opts = opts or {}
    local s, b = U.style(), U.button_style(opts.kind or "Secondary")
    local line = U.new("HorizontalBox", tree, "btn")
    local icon = nil
    if opts.icon then
      icon = U.icon(tree, opts.icon, 16, b.text)
      U.hrow(line, icon, 0, false, 8)
    elseif opts.glyph then
      icon = U.icon(tree, opts.glyph, 20, b.text)   -- sam glif (strzałki, zasilanie, zamknij): font ikon
      U.hrow(line, icon, 0)                          -- pułapka: bez tego glif nigdzie nie trafia (pusty kwadrat)
    end
    local label = U.text(tree, opts.label or "", s.SmallSize or 15, b.text, "SemiBold")
    if not opts.glyph then U.hrow(line, label) end
    local pad = opts.pad or { Left = 16, Top = 0, Right = 16, Bottom = 0 }
    local box = D.ui.box(tree, b.fill, b.outline, opts.radius or s.SmallCornerRadius or 8, 1, pad)
    pcall(function()
      box:SetContent(line)
      box:SetVerticalAlignment(2)
      box:SetHorizontalAlignment(opts.align or 2)
    end)
    pcall(function() box:SetVisibility(opts.click == false and 3 or 0) end)
    local root, frame = box, nil
    if opts.over ~= false and (opts.kind == "Ghost" or opts.kind == "Tab" or opts.over == true) then
      local o = U.panel("Window")
      frame = D.ui.box(tree, CLEAR, o.outline, opts.radius or s.SmallCornerRadius or 8, o.width, pad)
      pcall(function() frame:SetVisibility(1) end)
      local ov = U.new("Overlay", tree, "bov")
      local a, f = ov:AddChildToOverlay(box), ov:AddChildToOverlay(frame)
      for _, slot in ipairs({ a, f }) do
        pcall(function() slot:SetHorizontalAlignment(0) slot:SetVerticalAlignment(0) end)
      end
      root = ov
    end
    local holder = U.sized(tree, root, opts.width, opts.h or s.ControlHeightSmall or 34)
    local c = { Widget = box, Root = holder, Text = label, Icon = icon, Enabled = true, Shown = true, Frame = frame, Cache = {},
      Kind = opts.kind or "Secondary", Fill = b.fill, Hover = b.hover }
    c.Action = function(self)
      if self.Enabled ~= false and opts.fn then opts.fn(self) end
    end
    function c:SetIcon(glyph) U.set(U.content(self.Icon), self.Cache, "glyph", glyph or "") end
    function c:SetIconColor(color) U.tint(U.content(self.Icon), color, self.Cache, "icol") end
    c.Paint = function(self, hovered)
      local col = (hovered and self.Enabled ~= false) and self.Hover or self.Fill
      if col ~= self._col then
        self._col = col
        pcall(function() self.Widget:SetBrushColor(col) end)
      end
      if self.Frame ~= nil and hovered ~= self._hov then
        self._hov = hovered
        pcall(function() self.Frame:SetVisibility(hovered and 3 or 1) end)
      end
    end
    return c
  end

  -- Chip gry. opts: label, variant (plain/pusty, value, tier, status), icon, color, face, size, fn, tip.
  function U.chip(tree, opts)
    opts = opts or {}
    local s = U.style()
    local v = opts.variant or "plain"
    local fill, outline, color, face, size, pad, h
    if v == "value" then
      fill, outline, color, face, size, pad, h = U.M.value_fill, U.with_a(U.color("AccentBright"), U.M.value_outline_a),
        U.color("AccentBright"), "Medium", s.CaptionSize or 13, { Left = 8, Top = 0, Right = 8, Bottom = 0 }, 26
    elseif v == "tier" then
      fill, outline, color, face, size, pad = U.M.tier_fill, U.M.tier_outline, U.color("TextSubtle"), "SemiBold",
        s.SmallSize or 15, { Left = 8, Top = 3, Right = 8, Bottom = 3 }
    elseif v == "status" then
      fill, outline, color, face, size, pad = U.M.status_fill, U.with_a(U.color("Warning"), U.M.status_outline_a),
        U.color("Text"), "SemiBold", s.SmallSize or 15, { Left = 8, Top = 3, Right = 8, Bottom = 3 }
    else
      local p = U.panel("Inset")
      fill, outline, color, face, size, pad, h = p.fill, p.outline, U.color("TextSubtle"), "Medium",
        s.CaptionSize or 13, { Left = 8, Top = 0, Right = 8, Bottom = 0 }, 26
    end
    if opts.color then color = opts.color end
    if opts.face then face = opts.face end
    if opts.size then size = opts.size end
    local line = U.new("HorizontalBox", tree, "chip")
    local icon = nil
    if opts.icon then
      icon = U.icon(tree, opts.icon, 16, color)
      U.hrow(line, icon, 0, false, 4)
    end
    local label = U.text(tree, opts.label or "", size, color, face)
    U.hrow(line, label)
    local box = D.ui.box(tree, fill, outline, s.ChipRadius or 6, 1, pad)
    pcall(function()
      box:SetContent(line)
      box:SetVerticalAlignment(2)
    end)
    local root = box
    if h then root = U.sized(tree, box, nil, h) end
    local c = { Widget = box, Root = root, Text = label, Icon = icon, Fill = fill, Enabled = true, Shown = true, Cache = {} }
    if opts.fn then
      pcall(function() box:SetVisibility(0) end)
      c.Action = function(self) if self.Enabled ~= false then opts.fn(self) end end
      c.Paint = function(self, hovered)
        local col = hovered and U.M.hover_fill or self.Fill
        if col ~= self._col then
          self._col = col
          pcall(function() self.Widget:SetBrushColor(col) end)
        end
      end
    else
      pcall(function() box:SetVisibility(3) end)
    end
    c.Icon = icon
    function c:SetIcon(glyph) U.set(U.content(self.Icon), self.Cache, "glyph", glyph or "") end
    function c:SetIconColor(color) U.tint(U.content(self.Icon), color, self.Cache, "icol") end
    return c
  end

  -- Karta statystyki gry (Wydajność / Zasilanie / Saldo): panel Inset, etykieta z ikoną, wartość i jednostka.
  -- opts: label, icon, unit, color, fn, tip.
  function U.stat(tree, opts)
    opts = opts or {}
    local s = U.style()
    local col = U.new("VerticalBox", tree, "stat")
    local line = U.new("HorizontalBox", tree, "statl")
    local icon = nil
    if opts.icon then
      icon = U.icon(tree, opts.icon, 16, U.color("TextSubtle"))
      U.hrow(line, icon, 0, false, 8)
    end
    local label = U.text(tree, opts.label or "", s.CaptionSize or 13, U.color("TextSubtle"), "Medium")
    U.hrow(line, label)
    U.vrow(col, line)
    local vline = U.new("HorizontalBox", tree, "statv")
    local value = U.text(tree, "", s.SmallSize or 15, opts.color or U.color("Text"), "SemiBold")
    U.hrow(vline, value)
    local unit = U.text(tree, opts.unit or "", s.CaptionSize or 13, U.color("TextSubtle"), "Regular")
    local us = U.hrow(vline, unit, 4)
    pcall(function() us:SetVerticalAlignment(3) end)
    U.vrow(col, vline, 2)
    local surf = U.surface(tree, "Inset", { radius = s.SmallCornerRadius or 8, padding = { Left = 12, Top = 8, Right = 12, Bottom = 8 },
      over_kind = "Highlight" })
    pcall(function() surf.Widget:SetContent(col) end)
    local c = { Widget = surf.Widget, Root = surf.Root, Value = value, Label = label, Unit = unit,
      Icon = icon, Enabled = true, Shown = true, Cache = {} }
    if opts.fn then c.Action = function(self) if self.Enabled ~= false then opts.fn(self) end end end
    c.Paint = function(self, hovered) surf:SetOver(hovered == true) end
    function c:SetColor(color) U.tint(self.Value, color, self.Cache, "col") end
    function c:SetIcon(glyph) U.set(U.content(self.Icon), self.Cache, "glyph", glyph or "") end
    return c
  end

  -- Wiersz slotu w lewym raile: ikona, nazwa, chip wartości; pod spodem opis (widoczny, gdy jest).
  function U.row(tree, opts)
    opts = opts or {}
    local s = U.style()
    local col = U.new("VerticalBox", tree, "rowc")
    local line = U.new("HorizontalBox", tree, "rowl")
    local icon = U.icon(tree, opts.icon or "", 20, opts.icon_color or U.color("TextSubtle"))
    U.hrow(line, icon, 0, false, 8)
    local title = U.text(tree, "", s.SmallSize or 15, U.color("Text"), "SemiBold")
    U.hrow(line, title, 0, true)
    local chip = nil
    if opts.chip then
      chip = U.chip(tree, { variant = "value", label = "" })
      U.hrow(line, chip.Root, 8)
    end
    U.vrow(col, line)
    local desc = U.text(tree, "", s.SmallSize or 15, U.color("TextSubtle"), "Regular")
    U.vrow(col, desc, 4)
    pcall(function() desc:SetVisibility(1) end)
    local surf = U.surface(tree, "Inset", { over_kind = "Highlight", padding = { Left = 12, Top = 8, Right = 12, Bottom = 8 } })
    pcall(function() surf.Widget:SetContent(col) end)
    local c = { Widget = surf.Widget, Root = surf.Root, Title = title, Desc = desc, Chip = chip, Icon = icon,
      Enabled = true, Shown = true, Selected = false, Cache = {} }
    function c:SetIcon(glyph) U.set(U.content(self.Icon), self.Cache, "glyph", glyph or "") end
    c.Paint = function(self, hovered)
      local sel = self.Selected == true
      surf:SetOver(sel)
      surf:SetFill(sel and U.panel("Highlight").fill or (hovered and U.M.hover_fill or U.panel("Inset").fill))
    end
    return c
  end

  -- Karta części gry: panel Card, nazwa z ikoną i chip wartości, pod spodem plakietka szczebla i przycisk.
  function U.card(tree, opts)
    opts = opts or {}
    local s = U.style()
    local col = U.new("VerticalBox", tree, "cardc")
    local top = U.new("HorizontalBox", tree, "cardt")
    local icon = U.icon(tree, opts.icon or "", 16, U.color("TextSubtle"))
    U.hrow(top, icon, 0, false, 8)
    local name = U.text(tree, "", s.SmallSize or 15, U.color("Text"), "SemiBold")
    U.hrow(top, name, 0, true)
    local chip = U.chip(tree, { variant = "value", label = "" })
    U.hrow(top, chip.Root, 8)
    U.vrow(col, top)
    local bottom = U.new("HorizontalBox", tree, "cardb")
    local tier = U.chip(tree, { variant = "tier", label = "" })
    U.hrow(bottom, tier.Root)
    U.hrow(bottom, U.text(tree, "", 1, U.color("TextSubtle")), 0, true)
    U.vrow(col, bottom, 6)
    local surf = U.surface(tree, "Card", { over_kind = "Window", padding = { Left = 12, Top = 8, Right = 12, Bottom = 8 } })
    pcall(function() surf.Widget:SetContent(col) end)
    local buy = U.button(tree, { kind = "Secondary", label = "", icon = opts.buy_icon or U.glyph("plus"),
      pad = { Left = 12, Top = 0, Right = 12, Bottom = 0 }, width = opts.buy_width or 150, fn = opts.fn })
    U.hrow(bottom, buy.Root)
    local c = { Widget = surf.Widget, Root = surf.Root, Name = name, Chip = chip, Tier = tier, Buy = buy,
      Icon = icon, Part = nil, Slot = nil, Cache = {}, Enabled = true, Shown = true }
    function c:SetIcon(glyph) U.set(U.content(self.Icon), self.Cache, "glyph", glyph or "") end
    c.Paint = function(self, hovered)
      surf:SetOver(hovered == true)
      surf:SetFill(hovered and U.M.hover_fill or U.panel("Card").fill)
    end
    return c
  end

  -- Pasek opisu na dole strony (zamiennik tooltipa przy kursorze): panel Window, tytuł SemiBold 15,
  -- opis Regular 15 TextSubtle w dwóch liniach. Stała wysokość, żeby układ nie skakał.
  function U.tipbar(tree, height)
    local s = U.style()
    local p = U.panel("Window")
    local col = U.new("VerticalBox", tree, "tip")
    local title = U.text(tree, "", s.SmallSize or 15, U.color("Text"), "SemiBold")
    U.vrow(col, title)
    local body = U.text(tree, "", s.SmallSize or 15, U.color("TextSubtle"), "Regular", true)
    U.vrow(col, body, 4)
    local box = D.ui.box(tree, U.M.fill_dark, p.outline, s.CornerRadius or 12, p.width, { Left = 14, Top = 10, Right = 14, Bottom = 10 })
    pcall(function()
      box:SetContent(col)
      box:SetVisibility(3)
    end)
    local bar = { Root = U.sized(tree, box, nil, height or 94), Widget = box, Title = title, Body = body, Cache = {} }
    function bar:Show(title_text, body_text)
      U.set(self.Title, self.Cache, "t", title_text)
      U.set(self.Body, self.Cache, "b", body_text)
    end
    return bar
  end

  -- Nagłówek sekcji w stylu gry: Caption 13 SemiBold TextSubtle + opcjonalna ikona info.
  function U.caption(tree, text, info)
    local line = U.new("HorizontalBox", tree, "cap")
    local label = U.text(tree, text or "", U.size("CaptionSize"), U.color("TextSubtle"), "SemiBold")
    U.hrow(line, label)
    if info then U.hrow(line, U.icon(tree, U.glyph("info"), 16, U.color("TextSubtle")), 4) end
    return line, label
  end

  return U
end

return make
