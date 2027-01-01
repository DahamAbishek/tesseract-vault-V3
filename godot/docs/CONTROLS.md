# Controls

| Input | What it does | Uses a turn |
| --- | --- | --- |
| `W` `D` `S` `A` | Step up-right, down-right, down-left, up-left on screen | yes |
| `R` / `F` | Climb / go down | yes |
| `1`–`9`, number pad | Pick a layer: 1–3 x, 4–6 y (bottom to top), 7–9 z | no |
| `E` / `Q` | Turn the picked layer clockwise / counter-clockwise, as it looks | yes |
| `Space` | Wait | yes |
| `G` | Grab the key or the gold | yes |
| `Esc` | Pick no layer | no |
| `V` | My floor only. Turning it on also glides to the nearest corner view | no |
| `M` | Mark the floor of every watched room (a debug overlay) | no |
| `T`, `N` / `B` | Restart, next / previous level | no |
| Left-drag, wheel | Look around, zoom | no |
| `Left` / `Right` | Glide to the next corner view | no |
| `C` | Glide back to the default view | no |
| `F1`–`F10` | Debug: switch one effect off or on (see below) | no |
| `F11` | Debug: next quality tier | no |

The effects, in order: `F1` lamps, `F2` exit and player light, `F3` people and icon backing, `F4` wall profile, `F5` glow, `F6` grade, `F7` grain and vignette, `F8` haze, `F9` dust, `F10` antialiasing. Off means back to the Phase 2 value. Changing the tier switches everything on again.

Keys are physical positions, so they sit in the same place on any keyboard. Game keys are ignored while a turn plays. The camera always works.

## What the step keys mean after looking around

The compass in the HUD shows it: each arm is labelled with its key and the vault axis it stands for.

`OrbitRig.control_frame()` takes how far the camera has turned **from the default view** and rounds it to the nearest of the 24 ways to turn a cube. The default table is turned by that:

| Key | Default view | Quarter turn right | Half turn | Quarter turn left |
| --- | --- | --- | --- | --- |
| `W` | -z | -x | +z | +x |
| `D` | +x | -z | -x | +z |
| `S` | +z | +x | -z | -x |
| `A` | -x | +z | +x | -z |
| `R` / `F` | +y / -y | +y / -y | +y / -y | +y / -y |

("Right" means the camera moves to its right, yaw +90°.) At the default height this is exactly the web build's rule. Looking from well below the vault, the frame tips over and `R` / `F` stop meaning up and down. The compass shows that too.

`E` and `Q` are judged from the default camera position turned by the same frame. Picking a layer with `1`–`9` never depends on the view.
