> **AI Platform Manager — TEMPORARY NOTICE (2026-12-26):** the 25 December game update moved the game functions this mod hooks natively, so v1.0.7 ships with the mod safely disabled (no Agent Ops tab, no crash). HardMode, Upgrade All, Build Limits and Rack Cable Groups are unaffected. A rebuilt AI Platform Manager will follow on this page.

## Downloads

Ready-to-install releases with zip attachments: github.com/bartek1978/DCT-Mods-CosCosCos/releases — pick the latest release of each mod, download the zip, and copy the folder inside into DataCenter Tycoon/DCTMods.

# DataCenter Tycoon mods by CosCosCos

Five independent, unofficial host-side mods. Install any combination. Each requires UE4SS and DCT ModKit 0.8.4 or later.

| Mod | Source version | Features |
| --- | --- | --- |
| [Difficulty & Earnings](HardMode/) | 1.0.2 | Choose Easy, Default, Hard or Very Hard, then fine-tune earnings, XP, level thresholds, breakdowns, repairs and costs. Preview the expected rate and change per minute before launching or updating a product. |
| [Level-Based Build Limits](BuildLimit/) | 1.0.0 | Set how many racks, workstations, bot stations, cooling units and power sources each company level allows. Adjust drone capacity, order sizes, stock limits and unlock levels. |
| [Upgrade All](modUpgradeAll/) | 1.0.1 | One console tab to manage every rack: a game-style per-rack equipment menu (mount, buy, sell or downgrade parts, power, mode, group, rack upgrades), and a rack list with problem chips. Bulk upgrades are marked Coming soon. |
| [Rack Cable Groups](DistributorGroups/) | 1.0.0 | Assign distributors to groups A–F. Connect a single rack socket or all required utilities in the selected group, including power, network, cooling and drainage. |
| [AI Platform Manager](AIPlatformManager/) | 1.0.1 | Adds AI Platform Manager to Agent Ops and AI Platform as a fourth rack workload in the rack menu. Supports direct assignment from Projects or Mining. Ships with a native DLL (manager.dll) for routing. |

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

### AI Platform Manager

Adds an AI Platform tab to the Agent Ops console and AI Platform as a fourth rack workload in the rack menu, so AI work can run on regular racks. A project can be assigned to AI Platform directly from Projects or Mining. Routing is handled by a native DLL (manager.dll) shipped inside the mod folder.

### Upgrade All

Open any console TV and pick the Upgrade All tab. The rack list shows every rack and disk array with its tier, group, mode, token rate and problem chips (power, air, network, overloaded PSU, empty rack, no project). Bulk upgrades are temporarily disabled and marked "Coming soon".

Inside a rack you can mount, buy, sell or downgrade parts exactly like in the game's own rack menu: the power card shows draw versus PSU capacity, hovering a part shows the power delta in green or red, GPU cards list their RAM requirement and locked parts show the required company level. Power on/off, mode, group, selling the whole rack and rack upgrades work through the game itself; the mod never changes prices or the economy.

See each mod folder's README for details (Upgrade All is documented in Polish).

## License

[MIT](LICENSE)
