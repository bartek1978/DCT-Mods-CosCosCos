-- BuildLimit: limity zależne od poziomu firmy i spowolnienie progresji.
-- Każdy obiekt z menu budowy ma limit sztuk, który rośnie z poziomem firmy (szafy: tabela
-- per poziom, razem wszystkie tierze). Sprzęt w szafie ma limit liczby i rozmiaru na poziomie.
-- Ustawienia gracza są w config.json (launcher pokazuje je według „settings” w mod.json),
-- grupy, tabele per poziom i sprzęt w limits.json.
--
-- Gra pyta o możliwość budowy funkcją BaquBuildRules:CanPlace. Mod przestawia odpowiedź
-- na „nie”, gdy limit jest zajęty (game.lua). Liczby w danych gry ustawia tweakami (tweaks.lua).
-- Ctrl+F7 czyta pliki ponownie; awans robi to samo.

local limits = require("limits")
local game = require("game")
local tweaks = require("tweaks")

local rule, lang_code, last_level, pending_reason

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

-- Język gry: dwie pierwsze litery, tak jak w HardMode. Inne niż pl: angielski.
local function lang()
  if not lang_code then
    local code
    pcall(function()
      local lib = DCT.object("/Script/Engine.Default__KismetInternationalizationLibrary")
      code = lib:GetCurrentLanguage():ToString():lower():match("^(%a%a)")
    end)
    lang_code = limits.TEXT[code] and code or "en"
  end
  return lang_code
end

-- Czyta oba pliki, ustawia reguły i tweaki dla bieżącego poziomu.
local function load(reason)
  rule = limits.build(DCT.config({}), read_limits(), DCT.warn)
  game.begin() -- nowe reguły: klasyfikacja definicji i licznik od zera
  local level, top = game.levels()
  if not level then
    DCT.log("limity (%s): %s", reason, rule:summary(nil, nil))
    return
  end
  tweaks.register(rule, level, top)
  local cash = game.money()
  DCT.log("limity (%s, poziom %s%s): %s; sprzęt w szafie: %s; %s%s", reason, tostring(level),
    top and (" z " .. top) or "", rule:summary(level, top), rule:hardware_summary(level, top, game.ladders()),
    game.measure(), cash and ("; pieniądze: " .. cash) or "")
end

-- Usuwa z listy ModKitu tylko tweaki tego moda i prosi o ponowne zastosowanie (ModKit robi to
-- po 200 ms, najpierw przywracając wartości oryginalne). Zwraca false, gdy wewnętrzne struktury
-- ModKitu są inne.
local function drop_own_tweaks()
  local ok, res = pcall(function()
    local list = require("dctmk.tweaks").entries
    local kept = {}
    for _, e in ipairs(list) do
      if e.mod ~= DCT.mod.id then kept[#kept + 1] = e end
    end
    for i = #list, 1, -1 do list[i] = nil end
    for i, e in ipairs(kept) do list[i] = e end
    require("dctmk.kit").request_reapply()
    return true
  end)
  return ok and res == true, res
end

-- Ponownie czyta pliki: po wczytaniu gry i po awansie. Tweaki tego moda muszą zniknąć, zanim
-- load() odczyta poziomy odblokowania z gry, bo odczytałby już przesunięte.
local function refresh(reason)
  pending_reason = reason
  if drop_own_tweaks() then
    DCT.after(700, function()
      local why = pending_reason or "odświeżenie"
      pending_reason = nil
      load(why)
    end)
    return
  end
  -- ModKit innej budowy: to samo, co Ctrl+F7 (czyści tweaki wszystkich modów).
  local ok, e = pcall(function() require("dctmk.kit").reload_data() end)
  if not ok then
    pending_reason = nil
    DCT.warn("%s: nie mogę przeczytać plików ponownie: %s", reason, tostring(e))
  end
end

load("start")
game.start({ rule = function() return rule end, lang = lang })

DCT.on("game_ready", function()
  game.hook() -- raz, na wątku gry
  last_level = nil
  refresh("wczytana gra")
end)

DCT.on("map_loaded", function()
  game.begin()
  last_level = nil
end)

DCT.on("data_reloaded", function()
  local why = pending_reason or "Ctrl+F7"
  pending_reason = nil
  load(why)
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
    refresh("awans na poziom " .. level)
  end
end)
