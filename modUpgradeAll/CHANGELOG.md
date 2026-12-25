## 1.0.2

- Reworked the Agent Ops tab: game-style tab bar with F_DCT_Icons glyphs and clearer EN/PL labels.
# Upgrade All changelog

## Upgrade All 1.0.1

- Parts with a tier above the rack tier (for example a T5 GPU in a T2 rack) are now rejected before the mounting request is sent. The game silently refuses such mounts, so the menu used to wait for a result that never came. The locked card shows "Requires rack tier N".

## Upgrade All 1.0.0

- Adapt the mod to game version 1.0.3 (build 27671594) and the Steam Workshop mod system:
  updated `mod.json` metadata (`game_version`, `gameplay`, `tags`, explicit `multiplayer`,
  Polish description). No gameplay mechanics changed.

## Upgrade All 0.1.4

- Fix a fatal packaging flaw: the release zip was missing `infrastructure.lua`, which
  `game.lua`, `view_list.lua` and `view_rack.lua` require, so the 0.1.3 package could not load.
- Part mounting now sends its request inside a short reach window: build-distance settings
  (LookReach, MaxBuildDistance, ServerDistanceTolerance, MaxTraceDistance) are raised only for
  the moment the request is sent and restored right after, so the game no longer refuses
  legitimate installs.

## Upgrade All 0.1.3

- Open the rack list on every tab entry. Show part specifications and prices alongside
  purchase restrictions. Improve tab handoff and retain the widget creation speedup with
  stock ModKit. Remove temporary performance instrumentation.

## Upgrade All 0.1.2

- Temporarily disable the bulk upgrade button and mark it Coming soon.
- Reduce complete rack and part registry scans; spread part eligibility checks across game ticks.

## Upgrade All 0.1.1

- Polish and English text fixes across the console tab.

## Upgrade All 0.1.0

- First public release. Upgrade All console tab: rack list with problem chips, game-style
  per-rack equipment menu and a bulk upgrade panel.
