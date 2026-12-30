-- UpgradeAll/game.lua: dostęp do gry: rejestr postawionych rzeczy, łańcuchy ulepszeń, pieniądze i wywołanie ulepszenia.
--
-- Fakty o grze 1.0.2 (build 27393617) z dumpu Ctrl+F8 i z tekstów interfejsu w pliku exe (2026-12-18):
--   - ulepszenie to ADCTPlayerController:ServerUpgradeBuildable; klawisz U robi to samo dla rzeczy pod celownikiem
--     („Racks upgrade in place … Its parts, cables and project stay”, „Costs {1}: the new rack minus what this one cost”);
--   - łańcuchy: DCTUpgradeSettings.Chains („Racki”, 5 stopni; „Racki dyskowe”, 2 stopnie), Steps to miękkie referencje definicji;
--   - rejestr postawionych rzeczy: BaquBuildManager.Placed[i] z Actor, Definition i PaidCost.
-- NIEPOTWIERDZONE w grze: parametry ServerUpgradeBuildable (czytane przez refleksję), czy gra przyjmuje ulepszenie rzeczy
-- poza zasięgiem ręki i czy po ulepszeniu zostaje ten sam aktor. Obie niewiadome są logowane przy pierwszym użyciu.

local Core = require("core")
local Infrastructure = require("infrastructure")

local Game = {}

Game.RPC_NAME = "ServerUpgradeBuildable"
Game.RPC = "/Script/AITycoon.DCTPlayerController:ServerUpgradeBuildable"
Game.KSL = "/Script/Engine.Default__KismetSystemLibrary"
Game.PROGRESSION = "/Game/DCT/Data/DA_DCT_Progression.DA_DCT_Progression"
Game.BUILD_SETTINGS = "/Script/BaquBuild.Default__BaquBuildSettings"
Game.ACTION_SETTINGS = "DCTBuildActionSettings"
Game.FAR = 1000000        -- zasięg na czas wywołania, gdy włączono reach_bypass
Game.NEAR_CM = 30         -- „ten sam aktor”: zamieniony aktor stoi tu, gdzie stary
Game.BYPASS = false

-- Łańcuchy z dumpu 2026-12-18: używane, gdy ustawień gry nie da się odczytać.
Game.BUILTIN = {
  { name = "Racki", steps = { "DA_Build_ServerRack", "DA_Build_ServerRackT2", "DA_Build_ServerRackT3",
    "DA_Build_ServerRackT4", "DA_Build_ServerRackT5" } },
  { name = "Racki dyskowe", steps = { "DA_Build_StorageRackS1", "DA_Build_StorageRackS2" } },
}

local function valid(o)
  local ok, r = pcall(function() return o ~= nil and DCT.valid(o) == true end)
  return ok and r == true
end

-- Tekst z gry: FString/FName/FText przez DCT.value, na wszelki wypadek jeszcze przez ToString.
local function text_of(v, fallback)
  local ok, plain = pcall(DCT.value, v)
  if ok and type(plain) == "string" then return plain end
  local oks, s = pcall(function() return v:ToString() end)
  if oks and type(s) == "string" then return s end
  return fallback
end

local function full(o)
  local ok, name = pcall(function() return o:GetFullName() end)
  return ok and type(name) == "string" and name or nil
end

-- "BaquBuildableDefinition /Game/DCT/Data/DA_Build_X.DA_Build_X" -> "DA_Build_X"
local function short(o)
  local name = full(o)
  return name and name:match("%.([%w_%-]+)$") or nil
end

-- Tożsamość obiektów: nigdy nie wołaj metody na pustej referencji, pcall przed tym nie chroni.
local function same(a, b)
  if a == b then return true end
  if not (valid(a) and valid(b)) then return false end
  local ok, x, y = pcall(function() return a:GetAddress(), b:GetAddress() end)
  return ok and x ~= nil and x == y
end

local function address(o)
  local ok, x = pcall(function() return o:GetAddress() end)
  return ok and tonumber(x) or nil
end

local function location(o)
  local ok, l = pcall(function() return o:K2_GetActorLocation() end)
  if ok and type(l) == "table" and type(l.X) == "number" then return { x = l.X, y = l.Y, z = l.Z } end
  return nil
end

local function distance(a, b)
  if not (a and b) then return nil end
  local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
  return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function here()
  local pc = DCT.player()
  local pawn = pc and pc.Pawn
  return valid(pawn) and location(pawn) or nil
end

-- Rodzina szafy: najpierw po nazwie definicji (waniliowe), potem po klasie aktora — szafy
-- z modów mają własne nazwy definicji, ale aktor zostaje klasy waniliowej (IsA).
local function family_of(ref, def)
  if type(def) == "string" then
    if def:find("DA_Build_ServerRack", 1, true) == 1 then return "rack" end
    if def:find("DA_Build_StorageRack", 1, true) == 1 then return "array" end
  end
  if not valid(ref) then return nil end
  local okr, r = pcall(function() return ref:IsA("/Script/AITycoon.DCTServerRack") == true end)
  if okr and r then return "rack" end
  local oka, a = pcall(function() return ref:IsA("/Script/AITycoon.DCTStorageRack") == true end)
  if oka and a then return "array" end
  return nil
end

-- Postawione rzeczy: { { ref = aktor, id = adres, def = "DA_Build_X", family = "rack"/"array", paid = , dist = cm }, ... }
-- Krótki cache rejestru: pełny skan (find_all + pozycje każdego aktora) na wątku gry daje zacięcia
-- przy każdym wyborze (2026-12-19). Odległości liczone na świeżo z zapamiętanych pozycji; po montażu
-- albo ulepszeniu wołaj Game.invalidate_placed() (robi to console.lua).
local PLACED_TTL = 1.0
local placed_cache = nil   -- { list = {...bez dist}, pos = {[id] = pozycja}, when }

function Game.invalidate_placed() placed_cache = nil end

function Game.placed()
  local me, now = here(), os.clock()
  if placed_cache and now - placed_cache.when < PLACED_TTL then
    local out = {}
    for _, p in ipairs(placed_cache.list) do
      if valid(p.ref) then
        p.dist = distance(placed_cache.pos[p.id], me)
        out[#out + 1] = p
      end
    end
    return out
  end
  local raw, pos, out = {}, {}, {}
  local ok, managers = pcall(DCT.find_all, "BaquBuildManager")
  for _, m in ipairs(ok and managers or {}) do
    if valid(m) then
      local n = 0
      pcall(function() n = #m.Placed end)
      for i = 1, math.tointeger(n) or 0 do
        local oke, item = pcall(function()
          local e = m.Placed[i]
          local actor, def = e.Actor, e.Definition
          if not valid(actor) or not valid(def) then return nil end
          local name = short(def)
          if not name then return nil end
          return { ref = actor, id = address(actor), def = name, paid = tonumber(e.PaidCost) }
        end)
        if oke and item then
          if item.id == nil then
            -- bez adresu aktora nie da się wpisać do pos (table index is nil) — pomiń z ostrzeżeniem
            DCT.warn("rejestr: pozycja bez czytelnego adresu pominięta (%s)", tostring(item.def))
          else
            pcall(function() item.family = family_of(item.ref, item.def) end)
            raw[#raw + 1] = item
            pos[item.id] = location(item.ref)
            item.dist = distance(pos[item.id], me)
            out[#out + 1] = item
          end
        end
      end
    end
  end
  placed_cache = { list = raw, pos = pos, when = now }
  return out
end

-- Diagnostyka po wczytaniu: co stoi w hali, żeby w logu było widać, co jeszcze dałoby się ulepszać.
function Game.log_placed()
  local counts, names, parts = {}, {}, {}
  for _, p in ipairs(Game.placed()) do
    if not counts[p.def] then counts[p.def] = 0; names[#names + 1] = p.def end
    counts[p.def] = counts[p.def] + 1
  end
  table.sort(names)
  for _, name in ipairs(names) do parts[#parts + 1] = string.format("%s x%d", name, counts[name]) end
  local text = table.concat(parts, ", ")
  if #text > 700 then text = text:sub(1, 700) .. "…" end
  DCT.log("postawione: %s", text)
end

-- Definicje i łańcuchy --------------------------------------------------------------------------

local cache = {}
local sigs = {}   -- [ścieżka funkcji] = { sig = ... } albo { why = "unsupported" }

function Game.reset() cache = {}; sigs = {} end

local function tr(name, detail)
  local f = Game.trace
  if f then f(name, detail) end
end

local function unlock_level(def)
  local level = nil
  pcall(function()
    tr("info:unlock start", def)
    local ksl, prog = DCT.object(Game.KSL), DCT.object(Game.PROGRESSION)
    if not ksl or not prog then return end
    local want = full(def)
    local rows = prog.BuildableUnlocks
    for i = 1, #rows do
      local o = ksl:Conv_SoftObjectReferenceToObject(rows[i].Definition)
      if valid(o) and full(o) == want then level = tonumber(rows[i].Level) return end
    end
  end)
  tr("info:unlock koniec", tostring(level))
  return level
end

-- { name = nazwa z gry, cost = cena z katalogu, unlock = poziom firmy albo nil }; nil, gdy definicja nie jest załadowana.
function Game.info(def)
  if cache[def] ~= nil then return cache[def] end
  local out = nil
  local ok, e = pcall(function()
    tr("info:obiekt", def)
    local d = DCT.object("/Game/DCT/Data/" .. def .. "." .. def)
    if not valid(d) then tr("info:brak definicji", def) return end
    tr("info:ważna", def)
    out = { name = text_of(d.DisplayName, def), cost = tonumber(d.Cost), unlock = unlock_level(d) }
    tr("info:przeczytana", def)
  end)
  if not ok then DCT.warn("definicja %s: %s", def, tostring(e)) end
  if out then cache[def] = out end
  return out
end

-- Łańcuchy ulepszeń z ustawień gry; przy niepowodzeniu tabela z dumpu. Łańcuch brany jest tylko w całości.
function Game.chains()
  if cache.chains then return cache.chains end
  local out = {}
  pcall(function()
    local ksl, s = DCT.object(Game.KSL), DCT.settings("DCTUpgradeSettings")
    if not ksl or not s then return end
    for i = 1, #s.Chains do
      local c = s.Chains[i]
      local steps = {}
      for j = 1, #c.Steps do
        local d = ksl:Conv_SoftObjectReferenceToObject(c.Steps[j])
        local name = valid(d) and short(d)
        if name then steps[#steps + 1] = name end
      end
      if #steps >= 2 and #steps == #c.Steps then
        out[#out + 1] = { name = text_of(c.Name, ("chain " .. i)), steps = steps }
      end
    end
  end)
  if #out == 0 then
    DCT.log("łańcuchów ulepszeń nie daje się odczytać z gry: tabela z dumpu")
    for i, c in ipairs(Game.BUILTIN) do out[i] = c end
  end
  local lines = {}
  for _, c in ipairs(out) do lines[#lines + 1] = c.name .. ": " .. table.concat(c.steps, " > ") end
  DCT.log("łańcuchy: %s", table.concat(lines, "; "))
  cache.chains = out
  return out
end

-- Wywołanie ulepszenia --------------------------------------------------------------------------

local TRIVIAL = {
  BoolProperty = false, ByteProperty = 0, EnumProperty = 0, IntProperty = 0, Int64Property = 0,
  UInt16Property = 0, UInt32Property = 0, UInt64Property = 0, FloatProperty = 0.0, DoubleProperty = 0.0,
}

-- Czy params (w kolejności z funkcji) nadają się do wywołania: jedna rzecz do ulepszenia, reszta prosta.
-- values: wartości po nazwie parametru (np. ExpectedTier = 2). Parametr wyjściowy prostego typu dostaje
-- tabelę {}, którą UE4SS wypełnia po wywołaniu (wynik czyta Game:begin). Zwraca argumenty i indeksy out.
function Game.args_for(params, ref, values)
  values = values or {}
  local args, outs, objects, used = {}, {}, 0, false
  for _, p in ipairs(params) do
    if p.object and not p.out then objects = objects + 1 end
  end
  if objects ~= 1 then return nil end
  for i, p in ipairs(params) do
    if p.object then
      if p.out then return nil end           -- obiekt wyjściowy: nie umiemy bezpiecznie
      if not used then args[i] = ref end
      used = true
    elseif p.kind == "StructProperty" then
      args[i] = nil
    elseif TRIVIAL[p.kind] ~= nil then
      if p.out then
        -- Tabela jak w konwencji parametrów wyjściowych UE4SS; jeśli mamy wartość, wypełniamy wstępnie
        -- (parametr może być wejściowo-wyjściowy). Wynik gra wpisze z powrotem.
        args[i] = values[p.name] ~= nil and { [p.name] = values[p.name] } or {}
        outs[#outs + 1] = i
      elseif values[p.name] ~= nil then
        args[i] = values[p.name]
      else
        args[i] = TRIVIAL[p.kind]
      end
    else
      return nil
    end
  end
  return args, outs
end

local function describe(p)
  local d = { name = "?", kind = "?", object = false, out = false, flags = nil }
  pcall(function()
    d.name = p:GetFName():ToString()
    d.kind = p:GetClass():GetFName():ToString()
    d.object = d.kind == "ObjectProperty"
    local flags = math.tointeger(tonumber(p.PropertyFlags))
    -- CPF_OutParm 0x100, CPF_ReturnParm 0x400. Flagi nieznane (nil) nie wykluczają parametru:
    -- złe -1 zrobiło z(Target) parametr wyjściowy i mod odmówił pracy (2026-12-18, gra 1.0.2).
    d.flags = flags
    if flags then d.out = (flags & 0x500) ~= 0 end
  end)
  return d
end

local sig_state = nil   -- { sig = ... } albo { why = "unsupported" }

-- Parametry ServerUpgradeBuildable, czytane raz z refleksji: { params, n, text }. nil i powód, gdy nieobsługiwane.
function Game.signature()
  if sig_state then
    if sig_state.sig then return sig_state.sig end
    return nil, sig_state.why
  end
  local fn = DCT.object(Game.RPC)
  local params, ok = {}, false
  if fn then
    ok = pcall(function() fn:ForEachProperty(function(p) params[#params + 1] = describe(p) end) end)
  end
  local text, flag_text = {}, {}
  for i, p in ipairs(params) do
    text[i] = p.name .. ":" .. p.kind .. (p.out and "(out)" or "")
    flag_text[i] = p.name .. "=" .. (p.flags ~= nil and string.format("%x", p.flags) or "?")
  end
  local line = table.concat(text, ", ")
  -- Parametr wyjściowy prostego typu jest w porządku (dostaje tabelę); wyjściowy obiekt odpada.
  if fn and ok and Game.args_for(params, false) then
    sig_state = { sig = { params = params, n = #params, text = line } }
    DCT.log("%s(%s)  [flagi: %s]", Game.RPC_NAME, line, table.concat(flag_text, ", "))
    return sig_state.sig
  end
  sig_state = { why = "unsupported" }
  DCT.warn("%s: nieobsługiwana sygnatura (%s): %s", Game.RPC_NAME, ok and "przeczytana" or "nieprzeczytana", line)
  return nil, "unsupported"
end

local function tier(ref)
  local t = nil
  pcall(function()
    if ref:IsA("/Script/AITycoon.DCTServerRack") == true then t = tonumber(ref:GetRackTier()) end
  end)
  return t
end

function Game.call(pc, args, n)
  local action, reach, build, maxd = nil, nil, nil, nil
  if Game.BYPASS then
    pcall(function()
      action = DCT.settings(Game.ACTION_SETTINGS)
      reach = action.LookReach
      action.LookReach = Game.FAR
    end)
    pcall(function()
      build = DCT.object(Game.BUILD_SETTINGS)
      maxd = build.MaxBuildDistance
      build.MaxBuildDistance = Game.FAR
    end)
  end
  local ok, e = pcall(function() pc[Game.RPC_NAME](pc, table.unpack(args, 1, n)) end)
  -- Odtworzenie tylko z odczytaną wartością: zapis nil do natywnej właściwości liczbowej
  -- mógłby utrwalić brak albo wywalić silnik (wzór parts.lua: zapis warunkowany reach ~= nil).
  if action and reach ~= nil then pcall(function() action.LookReach = reach end) end
  if build and maxd ~= nil then pcall(function() build.MaxBuildDistance = maxd end) end
  return ok, e
end

-- Adapter dla core.lua: funkcje z dwukropkiem, bo core.lua podaje adapter jako pierwszy argument ----

-- Rodzaje do ulepszenia; nil i powód ("nogame", "host", "unsupported"), gdy mod nie może działać.
function Game:classes()
  if not DCT.game_state() then return nil, "nogame" end
  if not DCT.has_authority() then return nil, "host" end
  local sig, why = Game.signature()
  if not sig then return nil, why end
  local plan = Core.plan(Game.placed(), Game.chains(), Game.info)
  return Core.visible(plan, DCT.level())   -- DCT.level to funkcja: poziom firmy albo nil
end

-- Rzecz pod celownikiem: jej adres albo nil.
function Game:aimed()
  local id = nil
  pcall(function()
    local _, info = DCT.aim()
    local placed = info and info.placed
    if valid(placed) then id = address(placed) end
  end)
  return id
end

function Game:money()
  return DCT.money()
end

-- Woła ulepszenie gry dla ref. extra: { tier = n } — trafia do parametru ExpectedTier
-- (sygnatura z gry 2026-12-18: Target:ObjectProperty, ExpectedTier:IntProperty). Zwraca token albo nil i powód.
function Game:begin(ref, next, extra)
  local sig, why = Game.signature()
  if not sig then return nil, why end
  local pc = DCT.player()
  if not valid(pc) then return nil, "error" end
  if not valid(ref) then return nil, "gone" end
  local values = {}
  if extra and extra.tier ~= nil then values.ExpectedTier = extra.tier end
  local args, outs = Game.args_for(sig.params, ref, values)
  if not args then return nil, "unsupported" end
  local token = { ref = ref, next = next, loc = location(ref), money = DCT.money(), tier = tier(ref) }
  local ok, e = Game.call(pc, args, sig.n)
  if ok and outs then
    for _, i in ipairs(outs) do
      local name = sig.params[i] and sig.params[i].name or ("#" .. tostring(i))
      local v = nil
      pcall(function() v = tonumber(args[i][name]) end)
      if v ~= nil then DCT.log("%s: parametr wyjściowy %s = %s", Game.RPC_NAME, name, tostring(v)) end
    end
  end
  if not ok then
    DCT.warn("%s: %s", Game.RPC_NAME, tostring(e))
    return nil, "error"
  end
  return token
end

-- Efekt ulepszenia: nil, gdy jeszcze nie widać; { ok = true, cost = różnica pieniędzy }, gdy się udało.
-- Udało się, gdy w rejestrze rzecz ma już następny stopień albo gdy szafa ma wyższy tier.
-- Zamieniony aktor liczy się tylko wtedy, gdy starego nie ma już w rejestrze: sam sąsiad wyższego stopnia
-- to za mało.
function Game:check(token)
  local now_def, listed, moved = nil, false, false
  pcall(function()
    local ok, managers = pcall(DCT.find_all, "BaquBuildManager")
    for _, m in ipairs(ok and managers or {}) do
      if valid(m) then
        local n = 0
        pcall(function() n = #m.Placed end)
        for i = 1, math.tointeger(n) or 0 do
          local oke, hit = pcall(function()
            local e = m.Placed[i]
            local actor, def = e.Actor, e.Definition
            if not valid(actor) or not valid(def) then return nil end
            local name = short(def)
            if not name then return nil end
            if same(actor, token.ref) then return { same = true, def = name } end
            if name == token.next and token.loc then
              local d = distance(location(actor), token.loc)
              if d and d <= Game.NEAR_CM then return { moved = true } end
            end
            return nil
          end)
          if oke and hit then
            if hit.same then now_def, listed = hit.def, true else moved = true end
          end
        end
      end
    end
  end)
  local rose = false
  if token.tier and valid(token.ref) then
    local now_tier = tier(token.ref)
    rose = now_tier ~= nil and now_tier > token.tier
  end
  if now_def == token.next or rose or (moved and not listed) then
    local money = DCT.money()
    return { ok = true, cost = (token.money ~= nil and money ~= nil) and (token.money - money) or nil }
  end
  return nil
end

-- Akcje natywnego menu szafy (2026-12-19, "pełna funkcjonalność"): bezpieczny wzorzec
-- ServerUpgradeBuildable — jedna rzecz obiektowa + wartości proste po nazwie, sygnatura z refleksji. --

-- Sygnatura dowolnej funkcji gry po ścieżce (wzór signature(), cache per ścieżka).
local function signature_of(path, label)
  if sigs[path] ~= nil then
    if sigs[path].sig then return sigs[path].sig end
    return nil, sigs[path].why
  end
  local fn = DCT.object(path)
  local params, ok = {}, false
  if fn then
    ok = pcall(function() fn:ForEachProperty(function(p) params[#params + 1] = describe(p) end) end)
  end
  local text = {}
  for i, p in ipairs(params) do text[i] = p.name .. ":" .. p.kind .. (p.out and "(out)" or "") end
  local line = table.concat(text, ", ")
  if fn and ok and Game.args_for(params, false) then
    sigs[path] = { sig = { params = params, n = #params, text = line } }
    DCT.log("%s(%s)", label or path, line)
    return sigs[path].sig
  end
  sigs[path] = { why = "unsupported" }
  DCT.warn("%s: nieobsługiwana sygnatura (%s): %s", label or path, ok and "przeczytana" or "nieprzeczytana", line)
  return nil, "unsupported"
end

-- Wywołanie metody obj:name: jedna rzecz obiektowa (target, domyślnie sam obj) + values po nazwie
-- parametru. Zwraca true albo nil i powód.
function Game.call_action(obj, class_path, name, target, values)
  local sig, why = signature_of(class_path .. ":" .. name, name)
  if not sig then return nil, why end
  if not valid(obj) then return nil, "gone" end
  local args = Game.args_for(sig.params, target or obj, values or {})
  if not args then return nil, "unsupported" end
  local ok, e = pcall(function() obj[name](obj, table.unpack(args, 1, sig.n)) end)
  if not ok then
    DCT.warn("%s: %s", name, tostring(e))
    return nil, "error"
  end
  return true
end

-- Pierwszy parametr prosty podanego rodzaju dostaje wartość (nazwa parametru bywa nieznana,
-- więc czytamy ją z sygnatury; bez takiego parametru wartość ginie).
local function with_first_simple(sig, kinds, value)
  local values = {}
  for _, p in ipairs(sig.params or {}) do
    if not p.object and not p.out and kinds[p.kind] then values[p.name] = value return values end
  end
  return values
end

-- Sprzedaż szafy razem z zawartością (ClientSellRackResult wraca z refundem i powodem).
function Game.sell_rack(ref)
  local pc = DCT.player()
  if not valid(pc) then return nil, "nogame" end
  return Game.call_action(pc, "/Script/AITycoon.DCTPlayerController", "ServerSellRackWithContents", ref, {})
end

-- Zasilanie szafy (SetPoweredOn: bool). Sygnatura NIE MA parametru obiektowego, a adapter
-- wymusza dokładnie jeden — wołamy więc bezpośrednio na szafie (sprawdzone w grze 21:08).
function Game.set_power(ref, on)
  if not valid(ref) then return nil, "gone" end
  local ok, e = pcall(function() ref.SetPoweredOn(ref, on ~= false) end)
  if not ok then
    DCT.warn("SetPoweredOn: %s", tostring(e))
    return nil, "error"
  end
  return true
end

-- Tryb pracy szafy (ServerSetRackMode: liczba/enum).
function Game.set_mode(ref, mode)
  local pc = DCT.player()
  if not valid(pc) then return nil, "nogame" end
  local sig, why = signature_of("/Script/AITycoon.DCTPlayerController:ServerSetRackMode", "ServerSetRackMode")
  if not sig then return nil, why end
  return Game.call_action(pc, "/Script/AITycoon.DCTPlayerController", "ServerSetRackMode", ref,
    with_first_simple(sig, { IntProperty = true, Int64Property = true, ByteProperty = true,
      EnumProperty = true, UInt32Property = true }, tonumber(mode) or 0))
end

-- Grupa szafy (ServerSetRackGroup) i tryb grupy (ServerSetRackGroupMode).
function Game.set_group(ref, group)
  local pc = DCT.player()
  if not valid(pc) then return nil, "nogame" end
  local sig, why = signature_of("/Script/AITycoon.DCTPlayerController:ServerSetRackGroup", "ServerSetRackGroup")
  if not sig then return nil, why end
  return Game.call_action(pc, "/Script/AITycoon.DCTPlayerController", "ServerSetRackGroup", ref,
    with_first_simple(sig, { IntProperty = true, Int64Property = true, ByteProperty = true,
      EnumProperty = true, UInt32Property = true }, tonumber(group) or 0))
end

-- Bieżący stan szafy do etykiet przycisków: { power = bool, mode = n, group = n } + infrastruktura.
function Game.rack_state(ref, entry)
  local st = {}
  -- valid() PRZED dotknięciem aktora: pcall nie chroni przed AV na martwej referencji
  -- (awaria 2026-12-19 ~22:50, AV read 0xffff…, tuż po wejściu na listę).
  if not valid(ref) then return st end
  pcall(function() st.power = ref:IsPoweredOn() == true end)
  pcall(function() st.mode = tonumber(ref.RackMode) end)
  if st.mode == nil then pcall(function() st.mode = tonumber(ref:GetRackMode()) end) end
  pcall(function() st.pending_mode = tonumber(ref.PendingRackMode) end)
  pcall(function() st.group = tonumber(ref:GetRackGroup()) end)
  -- Infrastruktura jak w chipach natywnego menu (Zasilanie/Powietrze/Sieć) i przyczyna throttlingu:
  -- źródła zwracają „None”, gdy czegoś brakuje; GetThrottleInfo ma współczynniki 0..1 i powód.
  local ksl = DCT.object("/Script/Engine.Default__KismetSystemLibrary")
  local function src_name(f)
    local ok, v = pcall(function()
      local o = ref[f](ref)
      if o == nil then return nil end
      local s = ksl and ksl:GetObjectName(o) or nil
      return s and s:ToString() or nil
    end)
    return ok and v or nil
  end
  st.power_src = src_name("GetPowerSource")
  st.cool_src = src_name("GetCoolingSource")
  st.data_src = src_name("GetDataSource")
  if Infrastructure.cooling_kind(entry) == "liquid" then
    -- LoopLines is the native water/drain connection state, also used by DistributorGroups.
    st.water_connected, st.drain_connected = false, false
    pcall(function()
      local lines = ref.LoopLines
      if not valid(lines) then return end
      local states = lines.States
      if not states then return end
      local n = type(states) == "table" and #states or states:GetArrayNum()
      if type(states) == "table" and type(states.GetArrayNum) == "function" then n = states:GetArrayNum() end
      for i = 1, n do
        pcall(function()
          local state = states[i]
          if not state then return end
          local kind = tonumber(state.Kind)
          if not kind and state.Kind ~= nil then kind = tonumber(state.Kind:get()) end
          if kind == 3 then st.water_connected = valid(state.Source)
          elseif kind == 4 then st.drain_connected = valid(state.Source) end
        end)
      end
    end)
  end
  pcall(function() st.outage = ref:HasNetworkOutage() == true end)
  pcall(function() st.project = tonumber(ref:GetAssignedProjectId()) end)
  pcall(function()
    local tf = ref:GetThrottleInfo()
    st.tf = {
      power = tonumber(tf.PowerFactor), cool = tonumber(tf.CoolingFactor),
      net = tonumber(tf.NetworkFactor), cause = tonumber(tf.Cause),
      output = tonumber(tf.OutputFactor), lost = tonumber(tf.LostTokensPerSecond),
    }
  end)
  return st
end

return Game
