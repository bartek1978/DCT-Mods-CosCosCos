-- Menu HardMode w menu głównym gry.
-- Po kliknięciu „Nowa gra” albo „Wczytaj grę” gra otwiera jedno okno „Rozpocznij grę”:
-- jego widget DCTSaveGamesWidget zmienia wtedy widoczność z 1 (zwinięty) na 4 (widoczny).
-- Nad tym oknem pokazuję panel ze współczynnikami. Panel znika razem z oknem gry (także
-- po Esc, które zamyka okno gry) albo po „Zastosuj” i „Zamknij”. Poza menu głównym
-- nic się nie pokazuje.
--
-- Panel korzysta z budulców DCT.ui (tekst, zaokrąglone pola, menu, przyciski), ale nie
-- z Menu:open(): to odmawia otwarcia, gdy gra już pokazuje kursor, a przy zamknięciu
-- zabiera grze mysz.
--
-- Kliknięcia biorę z pozycji w zdarzeniu myszy (naciśnięcie, ruch, puszczenie) i położenia
-- kontrolki w geometrii widgetu. Stan „najechania” (IsHovered) bywa w chwili naciśnięcia
-- jeszcze nieaktualny, więc jest tylko drugą drogą, gdy pozycji nie da się odczytać.

local M = {}

local TEXT = {
  pl = {
    title = "Hard Mode",
    subtitle = "1 = wartość z gry. Obowiązuje nowej albo wczytanej gry.",
    sections = { "Awarie i naprawy", "Koszty", "Dostawy i finansowanie" },
    labels = {
      failure_rate = "Częstotliwość awarii",
      repair_time = "Czas napraw",
      build_cost = "Koszt budowy",
      part_cost = "Cena części",
      refund = "Zwrot przy sprzedaży",
      delivery_time = "Czas dostawy",
      late_interest = "Odsetki za spóźnienie",
    },
    -- Co zmienia współczynnik: czas albo pieniądze, z wartością po zmianie i wartością z gry.
    info = {
      failure_rate = "Czas: awaria średnio co %s min (w grze %s min)",
      repair_time = "Czas: przytrzymanie naprawy, np. restart szafy %s s (w grze %s s)",
      build_cost = "Pieniądze: budowa kosztuje %s%% cen z gry",
      part_cost = "Pieniądze: części kosztują %s%% cen z gry",
      refund = "Pieniądze: zwrot przy rozbieraniu %s%% zwrotu z gry",
      delivery_time = "Czas: dostawa ciężarówką %s s, ekspres %s s (w grze %s s i %s s)",
      late_interest = "Pieniądze: odsetki od spóźnionej raty %s%% stawki z gry",
    },
    value = "x%s",
    default = "domyślnie x%s",
    decimal = ",",
    apply = "Zastosuj",
    defaults = "Domyślne",
    close = "Zamknij",
  },
  en = {
    title = "Hard Mode",
    subtitle = "1 = the game's own value. Applies to the next game you start or load.",
    sections = { "Breakdowns and repairs", "Costs", "Deliveries and financing" },
    labels = {
      failure_rate = "Breakdown frequency",
      repair_time = "Repair hold time",
      build_cost = "Build cost",
      part_cost = "Hardware cost",
      refund = "Refund when selling",
      delivery_time = "Delivery time",
      late_interest = "Late-payment interest",
    },
    info = {
      failure_rate = "Time: a breakdown every %s min on average (game: %s min)",
      repair_time = "Time: repair hold, e.g. rack restart %s s (game: %s s)",
      build_cost = "Money: building costs %s%% of the game's prices",
      part_cost = "Money: hardware costs %s%% of the game's prices",
      refund = "Money: dismantling refunds %s%% of the game's refund",
      delivery_time = "Time: truck delivery %s s, express %s s (game: %s s and %s s)",
      late_interest = "Money: interest on a late payment %s%% of the game's rate",
    },
    value = "x%s",
    default = "default x%s",
    decimal = ".",
    apply = "Apply",
    defaults = "Defaults",
    close = "Close",
  },
}

local ROWS = {
  { "failure_rate", "repair_time" },
  { "build_cost", "part_cost", "refund" },
  { "delivery_time", "late_interest" },
}
local STEP = 0.25 -- ten sam krok co w mod.json
local PANEL_WIDTH, PANEL_HEIGHT = 700, 1040 -- jednostki interfejsu gry; okno gry ma ich ok. 1117 w pionie
local SLIDER_HEIGHT = 22 -- wysokość paska suwaka
local COLLAPSED, HIDDEN = 1, 2 -- ESlateVisibility; 3 i 4 są nadal widoczne
local DIALOG = "DCTSaveGamesWidget" -- okno „Rozpocznij grę” gry
local LAYOUT = "/Script/UMG.Default__WidgetLayoutLibrary" -- pozycja kursora, skala i rozmiar viewportu
local SCROLLBAR = 10 -- jednostki: grubość paska przewijania listy, ustawiana przez mod, żeby szerokość
local SCROLLBAR_PAD = 0 -- suwaka dała się policzyć (pole rozmiaru nie ogranicza szerokości w poziomie)
local HOLD_GAP = 0.25 -- s: tyle czasu bez kolejnego wołania znaczy, że przycisk puszczono
local FIRST_REPEAT = 1.2 -- s: tyle od naciśnięcia czekam na pierwsze powtórzenie
local DRAG_BAND = 40 -- w pionie: tak daleko od suwaka można zejść w trakcie przeciągania

-- Wartości z gry do opisów: klasa ustawień, właściwość, i czy współczynnik dzieli czas (awarie).
local LIVE = {
  failure_rate = { "DCTBreakdownSettings", "MeanMinutesBetweenIncidents", true },
  repair_time = { "DCTBreakdownSettings", "RackRestartHoldSeconds", false },
  delivery_time = { "DCTSupplySettings", "FreightDeliverySeconds", false },
  delivery_time_express = { "DCTSupplySettings", "FreightExpressDeliverySeconds", false },
}

-- main.lua: DEFAULTS, LIMITS, read_config, save_config, next_reason
local deps, T
local panel, working, offered -- offered: panel pokazany dla bieżącego otwarcia okna gry
local seen_hidden = false
local forced, forced_open -- podstawa dla sond: pozycja kursora i panel otwarty bez okna gry
local made = 0 -- licznik nazw widgetów

local function alive(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function game_lang()
  -- Ten sam sposób co OutdoorArea i CableManagement: dwie pierwsze litery języka gry.
  local lib = DCT.object("/Script/Engine.Default__KismetInternationalizationLibrary")
  local code
  pcall(function() code = lib:GetCurrentLanguage():ToString():lower():match("^(%a%a)") end)
  return code and TEXT[code] and code or "en"
end

local function close_panel()
  local p = panel
  panel, forced, forced_open = nil, nil, false
  -- Po wczytaniu gry kontroler gracza (właściciel widgetu) już nie istnieje.
  if p and alive(p.widget) then pcall(function() p.widget:RemoveFromParent() end) end
end

local function apply_and_close()
  local ok, err = pcall(deps.save_config, working)
  if not ok then
    DCT.warn("menu: config.json nie zapisany (%s); współczynniki bez zmian", tostring(err))
    return
  end
  -- To samo, co Ctrl+F7: czyści tweaki i czyta je ponownie, a zdarzenie data_reloaded woła
  -- register() z nowym config.json. Moduł wewnętrzny ModKitu, stąd pcall.
  deps.next_reason("menu")
  local reloaded, e = pcall(function() require("dctmk.kit").reload_data() end)
  if not reloaded then
    DCT.warn("menu: nie mogę zastosować współczynników w tej wersji ModKitu; naciśnij Ctrl+F7 (%s)", tostring(e))
  end
  close_panel()
end

-- Liczby --------------------------------------------------------------------------------

-- Liczba albo wartość opakowanego parametru silnika, albo nil.
local function number(v)
  if v == nil then return nil end
  if type(v) == "number" then return v end
  local ok, n = pcall(function() return v:get() end)
  return ok and type(n) == "number" and n or nil
end

local function num(v)
  v = math.floor(v * 100 + 0.5) / 100
  local s = v == math.floor(v) and string.format("%d", v) or ("%g"):format(v)
  return (s:gsub("%.", T.decimal))
end

local function q(v) return v and num(v) or "?" end

-- Wartość z gry odczytana z ustawień klasy. Po zastosowaniu tweaków jest tam oryginał
-- razy (albo podzielony przez) działający współczynnik.
local function game_value(spec, applied)
  local ok, now = pcall(function() return DCT.get(DCT.settings(spec[1]), spec[2]) end)
  if not ok or type(now) ~= "number" then return nil end
  return spec[3] and now * applied or now / applied
end

local function info_text(key, f, base)
  local text
  if key == "failure_rate" or key == "repair_time" then
    local b = base[key]
    -- awarie: czas podzielony przez współczynnik; naprawy: czas razy współczynnik
    local now = b and (key == "failure_rate" and b / f or b * f) or nil
    text = T.info[key]:format(q(now), q(b))
  elseif key == "delivery_time" then
    local b, b2 = base.delivery_time, base.delivery_time_express
    text = T.info[key]:format(q(b and b * f), q(b2 and b2 * f), q(b), q(b2))
  else
    text = T.info[key]:format(num(f * 100))
  end
  return text .. " · " .. T.default:format(num(deps.DEFAULTS[key]))
end

-- Pozycje -------------------------------------------------------------------------------

-- Pozycja kursora z pliku debug_mouse.txt w katalogu moda („x, y”), do testów bez ruszania
-- prawdziwej myszy. Bez pliku: nic.
local function debug_mouse_xy()
  local ok, x, y = pcall(function()
    local f = io.open(DCT.mod.dir .. "/debug_mouse.txt", "rb")
    if not f then return nil end
    local text = f:read("a")
    f:close()
    return text:match("^%s*([%d%.%-]+)%s*,%s*([%d%.%-]+)")
  end)
  if ok and x and y then return tonumber(x), tonumber(y) end
  return nil
end

-- Pozycja kursora w pikselach viewportu, albo nil. Kolejność źródeł: podstawa z sondy, plik
-- testowy, biblioteka układu (jedyna droga, która w menu głównym daje liczby: kontroler gracza
-- zwraca tam fałsz i zera). Silnik podaje pozycję w jednostkach przed skalą interfejsu, więc
-- piksele wychodzą dopiero po pomnożeniu przez skalę (sprawdzone w grze: kliknięcia w „Zamknij”
-- i „X” bez tego trafiały 12,5% za daleko).
local mouse_note = false
local function mouse_xy()
  if forced then return forced.x, forced.y end
  local x, y = debug_mouse_xy()
  if x then return x, y end
  local ok, mx, my = pcall(function()
    local pc, lib = DCT.player(), DCT.object(LAYOUT)
    local pos, scale = lib:GetMousePositionOnViewport(pc), lib:GetViewportScale(pc)
    return number(pos.X) * scale, number(pos.Y) * scale
  end)
  if ok and mx and my then return mx, my end
  if not mouse_note then
    mouse_note = true
    DCT.log("pozycji kursora nie da się odczytać (%s); zostaje stan „najechania”", tostring(ok and "brak liczb" or mx))
  end
  return nil
end

-- Trzymanie lewego przycisku. Podpięcie klawisza woła mod przy naciśnięciu, potem przy trzymaniu
-- wielokrotnie (po ok. 0,45 s, dalej co ok. 0,15 s) i na koniec przy puszczeniu, a tych wołań
-- nie da się od siebie odróżnić. O puszczeniu decydują więc dwa źródła:
--   * stan przycisku w Slate (KismetInputLibrary:IsKeyDown), jeśli silnik go udostępnia;
--   * w przeciwnym razie rytm wołań: dopóki przychodzą, przycisk jest trzymany.
-- Kontrolera gracza (IsInputKeyDown) nie używam: w menu głównym widzi mysz jako puszczoną także
-- przy trzymaniu (sprawdzone w grze 2026-12-15), więc przerywał przeciąganie od razu.
local LEFT_BUTTON = { KeyName = FName("LeftMouseButton") }
local key_note, key_broken = false, false
local function button_down() -- true albo false ze Slate; nil, gdy silnik nie odpowiada
  if key_broken then return nil end
  local ok, down = pcall(function()
    return DCT.object("/Script/Engine.Default__KismetInputLibrary"):IsKeyDown(DCT.player(), LEFT_BUTTON) == true
  end)
  if ok then return down end
  if not key_note then
    key_note = true
    DCT.log("stanu przycisku myszy w Slate nie udało się odczytać (%s); o puszczeniu decyduje rytm wołań", tostring(down))
  end
  return nil
end

-- Początek trzymania: p.hold liczy wołania od naciśnięcia. Przy naciśnięciu przycisk jest na pewno
-- wciśnięty, więc gdy Slate mówi, że nie jest, jego stan jest niewiarygodny i zostaje rytm wołań.
local function start_hold(p)
  local now = os.clock()
  p.pressed = now
  p.hold = { since = now, last = now, repeats = 0 }
  if not forced and button_down() == false then
    key_broken = true
    DCT.log("stan przycisku w Slate mówi „puszczony” przy naciśnięciu; o puszczeniu decyduje rytm wołań")
  end
end

-- Czy przycisk już puszczono.
local function hold_over(p, now)
  local down = button_down()
  if down ~= nil then return not down end
  local h = p.hold
  if now - h.last < HOLD_GAP then return false end
  return not (h.repeats == 0 and now - h.since < FIRST_REPEAT)
end

-- Widgety --------------------------------------------------------------------------------

-- Nazwa musi różnić się od wzorca ModKitu („<id moda>_<klasa><licznik>”), bo przy tej samej
-- nazwie w tym samym właścicielu silnik zwraca już istniejący widget zamiast tworzyć nowy.
local function new(class, tree)
  made = made + 1
  local o = StaticConstructObject(StaticFindObject("/Script/UMG." .. class), tree, FName("HardModePanel_" .. class .. "_" .. made))
  if not alive(o) then error("nie mogę utworzyć " .. class, 0) end
  return o
end

local function pad(l, t, r, b) return { Left = l, Top = t or l, Right = r or l, Bottom = b or t or l } end

-- Wyrównania w UMG: 0 = wypełnij, 1 = do lewej/góry, 2 = środek, 3 = do prawej/dołu.
local FILL, MIDDLE = 0, 2
-- ESlateSizeRule: 0 = rozmiar z zawartości, 1 = wypełnia wolne miejsce.
local BY_CONTENT, STRETCH = 0, 1

local function add_to_row(row, child, left, stretch) -- stretch: zajmuje wolną szerokość
  local slot = row:AddChildToHorizontalBox(child)
  slot:SetPadding(pad(left or 0, 0, 0, 0))
  slot:SetVerticalAlignment(MIDDLE)
  if stretch then slot:SetSize({ SizeRule = STRETCH, Value = 1 }) end
  return slot
end

local function hovered(box)
  local ok, h = pcall(function() return box:IsHovered() end)
  return ok and h == true
end

local function set_index(sl, n)
  working[sl.key] = deps.LIMITS[sl.key][1] + math.max(0, math.min(sl.steps, n)) * STEP
end
local function index_of(sl) return math.floor((working[sl.key] - deps.LIMITS[sl.key][1]) / STEP + 0.5) end

-- Suwak: ramka z segmentami, jeden na każdą wartość. Segmenty do bieżącej wartości są
-- niebieskie, bieżący jaśniejszy, reszta przezroczysta i widać przez nią tło ramki.
-- Kliknięcie wybiera segment pod kursorem; w trakcie przeciągania wartość podąża za kursorem.
local SLIDER_PAD = 3 -- boczne wypełnienie ramki: o tyle pasek jest węższy od swojego pola
local function make_slider(tree, key)
  local ui = DCT.ui
  local s = ui.style()
  local lo, hi = deps.LIMITS[key][1], deps.LIMITS[key][2]
  local row = new("HorizontalBox", tree)
  local holder = new("SizeBox", tree)
  local clear = { R = 0, G = 0, B = 0, A = 0 }
  local sl = { key = key, segs = {}, colors = {}, steps = math.floor((hi - lo) / STEP + 0.5), row = row, holder = holder }
  for _ = 0, sl.steps do
    local seg = ui.box(tree, clear, clear, 4, 0, pad(0))
    local slot = row:AddChildToHorizontalBox(seg)
    slot:SetPadding(pad(1, 0))
    slot:SetSize({ SizeRule = STRETCH, Value = 1 })
    slot:SetVerticalAlignment(FILL) -- segment bez zawartości nie ma wysokości: wypełnia pasek
    sl.segs[#sl.segs + 1] = seg
  end
  holder:SetHeightOverride(SLIDER_HEIGHT)
  holder:SetContent(row)
  local frame = new("SizeBox", tree) -- ramka daje paskowi wysokość
  frame:SetHeightOverride(SLIDER_HEIGHT + 8)
  local track = ui.box(tree, s.InputFill, s.InputOutline, s.SmallCornerRadius, 1, pad(SLIDER_PAD, 4))
  track:SetContent(holder)
  frame:SetContent(track)
  sl.frame = frame

  -- Segment na danej pozycji; r = pasek w pikselach viewportu (patrz layout()); dragging: szeroki
  -- pas w pionie, żeby wyjechanie z paska nie zrywało przeciągania.
  function sl:index_at(mx, my, dragging, r)
    if not r then return nil end
    local band = dragging and DRAG_BAND or 0
    if my < r.y - band or my > r.y + r.h + band or mx < r.x - 8 or mx > r.x + r.w + 8 then return nil end
    return math.max(0, math.min(self.steps, math.floor((mx - r.x) / r.w * (self.steps + 1))))
  end
  -- Bez położeń kontrolek: segment, który silnik uznaje za najechany.
  function sl:hovered_index()
    for i, seg in ipairs(self.segs) do
      if hovered(seg) then return i - 1 end
    end
  end
  function sl:update()
    local n = index_of(self)
    for i, seg in ipairs(self.segs) do
      local color = i - 1 == n and s.AccentBright or (i - 1 < n and s.Accent or clear)
      if self.colors[i] ~= color then
        self.colors[i] = color
        seg:SetBrushColor(color)
      end
    end
  end
  return sl
end

-- Karta: nazwa z wartością, opis, suwak. items dostaje odstęp z kartą, bo kolejność dzieci listy
-- jest potrzebna do liczenia położeń.
local function add_card(m, sliders, items, base, key)
  local ui, s, tree = DCT.ui, DCT.ui.style(), m.tree
  local p = s.panels and s.panels[1] -- karta: ten sam styl co wiersze menu ModKitu
    or { fill = { R = 0.0018, G = 0.0056, B = 0.0137, A = 0.96 }, outline = s.InputOutline, width = 1 }
  local col = new("VerticalBox", tree)
  local head = new("HorizontalBox", tree)
  local value = ui.text(tree, "", s.BodySize, s.Text, "SemiBold")
  add_to_row(head, ui.text(tree, T.labels[key], s.BodySize, s.Text, "Regular"), 0, true)
  add_to_row(head, value, s.SpaceM)
  col:AddChildToVerticalBox(head)
  local sl = make_slider(tree, key)
  local slot = col:AddChildToVerticalBox(sl.frame) -- suwak nad opisem: zmiana długości opisu nie przesuwa własnego paska
  slot:SetPadding(pad(0, 6, 0, 0))
  local info = ui.text(tree, "", s.SmallSize, s.TextSubtle, "Regular")
  pcall(function() info:SetAutoWrapText(true) end) -- długi opis łamie się w karcie zamiast wychodzić za nią
  slot = col:AddChildToVerticalBox(info)
  slot:SetPadding(pad(0, 2))
  local card = ui.box(tree, p.fill, p.outline, s.SmallCornerRadius, p.width, pad(s.SpaceL, 0))
  card:SetContent(col)
  local gap = new("Border", tree) -- odstęp między kartami i miejsce na pasek przewijania
  gap:SetBrushColor({ R = 0, G = 0, B = 0, A = 0 })
  gap:SetPadding(pad(0, 0, s.SpaceM, 8))
  gap:SetContent(card)
  m.list:AddChild(gap)
  sliders[#sliders + 1] = sl
  items[#items + 1] = gap
  sl.gap, sl.line, sl.info = gap, head, info -- wysokości nad paskiem w tej karcie

  local last_value, last_info
  m.controls[#m.controls + 1] = { update = function()
    local v, i = T.value:format(num(working[key])), info_text(key, working[key], base)
    if v ~= last_value then last_value = v; value:SetText(FText(v)) end
    if i ~= last_info then last_info = i; info:SetText(FText(i)) end
    sl:update()
  end }
end

local function build_menu(m)
  local sliders, base, items = {}, {}, {}
  for name, spec in pairs(LIVE) do base[name] = game_value(spec, working[name:gsub("_express$", "")]) end
  m.sliders, m.items = sliders, items
  local ui, s = DCT.ui, DCT.ui.style()
  -- Pasek przewijania zawsze ten sam: bez tego szerokość kart zależy od tego, czy lista się przewija.
  pcall(function()
    m.list:SetScrollbarThickness(SCROLLBAR)
    m.list:SetScrollbarPadding(SCROLLBAR_PAD)
    m.list:SetAlwaysShowScrollbar(true)
  end)
  for i, keys in ipairs(ROWS) do
    -- Nagłówek sekcji jak m:section, tylko zapisany do items: jego wysokość liczy się w układzie.
    local title = ui.text(m.tree, T.sections[i]:upper(), s.CaptionSize, s.TextMuted, "SemiBold")
    m.list:AddChild(title)
    items[#items + 1] = title
    for _, key in ipairs(keys) do add_card(m, sliders, items, base, key) end
  end
  m:button(T.defaults, "Secondary", function()
    for key in pairs(deps.DEFAULTS) do working[key] = deps.DEFAULTS[key] end
  end)
  m:button(T.apply, "Primary", apply_and_close)
  m:button(T.close, "Ghost", close_panel)
end

local layout -- zdefiniowane niżej: liczy położenia kontrolek; przeciąganie odświeża je co odczyt
local function paint_loop()
  local p = panel
  if not p then return true end
  if not alive(p.widget) then panel = nil; return true end
  if not forced and p.hold and hold_over(p, os.clock()) then p.hold, p.drag = nil, nil end
  if p.drag then -- przeciąganie: kursor odpytywany co odczyt, aż do puszczenia
    local lay = layout(p) -- układ od nowa: opisy zmieniają wysokość razem z wartością
    if lay then
      p.lay = lay
      local mx, my = mouse_xy()
      local n = mx and p.drag:index_at(mx, my, true, lay.sliders[p.drag.key]) or nil
      if n and n ~= index_of(p.drag) then set_index(p.drag, n) end
    end
  end
  local ok, e = pcall(p.menu.paint, p.menu)
  if not ok then
    DCT.warn("menu zamknięte: %s", tostring(e))
    close_panel()
    return true
  end
end

local function open_panel()
  if panel then return end -- tylko jeden panel naraz
  local pc, ui = DCT.player(), DCT.ui
  if not pc or type(ui) ~= "table" or type(ui.menu) ~= "function" then
    DCT.warn("menu: brak kontrolera gracza albo DCT.ui w tej wersji ModKitu")
    return
  end
  T = T or TEXT[game_lang()]
  working = deps.read_config()
  local ok, m = pcall(ui.menu, { title = T.title, subtitle = T.subtitle, width = PANEL_WIDTH, height = PANEL_HEIGHT, build = build_menu })
  if not ok then DCT.warn("menu: %s", tostring(m)); return end
  local built, w = pcall(m.build, m, pc)
  if not built then DCT.warn("menu: nie mogę zbudować panelu: %s", tostring(w)); return end
  -- Pierwszy przycisk to „X” z nagłówka; bez tego zamykałby menu ModKitu, a nie panel.
  local x = m.controls[1]
  if x and x.fn then x.fn = close_panel end
  w.bIsFocusable = false -- klawiatura zostaje przy oknie gry, więc Esc zamyka oba
  w:SetVisibility(4) -- widoczny, sam nie łapie myszy
  w:AddToViewport(50) -- nad oknem gry
  panel = { menu = m, widget = w, sliders = m.sliders, moved = os.clock() }
  DCT.every(50, paint_loop)
  DCT.log("menu otwarte nad oknem „Rozpocznij grę”")
end

-- Położenia kontrolek --------------------------------------------------------------------
-- Silnik nie udostępnia z Luy geometrii widgetów (struktura wychodzi pusta, a funkcji
-- pomocniczych nie ma w tej wersji). Zna za to skalę interfejsu, rozmiar viewportu i pożądane
-- rozmiary widgetów. Okno panelu ma stały rozmiar i jest wyśrodkowane, a listę buduję ja, więc
-- położenie każdej kontrolki w jednostkach układu wychodzi z wypełnień i wysokości nad nią.

-- Wysokość pożądana widgetu (jednostki układu), albo nil.
local function height_of(w)
  local ok, h = pcall(function()
    local v = w:GetDesiredSize()
    return number(v.Y)
  end)
  return ok and h or nil
end

-- Szerokość pożądana widgetu (jednostki układu), albo nil.
local function width_of(w)
  local ok, wd = pcall(function()
    local v = w:GetDesiredSize()
    return number(v.X)
  end)
  return ok and wd or nil
end

-- skala, szerokość i wysokość viewportu w pikselach, albo nil.
local function viewport_of(pc)
  local ok, scale, vw, vh = pcall(function()
    local lib = DCT.object(LAYOUT)
    local v = lib:GetViewportSize(pc)
    return lib:GetViewportScale(pc), number(v.X), number(v.Y)
  end)
  if ok and scale and vw and vh and scale > 0 then return scale, vw, vh end
  return nil
end

-- Położenia w pikselach viewportu, albo nil i powód:
--   sliders[klucz] i buttons[kontrolka z m.controls] = { x, y, w, h }; skala, okno (x, y, w, h).
layout = function(p)
  local m, s = p.menu, DCT.ui.style()
  local pc = DCT.player()
  local scale, vw, vh
  if pc then scale, vw, vh = viewport_of(pc) end
  if not scale then return nil, "brak skali albo rozmiaru viewportu" end
  local ox, oy = (vw - PANEL_WIDTH * scale) / 2, (vh - PANEL_HEIGHT * scale) / 2
  local function rect(x, y, w, h) return { x = ox + x * scale, y = oy + y * scale, w = w * scale, h = h * scale } end
  local out = { sliders = {}, buttons = {}, skala = scale,
    okno = { x = ox, y = oy, w = PANEL_WIDTH * scale, h = PANEL_HEIGHT * scale } }

  -- Kolumna okna (tak buduje ją ModKit): nagłówek, ewentualny pasek „top”, lista, stopka. ModKit
  -- dokładał już nowe dzieci, więc wysokości przed listą liczę po kolei, a stopkę biorę po nazwie.
  local ok, before, footer_h = pcall(function()
    local column, list_name, sum = m.list:GetParent(), m.list:GetFullName(), 0
    for i = 0, 31 do
      local child = column:GetChildAt(i)
      if not alive(child) then break end
      if child:GetFullName() == list_name then return sum, height_of(m.footer) end
      local h = height_of(child)
      if not h then return nil end
      sum = sum + h
    end
    return nil, height_of(m.footer)
  end)
  if not ok or not (before and footer_h) or footer_h <= 0 then return nil, "brak wysokości nagłówka i stopki" end

  -- Lista: treść pod nagłówkiem. Gdy jest wyższa od listy, jest przewinięta o „offset” do góry.
  -- Bez odczytu przewinięcia jest ono nieznane, więc dłuższa lista wyklucza liczenie położeń.
  local top = s.SpaceXL + before + s.SpaceL
  local visible = PANEL_HEIGHT - 2 * s.SpaceXL - before - footer_h - 2 * s.SpaceL
  local heights, content = {}, 0
  for i, item in ipairs(m.items) do
    heights[i] = height_of(item)
    if not heights[i] or heights[i] <= 0 then return nil, "brak wysokości elementu listy" end
    content = content + heights[i]
  end
  local ok_off, offset = pcall(function() return m.list:GetScrollOffset() end)
  if not ok_off or type(offset) ~= "number" then
    offset = 0
    if content > visible + 1 then return nil, string.format("lista do przewijania (%.0f z %.0f)", content, visible) end
  end
  local by_gap = {}
  for _, sl in ipairs(p.sliders) do by_gap[sl.gap] = sl end
  local y = -offset
  for i, item in ipairs(m.items) do
    local sl = by_gap[item]
    if sl then
      local line_h = height_of(sl.line)
      if not line_h or line_h <= 0 then return nil, "brak wysokości wiersza karty" end
      -- w karcie: wiersz z nazwą, ramka suwaka (+6); w ramce pasek (+4)
      -- szerokość paska: okno minus wypełnienia okna, karty i ramki, odstęp z prawej i pasek przewijania
      local bar_w = PANEL_WIDTH - 2 * s.SpaceXL - s.SpaceM - SCROLLBAR - 2 * SCROLLBAR_PAD - 2 * s.SpaceL - 2 * SLIDER_PAD
      out.sliders[sl.key] = rect(s.SpaceXL + s.SpaceL + SLIDER_PAD, top + y + line_h + 6 + 4, bar_w, SLIDER_HEIGHT)
    end
    y = y + heights[i]
  end

  -- Przyciski: „X” na końcu nagłówka, reszta w stopce wyrównanej do prawej, po 8 jednostek odstępu.
  -- m.controls miesza przyciski z wpisami odświeżania kart, więc bierze tylko te z przyciskiem.
  local buttons = {}
  for _, c in ipairs(m.controls) do
    if c.fn and alive(c.box) then buttons[#buttons + 1] = c end
  end
  local xw = width_of(buttons[1] and buttons[1].box)
  if not xw or xw <= 0 then return nil, "brak szerokości „X”" end
  -- „X” jest w wierszu nagłówka wyśrodkowany w pionie: nagłówek jest wyższy niż ten przycisk.
  local okH, head_h = pcall(function() return height_of(m.list:GetParent():GetChildAt(0)) end)
  local x_dy = okH and head_h and math.max(0, (head_h - s.ControlHeightSmall) / 2) or 0
  out.buttons[buttons[1]] = rect(PANEL_WIDTH - s.SpaceXL - xw, s.SpaceXL + x_dy, xw, s.ControlHeightSmall)
  local total, widths = 0, {}
  for i = 2, #buttons do
    widths[i] = width_of(buttons[i].box)
    if not widths[i] or widths[i] <= 0 then return nil, "brak szerokości przycisku" end
    total = total + 8 + widths[i]
  end
  local x = PANEL_WIDTH - s.SpaceXL - total
  for i = 2, #buttons do
    x = x + 8
    out.buttons[buttons[i]] = rect(x, PANEL_HEIGHT - s.SpaceXL - footer_h, widths[i], footer_h)
    x = x + widths[i]
  end
  return out
end

-- Kliknięcia ----------------------------------------------------------------------------

local function run_button(p, c, how)
  DCT.log("klik (%s): przycisk", how)
  start_hold(p) -- do puszczenia następne wołania są powtórzeniami
  c.fn()
  if panel == p then p.menu:paint() end
end

local function start_drag(p, sl, n, how)
  start_hold(p)
  p.drag = sl
  set_index(sl, n)
  DCT.log("klik (%s): suwak %s -> x%s", how, sl.key, num(working[sl.key]))
end

local function handle_press()
  local p = panel
  if not p then return end
  local ok, e = pcall(function()
    local mx, my = mouse_xy()
    local lay, why = nil, "brak pozycji kursora"
    if mx then lay, why = layout(p) end
    if not p.layout_note then -- jedno zdanie na panel: po czym rozpoznaje kliknięcia
      p.layout_note = true
      if lay then
        DCT.log("klik rozpoznawany po pozycji kursora (skala %s, okno x %s, y %s, kursor %s, %s)",
          tostring(lay.skala), tostring(math.floor(lay.okno.x)), tostring(math.floor(lay.okno.y)), tostring(mx), tostring(my))
      else
        DCT.log("klik rozpoznawany po najechaniu (%s; kursor %s, %s)", tostring(why), tostring(mx), tostring(my))
      end
    end
    if lay then
      p.lay = lay
      for _, sl in ipairs(p.sliders) do
        local n = sl:index_at(mx, my, false, lay.sliders[sl.key])
        if n then return start_drag(p, sl, n, "pozycja " .. tostring(mx) .. ", " .. tostring(my)) end
      end
      for _, c in ipairs(p.menu.controls) do
        local r = lay.buttons[c]
        if r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h then return run_button(p, c, "pozycja") end
      end
      DCT.log("klik: poza kontrolkami panelu (kursor %s, %s)", tostring(mx), tostring(my))
      return
    end
    for _, sl in ipairs(p.sliders) do -- bez położenia nie ma też przeciągania: tylko wybór segmentu
      local n = sl:hovered_index()
      if n then
        p.pressed = os.clock()
        set_index(sl, n)
        DCT.log("klik (najechanie): suwak %s -> x%s", sl.key, num(working[sl.key]))
        return
      end
    end
    for _, c in ipairs(p.menu.controls) do
      if c.fn and alive(c.box) and hovered(c.box) then return run_button(p, c, "najechanie") end
    end
    DCT.log("klik: poza kontrolkami panelu")
  end)
  if not ok then
    DCT.warn("menu zamknięte: %s", tostring(e))
    if panel == p then close_panel() end
  end
end

local function on_key_press()
  local p = panel
  if not p then return end
  local now, h = os.clock(), p.hold
  if h and not forced then -- trwa trzymanie: kolejne wołanie jest powtórzeniem, puszczeniem albo nowym naciśnięciem
    local down, gap = button_down(), now - h.last
    -- Bez stanu przycisku wołanie zgodne z rytmem powtórzeń jest powtórzeniem; poza rytmem to nowe
    -- naciśnięcie, bo poprzedne wołanie było puszczeniem. h.t to odstęp między powtórzeniami.
    local off_rhythm = down == nil and h.t ~= nil and math.abs(gap - h.t) > math.max(0.04, 0.25 * h.t)
    if down ~= false and not off_rhythm then
      if down == nil and h.repeats >= 1 and h.t == nil then h.t = gap end
      h.last, h.repeats = now, h.repeats + 1
      return
    end
    p.hold, p.drag = nil, nil
    if down == false then return end -- przycisk puszczony: to wołanie jest z puszczenia
  end
  handle_press()
end

-- Kiedy pokazywać -----------------------------------------------------------------------

local function is_shown(w)
  local ok, v = pcall(function() return w:GetVisibility() end)
  return ok and v ~= COLLAPSED and v ~= HIDDEN
end

-- exists: okno gry w ogóle jest w pamięci; visible: któreś jego wystąpienie jest widoczne.
local function dialog_state()
  local exists, visible = false, false
  for _, w in ipairs(DCT.find_all(DIALOG)) do
    exists = true
    if is_shown(w) then visible = true end
  end
  return exists, visible
end

local ticks = 0 -- kolejne odczyty z rzędu, w których okno gry jest widoczne

-- Zdarzenie map_loaded nie odpala się przy każdym starcie gry: hook LoadMap bywa zarejestrowany
-- za późno i menu główne ładuje się bez niego. Dlatego przy każdym odczycie sprawdzam bieżący
-- świat gry: tylko w nim panel może się pokazać.
local function in_menu_world()
  local ok, name = pcall(function() return DCT.world():GetFullName() end)
  return ok and type(name) == "string" and name:find("L_MainMenu", 1, true) ~= nil
end

local function watch()
  if forced_open then return end -- panel otwarty przez sondę: obserwacja okna gry nie miesza się
  if not in_menu_world() then
    ticks, offered = 0, false
    if panel then close_panel() end
    return
  end
  local exists, visible = dialog_state()
  if visible then
    ticks = ticks + 1
    -- Po starcie widget powstaje widoczny, a gra zwija go dopiero po chwili. Czekam więc, aż
    -- okno było raz schowane i widać je od dwóch odczytów: wtedy to kliknięcie gracza.
    if seen_hidden and ticks >= 2 and not panel and not offered then -- raz na jedno otwarcie
      offered = true
      open_panel()
    end
  else
    ticks, offered = 0, false
    if exists then seen_hidden = true end
    if panel then close_panel() end
  end
end

function M.start(d)
  deps = d
  -- Zdarzenia tylko zamykają panel od razu; czy jesteśmy w menu głównym, decyduje świat gry.
  DCT.on("map_loaded", function(world)
    local name = "?"
    pcall(function() name = world:GetFullName() end)
    if not name:find("L_MainMenu", 1, true) then close_panel() end
  end)
  DCT.on("game_ready", close_panel)
  -- Zdarzenia myszy na widgecie utworzonym z Luy nie odpalają się w tej grze (sprawdzone
  -- w grze 1.0.2), więc lewy przycisk idzie z podpięcia klawisza.
  local ok, e = pcall(DCT.key, "LEFT_MOUSE_BUTTON", on_key_press)
  if not ok then DCT.warn("menu: lewy przycisk myszy niepodpięty: %s", tostring(e)) end
  -- Do testów bez prawdziwej myszy: Ctrl+Shift+Alt+F6 woła to samo, co naciśnięcie albo
  -- puszczenie lewego przycisku, a pozycję kursora bierze z debug_mouse.txt.
  pcall(DCT.key, "F6", { "CONTROL", "SHIFT", "ALT" }, on_key_press)
  DCT.every(150, watch)
  DCT.log("menu: czekam na okno „Rozpocznij grę” w menu głównym")
end

-- Interfejs dla sond: z innego moda `DCT.import("HardMode")`. Pozwala przećwiczyć panel w grze
-- bez myszy i klawiatury. open() pokazuje panel także bez okna gry (tylko w menu głównym).
function M.api()
  return {
    open = function()
      if not in_menu_world() then return false end -- panel należy do menu głównego, także dla sond
      offered, forced_open = true, true
      open_panel()
      return panel ~= nil
    end,
    press = function(x, y) forced = { x = x, y = y }; on_key_press() end, -- naciśnięcie na pozycji
    move = function(x, y) forced = { x = x, y = y } end, -- ruch z trzymanym przyciskiem
    release = function() forced = nil; if panel then panel.drag, panel.hold = nil, nil end end, -- puszczenie
    close = close_panel,
    -- Położenia w pikselach viewportu: sliders[klucz] = { x, y, w, h }, buttons[kontrolka];
    -- drugi wynik to powód, gdy położeń nie da się liczyć.
    rects = function()
      if not panel then return nil, "panel zamknięty" end
      return layout(panel)
    end,
    state = function()
      local out = { open = panel ~= nil }
      if panel then
        out.drag = panel.drag and panel.drag.key or false
        for _, sl in ipairs(panel.sliders) do out[sl.key] = working[sl.key] end
      end
      return out
    end,
  }
end

return M
