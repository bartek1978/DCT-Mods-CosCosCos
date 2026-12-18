# Difficulty & Earnings changelog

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
