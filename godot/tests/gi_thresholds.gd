class_name GiThresholds
extends RefCounted
## Limits for run_gi.gd, as differences in brightness on the 0 to 255 scale.
##
## The rule, fixed before the candidates were judged: at least three times
## what the Flat look gives (which is right by construction; where that is zero,
## three times 0.5), and at most a third of what a known-bad setup gives.

## Flat 0.000, so at least 1.5. Lamps left behind give 8.31, so at most 2.77.
const STALE := 2.0
## Flat 0.000, so at least 1.5. A 10% wobble gives 4.93, so at most 1.64.
const STILL := 1.5
## Times what Flat gives in the same orbit, from the prompt.
const ORBIT_RATIO := 2.0
## Flat 0.000, so at least 1.5. Long-reaching lamps on one layer give 10.39, so at most 3.46.
const LEAK := 2.0
