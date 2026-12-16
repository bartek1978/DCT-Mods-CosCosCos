-- DistributorGroups: rozdzielacze w grupach szaf A–F i łączenie szaf z rozdzielaczami danej grupy.
-- Wyceluj w rozdzielacz albo szafę i naciśnij klawisz moda: wybierz grupę strzałkami i potwierdź Enterem.
-- Celowanie w konkretne gniazdo szafy łączy tylko to medium. Nic nie łączy się samo.
local DEFAULTS = { menu_key = "F7", show_hint = true, lang = "auto", bypass_rules = true }

-- Folder moda ze ścieżki tego pliku: działa też, gdy kod uruchomiono w działającej grze (testy przez sondę),
-- a DCT.mod.dir wskazuje wtedy na inny mod.
local SOURCE = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("^/+([%a]:)", "%1")   -- bez „@” i bez „/C:”
local HERE = SOURCE:match("^(.*)[/\\][^/\\]*$") or DCT.mod.dir

local cfg = DCT.config(DEFAULTS)
local Connect = require("connect")
local Game = require("game")
local Groups = require("groups")
local Aim = require("aim")
local Texts = require("texts")
local Panel = require("panel")

-- Adapter czystej logiki: obiekty z gry, grupa rozdzielacza z pliku moda.
local function adapter()
  return {
    distributors = Game.distributors,
    group_of = function(d)
      local g = Groups.of(d)
      return g ~= 0 and g or nil
    end,
    needs = Game.needs,
    source = Game.source,
    outlet_kind = Game.outlet_kind,
    free_outlets = Game.free_outlets,
    takes_after = Game.takes_after,
    distance = Game.distance,
    begin = Game.begin,
    step = Game.step,
    cancel = Game.cancel,
  }
end

Texts.init(DCT, cfg.lang)
Groups.init(HERE .. "/groups.txt")
Game.BYPASS = cfg.bypass_rules ~= false            -- zasięg i kierunek gniazd obchodzone na czas łączenia
Panel.init({ connect = Connect, game = Game, groups = Groups, aim = Aim, texts = Texts, adapter = adapter, cfg = cfg })

DCT.on("map_loaded", function()
  Panel.reset()
  Groups.reset()
  Texts.refresh()
end)

DCT.on("game_ready", function()
  -- Obiekt zapisu żyje w pamięci tylko chwilę: nazwa slotu musi być zapamiętana zaraz po wczytaniu gry.
  DCT.after(1500, function()
    local ok, e = pcall(Groups.capture)
    if not ok then DCT.warn("rozpoznanie slotu: %s", tostring(e)) end
  end)
end)

DCT.on("data_reloaded", function()
  cfg = DCT.config(DEFAULTS)                    -- klawisza nie da się przepiąć bez restartu gry
  Panel.init({ connect = Connect, game = Game, groups = Groups, aim = Aim, texts = Texts, adapter = adapter, cfg = cfg })
  Texts.init(DCT, cfg.lang)
end)

-- Ponowne uruchomienie w działającej grze: poprzednia wersja zatrzymuje swój licznik, a klawisze prowadzą do nowej.
local previous = rawget(_G, "DistributorGroups_stop")
if type(previous) == "function" then previous() end
local running = true

local function current()
  return rawget(_G, "DistributorGroups_panel") or Panel        -- najnowsza wersja po ponownym uruchomieniu
end
local function bind(key, fn)
  local ok, e = pcall(DCT.key, key, function()
    local panel = current()
    fn(panel)
  end)
  if not ok then DCT.warn("klawisz %s: %s", tostring(key), tostring(e)) end
end
-- Klawisze wiąże tylko pierwsza wersja: przy ponownym uruchomieniu prowadzą do najnowszej, bo wołają current().
if not rawget(_G, "DistributorGroups_keys") then
  rawset(_G, "DistributorGroups_keys", true)
  bind(cfg.menu_key, function(panel) panel.toggle() end)
  bind("LEFT_ARROW", function(panel) panel.change(-1) end)
  bind("RIGHT_ARROW", function(panel) panel.change(1) end)
  bind("RETURN", function(panel) panel.confirm() end)
end
rawset(_G, "DistributorGroups_panel", Panel)
rawset(_G, "DistributorGroups_stop", function()
  running = false
  Panel.reset()
end)

DCT.every(200, function()
  if not running then return true end
  local done, err = pcall(Panel.tick)
  if not done then DCT.warn("tick: %s", tostring(err)) end
end)

DCT.log("DistributorGroups: klawisz %s, grupy w %s", tostring(cfg.menu_key), HERE .. "/groups.txt")
