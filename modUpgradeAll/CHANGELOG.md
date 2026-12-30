## 1.0.4

- Fixed: parts added by other mods were missing from upgrade plans. The rack-tier gate compared the part's ladder position (rank) with the rack tier, so heavily extended catalogs (e.g. 58 GPUs) pushed modded parts past any reachable tier. The gate now uses the part's own Tier field (like the native rack menu); ladder order is unchanged.

## 1.0.3

- Mount timeouts now report a real, localized reason ("the game refused to remove the old part" for swaps, "no answer from the game" otherwise) instead of a raw status key like "place_timeout".
- Localized the sell-part error messages ("no part in the slot" / "bad reference") into texts.lua so they follow the chosen language.
- The rack GROUP stepper now wraps only within groups A–F (1–6) and cannot go past 6.
- The bulk plan list shows "First 12 of N items" on the count chip when the plan has more rows than fit the list.
- Placed-item registration skips entries whose actor address is unreadable (with a log warning) instead of erroring out.
- Removed a leftover developer note from the Polish level-locked message.
- The "Upgrade all - Coming soon" button label and tooltip now come from texts.lua (Polish: "wkrótce").
- The sell-part button refund now uses thousands-separated money formatting like other prices.
- The disk-array capacity stat card got its own tooltip text instead of repeating the title.
- Balance stat cards are formatted from the number where one is available, so a negative balance keeps its sign.
- A single tick error no longer disarms the console polling loop; the error is logged and polling continues.
- Parts.reset() now also clears last_error and the degraded flag.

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
