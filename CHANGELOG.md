# Changelog

## AI Platform Manager 1.0.0

Initial source publication: AI Platform tab in Agent Ops, AI Platform as a fourth rack workload, direct assignment from Projects or Mining. Ships with the native manager.dll for routing.

## Upgrade All 0.1.4

Fix a fatal packaging flaw: the release zip was missing `infrastructure.lua`, which `game.lua`, `view_list.lua` and `view_rack.lua` require, so the 0.1.3 package could not load. Also mount parts through an in-menu reach window: build-distance settings are raised only for the moment the mounting request is sent, so the game no longer refuses legitimate installs.

## Difficulty & Earnings 0.3.19

Fix Agent Ops net-income tooltip: scale product revenue only, preserving the game conversion for AI Platform and mining income. Rework the new-device grace period texts (English and Polish). The 0.3.17/0.3.18 packages were missing `patches/project-earnings.json`; 0.3.19 ships it.

## Level-Based Build Limits 0.2.14

Remove the remote part-mounting block introduced in 0.2.13 (settings `block_remote_mount` and `remote_mount_distance` are gone).

## Upgrade All 0.1.3

Open the rack list on every tab entry. Show part specifications and prices alongside purchase restrictions. Improve tab handoff and retain the widget creation speedup with stock ModKit. Remove temporary performance instrumentation.

## Difficulty & Earnings 0.3.18

Fix slider hit detection and update difficulty presets to cover all numeric settings. Preserve original values when reapplying settings. Use unique widget names with stock ModKit to retain the menu speedup. Remove temporary performance instrumentation.

## Upgrade All 0.1.2
- Temporarily disable the bulk upgrade button and mark it yellow with a Coming soon label in English and Polish.
- Reduce complete rack and part registry scans, and reuse data for menu-only interactions.
- Spread part eligibility checks across game ticks, throttle upgrade confirmation polling and reduce redundant widget updates.
- Add timing logs for slow menu operations.

## Difficulty & Earnings 0.3.17
- Menu and settings text fixes (Polish and English), English "Defaults" button label, description consistency.

## Level-Based Build Limits 0.2.13
- Polish and English text fixes in launcher labels and descriptions.

## Rack Cable Groups 0.1.4
- Polish text fixes (translated cable-length message, consistent "kable", neutral refill wording).

## Upgrade All 0.1.1
- Polish and English text fixes across the console tab (grammar, consistent "szafa" wording, GPU plural).

## modUpgradeAll 0.1.0
- First public release. Upgrade All console tab: rack list with problem chips, game-style per-rack equipment menu (mount/buy/sell/downgrade parts, power, mode, group, rack upgrades, power delta on hover) and a bulk upgrade panel.

## Difficulty & Earnings 0.3.15

- Adjust operating costs independently for supported cooling equipment and fuel-powered generators and reactors.
- Edit difficulty settings with sliders and apply the changes together. The game reloads mod settings when Earnings changes require it.
- Label the projected total payout separately from per-minute revenue in the update planner. Earnings code patches depend on the game build.

## Level-Based Build Limits 0.2.11

- Show the current count and cap for the shared construction pool on build-menu cards.
- Improve pool classification for build variants by checking inherited actor classes when there is no explicit pool assignment.

## Difficulty & Earnings 0.3.14

- Fix startup when XP gain uses a fractional multiplier.

## Difficulty & Earnings 0.3.13

- Show After launch or After update alongside Change in the forecast while editing a product plan. Both rates include Earnings once.
- Use the game’s recurring rate calculation with expected revenue, launch payout, decay and expected losses from flops. Actual outcomes vary.
- Remove the separate forecast overlay, keyboard shortcut and polling timer. Earnings remains controlled by the multiplier.

## Difficulty & Earnings 0.3.12, Level-Based Build Limits 0.2.1 and Rack Cable Groups 0.1.3

The display names have changed. Existing folder names, mod IDs and configuration paths stay the same. All three mods require DCT ModKit 0.8.3 or later and default to English with Polish available in settings.

### Difficulty & Earnings 0.3.12 (source folder: HardMode)

- Apply one of four difficulty presets before starting or loading a game. Adjust XP gain and level thresholds independently.
- Scale product payouts and displayed revenue with Earnings. The same setting affects AI platform prices, mining and cloud rental.
- Separate estimated total revenue from rates per minute. Press F6 for the expected rate after an update and its change in $/min for queued and running updates.
- Forecast calculations passed offline checks. The F6 panel still needs in-game verification.

### Level-Based Build Limits (BuildLimit 0.2.1)

- Reapply company-level limits when the company levels up or settings reload.
- Adjust drone capacity, order and stock limits, and shift unlock levels using the game catalogs.

### Rack Cable Groups (DistributorGroups 0.1.3)

- Select a socket to connect one utility. Press Up in the rack group picker to connect all required utilities.
- Keep the assigned group visible on distributor screens and store assignments per save.

## DistributorGroups 0.1.2

Shows the assigned group on the distributor screen and connects racks by group.

- Display the group label inside the distributor screen, including screens with a Border layout.
- Press `1` to open the group picker, use the arrow keys to select a group, and press `Enter` to connect.
- Keep group assignments per save slot. Close the picker when the aimed target changes.
- Skip cables that exceed the game limit in a straight line and attempt to plug in once per candidate.

Requires DCT ModKit 0.8.3 or later. Host only.
