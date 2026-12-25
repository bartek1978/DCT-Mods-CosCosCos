## 1.0.5

- The mod now starts even when the ProjectEligibility native hook cannot be installed (the game update moved that function); the platform, rack assignment from the mod's tab and groups keep working. Only the "assign directly from Projects" integration is degraded until the hook is re-derived.
## 1.0.4

- Updated the native component's integrity check to accept the current game build (the mod reported ERR Unsupported game executable after the game update).
# Changelog — AI Platform Manager

## 1.0.3

- Startup log now reports the version from mod.json (game build 27671594) instead of a stale hard-coded build number.
- Group names ("Ungrouped", "Group X") are now translated in Polish ("Bez grupy", "Grupa X").
- Model hint shows a neutral "Status unknown" state when routing data is unavailable instead of falsely claiming "Selected manually".

## 1.0.2

- Reworked the Agent Ops tab: game-style tab bar with F_DCT_Icons glyphs and clearer EN/PL labels.

## 1.0.1

- Routing patches updated for the game build from 2026-12-25 (field offsets in the payment site moved by +8, register and call displacement changes). All eight patch sites verified unique in the new executable.

## 1.0.0

- Dostosowanie do gry 1.0.3 / Steam Workshop (build 27671594): metadane mod.json
  (`game_version`, `gameplay`, `tags`, `descriptions` pl). Bez zmian mechanik.
