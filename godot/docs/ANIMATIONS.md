# Characters and animations

## What is in the packs

All three are by Quaternius, CC0, and use the same 65 bone names, so the clips play on the characters without retargeting.

**Universal Base Characters [Standard]:** `Male` (12,913 triangles) and `Female` (14,418), with one hairstyle each. The pack has one set of proportions, a normal adult build, and doesn't name it. Both wear only underwear.

**Universal Animation Library [Standard]**, `UAL1_Standard.glb`, 43 clips (the page says 45): A_TPose, Crouch_Fwd_Loop, Crouch_Idle_Loop, Dance_Loop, Death01, Driving_Loop, Fixing_Kneeling, Hit_Chest, Hit_Head, Idle_Loop, Idle_Talking_Loop, Idle_Torch_Loop, Interact, Jog_Fwd_Loop, Jump_Land, Jump_Loop, Jump_Start, PickUp_Table, Pistol_Aim_Down, Pistol_Aim_Neutral, Pistol_Aim_Up, Pistol_Idle_Loop, Pistol_Reload, Pistol_Shoot, Punch_Cross, Punch_Jab, Push_Loop, Roll, Sitting_Enter, Sitting_Exit, Sitting_Idle_Loop, Sitting_Talking_Loop, Spell_Simple_Enter, Spell_Simple_Exit, Spell_Simple_Idle_Loop, Spell_Simple_Shoot, Sprint_Loop, Swim_Fwd_Loop, Swim_Idle_Loop, Sword_Attack, Sword_Idle, Walk_Formal_Loop, Walk_Loop.

**Universal Animation Library 2 [Standard]**, `UAL2_Standard.glb`, 43 clips: A_TPose, Chest_Open, ClimbUp_1m, Consume, Farm_Harvest, Farm_PlantSeed, Farm_Watering, Hit_Knockback, Idle_FoldArms_Loop, Idle_Lantern_Loop, Idle_No_Loop, Idle_Rail_Call, Idle_Rail_Loop, Idle_Shield_Break, Idle_Shield_Loop, Idle_TalkingPhone_Loop, LayToIdle, Melee_Hook, Melee_Hook_Rec, NinjaJump_Idle_Loop, NinjaJump_Land, NinjaJump_Start, OverhandThrow, Shield_Dash, Shield_OneShot, Slide_Exit, Slide_Loop, Slide_Start, Sword_Block, Sword_Dash, Sword_Heavy_Combo, Sword_Regular_A, Sword_Regular_A_Rec, Sword_Regular_B, Sword_Regular_B_Rec, Sword_Regular_C, Sword_Regular_Combo, TreeChopping_Loop, Walk_Carry_Loop, Yes, Zombie_Idle_Loop, Zombie_Scratch, Zombie_Walk_Fwd_Loop.

We use the versions without root motion. Godot drops `_Loop` from a clip's name on import and sets it to loop.

## What we use

| Needed | Clip | Pack | How well it fits |
| --- | --- | --- | --- |
| Idle | `Idle_Loop` | 1 | good |
| Walk | `Jog_Fwd_Loop` | 1 | a jog instead of a walk, see below |
| Climb up or down | `Jump_Loop` | 1 | approximation: an airborne pose, nobody uses a ladder |
| Turn | none | | **missing.** The person's root turns while the current clip plays on |
| Pick up | `PickUp_Table` | 1 | good, sped up 1.7 times to fit the 0.5 s beat |
| Look around (suspicious) | `Idle_Torch_Loop` | 1 | approximation: holds up an invisible torch |
| Alert | `Spell_Simple_Idle_Loop` | 1 | approximation: an outstretched open hand reads as "halt" |
| Grab and hold | `Push_Loop`, one frozen moment | 1 | approximation: both arms on the player |
| Hands up (player caught) | `Zombie_Idle_Loop` | 2 | **missing.** A slumped, beaten pose instead. No clip raises both hands |
| Win | `Yes` | 2 | approximation: a thumbs-up. `Dance_Loop` was the other choice, and too cheerful |

`CharacterMotion` holds this mapping. After changing it, run `scripts/dev/build_clip_library.gd` to rebuild `assets/animations/vault_clips/vault_clips.res`.

## Feet and distance

A step covers 5.36 m in 0.9 s, about 6 m/s. That is a jog: the jog clip covers 5.9 m/s on its own, so it now plays at close to its natural speed. The walk clip covers 0.98 m/s, so walking would need about 3 s per step at a brisk pace.

While someone travels, the clip is moved on by the **distance covered**, not by time. So the feet keep up through the slow start, the fast middle and the slow end. `run_anim.gd` checks it by crossing rooms with the real easing and measuring how far a planted foot slides.

## Clothes

`Garments` cuts a jacket, trousers and boots from the model's own skin. Each is a separate shell, smoothed so that no muscles show, with open hems. They move with the same skeleton, so every clip fits. On top come rigid pieces on single bones: a cap, vest, radio, belt and holster for guards, a backpack and belt for the player. All of it is made here, so there is nothing to license. Skin, faces and hair keep the pack's own textures.
