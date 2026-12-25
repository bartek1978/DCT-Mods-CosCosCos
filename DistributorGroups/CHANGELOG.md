# Changelog

## 1.0.1

- Outlet numbers read from the character or consumers are now unwrapped from UE4SS wrappers before comparison, so occupied sockets are no longer miscounted as free.
- README now describes the default behavior instead of claiming normal cable rules still apply: reach and socket direction are bypassed by default, with a settings toggle to restore them.
- `min_modkit` raised to 0.8.4 to match the documented requirement.
- The English `cable_too_long` reason now starts lowercase like the other reasons.
- The report line no longer produces a double colon in Polish: the separator after the group name is localized.
- When UE4SS does not expose the top-row 1 key, the on-screen hint no longer advertises it.
- A part of the report where every cable was already connected now reads "already had it" instead of "0 connected".
- Medium kind 1 is now consistently named "cooling" in texts, matching the game and the mod description.

## 1.0.0

- Dostosowanie do gry 1.0.3 (build 27671594) i Steam Workshop: uzupełnione nowe pola
  `mod.json` (`game_version`, `gameplay`, `tags`). Bez zmian mechanik.

## 0.1.4

- Wersja robocza przed migracją na warsztat Steam (bez zmian opisanych tutaj — patrz
  historia kopii zapasowych w katalogu warsztatu).
