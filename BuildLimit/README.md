## 🚀 Level-Based Build Limits: unlock your data center piece by piece
Tired of placing forty racks on day one? This mod ties racks, workstations, bots, cooling and power to company levels — and lets you tune every number.
---
## ⚙️ What it does

- **Limits per company level:** how many racks, workstations, bot stations, cooling units and power sources each level allows
- **Drone capacity and orders:** adjust drone count, order sizes and stock limits
- **Unlock pacing:** set at which level each part of the data center unlocks

## ⚠️ Requirements / Wymagania

- Data Center Tycoon **1.0.3 or newer**
- **Community DCT ModKit (UE4SS, 0.8.4+)** installed — without it only the mod's data files load, every feature needs it
- **Allow the mod's code changes** when the game asks on startup

## 💡 Good to know

- Tested only on the vanilla game 1.0.3
- **Steam Workshop version only:** use the Steam version as your base — don't mix it with copies installed via ModRack Launcher or GitHub
- All values are configurable — the defaults only rebalance the campaign pacing
- `limits.json` is strict JSON — no comments allowed. Format reference:
  - **`groups`:** the pattern matches the definition name without the `DA_Build_` prefix, `*` stands for any string; the first matching group wins; one group counts all its definitions together. A definition without a group follows the default rule: each kind on its own, using `default_start` and `default_per_level` from the mod settings. A group may have exactly one of: `"use": "racks"|"workstations"|"bots"|"cooling"|"power"` (numbers from the mod settings), `"start"` and `"per_level"` (own numbers), `"levels": [...]` (a limit per level from 1; the last one applies further on), or `"unlimited": true`. A `"default": { "unlimited": true }` entry disables the default rule (only groups have limits).
  - **`hardware`:** per company level, from level 1; the last value applies further on. Size is the step in the game's size ladder (game 1.0.2: GPU 1=3 tok/s (GTR 1066), 2=6 (RXT 4069), 3=14 (RXT 4096), 4=28 (AX101), 5=55 (HX101), 6=100 (BX201), 7=160 (BX301); RAM 1=16 GB up to 5=256 GB; PSU 1=650 W up to 6=6000 W). Level 1 is the minimal rack: one GTR 1066, 16 GB, a 650 W PSU — 250 W draw. Instead of lists you can use `count_start`/`count_every`/`size_start`/`size_every` (the number grows by 1 every `every` levels); a list takes precedence. `spare_parts` is how many parts of a category more than rack slots may exist in the company in total (shelves and racks).

---
[Mod page & updates / Strona moda i aktualizacje: github.com/bartek1978/DCT-Mods-CosCosCos](https://github.com/bartek1978/DCT-Mods-CosCosCos)
---
## 🚀 Level-Based Build Limits — po polsku
Męczy Cię stawianie czterdziestu szaf pierwszego dnia? Ten mod uzależnia szafy, stanowiska, boty, chłodzenie i zasilanie od poziomu firmy — a każdą liczbę możesz ustawić sam.
## ⚙️ Co robi

- **Limity na poziom firmy:** ile szaf, stanowisk pracy, stacji botów, jednostek chłodzenia i źródeł zasilania pozwala każdy poziom
- **Drony i zamówienia:** dostosuj liczbę dronów, wielkość zamówień i limity zapasów
- **Tempo odblokowań:** ustal, na którym poziomie odblokowuje się każda część centrum danych

## ⚠️ Wymagania

- Data Center Tycoon **1.0.3 lub nowsza**
- Zainstalowany **community ModKit DCT (UE4SS, 0.8.4+)** — bez niego ładują się tylko dane moda, pełne funkcje wymagają ModKitu
- **Zatwierdź zmiany kodu moda**, gdy gra zapyta przy starcie

## 💡 Warto wiedzieć

- Testowane tylko na czystej grze 1.0.3
- **Tylko wersja ze Steam Workshop:** wersja Steam jest podstawowa — nie mieszaj jej z kopiami z ModRack Launchera ani GitHuba
- Wszystkie wartości są konfigurowalne — domyślne tylko wyważają tempo kampanii
- `limits.json` to ścisły JSON — bez komentarzy. Opis formatu:
  - **`groups`:** wzorzec pasuje do nazwy definicji bez prefiksu `DA_Build_`, `*` zastępuje dowolny ciąg; pierwsza pasująca grupa wygrywa; jedna grupa liczy wszystkie swoje definicje razem. Definicja bez grupy podlega zasadzie domyślnej: każdy rodzaj osobno, według `default_start` i `default_per_level` z ustawień moda. Grupa może mieć dokładnie jedno z: `"use": "racks"|"workstations"|"bots"|"cooling"|"power"` (liczby z ustawień moda), `"start"` i `"per_level"` (własne liczby), `"levels": [...]` (limit na każdym poziomie od 1.; ostatni obowiązuje dalej), lub `"unlimited": true`. Wpis `"default": { "unlimited": true }` wyłącza zasadę domyślną (limity mają tylko grupy).
  - **`hardware`:** zależnie od poziomu firmy, od poziomu 1; ostatnia wartość obowiązuje dalej. Rozmiar to szczebel w drabince rozmiarów z katalogu gry (gra 1.0.2: GPU 1=3 tok/s (GTR 1066), 2=6 (RXT 4069), 3=14 (RXT 4096), 4=28 (AX101), 5=55 (HX101), 6=100 (BX201), 7=160 (BX301); RAM 1=16 GB do 5=256 GB; zasilacz 1=650 W do 6=6000 W). Poziom 1 to minimalna szafa: jeden GTR 1066, 16 GB i zasilacz 650 W, razem 250 W poboru. Zamiast list można użyć `count_start`/`count_every`/`size_start`/`size_every` (co `every` poziomów liczba rośnie o 1); lista ma pierwszeństwo. `spare_parts` to ile części danej kategorii więcej niż miejsca w szafach może być w firmie łącznie (na półkach i w szafach).

---
