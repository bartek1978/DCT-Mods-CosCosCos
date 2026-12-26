## 1.0.7

- TEMPORARY: the mod disables itself cleanly. The game update moved the functions it hooks natively; hooking them blindly crashed the game, so until they are re-derived and validated one by one, AI Platform Manager stays inert — no tab in Agent Ops, no native component, game stability unaffected. Nothing else changed; reinstall this version to make the mod wait quietly instead of showing an error.## 1.0.6

- Attempted re-derivation of the six native hook targets: four addresses were located statically but proved unstable at runtime (the game crashed on save load), so the native component ships with the hooks disabled until each target can be confirmed empirically. The manager stays inactive ("Routing inactive"); game stability is not affected.
## 1.0.5

- Known issue: the game update moved the functions this mod hooks natively, so the manager reports "Routing inactive" and the rack list stays empty; game stability is not affected. A re-derived build will follow.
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
