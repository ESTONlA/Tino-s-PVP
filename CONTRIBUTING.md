# Contributing to Tino's PVP

Tino's PVP is in pre-release. Bug reports, documentation fixes, UI improvements, and gameplay changes are welcome. Reports about Steam invites, player joins and leaves, and the transition between Arena and Campaign are especially useful at this stage.

[Report a bug or suggest a feature][issues] · [Set up a development copy](#set-up-a-development-copy) · [Test in HOOD](#test-in-hood) · [Open a pull request](#open-a-pull-request)

## Report a bug or suggest a feature

Look through the [open issues][issues] first. If someone already reported the same bug, add any new reproduction steps or logs to that issue.

A good bug report includes the HOOD version, the mod version, and the pre-release tag or commit if you know it. Describe what you expected, what happened, and the shortest steps that reproduce it starting from the title screen. For lobby issues, include how many players were there, whether you hosted or joined, and how the other players joined. List any other mods enabled when it happened.

For startup or script errors on Windows, attach the relevant section of `godot.log` from `%APPDATA%\Godot\app_userdata\HOOD\logs`. Include the first error and its stack trace when available. Crop screenshots and remove personal information from logs before posting them.

For a feature idea, describe what players would do differently and where it belongs. A short example helps, especially for changes to match rules, menus, or the Steam lobby.

## Set up a development copy

1. Fork the [official repository][repository] and create a branch from `main`. A name like `fix/guest-ready-state` makes the purpose easy to see.
2. Clone your fork into the HOOD install at `mods/tinos_pvp`. If you already have a release installed, move that copy out of `mods` before cloning. The loader should find exactly one copy, with its manifest at `HOOD/mods/tinos_pvp/mod.json`.
3. Use the HOOD build listed under `game_version` in [mod.json](mod.json). Launch through Steam, enable **Tino's PVP** in **Mods**, approve the code-mod prompt, and restart when prompted. Steam is required to exercise lobby creation and invitations.
4. Restart HOOD after changing scripts or scenes so the loader picks up your branch's files. Follow the [installation notes](README.md#installation) for the in-game controls.

### Where to make changes

| Area | Files |
| --- | --- |
| Lobby layout and controls | [Lobby scene](ui/lobby_view.tscn) and [player row scene](ui/lobby_player_row.tscn) |
| UI behavior and styling | [Lobby controller](ui/lobby_view.gd) and [panel shader](ui/lobby_chrome.gdshader) |
| Steam invites, roster, and ready state | [Steam lobby](lobby/steam_lobby.gd) |
| Match settings and validation | [Match rules](lobby/match_rules.gd) |
| Arena population and session cleanup | [Arena session](arena/arena_session.gd) |
| Entry point, menu routing, and game hooks | [Mod entry](main.gd) and [manifest](mod.json) |

Keep layout changes in the `.tscn` files and state or signal handling in GDScript. When adding a match setting, check its default, limits, and guest behavior together. Keep changes to HOOD hooks scoped to the mode that needs them.

## Test in HOOD

Pick the checks that fit the change and write down what you observed. A solo run is enough for many UI changes. Host and guest behavior needs testing on both sides to verify it.

| If you changed | Try this in game |
| --- | --- |
| Lobby UI or navigation | Open **Play**, change a setting, go **Back**, and reopen the lobby. Check **Campaign** opens the standard Play screen. For layout changes, try a smaller window and attach a screenshot. |
| Steam lobby or rules | Use two players with the same mod build. Create a lobby, accept an invite, change a rule from the host, and check that the guest sees it. Check ready status and the roster after someone leaves. |
| Arena or save handling | Open **Explore Solo**, check there are no NPCs or AI traffic, and try entering a parked vehicle. Leave Arena and check that Campaign loads with its normal population and save behavior. |
| Loader hooks or startup | Restart with the mod enabled, check the log for patch or script errors, and try the menu or session path your change affects. |

## Open a pull request

Open your PR against `main` in the [official repository][repository]. Keep it focused on one change or a closely related set of changes. Link the issue if there is one. Include screenshots for visual changes and the player count for Steam tests. If you could only test solo, say so.

You can use this format for the PR description.

```markdown
## What changed
Describe the behavior players or contributors will see.

## How I tested it
Write down the HOOD build, the mode, and what happened. Include the number of
players if you tested Steam multiplayer.

## Related issue or screenshots
Link the issue or attach images when relevant.
```

Keep game files, personal save data, and packaged mod builds out of the PR. Include original work or material you have permission to contribute.

## License and forks

Use a GitHub fork to submit changes for review and keep the license notice with the code. Share the official project or download link with players. Re-uploads, mirrors, and releases from forks require written permission from RealEstonia under the [license](LICENSE).

You retain copyright in your contribution. The [license](LICENSE) explains the permission you grant RealEstonia when you submit it for inclusion in Tino's PVP.

[repository]: https://github.com/ESTONlA/Tino-s-PVP
[issues]: https://github.com/ESTONlA/Tino-s-PVP/issues
