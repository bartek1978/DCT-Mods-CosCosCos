# DataCenter Tycoon mods by CosCosCos

Four independent, unofficial host-side mods. Install any combination. Each requires UE4SS and DCT ModKit 0.8.4 or later (Upgrade All needs 0.8.4).

| Mod | Source version | Features |
| --- | --- | --- |
| [Difficulty & Earnings](HardMode/) | 0.3.17 | Choose Easy, Default, Hard or Very Hard, then fine-tune earnings, XP, level thresholds, breakdowns, repairs and costs. Preview the expected rate and change per minute before launching or updating a product. |
| [Level-Based Build Limits](BuildLimit/) | 0.2.13 | Set how many racks, workstations, bot stations, cooling units and power sources each company level allows. Adjust drone capacity, order sizes, stock limits and unlock levels. |
| [Upgrade All](modUpgradeAll/) | 0.1.1 | One console tab to manage every rack: a game-style per-rack equipment menu (mount, buy, sell or downgrade parts, power, mode, group, rack upgrades), a rack list with problem chips and a bulk upgrade panel with prices. |
| [Rack Cable Groups](DistributorGroups/) | 0.1.4 | Assign distributors to groups A–F. Connect a single rack socket or all required utilities in the selected group, including power, network, cooling and drainage. |

## Installation

1. Download the [current source](https://github.com/bartek1978/DCT-Mods-CosCosCos/archive/refs/heads/main.zip) and extract it. [Release packages](https://github.com/bartek1978/DCT-Mods-CosCosCos/releases) and ModRack may contain earlier versions.
2. Close the game and back up any existing mod folders. Copy the folders you want into DataCenter Tycoon/DCTMods. Each mod.json should be directly inside its mod folder, for example DCTMods/HardMode/mod.json.
3. Open My mods in ModRack to configure settings. English is the default. Select Polish under Language to switch.

Keep the original folder names HardMode, BuildLimit and DistributorGroups when upgrading. The display names changed, but the IDs stayed the same.

## Controls and settings

### Difficulty & Earnings

Choose a preset before starting or loading a game. A multiplier of 1 keeps the original value. Earnings at 0.25 pays one quarter of the base rate. In a new product plan, After launch and Change use zero as the starting rate. For an update, After update and Change use the existing product rate. Both appear below Average before confirmation. The one-time launch payment is excluded from recurring revenue. Estimated total revenue covers the payout period. The forecast shows the expected rate and change per minute. Random outcomes can change the final rate.

The Earnings patches depend on the game build. Check the ModKit log for patch errors after game updates. Allow code patches for the inline forecast. Its calculations have been tested offline only.

### Level-Based Build Limits

The default rack limit starts at eight and increases by two per company level. Change starting limits and growth in the launcher. Edit BuildLimit/limits.json for custom groups of buildable objects.

### Rack Cable Groups

Aim at a distributor, press 1, and select a group with Left or Right. The assignment is saved immediately. Enter starts connecting racks in that group. To connect a single utility, aim at a rack socket, press 1, select the group and press Enter. Use Up in the group picker to connect all required utilities. The cable length limit still applies. Disable bypass_rules to keep the usual reach and facing requirements.

See the [changelog](CHANGELOG.md) for source changes and release history. Co-op has not been verified.

### Upgrade All

Open any console TV and pick the Upgrade All tab. The rack list shows every rack and disk array with its tier, group, mode, token rate and problem chips (power, air, network, overloaded PSU, empty rack, no project). Select racks and open the bulk panel for a full plan with prices: part swaps, fills for empty slots and rack upgrades, ranked by gain per dollar, with "buy all" and "buy what fits" windows.

Inside a rack you can mount, buy, sell or downgrade parts exactly like in the game's own rack menu: the power card shows draw versus PSU capacity, hovering a part shows the power delta in green or red, GPU cards list their RAM requirement and locked parts show the required company level. Power on/off, mode, group, selling the whole rack and rack upgrades work through the game itself; the mod never changes prices or the economy.

See each mod folder's README for details (Upgrade All is documented in Polish).

## License

[MIT](LICENSE)
