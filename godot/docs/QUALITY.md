# Quality tiers

`QualityManager` picks one of the looks in `scripts/look/look_presets.gd`. Start the game with `-- --quality=low`, press `F11` for the next tier, or call `main.quality.set_tier("low")`. **High is the default.**

| | Low | Medium | High | Cinematic | Flat (hidden) |
| --- | --- | --- | --- | --- | --- |
| Lamp in every room, wall profile, people and icon backing | yes | yes | yes | yes | no |
| Colour grade, haze, vignette | yes | yes | yes | yes | no |
| Key light casts shadows | no | yes | yes | yes | yes |
| Glow | no | yes | yes | yes | no |
| Grain (1.5%), dust | no | no | yes | yes | no |
| Antialiasing | MSAA 2x | MSAA 4x | MSAA 4x | MSAA 8x | MSAA 4x |
| Pixels drawn per side | 1x | 1x | 1x | 1.5x | 1x |

Every tier passes the same readability test, so Low hides nothing a player needs. Flat is Phase 2's look. Tests use it as the yardstick, and it should not be in a menu.

## Measured

1920x1080, vsync off, level 4, plugged in, Windows on its Balanced plan, RTX 5050 Laptop. The middle one of three rounds.

| Tier | Average, still | Worst second, turning | Worst frame | Video memory | GPU |
| --- | --- | --- | --- | --- | --- |
| Low | 2.71 ms (limit 3.5) | 357 fps (120) | 8.3 ms (20) | 465 MB (2 GB) | 2.45 ms |
| Medium | 3.84 ms (6) | 255 fps (90) | 10.4 ms (25) | 539 MB (2 GB) | 3.43 ms |
| High | 3.85 ms (10) | 256 fps (60) | 9.0 ms (30) | 546 MB (3 GB) | 3.43 ms |
| Cinematic | no budget | | | | |

Medium and High cost the same: grain and dust are almost free. What separates Low from them is glow (about 0.45 ms), shadows and antialiasing.

On battery this laptop holds the game at 60 fps whatever the tier, so the budget test fails there. Plug it in first.

## For Phase 4's menu

- One "Quality" choice from `QualityManager.tier_names()`, saved between runs.
- Separate switches for **grain** and **glow**. They are a matter of taste, and `LookPreset.without()` already supports switching one effect off.
- Vsync and a frame limit. Without one the game draws over 250 frames a second and warms the laptop for nothing.
- Leave Cinematic out, or call it "Photo". It is made for pictures.
