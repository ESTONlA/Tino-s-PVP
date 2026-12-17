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

### Loadout editor

![Custom Arena loadout with 3D previews of HOOD's shotgun, pistol, and grenades](Readme%20images/arena-loadout-editor.png)

## Round previews

### Countdown

![Arena countdown in Brookhatten](Readme%20images/arena-round-countdown.png)

### Live round HUD

![Round timer and points below the HOOD compass](Readme%20images/arena-round-hud.png)

### Free-for-all scoreboard

![Live scoreboard showing points, eliminations, and deaths for four example players](Readme%20images/arena-round-scoreboard.png)

### Respawn countdown

![Arena respawn countdown during HOOD's death screen](Readme%20images/arena-round-respawn.png)

### Draw

![Arena results with a draw and shared first place](Readme%20images/arena-round-draw.png)

### Score-limit win

![Arena results after a score-limit win, with actions to return to the lobby or leave](Readme%20images/arena-round-winner.png)

## Features

- **Steam lobby** for up to eight players, with invites, a player roster, and ready status. Friends need the same mod build enabled.
- **Loadouts** let each player save up to ten kits. Pick a rifle or shotgun, a pistol, knife, or police baton, and an optional supply of ten grenades. The lobby shows everyone's equipped kit before the match.
- **Start Match** takes the Steam lobby into Brookhatten. The loading screen shows each player's progress, and the host's settings carry into the session.
- **Free for all** starts with a shared countdown. Hold **F7** for everyone's points, eliminations, and deaths. The host ends the round at the time or score limit and shows the final standings, including draws.
- **Arena** uses the original Brookhatten map. Choose **Explore Solo** to roam or drive in a temporary session with household saves disabled.
- **Match setup** lets the host set the round timer (1 to 60 minutes), score limit (1 to 100 points), and respawn delay (1 to 30 seconds). Guests see the host's settings.
- **Spawns and respawns** are spread across Brookhatten. The host skips obstructed locations and favors distance from other players. The eliminated player sees a countdown and respawns with a fresh copy of the kit they brought into the match.
- **Rematches** return the group to the same Steam lobby after the results. The host's rules carry over, ready status clears, and each new round loads a fresh city. Players arriving during a round can wait in the lobby for the next one.
- **Campaign** opens HOOD's standard solo, host, and join options. HOOD's usual gameplay-mod matching applies to campaign co-op.

Firearm, melee, grenade, and direct run-over eliminations earn one point for the attacker. Environmental deaths, self-eliminations, and deaths without a confirmed attacker count only toward the victim's deaths. In online Arena, firearms have unlimited reserve ammo and reload normally. Weapons start in hotbar slots one and two. Grenades come in two stacks of five in slots three and four. Each throw consumes one grenade.

## Installation

1. Use HOOD's built-in mod loader. Install the release in HOOD's `mods` folder.
2. Launch HOOD through Steam. Open **Mods**, enable **Tino's PVP**, approve the code-mod prompt, and restart when prompted.
3. Open **Play**. Choose **Create Lobby → Invite Friends**, then **Start Match** when your group is in the lobby. Choose **Explore Solo** to enter Arena by yourself.

**Back** keeps your lobby open. Use **Leave Lobby** to disconnect before exploring solo. Arena exploration and local match settings work with Steam offline. Settings last for the current game run.

## Edit the UI in Godot

Import [project.godot](project.godot) from Godot's Project Manager. Open `ui` in the FileSystem dock to edit the lobby, loadout editor, loading screen, round HUD, and standings scenes.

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
  round_controller.gd     Host clock, score sync, and timed respawns
  round_state.gd          Free-for-all scoring and round transitions
  spawn_points.gd         Brookhatten locations and spawn clearance checks
lobby/
  match_rules.gd          Match defaults, limits, and validation
  steam_lobby.gd          Invites, membership, ready status, and rule sync
loadouts/
  catalog.gd              Stock equipment choices and loadout validation
  library.gd              Local JSON storage and equipped loadout
ui/
  lobby_view.tscn         Editable lobby screen and control hierarchy
  lobby_view.gd           Binds the scene to the lobby and match rules
  lobby_player_row.tscn   Reusable player roster row
  loadout_editor.tscn     Editable loadout screen and control hierarchy
  loadout_editor.gd       Saved kit and equipment selection controls
  loadout_slot.tscn       Equipment card, 3D preview viewport, and item picker
  item_preview.gd        Frames stock HOOD models for equipment cards
  lobby_chrome.gdshader   Grid backdrop and panel borders
  arena_loading.tscn      Match loading screen and player status list
  round_hud.tscn          Countdown and remaining time
  round_results.tscn      Live scoreboard, final standings, and lobby return
  round_standing.tscn     Reusable standings row
```

The source badge counts GDScript lines excluding blank lines and comment-only lines. The downloads badge counts GitHub release assets.

## License and contributions

Bug reports and pull requests are welcome. Read the [contribution guide](CONTRIBUTING.md) before opening a PR. The [license](LICENSE) allows private changes and contributions. Re-uploads, mirrors, and unofficial releases require written permission from RealEstonia.

[stars-badge]: https://img.shields.io/github/stars/ESTONlA/Tino-s-PVP?style=flat-square&label=stars
[contributors-badge]: https://img.shields.io/github/contributors/ESTONlA/Tino-s-PVP?style=flat-square&label=contributors
[downloads-badge]: https://img.shields.io/github/downloads/ESTONlA/Tino-s-PVP/total.svg?style=flat-square&label=release%20downloads
[lines-badge]: https://img.shields.io/badge/GDScript%20LOC-1721-5865f2?style=flat-square
[license-badge]: https://img.shields.io/badge/license-custom-555?style=flat-square
[stars]: https://github.com/ESTONlA/Tino-s-PVP/stargazers
[contributors]: https://github.com/ESTONlA/Tino-s-PVP/graphs/contributors
[releases]: https://github.com/ESTONlA/Tino-s-PVP/releases
