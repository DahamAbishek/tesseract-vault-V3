# Assets and third-party code

Everything here that was not written for this project. `tests/run_assets.gd` checks this table.

| Path | Name | Author | Source URL | Licence | Retrieved | Modified | Used for | Evidence |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `assets/textures/Concrete034/` | Concrete 034 (1K JPG) | ambientCG | https://ambientcg.com/view?id=Concrete034 | CC0 1.0 | 2027-01-01 | no (tinted in the shader) | walls | "All ambientCG assets are provided under the Creative Commons CC0 1.0 Universal License" (docs.ambientcg.com/license) |
| `assets/textures/DiamondPlate008C/` | Diamond Plate 008 C (1K JPG) | ambientCG | https://ambientcg.com/view?id=DiamondPlate008C | CC0 1.0 | 2027-01-01 | no (tinted in the shader) | floors, walkways | "All ambientCG assets are provided under the Creative Commons CC0 1.0 Universal License" (docs.ambientcg.com/license) |
| `assets/textures/PaintedMetal004/` | Painted Metal 004 (1K JPG) | ambientCG | https://ambientcg.com/view?id=PaintedMetal004 | CC0 1.0 | 2027-01-01 | no (tinted in the shader) | door frames and leaves | "All ambientCG assets are provided under the Creative Commons CC0 1.0 Universal License" (docs.ambientcg.com/license) |
| `assets/textures/Metal009/` | Metal 009 (1K JPG) | ambientCG | https://ambientcg.com/view?id=Metal009 | CC0 1.0 | 2027-01-01 | no (tinted in the shader) | edges, rails, grating | "All ambientCG assets are provided under the Creative Commons CC0 1.0 Universal License" (docs.ambientcg.com/license) |
| `assets/textures/Rubber004/` | Rubber 004 (1K JPG) | ambientCG | https://ambientcg.com/view?id=Rubber004 | CC0 1.0 | 2027-01-01 | no (tinted in the shader) | door gaskets | "All ambientCG assets are provided under the Creative Commons CC0 1.0 Universal License" (docs.ambientcg.com/license) |
| `assets/hdri/empty_warehouse_01/` | Empty Warehouse 01 (1K HDR) | Sergej Majboroda | https://polyhaven.com/a/empty_warehouse_01 | CC0 1.0 | 2027-01-01 | no | reflections only | Page shows "CC0"; "Our assets are all licensed as CC0" (polyhaven.com/license) |
| `assets/characters/universal_base_characters/` | Universal Base Characters [Standard] | Quaternius | https://quaternius.com/packs/universalbasecharacters.html | CC0 1.0 | 2027-01-01 | no (clothes are added at run time) | the player and the guards | LICENSE.txt in the folder: "CC0 1.0 Universal"; the page says "License: CC0" |
| `assets/animations/universal_animation_library/` | Universal Animation Library [Standard] | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html | CC0 1.0 | 2027-01-01 | no | most clips | LICENSE.txt in the folder: "CC0 1.0 Universal"; the page says "License: CC0" |
| `assets/animations/universal_animation_library_2/` | Universal Animation Library 2 [Standard] | Quaternius | https://quaternius.com/packs/universalanimationlibrary2.html | CC0 1.0 | 2027-01-01 | no | two clips | LICENSE.txt in the folder: "CC0 1.0 Universal"; the page says "License: CC0" |
| `assets/animations/vault_clips/` | The nine clips in use | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html | CC0 1.0 | 2027-01-01 | yes: copied out of the two libraries by `scripts/dev/build_clip_library.gd` | all character animation | same as the two libraries |
| `assets/look/vault_grade/` | The colour grade, a 32-step colour table | original work, made for this game by `tools/make_grade.gd` | https://github.com/DahamAbishek/tesseract-vault-V3 | CC0 1.0 | 2027-01-01 | no | the look of every tier except Flat | computed from a formula in the script; no picture or table from anywhere else went into it |
| `addons/godot_ai/` | Godot AI editor plugin 4.6.8 | see its README.md | https://github.com/hi-godot/godot-ai | MIT | 2027-01-01 | no | editor only | `addons/godot_ai/LICENSE` |
| `icon.svg` | Godot project icon | Andrea Calabró | https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt | CC-BY 4.0 | 2027-01-01 | no | window icon | COPYRIGHT.txt: "Godot Engine logo", "License: CC-BY-4.0" |

Room kit, props, icons and outlines are built in code. No audio or fonts are imported.
