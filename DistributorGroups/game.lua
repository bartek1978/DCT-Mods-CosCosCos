-- DistributorGroups/game.lua: styk z grą dla logiki łączenia: szafy, rozdzielacze, gniazda i sekwencja kabla.
-- Połączenie idzie tą samą drogą co gracz z kablem w ręce: postać celuje w gniazdo wyjściowe i wchodzi w interakcję
-- ze źródłem, potem celuje w gniazdo szafy i wchodzi w interakcję ze szafą. Gra sama planuje trasę i sprawdza zasady
-- (zasięg, zasilanie rozdzielacza, limit stopni).
local Game = {}

Game.KIND_NAME = { [0] = "Power", [1] = "Cooling", [2] = "Data", [3] = "Water", [4] = "Drain" }
local SOURCE = { [0] = "PowerSource", [1] = "CoolingSource", [2] = "DataSource" }
local OUTLET = { [0] = "PowerOutlet", [1] = "CoolingOutlet", [2] = "DataOutlet" }
local PORT = { [0] = "PowerPort", [1] = "CoolingPort", [2] = "DataPort" }

local port_class = nil

local function try(fn, ...)
  local ok, r = pcall(fn, ...)
  if ok then return r end
  return nil
end

-- Ważność tak w silniku: własne IsValid() UE4SS przez minutę uznaje zniszczone obiekty za dobre,
-- a czytanie z takiego (np. szafy sprzedanej, gdy gracz nadal na nią celuje) może położyć grę.
local ENGINE_VALID = "/Script/Engine.KismetSystemLibrary:IsValid"
local KISMET = "/Script/Engine.Default__KismetSystemLibrary"
local function valid(o)
  if o == nil then return false end
  if try(function() return o:IsValid() == true end) ~= true then return false end
  local ksl, fn = try(DCT.object, KISMET), try(DCT.object, ENGINE_VALID)
  if not ksl or not fn then return true end          -- brak funkcji silnika: zostaje sprawdzenie UE4SS
  return try(fn, ksl, o) ~= false
end
Game.valid = valid

-- Rodzaj medium jako liczba: pole rodzaju bywa opakowane i wtedy nie równa się liczbie.
local function kind_number(v)
  if type(v) == "number" then return v end
  if v == nil then return nil end
  return tonumber(v) or tonumber(try(function() return v:get() end))
end

local function same(a, b)
  if not valid(a) or not valid(b) then return false end
  local x, y = try(function() return a:GetAddress() end), try(function() return b:GetAddress() end)
  return x ~= nil and x == y
end
Game.same = same

local function text_of(v)
  local s = try(function() return DCT.value(v) end)
  return type(s) == "string" and s or ""
end

-- Szafy z gniazdami kablowymi (półki magazynowe też są DCTServerRack, ale nie mają gniazd).
function Game.racks()
  local out = {}
  for _, r in ipairs(DCT.find_all("DCTServerRack")) do
    if valid(r) and #Game.needs(r) > 0 then out[#out + 1] = r end
  end
  return out
end

function Game.rack_group(rack)
  local g = try(function() return rack:GetRackGroup() end)
  return type(g) == "number" and g or 0
end

function Game.rack_name(rack)
  local s = text_of(try(function() return rack:GetRackName() end))
  if s ~= "" then return s end
  s = text_of(try(function() return rack.CustomRackName end))
  return s ~= "" and s or "Rack"
end

function Game.distributor_name(d)
  local s = text_of(try(function() return d.CustomName end))
  if s ~= "" then return s end
  s = text_of(try(function() return d:GetDeviceName() end))
  return s ~= "" and s or "Distributor"
end

-- Element listy z silnika bywa opakowany (RemoteUnrealParam): dopiero po rozpakowaniu jest obiektem.
local function unwrap(x)
  local t = try(function() return x:type() end)
  if t == "RemoteUnrealParam" or t == "LocalUnrealParam" then return try(function() return x:get() end) end
  return x
end

-- Porty pętli wodnej: komponenty DCTCablePortComponent szafy o rodzaju woda albo odpływ
-- (InPort_Water, InPort_Drain). Gra zwraca listę komponentów jako zwykłą tabelę z opakowanymi elementami.
function Game.loop_port(rack, kind)
  if not valid(rack) then return nil end
  if not valid(port_class) then port_class = DCT.object("/Script/AITycoon.DCTCablePortComponent") end
  if not valid(port_class) then return nil end
  local list = try(function() return rack:K2_GetComponentsByClass(port_class) end)
  if type(list) ~= "table" then return nil end
  for _, wrapped in ipairs(list) do
    local comp = unwrap(wrapped)
    if valid(comp) and kind_number(try(function() return comp.Kind end)) == kind then return comp end
  end
  return nil
end

local function loop_states(rack)
  local lines = rack.LoopLines
  if not valid(lines) then return nil end                 -- pusty wskaźnik: bez sprawdzenia odczyt pole psuje grę
  local states = try(function() return lines.States end)
  if states == nil then return nil end
  local n = try(function() return states:GetArrayNum() end) or 0
  return states, n
end

local function loop_state(rack, kind)
  local states, n = loop_states(rack)
  if not states then return nil end
  for i = 1, n do
    local state = try(function() return states[i] end)
    if state and kind_number(try(function() return state.Kind end)) == kind then return state end
  end
  return nil
end

-- Gniazdo wejściowe szafy dla medium: zasilanie, powietrze i sieć to pola szafy; woda i odpływ to porty pętli
-- (InPort_Water, InPort_Drain). Są na szafie, także zanim pętla zostanie połączona.
function Game.rack_port(rack, kind)
  local field = PORT[kind]
  if field then
    local p = try(function() return rack[field] end)
    return valid(p) and p or nil
  end
  if kind == 3 or kind == 4 then return Game.loop_port(rack, kind) end
  return nil
end

-- Czego szafa potrzebuje: rodzaje jej gniazd wejściowych, w stałej kolejności.
function Game.needs(rack)
  local out = {}
  for kind = 0, 4 do
    if Game.rack_port(rack, kind) then out[#out + 1] = kind end
  end
  return out
end

-- Źródło szafy dla medium, albo nil.
function Game.source(rack, kind)
  local s = nil
  local field = SOURCE[kind]
  if field then
    s = try(function() return rack[field] end)
  else
    local state = loop_state(rack, kind)
    if state then s = try(function() return state.Source end) end
  end
  return valid(s) and s or nil
end

function Game.distributors()
  local out = {}
  for _, d in ipairs(DCT.find_all("DCTDistributor")) do
    if valid(d) and Game.outlet_count(d) > 0 then out[#out + 1] = d end
  end
  return out
end

-- Pojemność źródła: liczba gniazd rozdzielacza, a dla rozgałęźnika i wzmacniacza (jedno gniazdo kablowe)
-- limit połączeń gry.
function Game.outlet_count(d)
  local n = try(function() return d.OutletPorts:GetArrayNum() end)
  if type(n) == "number" and n > 0 then return n end
  local port = try(function() return d.CablePort end)
  local max = valid(port) and try(function() return d:GetMaxConnections() end) or nil
  return type(max) == "number" and max or 0
end

function Game.outlet_kind(d)
  return try(function() return d:GetKind() end)
end

-- Zajęte gniazda źródła, liczone jak w grze: po konsumentach, które wskazują to źródło.
function Game.used_outlets(source)
  local used = {}
  local function add(src, outlet)
    local n = kind_number(outlet)                -- CarriedOutlet/Outlet bywa opakowany: rozwiń przed porównaniem
    if type(n) == "number" and same(src, source) then used[n] = true end
  end
  for _, r in ipairs(DCT.find_all("DCTServerRack")) do
    for kind = 0, 2 do
      add(try(function() return r[SOURCE[kind]] end), try(function() return r[OUTLET[kind]] end))
    end
    local states, n = loop_states(r)
    for i = 1, n or 0 do                       -- szafa bez pętli (np. półka magazynowa) nie ma stanów
      local state = try(function() return states[i] end)
      if state then add(try(function() return state.Source end), try(function() return state.Outlet end)) end
    end
  end
  for _, d in ipairs(DCT.find_all("DCTDistributor")) do
    add(try(function() return d.InputSource end), try(function() return d.InputOutlet end))
  end
  for _, c in ipairs(DCT.find_all("DCTCharacter")) do
    add(try(function() return c.CarriedCableSource end), try(function() return c.CarriedOutlet end))
  end
  return used
end

-- Wolne gniazda: pojemność minus zajęte numery. Rozdzielacz numeruje gniazda od 0, rozgałęźnik od 1.
function Game.free_outlets(d)
  local total, used, taken = Game.outlet_count(d), Game.used_outlets(d), 0
  for _ in pairs(used) do taken = taken + 1 end
  return math.max(0, total - taken)
end

-- Pierwsze wolne gniazdo: numer (od 0) i jego port. Rozgałęźnik ma jedno gniazdo, a numer wybiera gra.
function Game.first_free_outlet(d)
  local total, used = Game.outlet_count(d), Game.used_outlets(d)
  local outs = try(function() return d.OutletPorts end)
  local n = outs ~= nil and try(function() return outs:GetArrayNum() end) or 0
  for i = 0, math.min(total, n) - 1 do
    if not used[i] then
      local port = try(function() return outs[i + 1] end)
      if valid(port) then return i, port end
    end
  end
  if n == 0 and Game.free_outlets(d) > 0 then return nil, try(function() return d.CablePort end) end
  return nil, nil
end

-- Czy rozdzielacz jest zasilany (łańcuchem wejść) z tej szafy: wtedy kabel utworzyłby pętlę.
function Game.takes_after(d, rack)
  local at = d
  for _ = 1, 40 do
    at = try(function() return at.InputSource end)
    if not valid(at) then return false end
    if same(at, rack) then return true end
  end
  return true
end

function Game.distance(rack, d)
  local a, b = try(function() return rack:K2_GetActorLocation() end), try(function() return d:K2_GetActorLocation() end)
  if not a or not b then return math.huge end
  return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- Celowanie ------------------------------------------------------------------------------

Game.AIM_RADIUS = 15            -- cm od osi patrzenia do środka gniazda

-- Rodzaj gniazda szafy pod celownikiem (numer) albo nil, gdy gracz patrzy na korpus.
-- Bez kabla w ręce gra nie udostępnia gniazda pod celownikiem, więc liczy się odległość osi patrzenia od gniazda.
function Game.aimed_kind(rack)
  local kind = Game.aimed_port(function(kind) return Game.rack_port(rack, kind) end)
  return kind
end

-- Numer gniazda wyjściowego rozdzielacza pod celownikiem (od 0) albo nil, gdy gracz patrzy na korpus.
function Game.aimed_outlet(d)
  return Game.aimed_port(function(kind) return nil end, d)
end

-- Wspólne liczenie: port pod osią patrzenia. get(kind, d) zwraca port, a przy d też numer gniazda.
function Game.aimed_port(get, d)
  local pc = DCT.player()
  local cam = pc and valid(pc.PlayerCameraManager) and pc.PlayerCameraManager or nil
  local from = cam and try(function() return cam:GetCameraLocation() end) or nil
  local rot = cam and try(function() return cam:GetCameraRotation() end) or nil
  if not from or not rot then return nil end
  local p, y = math.rad(rot.Pitch), math.rad(rot.Yaw)
  local fx, fy, fz = math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p)
  local best, best_gap = nil, Game.AIM_RADIUS
  local function consider(port, label)
    local to = port and try(function() return port:K2_GetComponentLocation() end) or nil
    if not to then return end
    local dx, dy, dz = to.X - from.X, to.Y - from.Y, to.Z - from.Z
    local along = dx * fx + dy * fy + dz * fz             -- odległość wzdłuż osi patrzenia
    if along > 0 then
      local gap = math.sqrt(math.max(0, dx * dx + dy * dy + dz * dz - along * along))
      if gap < best_gap then best, best_gap = label, gap end
    end
  end
  if d ~= nil then
    local outs = try(function() return d.OutletPorts end)
    local n = outs and try(function() return outs:GetArrayNum() end) or 0
    for i = 1, n do consider(try(function() return outs[i] end), i - 1) end
  else
    for kind = 0, 4 do consider(get(kind), kind) end
  end
  return best
end

-- Połączenie kabla -----------------------------------------------------------------------

-- Gra pozwala wziąć kabel i wpinać go tylko, gdy postać stoi w zasięgu interakcji i od frontu gniazda
-- (front to oś +X gniazda). Mod na czas wywołań zwraca gniazdo ku postaci i podnosi zasięg, a potem wraca
-- do stanu z gry, więc liczy się tylko limit długości kabla. Zmierzone 15.12.2026: bez tego odmowa przy
-- 690 cm i gniazdach zwróconych od postaci, z tym 3 połączenia na 3 próby.
Game.BYPASS = true
Game.REACH = 5000               -- cm: zasięg interakcji na czas łączenia
Game.WAIT_TICKS = 12            -- ile kroków czekać, aż gra dokończy wpięcie (ok. 2,4 s), z trzema ponowieniami
Game.JOB_GAP = 0.7              -- sekundy przerwy między kolejnymi kablami: gra nie przyjmuje interakcji zaraz po sobie

local function player()
  local pc = DCT.player()
  local pawn = pc and valid(pc.Pawn) and pc.Pawn or nil
  local ic = pawn and try(function() return pawn.Interaction end)
  if not valid(pawn) or not valid(ic) then return nil end
  return pc, pawn, ic
end

local function carrying(pawn)
  return try(function() return pawn:IsCarryingCable() == true end) == true
end

local function drop(pawn)
  pcall(function() pawn:ServerDropCarriedCable() end)
end

-- Zwraca gniazdo frontem ku postaci; wynikiem jest funkcja przywracająca, albo nil.
local function turn_to_player(port, here)
  local at = try(function() return port:K2_GetComponentLocation() end)
  local rot = try(function() return port:K2_GetComponentRotation() end)
  local mobility = try(function() return port.Mobility end)
  if not at or not rot then return nil end
  local dx, dy, dz = here.X - at.X, here.Y - at.Y, here.Z - at.Z
  local yaw = math.deg(math.atan(dy, dx))
  local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
  pcall(function() port:SetMobility(2) end)          -- Movable: tylko na czas wywołań
  pcall(function() port:K2_SetWorldLocationAndRotation({ X = at.X, Y = at.Y, Z = at.Z }, { Pitch = pitch, Yaw = yaw, Roll = 0 }, false, {}, true) end)
  return function()
    pcall(function() port:K2_SetWorldLocationAndRotation({ X = at.X, Y = at.Y, Z = at.Z }, { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll }, false, {}, true) end)
    if type(mobility) == "number" then pcall(function() port:SetMobility(mobility) end) end
  end
end

-- Podnosi zasięg interakcji postaci; wynikiem jest funkcja przywracająca.
local function raise_reach(ic)
  if not Game.BYPASS then return function() end end
  local distance, tolerance = try(function() return ic.InteractionDistance end), try(function() return ic.ServerDistanceTolerance end)
  pcall(function() ic.InteractionDistance, ic.ServerDistanceTolerance = Game.REACH, Game.REACH end)
  return function()
    pcall(function() ic.InteractionDistance, ic.ServerDistanceTolerance = distance, tolerance end)
  end
end

local function log_refusal(label, here, port)
  local to = try(function() return port:K2_GetComponentLocation() end)
  if not to or not here then
    DCT.log("  odmowa %s", label)
    return
  end
  DCT.log("  odmowa %s: gniazdo %.0f cm od postaci, obejście reguł=%s", label,
    math.sqrt((to.X - here.X) ^ 2 + (to.Y - here.Y) ^ 2 + (to.Z - here.Z) ^ 2), tostring(Game.BYPASS))
end

-- Wzięcie kabla z gniazda rozdzielacza i wpinięcie go w gniazdo szafy, w jednej klatce: w następnej gra odmawia
-- i kabel zostawał w ręce. Gniazdo: to, na które patrzył gracz (forced, numer od 0), albo pierwsze wolne.
-- Zwraca true (połączono), op (gra jeszcze kończy wpięcie) albo false i powód.
-- Gra odmawia cicho: po nieudanej próbie kabel wraca do źródła, żeby nie został w ręce.
-- Only reject a mathematically impossible cable; the game validates routed length.
local function cable_too_long(rack, out_port, in_port)
  local catalog = try(DCT.object, "/Game/DCT/Data/DA_DCT_HardwareCatalog.DA_DCT_HardwareCatalog")
  local limit = catalog and try(function() return catalog.MaxCableLength end)
  if type(limit) ~= "number" or limit <= 0 then return false end
  local extra = DCT.cables and try(DCT.cables.max_length_of, rack)
  if type(extra) == "number" then limit = math.max(limit, extra * 100) end
  local a = try(function() return out_port:K2_GetComponentLocation() end)
  local b = try(function() return in_port:K2_GetComponentLocation() end)
  if not a or not b then return false end
  return (a.X-b.X)^2 + (a.Y-b.Y)^2 + (a.Z-b.Z)^2 > limit^2
end

function Game.begin(rack, d, kind, forced)
  local _, pawn, ic = player()
  if not pawn then return false, "no_player" end
  if not valid(rack) or not valid(d) then return false, "not_connected" end
  if carrying(pawn) then return false, "busy" end
  local outlet, port
  if forced ~= nil then
    outlet = forced
    port = try(function() return d.OutletPorts[forced + 1] end)
    if not valid(port) or Game.used_outlets(d)[forced] then return false, "no_free_outlet" end
  else
    outlet, port = Game.first_free_outlet(d)
    if not port then return false, "no_free_outlet" end
  end
  local in_port = Game.rack_port(rack, kind)
  if not in_port then return false, "no_port" end
  if cable_too_long(rack, port, in_port) then return false, "cable_too_long" end
  local here = try(function() return pawn:K2_GetActorLocation() end)
  local undo_reach = raise_reach(ic)

  local undo_turn = Game.BYPASS and here and turn_to_player(port, here) or nil
  local ok = pcall(function()
    pawn:ServerSetAimedCablePort(port)
    ic:Server_Interact(d)
  end)
  if undo_turn then undo_turn() end
  local src = try(function() return pawn.CarriedCableSource end)
  local taken = kind_number(try(function() return pawn.CarriedOutlet end))
  if not ok or not carrying(pawn) or not same(src, d) or (outlet ~= nil and taken ~= outlet) then
    if carrying(pawn) then drop(pawn) end
    undo_reach()
    log_refusal(ok and "wzięcia kabla" or "wzięcia (błąd wywołania)", here, port)
    return false, ok and "refused" or "error"
  end

  undo_reach()
  -- Let the pickup interaction settle before plugging.
  return { rack = rack, d = d, kind = kind, port = in_port, outlet = taken, wait = 0 }
end

-- Kolejne kroki: czekanie, aż gra dokończy wpięcie (planuje trasę kabla). Zwraca true, "wait" albo false i powód.
-- Gdy kabel wciąż jest w ręce, wpnięcie jest powtarzane: gra nie przyjmuje interakcji zaraz po innej
-- (np. zaraz po tym, jak gracz odpiał kabel ręcznie).
local function owns_cable(pawn, op)
  return carrying(pawn)
    and same(try(function() return pawn.CarriedCableSource end), op.d)
    and kind_number(try(function() return pawn.CarriedOutlet end)) == op.outlet
end

function Game.step(op)
  local _, pawn, ic = player()
  if not pawn then return false, "no_player" end
  if not valid(op.rack) or not valid(op.d) or not valid(op.port) then
    Game.cancel(op)
    return false, "not_connected"
  end
  op.wait = op.wait + 1
  local source = Game.source(op.rack, op.kind)
  if same(source, op.d) and not owns_cable(pawn, op) then return true end
  if not owns_cable(pawn, op) then
    if op.wait < Game.WAIT_TICKS then return "wait" end
    return false, "not_connected"
  end
  if not valid(source) and (op.wait == 3 or op.wait == 6 or op.wait == 9) then
    local here = try(function() return pawn:K2_GetActorLocation() end)
    local undo_reach = raise_reach(ic)
    local undo_turn = Game.BYPASS and here and turn_to_player(op.port, here) or nil
    local ok, err = pcall(function()
      pawn:ServerSetAimedCablePort(op.port)
      ic:Server_Interact(op.rack)
    end)
    if undo_turn then undo_turn() end
    undo_reach()
    if not ok then DCT.warn("DistributorGroups: plug interaction: %s", tostring(err)) end
    local name = try(function() return op.port:GetFullName() end)
    DCT.log("plug attempt %d: medium=%d outlet=%s target=%s attached=%s",
      op.wait / 3, op.kind, tostring(op.outlet), tostring(name),
      tostring(same(Game.source(op.rack, op.kind), op.d)))
  end
  if op.wait >= Game.WAIT_TICKS then
    drop(pawn)
    -- Allow the drop to settle before the queue tries another distributor.
    if op.wait < Game.WAIT_TICKS + 3 then return "wait" end
    log_refusal("plug or cable release", try(function() return pawn:K2_GetActorLocation() end), op.port)
    return false, "refused"
  end
  return "wait"
end

function Game.cancel(op)
  local _, pawn = player()
  if pawn and owns_cable(pawn, op) then drop(pawn) end
end

function Game.unplug(rack, kind)
  local _, pawn, ic = player()
  if not pawn then return false end
  if not valid(rack) or not Game.source(rack, kind) then return false end
  if carrying(pawn) then return false end
  local port = Game.rack_port(rack, kind)
  if not port then return false end
  local here = try(function() return pawn:K2_GetActorLocation() end)
  local undo_reach = raise_reach(ic)
  local undo_turn = Game.BYPASS and here and turn_to_player(port, here) or nil
  pcall(function()
    pawn:ServerSetAimedCablePort(port)
    ic:Server_Interact(rack)
  end)
  if undo_turn then undo_turn() end
  undo_reach()
  if carrying(pawn) then
    drop(pawn)
    return true
  end
  return Game.source(rack, kind) == nil
end

return Game
