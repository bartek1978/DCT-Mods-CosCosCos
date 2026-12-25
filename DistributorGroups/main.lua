-- DistributorGroups: rozdzielacze w grupach szaf A–F i łączenie szaf z rozdzielaczami danej grupy.
-- Wyceluj w rozdzielacz albo szafę i naciśnij klawisz moda: wybierz grupę strzałkami i potwierdź Enterem.
-- Celowanie w konkretne gniazdo szafy łączy tylko to medium. Nic nie łączy się samo.
local DEFAULTS = { show_hint = true, lang = "en", bypass_rules = true }

local cfg = DCT.config(DEFAULTS)
local Connect = require("connect")
local Game = require("game")
local Groups = require("groups")
local Aim = require("aim")
local Texts = require("texts")
local Panel = require("panel")
local Labels = require("labels")
local labels = Labels.new(Game, Groups, Texts)
cfg.menu_key = "1"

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

-- Find the UE4SS name for the top-row 1 (Windows virtual key 0x31) before the panel reads it.
local number_key
for name, code in pairs(Key or {}) do
  if type(name) == "string" and code == 0x31 then number_key = name; break end
end
local key_ok = number_key ~= nil                  -- czy klawisz 1 udało się powiązać w UE4SS
if not number_key then DCT.warn("DistributorGroups: top-row 1 is unavailable in UE4SS") end

Groups.start(Game)
Texts.init(DCT, cfg.lang == "pl" and "pl" or "en")
Game.BYPASS = cfg.bypass_rules ~= false            -- zasięg i kierunek gniazd obchodzone na czas łączenia
Panel.init({ connect = Connect, game = Game, groups = Groups, aim = Aim, texts = Texts, adapter = adapter, cfg = cfg, key_ok = key_ok })

DCT.on("map_loaded", function()
  Panel.reset()
  labels.reset()
  Texts.refresh()
end)

DCT.on("data_reloaded", function()
  cfg = DCT.config(DEFAULTS)
  cfg.menu_key = "1"
  Panel.init({ connect = Connect, game = Game, groups = Groups, aim = Aim, texts = Texts, adapter = adapter, cfg = cfg, key_ok = key_ok })
  Game.BYPASS = cfg.bypass_rules ~= false
  Texts.init(DCT, cfg.lang == "pl" and "pl" or "en")
end)

local function bind(key, fn)
  local ok, e = pcall(DCT.key, key, function() fn(Panel) end)
  if not ok then DCT.warn("klawisz %s: %s", tostring(key), tostring(e)) end
end
if number_key then
  bind(number_key, function(panel) panel.toggle() end)
  DCT.log("DistributorGroups: group picker key 1 (%s)", number_key)
end
bind("LEFT_ARROW", function(panel) panel.change(-1) end)
bind("RIGHT_ARROW", function(panel) panel.change(1) end)
bind("RETURN", function(panel) panel.confirm() end)
bind("UP_ARROW", function(panel) panel.confirm(true) end)

DCT.every(200, function()
  local done, err = pcall(Panel.tick)
  if not done then DCT.warn("tick: %s", tostring(err)) end
end)

DCT.every(1000, labels.refresh)
DCT.on("save_loaded", labels.refresh)
