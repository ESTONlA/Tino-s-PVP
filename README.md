# Tino's PVP

[![GitHub stars][stars-badge]][stars]
[![GitHub contributors][contributors-badge]][contributors]
[![GitHub release downloads][downloads-badge]][releases]
[![GDScript source lines][lines-badge]](#source-layout)
[![Custom license][license-badge]](LICENSE)

**Tino's PVP** is a HOOD mod by **RealEstonia**. It adds a friends-only Steam lobby to **Play** and opens Brookhatten for solo exploration with NPCs and AI traffic removed and parked vehicles unlocked.

[Releases][releases] | [Installation](#installation) | [Previews](#lobby-previews) | [Contributing](CONTRIBUTING.md)

## Lobby previews

![Match rules and Steam lobby in HOOD](Readme%20images/tinos-pvp-match-rules.png)

![Steam lobby with a sample roster](Readme%20images/tinos-pvp-steam-lobby.png)

## Round previews

### Countdown

![Arena countdown in Brookhatten](Readme%20images/arena-round-countdown.png)

### Live round HUD

![Round timer and points below the HOOD compass](Readme%20images/arena-round-hud.png)

### Draw

![Arena results with a draw and shared first place](Readme%20images/arena-round-draw.png)

### Score-limit win

![Arena results when a player reaches the score limit](Readme%20images/arena-round-winner.png)

## Features

- **Steam lobby** for up to eight players, with invites, a player roster, and ready status. Friends need the same mod build enabled.
- **Start Match** takes the Steam lobby into Brookhatten. The loading screen shows each player's progress, and the host's settings carry into the session.
- **Online rounds** start with a short countdown after loading. The HUD shows the time and your score. The host ends the round at the time or score limit, then everyone sees the standings, including draws.
- **Arena** uses the original Brookhatten map. Choose **Explore Solo** to roam or drive in a temporary session with household saves disabled.
- **Match setup** lets the host set the round timer (1 to 60 minutes), score limit (1 to 100 points), and respawn delay (1 to 30 seconds). Guests see the host's settings.
- **Campaign** opens HOOD's standard solo, host, and join options. HOOD's usual gameplay-mod matching applies to campaign co-op.

Direct firearm and melee eliminations earn points. Custom respawning is planned.

## Installation

1. Use HOOD's built-in mod loader. Install the release in HOOD's `mods` folder.
2. Launch HOOD through Steam. Open **Mods**, enable **Tino's PVP**, approve the code-mod prompt, and restart when prompted.
3. Open **Play**. Choose **Create Lobby → Invite Friends**, then **Start Match** when your group is in the lobby. Choose **Explore Solo** to enter Arena by yourself.

**Back** keeps your lobby open. Use **Leave Lobby** to disconnect before exploring solo. Arena exploration and local match settings work with Steam offline. Settings last for the current game run.

## Edit the UI in Godot

Import [project.godot](project.godot) from Godot's Project Manager. Open `ui` in the FileSystem dock to edit the lobby, loading screen, round HUD, and standings scenes.

**Run Project** previews the lobby layout. Open an individual scene and choose **Run Current Scene** to preview it. HOOD provides the gameplay scripts, native theme, and Steam lobby behavior when it runs the mod.

Keep `project.godot` and the generated `.godot/` folder out of the playable release. For a ZIP, the archive should contain `mods/tinos_pvp/mod.json`. Move the source checkout out of HOOD's `mods` folder before testing the release there.

Keep internal scene resource paths relative to their `.tscn` files so the same scenes load in Godot and in HOOD. If Godot rewrites a link as `res://ui/lobby_chrome.gdshader` when you save, change it back to `lobby_chrome.gdshader` before packaging.

## Source layout

```text
mod.json                  Mod metadata and hooks into HOOD
main.gd                   Mod entry point and menu navigation
arena/
  arena_session.gd        Temporary sessions and city population setup
  arena_match.gd          Steam match handoff and per-player loading state
  round_controller.gd     Host clock, score sync, and round presentation
  round_state.gd          Countdown, score limit, and standings rules
lobby/
  match_rules.gd          Match defaults, limits, and validation
  steam_lobby.gd          Invites, membership, ready status, and rule sync
ui/
  lobby_view.tscn         Editable lobby screen and control hierarchy
  lobby_view.gd           Binds the scene to the lobby and match rules
  lobby_player_row.tscn   Reusable player roster row
  lobby_chrome.gdshader   Grid backdrop and panel borders
  arena_loading.tscn      Match loading screen and player status list
  round_hud.tscn          Countdown and remaining time
  round_results.tscn      Final standings and leave action
  round_standing.tscn     Reusable standings row
```

The source badge counts GDScript lines excluding blank lines and comment-only lines. The downloads badge counts GitHub release assets.

## License and contributions

Bug reports and pull requests are welcome. Read the [contribution guide](CONTRIBUTING.md) before opening a PR. The [license](LICENSE) allows private changes and contributions. Re-uploads, mirrors, and unofficial releases require written permission from RealEstonia.

[stars-badge]: https://img.shields.io/github/stars/ESTONlA/Tino-s-PVP?style=flat-square&label=stars
[contributors-badge]: https://img.shields.io/github/contributors/ESTONlA/Tino-s-PVP?style=flat-square&label=contributors
[downloads-badge]: https://img.shields.io/github/downloads/ESTONlA/Tino-s-PVP/total.svg?style=flat-square&label=release%20downloads
[lines-badge]: https://img.shields.io/badge/GDScript%20LOC-952-5865f2?style=flat-square
[license-badge]: https://img.shields.io/badge/license-custom-555?style=flat-square
[stars]: https://github.com/ESTONlA/Tino-s-PVP/stargazers
[contributors]: https://github.com/ESTONlA/Tino-s-PVP/graphs/contributors
[releases]: https://github.com/ESTONlA/Tino-s-PVP/releases
