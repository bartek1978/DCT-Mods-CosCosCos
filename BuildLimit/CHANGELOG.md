# Changelog

## 1.0.1

- Removed `//` comments from `limits.json` (a strict `DCT.json.decode` rejected the file); the format reference now lives in README.md, all values unchanged.
- Aligned `min_modkit` in `mod.json` with the documented requirement (0.8.3 → 0.8.4).
- Fixed Polish typos in `limits.lua` comments („przymiotnik”, „przyszły”, „wyższym”).
- Noted in the changelog that the 0.2.12 test suite (`harness.lua` + `run.sh`) lives outside the mod folder, in `MyFirstMod/BuildLimit-test`.
- Documented in `limit_menu.lua` that the limit bubble anchored at Y=0.96 may collide with build-menu card tooltips; no repositioning without in-game testing.

## 1.0.0

- Dostosowanie do gry 1.0.3 (build 27671594) i Steam Workshop: uzupełnione nowe pola
  `mod.json` (`game_version`, `gameplay`, `tags`). Bez zmian mechanik.

## 0.2.14

- Removed the remote part-mounting block added in 0.2.13: the settings `block_remote_mount`
  and `remote_mount_distance` and the pawn-to-rack distance check are gone.

## 0.2.13

- Guard against the empty-slot null-pointer wrapper found by UpgradeAll (2026-12-18): an empty
  slot's Occupant can come back as a wrapped null pointer instead of nil, and reading from such a
  wrapper crashes the game natively. The occupant is now validated before use.

## 0.2.12

- Added `can_mount_part(rack, part_def, snap)` to `game.lua`: a public wrapper around the
  existing part decision logic (`part_decide`/`part_total`, the hardware catalog and the
  placed-parts registry). Returns `true` when the part may be mounted, otherwise the
  refusal reason text. The optional `snap` argument is the slot snap point; without it the
  decision is computed without the part being replaced (empty slot case).
- Exported `can_mount_part` through `DCT.export` in `main.lua` so other mods can call it
  via `DCT.import("BuildLimit")`. An internal error never blocks mounting (falls back to
  `true`).
- Added an offline test suite (`harness.lua` + `run.sh` on fengari) covering mount
  permission, tier refusal, count refusal, missing rack and the export path.
  The suite lives outside the mod folder, in `MyFirstMod/BuildLimit-test`.
