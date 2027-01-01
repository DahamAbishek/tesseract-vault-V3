# Audio

**Nobody has listened to any of this.** It was written by an AI that cannot hear. The tests only prove that the right file plays at the right moment, at a sane level. To listen: open `scenes/dev/sound_test.tscn` in the editor and press F6. Every cue has a play button, its bus and its gain.

## Where the sounds come from

All of them are made by `tools/make_sounds.gd`, from sines and noise. No recording is used, so source and licence are the same for every one: original work, CC0 1.0. 16-bit, 44.1 kHz, mono, 2 MB in total. There is no music. The `Music` bus and its volume exist for later, and Settings shows no slider for it because it would do nothing.

## The cues

The peak is after the cue's gain, before the volume settings.

| Cue | Files | Bus | Gain | Seconds | Peak | Heard when |
| --- | --- | --- | --- | --- | --- | --- |
| `step_player` | 4 | SFX | -6 dB | 0.16 | -12.0 dBFS | player moved |
| `step_guard` | 4 | SFX | -10 dB | 0.16 | -16.0 dBFS | guards moved |
| `turn_start` | 1 | SFX | -4 dB | 0.60 | -10.0 dBFS | layer turned |
| `turn_settle` | 1 | SFX | -3 dB | 0.50 | -10.2 dBFS | layer settled |
| `doors_shut` | 1 | SFX | -9 dB | 0.19 | -15.0 dBFS | doors shutting |
| `doors_open` | 1 | SFX | -11 dB | 0.25 | -17.3 dBFS | doors opening |
| `pick_key` | 1 | SFX | -5 dB | 0.42 | -11.0 dBFS | took key |
| `pick_gold` | 1 | SFX | -4 dB | 0.82 | -10.0 dBFS | took gold |
| `suspicious` | 1 | SFX | -2 dB | 0.42 | -8.0 dBFS | guard suspicious |
| `alerted` | 1 | SFX | 0 dB | 0.60 | -6.0 dBFS | walked into guard, guard alerted |
| `calm` | 1 | SFX | -7 dB | 0.50 | -13.0 dBFS | guard unaware |
| `arrest` | 1 | SFX | 0 dB | 0.84 | -6.0 dBFS | arrested |
| `refused` | 1 | SFX | -10 dB | 0.17 | -16.0 dBFS | move refused |
| `win` | 1 | SFX | -2 dB | 1.39 | -8.0 dBFS | won |
| `new_best` | 1 | UI | -5 dB | 0.92 | -11.0 dBFS | new best |
| `ui_hover` | 1 | UI | -18 dB | 0.03 | -25.9 dBFS | hovered |
| `ui_click` | 1 | UI | -10 dB | 0.06 | -16.9 dBFS | clicked |
| `ui_back` | 1 | UI | -10 dB | 0.08 | -16.8 dBFS | went back |
| `ui_confirm` | 1 | UI | -9 dB | 0.16 | -15.0 dBFS | confirmed |
| `pause_in` | 1 | UI | -10 dB | 0.19 | -16.0 dBFS | paused |
| `pause_out` | 1 | UI | -10 dB | 0.19 | -16.0 dBFS | resumed |
| `room_tone` | 1 | Ambience | -14 dB | 12.00 | -20.0 dBFS | always |

To change one, edit its row in `scripts/audio/audio_cues.gd` (bus, gain, pitch spread) or its recipe in `tools/make_sounds.gd`. To replace it, put a WAV of the same name in `assets/audio/vault_sounds/` and add a row for it to `ASSETS.md`.

## What is silent on purpose

Waiting, losing (the alarm and the arrest have just been heard), starting a level, and opening the result without a new best. A turn that is skipped or loaded is silent too.

## How it hangs together

`VaultView` says when something happens: `told` passes on the rules' sentences at the moment the picture shows them, and `moment` covers what the rules have no sentence for, such as doors shutting. `SoundBoard` looks each one up in `AudioCues.EVENTS` and plays the cue with one of 12 fixed players. The sentences come from the frozen rules, so `AudioCues.SENTENCES` recognises them by how they begin and end, and `run_audio.gd` reads the rules' source to make sure none is missing.

Two guards who notice at the same moment make one sound.

## Buses

`Music`, `SFX`, `UI` and `Ambience` all go to `Master`, which has a limiter. Defaults: Master 80%, Music 60%, SFX 80%, UI 70%, Ambience 70%. `default_bus_layout.tres` is made by `tools/make_bus_layout.gd`.
