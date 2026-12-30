## 1.0.7

- Re-enabled eight earnings display patches on game 1.0.3 (all verified in-game: unique patterns, correct stub targets): new-product / project-plan / update-wizard averages, the draft forecast rate row, the estimated-total-revenue label and its localization key, the overview department rate and the market products aggregate. Revenue shown in the product wizard, plan screens and market readouts now follows the earnings multiplier.
- Still disabled (crash in-game, keep off): the two Overview tooltip/breakdown call-site patches - the wrapper frame breaks the game function's return-address-based caller identification. They need a consumer-site patch instead.

## 1.0.6

- Temporarily disabled ten code patches whose call targets were re-derived for a changed game executable and could not be confirmed in-game (they crashed the game while loading a save). Everything else works as before; the disabled pieces (forecast averages and change rows in the wizard, overview tooltips, Market aggregate readout, estimated-total-revenue label) come back once re-verified.
## 1.0.5

- Fixed the field size of the Polish forecast-row labels (the game refused two patches because expect and replace differed in length) — forecast rows now localize fully in both languages.
## 1.0.4

- Fixed the Rename Adds patch to not match bytes rewritten by the preceding localization-key patch — with patches applied in order it reported pattern not found at startup.
# Difficulty & Earnings changelog

## 1.0.3

- The x1 tick on sliders now sits at the thumb-track center (thumb travel is shorter than the track), so it lines up with the thumb for values near 1.
- Slider thumbs take their fractional position for off-grid preset values (0.85, 1.10, 1.20), keeping the thumb and the value label consistent for starting positions.
- Removed the leftover temporary "PERF slider hitboxes" log line on the first panel click, as already declared in 0.3.18.
- Fixed Polish wording in the startup-time description: "boot szafy" replaced with native phrasing ("uruchomienie urządzeń i szaf po zaniku zasilania").
- Fixed Polish wording in the refund description: the tautology "zwrot przy rozbieraniu ... zwrotu z gry" is now "rozbieranie zwraca ... zwrotu z gry".
- mod.json: `min_modkit` raised to 0.8.4 to match the "0.8.4+" requirement stated in the description.

## 1.0.2

- Restored the patches dropped in 1.0.1, re-derived for the game build of 2026-12-25:
  draft forecast rows in the product update wizard (with Polish labels), scaled formatted
  averages on the plan screens and update wizard, overview tooltips, scaled update toasts
  and the Market aggregate revenue readout.
- All 30 patch patterns verified unique against the new executable; runtime constants are
  still generated per difficulty factor and language by the mod itself.
## 1.0.1

- Code patches ported to the game build of 2026-12-25: the constants block, the payouts
  multiplier and the per-site earnings scalings (Agent Ops cards, company menu, HUD net
  earnings, update wizard rate, estimated-total-revenue label) all verified unique in the
  new executable.
- Dropped until re-derived: the injected forecast rows in the product wizard, scaled
  formatted averages in plan screens and overview tooltips, and scaled update toasts.
## Difficulty & Earnings 1.0.0

- Dostosowanie do gry 1.0.3 (build 27671594) i publikacji w Steam Workshop: dopisanie pól metadanych mod.json (`game_version`, `gameplay`, `tags`), bez zmian mechanik ani wartości ustawień.

## Difficulty & Earnings 0.3.19

- Fix Agent Ops net-income tooltip: scale product revenue only, preserving the game conversion for AI Platform and mining income that already use scaled game prices.

## Difficulty & Earnings 0.3.18

Fix slider hit detection and update difficulty presets to cover all numeric settings. Preserve original values when reapplying settings. Use unique widget names with stock ModKit to retain the menu speedup. Remove temporary performance instrumentation.

## 0.3.17

- Redesign the main-menu panel. Each setting is one row: label, slider and value on one line, the
  description under it. A section is a single panel with hairline dividers instead of one box per
  setting, so more settings fit on the first screen (11 instead of 9 by the layout model).
- Sliders take the game's own sizes (track 6, thumb 20 from `DA_DCT_UIStyle`): a visible track in
  the game's `ComputeIdle` shade and a tick at x1, the game's value. Dragging with the button held
  and every text of a setting (unit, value after the change, game value, default) stay as before.
- The preset bar sits above the scrolling list. The preset that matches the settings is
  highlighted; otherwise the bar says "Custom settings". A value that differs from the saved
  `config.json` is shown in the accent colour until Apply.
- Polish captions keep their diacritics in upper case ("POZIOM TRUDNOŚCI"; before "TRUDNOśCI").
- The row geometry lives in one table (`GEO`) shared by the builder and by the hit positions. The
  offline layout test (`MyFirstMod\HardMode-menu-redesign-test`) compares the hit positions with
  an independent layout model on the real ModKit UI builder: 80 checks in 6 configurations; a
  geometry error of 3 units or more fails it.
- NOT yet confirmed in game (the game was in use for other tests): the look itself,
  `Font.LetterSpacing`, `SetJustification`, the Overlay-based slider and the `ComputeIdle` read.
  Each is guarded; without it the panel is plainer and a warning goes to the log. See README.

## 0.3.16

- Add fine-tuning for breakdowns (overload, idle, sudden failures, warning time, incident cap, startup, grace periods, quiet stretch), five breakdown toggles, cloud contracts and reputation (penalties, cancel fee, completion bonus, reputation, competitor speed, offer frequency and expiry, cheapest-rack pick), loans (credit limits, fee, repayment window, early rebate, revenue garnishment cap) and separate cooling and power cost cards.
- Integer settings (incident cap, repayment minutes, credit lines) are set to absolute values rounded from runtime-read originals, so no fractional minutes or incidents appear; float settings use multipliers.
- Panel sections grow to seven; toggles show ON/OFF and fill 0 %/100 %. Every new slider shows the game's current value and the default.
- Runtime gate (GetScrollOffset, DCT.get/set on settings, ArrayProperty indexing CreditLines/Plans) NOT yet confirmed in game — see README. Code degrades per key with a logged warning if a gate mechanism fails. PayMin/PayMax stay scaled by Earnings; LateInterestPerMinute stays in Deliveries and financing.
- Fix menu displays after the independent review: integer-set keys (incident cap, repayment minutes, credit lines) read their "game" value from originals captured before any tweak, so rounding no longer distorts the base; the repayment window shows the same rounded minutes the tweak sets; SLA penalty, completion bonus and reputation-loss texts no longer present one number as the base of the pause, five-nines and cancel/terminate values — they state the per-point base and note the shared slider.

## 0.3.15

- Adjust operating costs independently for supported cooling equipment and fuel-powered generators and reactors.
- Edit difficulty settings with sliders and apply the changes together. The game reloads mod settings when Earnings changes require it.
- Label the projected total payout separately from per-minute revenue in the update planner. Earnings code patches depend on the game build.

## Difficulty & Earnings 0.3.14

- Fix startup when XP gain uses a fractional multiplier.

## Difficulty & Earnings 0.3.13

- Show After launch or After update alongside Change in the forecast while editing a product plan. Both rates include Earnings once.
- Use the game’s recurring rate calculation with expected revenue, launch payout, decay and expected losses from flops. Actual outcomes vary.
- Remove the separate forecast overlay, keyboard shortcut and polling timer. Earnings remains controlled by the multiplier.

## 0.3.12

- Apply one of four difficulty presets before starting or loading a game. Adjust XP gain and level thresholds independently.
- Scale product payouts and displayed revenue with Earnings. The same setting affects AI platform prices, mining and cloud rental.
- Separate estimated total revenue from rates per minute. Press F6 for the expected rate after an update and its change in $/min for queued and running updates.
- Forecast calculations passed offline checks. The F6 panel still needs in-game verification.

## 0.2.9-experimental

- English is the default in-game language. Select Polish in the launcher settings to switch languages.

## 0.2.8-experimental

- Clicking a slider keeps the selected value when the mouse-button state is unavailable. Moving toward Apply no longer drags the slider in that case.

## 0.2.7-experimental

- The market-products revenue card uses the same runtime Earnings multiplier as individual product cards when the page and revenue label are identified.

## 0.2.6-experimental

- The in-game panel, launcher description, and launcher settings use English.
- Easy, Default, Hard, and Very Hard presets set all ten difficulty options.
- XP gain and level thresholds have independent multipliers.
- Earnings adjusts base rates for the AI platform, mining, and cloud rental.
- Experimental hooks scale product payouts and individual product-card revenue text during play. The game must call the hooked functions for this to take effect.
- Previously modified save rates remain outside the scope of the runtime hooks.
