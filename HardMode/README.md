# Difficulty & Earnings (HardMode)

## Zmiany 0.3.17: wygląd panelu (NIEPOTWIERDZONE w grze)

Panel w menu głównym przestawiony na wiersze „etykieta | suwak | wartość” z opisem pod spodem,
sekcja jako jeden panel, suwak z kciukiem i kreską ×1, pasek presetów nad listą. Logika
współczynników, pliki `main.lua`, `patches/` i `config.json` bez zmian. Test offline
(`MyFirstMod\HardMode-menu-redesign-test\run.sh`) jest zielony, ale poniższych mechanizmów nie
da się sprawdzić bez gry — pisano to, gdy gra była używana do innych testów.

| # | Mechanizm | Status | Skutek niepowodzenia |
|---|-----------|--------|----------------------|
| a | nakładka `Overlay` z gniazdami (`AddChildToOverlay`, wypełnienie gniazda) jako suwak | **NIEPOTWIERDZONE** — nazwa funkcji jest w pliku exe gry; błąd budowania zamyka panel z wpisem „nie mogę zbudować panelu” | PLAN B: wrócić do paska `ProgressBar` ze starego wiersza |
| b | `Font.LetterSpacing` (rozstrzelenie podpisów; `SetLetterSpacing` nie istnieje w tej kompilacji) | **NIEPOTWIERDZONE**, w `pcall` | podpisy bez rozstrzelenia |
| c | `SetJustification` (wartość wyrównana do prawej) | **NIEPOTWIERDZONE**, w `pcall` | wartość wyrównana do lewej w swojej kolumnie |
| d | odczyt `ComputeIdle` z `DA_DCT_UIStyle` (kolor pustego toru) | **NIEPOTWIERDZONE**, w `pcall` | tor w kolorze zapasowym #1e2947 |
| e | zawijanie etykiety i opisu w wierszu (`SetAutoWrapText` w poziomym panelu) oraz wysokości z `GetDesiredSize` dla nowych wierszy | **NIEPOTWIERDZONE** — stąd mogą się różnić wysokości wierszy od modelu | PLAN B: poprawić `GEO` lub wrócić do kart |
| f | trafianie kliknięć w suwaki, segmenty, „X” i stopkę po nowym `layout()` | offline: 80 sprawdzeń, błąd geometrii od 3 jq wykrywany; w grze **NIEPOTWIERDZONE** | PLAN B: kopie zapasowe w `MyFirstMod\HardMode-backup-*` |

Jak przetestować: uruchomić grę, w menu głównym kliknąć „Nowa gra” albo „Wczytaj grę”, sprawdzić
wygląd panelu, przesunąć kilka suwaków z dołu przewiniętej listy, kliknąć każdy preset, „Zastosuj”
i „Zamknij”; przeczytać w `UE4SS.log` wpisy `[HardMode]` (żadnego `WARN`), a w `klik (pozycja …)`
sprawdzić, że kliknięty suwak jest tym, który się ruszył.


Konfigurowalne współczynniki trudności dla DataCenter Tycoon. Wszystkie ustawienia to
mnożniki: 1 = wartość z gry. Panel w menu głównym (suwaki trzymane z wyciśniętym
przyciskiem) pokazuje dla każdego suwaka jednostkę (czas albo pieniądze), wartość
aktualną z gry i wartość domyślną.

## Brama wdrożeniowa 0.3.16 (wymagany jednorazowy test w grze)

Trzy mechanizmy nie są obecne w dumpie i wymagają potwierdzenia w grze PRZED
publikacją. Status poniżej jest aktualizowany po teście; dopóki nie wszystkie trzy
mają „potwierdzone”, wersja nie jest gotowa do publikacji.

| # | Mechanizm | Status | Skutek niepowodzenia |
|---|-----------|--------|----------------------|
| a | `GetScrollOffset` zwraca liczbę po przewinięciu listy (panel ma teraz 31 suwaków, lista na pewno przewijana; fallback `IsHovered` nie obejmuje suwaków) | **NIEPOTWIERDZONE offline** — istniejący panel od 0.2.x już czyta `GetScrollOffset` w `pcall` (menu.lua, `layout()`), a zmiana 0.3.16 dodaje jednorazowy log asercji przy pierwszym przewinięciu | PLAN B: paginacja panelu — jedno widoku na sekcję (przyciski sekcji zamiast jednej listy) |
| b | `DCT.get`/`DCT.tweak` (set) na `settings:DCT*` (potrzebne do zaokrągleń IntProperty) | **NIEPOTWIERDZONE offline** — kod czyta oryginały w `pcall`; niepowodzenie pomija tweak z ostrzeżeniem w logu | PLAN B: `open_incidents`, `loan_window`, `loan_limits` wypadają z zakresu (kod już je pomija automatycznie z `DCT.warn`) |
| c | indeksowanie `settings:ArrayProperty` (`CreditLines[i]`, `Plans[i]`) jak `Parts[i].Price` na assetach | **NIEPOTWIERDZONE offline** — jw., `pcall` + ostrzeżenie | PLAN B: sekcja Kredyty redukuje się do `early_rebate` + `revenue_share` |

Jak przetestować: włączyć grę z modem, otworzyć panel „Rozpocznij grę”, przewinąć
listę i kliknąć suwak z dolnej połowy (a); ustawić `open_incidents`/`loan_window`/`loan_limits`
na wartość ≠ 1 i sprawdzić log oraz efekt w grze (b, c). Wynik wpisać do tabeli powyżej
i do CHANGELOG.

## Pola celowo POMINIĘTE (pełna, jawna lista — bez wildcardów)

Pola trzech klas ustawień (`DCTBreakdownSettings`, `DCTCloudSettings`, `DCTLoanSettings`)
objęte wcześniej istniejącymi kluczami:

- failure_rate: `MeanMinutesBetweenIncidents`, `CableDamageMeanMinutes`, `DriveMeanMinutes`,
  `RackFilterMeanMinutes`, `RackLoopMeanMinutes`, `RackMeanMinutesBetweenOutages`,
  `MinSecondsBetweenIncidents`, `MinSecondsBetweenFailures`, `MinSecondsBetweenDriveFailures`,
  `MinSecondsBetweenFilterClogs`, `MinSecondsBetweenLoopFouls`, `MinSecondsBetweenRackOutages`
- repair_time: `BleedHoldSeconds`, `BreakerPullSeconds`, `CableCutHoldSeconds`,
  `ConnectHoldSeconds`, `CoolantDrainSeconds`, `CoolantFillSeconds`, `CrankHoldSeconds`,
  `ExtractHoldSeconds`, `LeverPullSeconds`, `PourHoldSeconds`, `RackRestartHoldSeconds`,
  `RestartHoldSeconds`, `ServiceHoldSeconds`, `ValveTurnSeconds`, `WrapTurnSeconds`
- earnings: `PayMin`, `PayMax` (DCTCloudSettings) — POMINIĘTE w nowych kluczach,
  bo już skalowane przez earnings (main.lua, tweak `settings:DCTCloudSettings`)
- late_interest: `LateInterestPerMinute` (DCTLoanSettings) — zostaje w sekcji
  „Dostawy i finansowanie”

Pola niemapowane w ogóle (skip, powód: surowe parametry silnika bez wyraźnej osi
trudności — kolory/dźwięki/efekty, pacing wieloosobowy, szybkie naprawy, ryzyko kabli,
kwantyle ofert, tablice Kinds/Customers/Sla itd.). Pełna per-pole tabela dyspozycji
(pole → klucz moda | skip z powodem) jest utrzymywana w `hm_offline_verify.py`
(MyFirstMod), które asertuje jej zupełność względem dumpu.

Pola typu StructProperty (zakresy X/Y, DCTBreakdownSettings) — jawnie pominięte:

- `WarningToFailureSeconds` {X:150, Y:300} — okno od ostrzeżenia do awarii; pokrywa się
  osią suwaka `warning_time`, ale `warning_time` skaluje wyłącznie `MinWarningSeconds`
  (main.lua, BREAKDOWN_SUB). Mul/set na polach struktury (X/Y) nie jest potwierdzony
  runtime, więc skip świadomy; kandydat na rozszerzenie `warning_time` po potwierdzeniu
  bramy (wymaga odczytu/zapisu `WarningToFailureSeconds.X/.Y`).
- `CableDamageToCutSeconds` {X:150, Y:300} — system kabli poza zakresem.
- `CoolantBand` {X:0.6, Y:0.85} — pasmo poziomu płynu chłodzącego.
- `FailureEffectRate` {X:2, Y:22} — efekt wizualny awarii.
- `SparkInterval` {X:1.2, Y:3} — efekt iskier.
- Kolory (kosmetyka): `AlarmLightColor`, `BlownFuseColor`, `CleanCoolantColor`,
  `CloggedAirFilterColor`, `DirtyCoolantColor`, `DirtyFilterColor`, `FailureColor`,
  `WarningColor`.

## Zmiany 0.3.16

- 24 nowe suwaki i 6 przełączników w czterech nowych/piększonych sekcjach:
  Awarie i naprawy (8 suwaków + 5 przełączników), Koszty (cooling_cost, power_cost),
  Kontrakty i reputacja (8 suwaków + 1 przełącznik), Kredyty (5 suwaków).
- IntProperty (`MaxOpenIncidents`/`MaxOpenIncidentsCap`, `Plans[i].Minutes`,
  `CreditLines[i]`) przez SET absolutny z runtime-odczytanego oryginału i
  `math.floor(x+0.5)`; mul tylko na Float.
- Przełączniki: 1 = brak tweaka, 0 = set false (nigdy set true).
