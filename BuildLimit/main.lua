local limits = require("limits")
local game = require("game")
local tweaks = require("tweaks")
local menu = require("limit_menu")

local rule, lang_code, last_level
-- Przesunięcie poziomów odblokowania: które części są już zarejestrowane od ostatniego
-- przeczytania plików.
local unlocks = { supply = false, build = false }

-- nil bez pliku: wtedy grupy domyślne z limits.lua.
local function read_limits()
  local f = io.open(DCT.mod.dir .. "/limits.json", "rb")
  if not f then return nil end
  local src = f:read("a")
  f:close()
  local ok, data = pcall(DCT.json.decode, src)
  if not ok then
    DCT.warn("limits.json pominięty: %s", tostring(data))
    return nil
  end
  return data
end

local function lang()
  return lang_code or "en"
end

-- Czyta oba pliki, ustawia reguły i tweaki dla bieżącego poziomu.
local function apply_limits(reason)
  local cfg = DCT.config({ lang = "en" })
  lang_code = cfg.lang == "pl" and "pl" or "en"
  -- Zdalny montaż: domyślnie zablokowany, odległość czytana z configu (settings launchera).
  game.set_remote(cfg.block_remote_mount ~= false, tonumber(cfg.remote_mount_distance) or 600)
  rule = limits.build(cfg, read_limits(), DCT.warn)
  game.begin() -- nowe reguły: klasyfikacja definicji i licznik od zera
  local level, top = game.levels()
  if not level then
    DCT.log("limity (%s): %s", reason, rule:summary(nil, nil))
    return
  end
  tweaks.register(rule, level, top, unlocks)
  local cash = game.money()
  DCT.log("limity (%s, poziom %s%s): %s; sprzęt w szafie: %s; %s%s", reason, tostring(level),
    top and (" z " .. top) or "", rule:summary(level, top), rule:hardware_summary(level, top, game.ladders()),
    game.measure(), cash and ("; pieniądze: " .. cash) or "")
end

-- Przeliczenie po zdarzeniu, które nastąpiło przed chwilą (wczytana gra, awans): przez ten czas
-- gra dokończy ładowanie, a ModKit zastosuje zarejestrowane wcześniej tweaki.
local function apply_soon(reason)
  DCT.after(700, function() apply_limits(reason) end)
end

apply_limits("start")
game.start({ rule = function() return rule end, lang = lang })
menu.start(game, function() return rule end, lang)

-- API dla innych modów: błąd wewnętrzny nigdy nie blokuje montażu.
DCT.export({
  can_mount_part = function(rack, part_def, snap)
    local ok, r = pcall(game.can_mount_part, rack, part_def, snap)
    if ok then return r end
    return true
  end,
})

DCT.on("game_ready", function()
  game.hook() -- raz, na wątku gry
  last_level = nil
  apply_soon("wczytana gra")
end)

DCT.on("map_loaded", function()
  game.begin()
  last_level = nil
end)

DCT.on("data_reloaded", function()
  unlocks = { supply = false, build = false }
  apply_limits("ponowne czytanie plików")
end)

-- Awans: raz na sekundę porównuje poziom firmy.
DCT.every(1000, function()
  local level = game.levels()
  if not level then
    last_level = nil
  elseif last_level == nil then
    last_level = level
  elseif level ~= last_level then
    DCT.log("awans: poziom %s -> %s", last_level, level)
    last_level = level
    apply_soon("awans na poziom " .. level)
  end
end)
