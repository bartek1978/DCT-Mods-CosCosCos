# Upgrade All (modUpgradeAll)

Zakładka **Upgrade All** w konsoli Agent Ops (dostępna na każdym telewizorze w hali).
Wygląd i zachowanie odwzorowują natywne menu gry DataCenter Tycoon — te same panele, chipy,
ikony (font F_DCT_Icons) i kolory. Zakupy i ulepszenia wykonuje **gra** własnym RPC i za
własne ceny — mod niczego nie zmienia w ekonomii.

## Funkcje

### Lista szaf (Przegląd)
- Wszystkie szafy rack i macierze dyskowe w zasięgu, z numeracją zgodną z grą.
- Statystyki: saldo, liczba szaf, łączna wydajność (tok/s).
- Na każdym wierszu: plakietka szczebla (T1–T5), grupa (A–F), tryb (Projekty/Kopanie/Chmura/Platforma AI),
  wydajność oraz chipy problemów — te same, co w szczegółach szafy: **Zasilanie**,
  **Powietrze**, **Sieć** (czerwone), **Zasilacz przeciążony**, **Brak części**,
  **Brak projektu**.
- Zaznaczanie wielu szaf i przycisk **Ulepsz wszystko** (panel zbiorczy).

### Menu szafy
- Nagłówek w stylu gry: plakietka szczebla, chipy problemów, zasilanie ON/OFF, sprzedaż szafy.
- Karty statystyk: **Wydajność**, **Zasilanie** (pobór / pojemność zasilacza z katalogu,
  np. „825 / 650 W”), **Saldo**.
- Steppery **Tryb** i **Grupa** (Projekty/Kopanie, grupy A–F).
- Lewy rail slotów (GPU 4→1, RAM 4→1, CPU, PSU) z zamontowanymi częściami.
- Karty części dla wybranego slotu:
  - pobór w W, dla CPU „Obsługuje do N GPU”, dla GPU wymóg RAM,
  - pełna cena w pustym slocie, **wymiana** = cena nowej minus zwrot starej,
    **zejście na tańszą** = zielony odzysk „+X $”,
  - kłódka „Poziom N” dla części zablokowanych poziomem firmy (jak w menu gry),
  - najechanie na kartę: karta Zasilanie pokazuje różnicę poboru — **zieloną**, gdy
    projekcja mieści się w zasilaczu, **czerwoną** (i zostającą na stałe), gdy przekracza,
  - **Sprzedaj część** — wyjęcie zamontowanej części z pełnym zwrotem ceny.
- Ulepszenie szafy do następnego szczebla (z ceną; kłódka, gdy wymaga wyższego poziomu firmy).

### Panel zbiorczy (Ulepsz wszystko)
- Pełny plan: wymiany części, dokupienia w puste sloty i ulepszenia szaf, z cenami.
- Ranking po zysku na dolara i dwa okna zakupu: **Wszystko** oraz **Na ile stać**.
- Pusty plan mówi dlaczego (wyższe części wymagają wyższego szczebla szafy lub poziomu firmy).

## Instalacja
1. Wymagany **UE4SS** oraz **DCT ModKit 0.8.4+** (mod używa `DCT.ui.style()`).
2. Skopiuj folder `modUpgradeAll` do katalogu modów (obok innych modów DCT).
3. W `load_order` (ModKit) ustaw mod na plusie, np. `modUpgradeAll`.
4. Język: ustawienie moda `Language of the console tab` (English / Polski);
   domyślnie angielski.

## Uwagi
- Tryb multiplayer: `host_only` (akcje idą przez RPC hosta).
- Mod nie zmienia cen, szans ani ekonomii — wszystko rozlicza gra.
- Diagnostyka: opcjonalny `trace` w configu moda (log UE4SS).
