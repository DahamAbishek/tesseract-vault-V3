# Which lighting strategy, and why

**Decision: S1 without its screen-space parts.** Each room has its own lamp that turns with it, two light layers in a chessboard pattern, darker room edges drawn in the kit shader, and the HDRI for reflections. It has no GI technique, and nothing in it remembers an earlier frame.

Measured by `tests/run_gi.gd` on level 4 at 1920x1080, D3D12, RTX 5050 Laptop GPU, Balanced power plan. Differences are in brightness, 0 to 255.

| Candidate | Stale after a turn (worst of 18) | Flicker, standing still | Change per degree of orbit | Leak into the dark room | GPU still / turning | Video memory | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Limit** | **2.0** | **1.5** | **14.9** (2x Flat) | **2.0** | | | |
| S0 Flat (control) | 0.000 | 0.000 | 7.43 | 0.000 | 1.84 / 1.49 ms | 471 MB | right by construction |
| **S1 Lamps, layers, edge shade** | **0.000** | **0.000** | **6.49** | **0.000** | **2.63 / 2.31 ms** | **478 MB** | **chosen** |
| S1 + SSAO, SSIL, SSR | 0.000 | 0.000 | 6.49 | 0.000 | 4.04 / 3.73 ms | 609 MB | same picture, 1.4 ms dearer |
| S1 with area lights | 0.406 | 0.000 | 6.41 | **4.97** | 8.60 / 8.10 ms | 478 MB | leaks, three times the cost |
| S2a SDFGI, left alone | 0.211 | 0.000 | 5.29 | 0.000 | 5.69 / 5.59 ms | 1039 MB | adds almost nothing |
| S2b SDFGI, rebuilt after turns | 0.057 | 0.000 | 5.29 | 0.000 | 5.83 / 5.80 ms | 1039 MB | adds almost nothing |
| S3 VoxelGI, dynamic rooms | not finished | | | | **374 ms per frame** (Vulkan) | | unusable |
| S4 LightmapGI | rejected from the docs | | | | | | |
| S1 + a reflection probe per room | **7.584** | 0.949 | 6.41 | **15.95** | 3.11 / 2.47 ms | 999 MB | stale and leaking |
| *Known bad: lamps left behind* | **8.31** | 0.000 | 6.49 | 0.000 | | | caught |
| *Known bad: one layer, long reach* | 0.000 | 0.000 | 6.95 | **10.39** | | | caught |
| *Known bad: 10% wobble* | 0.000 | **4.93** | 6.67 | 0.000 | | | caught |

Pictures from the same three poses: `docs/screens/p3/gi/<candidate>.jpg`.

## What each one did

- **Screen-space effects** read the depth buffer. The kit and the people are drawn see-through, so they are not in it. Switching all three on changes no pixel.
- **SDFGI** changes the picture by 0.2 of 255, so it barely sees these rooms. It also replaces the ambient light, which is why its pictures are darker and browner. S2a was meant to be the "stale" control, but there is too little of its light to go stale. Lamps left behind in the world took that role, as the prompt allows.
- **VoxelGI** does see the kit in the dynamic mode (the picture changes by 4.9), but voxelises every piece in every frame. On D3D12 it overflows the descriptor heap ("not enough room in the RESOURCES descriptor heap", 67,000 errors in 55 seconds). On Vulkan it runs at under 3 frames a second. No tuning closes a gap of a hundred times.
- **LightmapGI** was not built. The docs say "baked lightmaps are completely static. Once baked, they can't be modified at all." Rooms here are made in code and change places every turn.
- **Reflection probes** did nothing at first, because their 1 m blend margin fades them out exactly where the walls are. With a thin margin (the one tuning pass) they work, and then fail: they keep what they saw in the middle of a turn, and they store the neighbour's light and hand it on.
- **Area lights** sit at the tube and reach over the wall. They also add cost to everything on screen, as the docs warn.

## Why lamps don't leak

Nothing here casts a shadow, so walls don't stop light. Two things do:

1. **Two layers.** Rooms with an even `x + y + z` are on one layer, odd ones on the other. Rooms next to each other always differ, and a quarter turn never changes a room's parity.
2. **Reach.** The nearest room on the same layer lies across an edge, 3.76 m from a lamp. Lamps reach 3.75 m.

People are on a third layer that every lamp lights. Someone crossing a doorway fades from one lamp to the next by distance, with no switch.

## The sky

The HDRI's reflections brighten the vault by 6.3 on average. That is the same light in every room at every moment, so it can't be stale, but it is light from outside. M2 turns it down and keeps it out of room edges.

## Low tier

The same strategy with plainer settings. There is no cheaper lighting worth switching to: lamps cost 0.8 ms.

## What would change this

- Kit walls that are opaque and write depth. Then SSAO and SSIL would reach them and deserve a second look.
- VoxelGI voxelising moving objects a hundred times faster, or fewer, larger pieces.

## How the limits were set

A limit had to be at least 3 times what Flat gives (or 1.5 if Flat gives zero), and at most a third of what a known-bad setup gives. The first version of the lab had no such gap, and was fixed first:

- **Flat looked stale (1.4).** Two vaults built from the same state did not look the same, because see-through surfaces at the same distance were drawn in any order. That was a real bug from Phase 2. Every surface now has its own fixed place in the order (`KitPiece`), and the difference is 0.000.
- **Flicker and leaks were averaged away.** Flicker now looks at the pixels that change most (1 in 250), and the leak rig uses brighter lamps, the same for everyone.

One thing was out of order: I saw S1's first numbers (all zero) before the limits were written down. The limits follow from the rule above and S1 sits at zero, so it made no difference.
