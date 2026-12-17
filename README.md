# DCT Mods by CosCosCos

Mods for DataCenter Tycoon, built on the DCT ModKit (Lua on UE4SS). Unofficial: not made by the game's developer.

## Mods

| Mod | Version | Needs DCT ModKit | What it does |
| --- | --- | --- | --- |
| [HardMode](HardMode) | 0.2.1 | 0.5.3 | Configurable difficulty: breakdown frequency, repair time, build and part costs, refunds, delivery time and late-payment interest. Every setting is a factor; 1 is the game's own value. |
| [BuildLimit](BuildLimit) | 0.2.0 | 0.5.4 | Limits that grow with the company level: racks, hardware per rack, workstations, bot stations, cooling and power sources, drones, order sizes. Unlock levels of materials and buildables move up. |
| [DistributorGroups](DistributorGroups) | 0.1.2 | 0.8.3 | Shows the group on the distributor screen. Aim at a device, press `1`, choose a group with the arrows and press `Enter` to connect. |

## Install

ModRack Launcher: Get mods, community mods.

By hand: download `<Mod>-v<version>.zip` from Releases and unpack it into `DataCenter Tycoon\DCTMods\`, so that `DCTMods\<Mod>\mod.json` exists. The game needs UE4SS 4.0.0 and the DCT ModKit.

Settings of each mod: in the launcher under My mods, or in the mod's `config.json` (Ctrl+F7 reloads it in game).

See the [changelog](CHANGELOG.md) for recent changes.

## Tested with

Game 1.0.2, UE4SS 4.0.0, DCT ModKit 0.6.1, single player. Co-op was not tested. All three mods run on the host only. The DistributorGroups 0.1.2 release requires ModKit 0.8.3 or later.

## License

MIT, see [LICENSE](LICENSE).
