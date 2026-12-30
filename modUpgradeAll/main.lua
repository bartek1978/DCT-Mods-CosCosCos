-- modUpgradeAll/main.lua: jedynym menu moda jest zakładka w konsoli Agent Ops (ekran TV;
-- jedna konsola HUD obsługuje wszystkie telewizory w hali). Mod kręci tylko konsolowym modułem
-- (polling Ensure i kliki); ulepszenia robi gra własnym RPC i za własne ceny (game.lua),
-- części montażem prowadzonym przez natywne menu szafy (parts.lua). Klik: globalny klawisz
-- lewego przycisku myszy ustawia flagę; tick sprawdza IsHovered celów.

require("fast_widgets").install(DCT, "modUpgradeAll")

local Game = require("game")
local Parts = require("parts")
local Plan = require("plan")
local Texts = require("texts")
local Console = require("console")

local VERSION = "1.0.5"
local DEFAULTS = { lang = "en", trace = false }
local cfg = DCT.config(DEFAULTS)

Console.init(Texts.get(cfg.lang))
Console.set_trace(cfg.trace == true)

-- Interfejs testowy dla sond (DCT.import("modUpgradeAll")).
DCT.export({
  release_agent_ops = Console.release_agent_ops,
  mount = function(rack, def) return Parts.mount(rack, def) end,
  mount_state = function() return Parts.degraded, Parts.degrade_reason, Parts.last_status end,
  rack = function(ref) return Parts.rack(ref) end,
  sort_catalog = function() return Parts.sort_catalog() end,
  begin_upgrade = function(ref, next, tier) return Game:begin(ref, next, { tier = tier }) end,
  check_upgrade = function(token) return Game:check(token) end,
})

-- Cooperative tab handoff using the stock ModKit event bus.
DCT.on("agent_ops:release", function(requester)
  if requester ~= DCT.mod.id then Console.release_agent_ops() end
end)

-- Globalny lewy przycisk myszy: jedyny wzorzec kliku (OnClicked nie da się podpiąć).
local ok_key, e_key = pcall(DCT.key, "LEFT_MOUSE_BUTTON", nil, function() Console.request() end)
if not ok_key then DCT.warn("lewy przycisk myszy: %s", tostring(e_key)) end

local watching = false

-- Jedna pętla pollingu na całą sesję; watch() nie dokłada drugiego timera, dopóki stary chodzi.
-- 33 ms (30 Hz): hover i klik na 10 Hz wyglądały jak menu poniżej fps gry (zgłoszenie 2026-12-19).
local function watch()
  if watching then return end
  watching = true
  DCT.every(33, function()
    local ok, e = pcall(function() Console.Tick() end)
    if not ok then
      -- Nie anuluj watchera ani nie brońuj watching: pojedynczy błąd ticka (np. przeładowanie
      -- mapy) nie może zabić pętli do zmiany mapy — loguj i kontynuuj.
      DCT.warn("tick: %s", tostring(e))
    end
  end)
end

watch()

DCT.on("game_ready", function()
  -- Mapa/zapis niszczy widgety konsoli: porzuć referencje, nie dotykaj starych.
  Game.reset()
  Plan.reset()   -- stałe numery szaf liczone od nowa (adresy aktorów po zmianie mapy są inne)
  Parts.reset()
  Console.reset()
  watch()
  DCT.after(1500, function()
    Game.signature()
    Game.log_placed()
  end)
end)

DCT.on("map_loaded", function()
  Parts.reset()
  Console.reset()
  watch()
end)

DCT.on("data_reloaded", function()
  cfg = DCT.config(DEFAULTS)
  Console.init(Texts.get(cfg.lang))
end)

-- Natywne menu szafy pokazuje części w kolejności tablicy katalogu; części modów są dokładane
-- na koniec, więc drabinka wydajności jest pomieszana. "tweaks_applied" pada po każdym
-- parts.ensure (start, mapa, game ready, hot reload) — sortujemy wtedy; operacja idempotentna.
DCT.on("tweaks_applied", function()
  local ok, done, detail = pcall(Parts.sort_catalog)
  if ok and done == true then
    DCT.log("catalog sorted by performance: %s parts", tostring(detail))
  elseif ok then
    DCT.log("catalog sort skipped: %s", tostring(detail))
  else
    DCT.warn("catalog sort: %s", tostring(done))
  end
end)

DCT.log("Upgrade All %s loaded: console tab, lang %s, trace %s", VERSION, tostring(cfg.lang),
  tostring(cfg.trace == true))
