# Tino's PVP

[![GitHub stars][stars-badge]][stars]
[![GitHub contributors][contributors-badge]][contributors]
[![GitHub release downloads][downloads-badge]][releases]
[![GDScript source lines in v0.1.0][lines-badge]](#source-layout)
[![HOOD compatibility][game-badge]](#installation)
[![Custom license][license-badge]](LICENSE)

**Tino's PVP** is a HOOD mod by **RealEstonia**. It adds a friends-only Steam lobby to **Play** and opens Brookhatten for solo exploration with NPCs and AI traffic removed and parked vehicles unlocked.

[Releases][releases] | [Installation](#installation) | [Previews](#lobby-previews) | [Contributing](CONTRIBUTING.md)

## Lobby previews

![Match rules and Steam lobby in HOOD](Readme%20images/tinos-pvp-match-rules.png)

[View the Steam lobby with a sample roster](Readme%20images/tinos-pvp-steam-lobby.png).

## Features

- **Steam lobby** for up to eight players, with invites, a player roster, and ready status. Friends need the same mod version enabled.
- **Arena** uses the original Brookhatten map. Choose **Explore Solo** to roam or drive in a temporary session with household saves disabled.
- **Match setup** lets the host set the round timer (1 to 60 minutes), score limit (1 to 100 points), and respawn delay (1 to 30 seconds). Guests see the host's settings.
- **Campaign** opens HOOD's standard solo, host, and join options. HOOD's usual gameplay-mod matching applies to campaign co-op.

Version **0.1.0** includes lobby setup and solo exploration. Online round launch, scoring, the round timer, and custom respawning are planned.

## Installation

1. Use HOOD **0.14.38** with its built-in mod loader. Place the mod in HOOD's `mods` folder so the manifest is at `HOOD/mods/tinos_pvp/mod.json`.
2. Launch HOOD through Steam. Open **Mods**, enable **Tino's PVP**, approve the code-mod prompt, and restart when prompted.
3. Open **Play**. Choose **Create Lobby → Invite Friends** to invite through the Steam Overlay, or choose **Explore Solo** to enter Arena by yourself.

**Back** keeps your lobby open. Use **Leave Lobby** to disconnect before exploring solo. Arena exploration and local match settings work with Steam offline. Settings last for the current game run.

## Source layout

```text
mod.json                  Mod metadata and hooks into HOOD
main.gd                   Mod entry point and menu navigation
arena/
  arena_session.gd        Temporary sessions and city population setup
lobby/
  match_rules.gd          Match defaults, limits, and validation
  steam_lobby.gd          Invites, membership, ready status, and rule sync
ui/
  lobby_view.tscn         Editable lobby screen and control hierarchy
  lobby_view.gd           Binds the scene to the lobby and match rules
  lobby_player_row.tscn   Reusable player roster row
  lobby_chrome.gdshader   Grid backdrop and panel borders
```

The source badge reports the v0.1.0 GDScript count, excluding blank lines and comment-only lines. The downloads badge counts GitHub release assets.

## License and contributions

Bug reports and pull requests are welcome. Read the [contribution guide](CONTRIBUTING.md) before opening a PR. The [license](LICENSE) allows private changes and contributions. Re-uploads, mirrors, and unofficial releases require written permission from RealEstonia.

[stars-badge]: https://img.shields.io/github/stars/ESTONlA/Tino-s-PVP?style=flat-square&label=stars
[contributors-badge]: https://img.shields.io/github/contributors/ESTONlA/Tino-s-PVP?style=flat-square&label=contributors
[downloads-badge]: https://img.shields.io/github/downloads/ESTONlA/Tino-s-PVP/total.svg?style=flat-square&label=release%20downloads
[lines-badge]: https://img.shields.io/badge/GDScript%20LOC-404-5865f2?style=flat-square
[game-badge]: https://img.shields.io/badge/HOOD-0.14.38-3f6652?style=flat-square
[license-badge]: https://img.shields.io/badge/license-custom-555?style=flat-square
[stars]: https://github.com/ESTONlA/Tino-s-PVP/stargazers
[contributors]: https://github.com/ESTONlA/Tino-s-PVP/graphs/contributors
[releases]: https://github.com/ESTONlA/Tino-s-PVP/releases
