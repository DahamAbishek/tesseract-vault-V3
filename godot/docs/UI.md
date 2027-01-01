# Interface

**Style.** Quiet and industrial: near-black panels, thin light lines, no colour except where the vault uses it too. Amber always means that a guard is on to you. Barlow Condensed in capitals for headings, Barlow for text, IBM Plex Mono for numbers and keys. All of it is one theme, `resources/vault_theme.tres`, made by `tools/make_theme.gd`.

## Screens

| Screen | Escape | Notes |
| --- | --- | --- |
| Main menu | nothing | Level 4 turns slowly behind it. Continue is off without a saved run |
| Choose a level | menu | Best turns, completed, how far a saved run is. Asks before a run is thrown away, and says why one can't be loaded |
| Settings | back | Takes effect at once. A new window size or mode goes back after 10 s unless kept |
| Controls | back | Written from `GameKeys`, the same table the game reads its keys from |
| Credits | menu | Made from `ASSETS.md` |
| Pause | go on | Restarting asks first once a turn was taken |
| Result | menu | Opens after the last beat. Shows turns, the best, and "New best" |

Each screen is a `Screen` and only says which button was pressed. `App` decides what that means, and `AppFlow` whether it is allowed.

## In the game

Two solid rails, 226 units wide, stand beside the picture: level, turn, goal, cover and events on the left; the picked layer, keys and compass on the right. They never cover the vault in the default view. Zoomed in close, the picture is cut by the rails.

With a larger interface the rails need more of the window, so the camera's lens widens to keep the vault in view, and the key list goes.

## Rules that `run_ui.gd` enforces

At 1280x720, 1366x768, 1920x1080, 2560x1080, 2560x1440 and 3840x2160, and with the interface at 130%:

- nothing overlaps, and everything stays 2% away from the window's edge
- text is at least 14 pixels high, 16 at 1920x1080, with enough contrast
- every control can be reached with the keyboard, and the focus can be seen
- no rail covers a person, an icon, the gold, the key or the exit in the default view
- every allowed way between screens works, and every other one is refused

## Adding a screen

Extend `Screen`, build it in `_init` with `_add_dialog` and `_add_button`, give it a state and its ways in `AppFlow`, and list it in `App._add_screens`. Then add it to `run_ui.gd` and `capture_ui.gd`. New buttons click by themselves; for another sound, add them to `App.BUTTON_SOUNDS`.
