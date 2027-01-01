class_name UiColors
extends RefCounted
## Every colour of the interface. Greys only: saturated colour belongs to the
## vault (see Palette), and appears in the UI only for the same meanings.

const INK := Color("#0b0d10")
## Panels let a little of the vault through. The rails beside the picture do
## not: they are its edge, and nothing may shine through them.
const PANEL := Color(INK, 0.88)
const LINE := Color("#c8ced6", 0.3)
const TEXT := Color("#e6e9ee")
const DIM := Color("#abb2bc")
const FOCUS := Color("#eef1f5")
const HOVER := Color("#eef1f5", 0.1)
const BUTTON := Color("#eef1f5", 0.04)
const DISABLED := Color("#7d8590")
## Behind a menu that lies over the vault.
const SHADE := Color(0.02, 0.025, 0.03, 0.6)
