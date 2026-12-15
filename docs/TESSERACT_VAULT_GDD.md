# The Tesseract Vault — Game Design Document
**v0.2 — design foundation for engineering, presentation direction added**

---

## 1. High Concept

The player is an infiltrator inside The Vault: a self-contained structure built as a literal 3×3×3 grid of rooms — 27 cells arranged like a Rubik's Cube. The building doesn't just *contain* a puzzle; it *is* one. Every wall, doorway, and guard patrol route is physically bound to a room-cell, and turning a layer of the Vault — exactly like twisting a face of a cube — carries all 9 of those rooms, and everything inside them, to new positions. Doors that lined up a moment ago no longer do. A guard blocking your only route can be rotated into a dead end. You solve the space in order to move through it.

## 2. Core Fantasy

Not a shooter, not a lock-picking sim — a *spatial* stealth puzzle. The tension lives entirely in the geometry: "if I turn this layer, do I trap myself, trap the guard, or open the path I actually need?" Every move is legible and reversible in principle (it's cube logic — anything can theoretically be undone with the inverse turn), which rewards planning over reflexes.

## 3. Presentation

Fixed 3D isometric camera — the genre lineage here is Fez, Monument Valley, Hitman GO — rendered in true 3D via R3F rather than 2D sprites, so layer rotations read as genuine physical motion instead of a cut. Slight orbit/zoom may be allowed for readability, but the default framing stays isometric so spatial relationships between layers stay legible mid-turn.

**Lighting and material language.** Reviewed a short clip of a mobile base-defense game's ad for visual-polish direction (no mechanical overlap with this project — not a gameplay reference). The techniques that transfer cleanly to a room-based puzzle, translated to this game's actual content:

- **Desaturated base, saturated accent only where it means something.** Stone/metal room surfaces stay muted; bright, fully-saturated color is spent exclusively on state, never on decoration. This gives the existing Unaware/Suspicious/Alerted guard states (sec 7) a free visual channel: a reserved accent color per state (e.g. cool gray-blue / amber / red), rendered as a glow or outline on the guard model, readable at a glance across the isometric view with no HUD element required.
- **Practical point lights per room, not flat ambient fill.** A single warm fixture per room (sconce, hanging lamp) as the dominant light source, with real falloff. Reads as more deliberate than uniform lighting, and has a gameplay side-effect worth keeping: light pools make room boundaries visually legible, reinforcing the room-cell structure the whole mechanic is built on.
- **Rim lighting on the player and guards.** Keeps both legible against room interiors and against the reduced-opacity cutaway geometry (sec 12, point 1) once a player is standing in an inner layer — a cheap, standard technique for keeping a silhouette readable through semi-transparent geometry in front of it.
- **A floating state indicator above each guard's head, redundant with its glow color.** Small, simple, camera-facing icon — not just the color from the point above. Pairing color with a second visual cue (shape or icon) rather than relying on color alone is both a readability win and an accessibility one (color-blind players still get the state).
- **A dashed-outline highlight on cells about to rotate.** Distinct from solid world geometry by line style, not just color — the same convention the reference clip uses for "this tile is interactive." Applied here: before committing to a twist, highlight the 9 cells that will move, so a rotation's consequences are visible before it's confirmed, not just after.
- *(Stretch, not MVP)* a faint edge-glow where a door is one position away from aligning with its neighbor — a "so close" cue for players mid-puzzle. Worth prototyping once the above are in, not before.

None of this changes the MVP/stretch split in sec 11 for mechanics — it's sequencing for the presentation layer specifically. The first four points are cheap (material/color/light-placement decisions, no new systems to build); the dashed-cell highlight needs the rotation-preview state the UI will already have to track; the edge-glow stretch item is explicitly lowest priority.

## 4. The Vault — Core Mechanic

**Structure.** The Vault is a 3×3×3 array of room-cells, indexed `[x][y][z]` with each axis in `{0, 1, 2}` — 27 cells total.

**Layers.** For each of the 3 axes (X, Y, Z), there are 3 turnable layers (index 0, 1, 2 along that axis), each containing 9 cells — 9 distinct slices, each rotatable 90° clockwise or counter-clockwise. This mirrors real cube notation (think `R`, `M`, `L` for the three layers on the X axis) and gives 9 × 2 = 18 possible single-turn moves at any time.

**What a turn does.** Rotating a layer:
- Remaps the position of all 9 room-cells in that layer — the array-transposition problem flagged in the original brief. This becomes `backend/app/core/matrix.py`.
- Carries the room's **contents with it**, including the player and any guards standing inside a room in that layer. If you're standing in a room that's part of the layer you turn, you turn with it. This is the mechanic's signature move: rotate the layer you're standing in to reposition *yourself* relative to a guard, rather than only rearranging the world around a fixed you.
- Reorients each room's **faces**. A door on a room's north wall is on its east wall after a 90° turn (the room rotates as a rigid body). Connectivity between neighboring rooms is therefore **recomputed after every turn**, never cached — a passage that existed a moment ago may vanish, and a new one may appear.

## 5. Room Anatomy

Each room-cell is a cube with 6 faces. Cells on the outer surface of the 3×3×3 have some faces touching the Vault's exterior — permanently solid, with exactly one exception: a single designated **Entrance/Exit** face on one boundary cell, which is the level's start and extraction point. It's fixed to the Vault's outer shell rather than to the rotating room-cell, so it never rotates out of reach.

Each face is one of:
- `Wall` — solid
- `Door` — passable only if the adjoining cell's matching face is also a `Door` under the current rotation state
- `Boundary` — outer shell, always solid (the default for outward-facing sides of edge/corner cells)

Room **types** (independent of door layout):
- `Empty` — pass-through space
- `PlayerStart` — one per level
- `Objective` — holds the goal item
- `GuardPost` — a guard's patrol anchor
- `Locked` — passable only after the player has picked up the matching key elsewhere in the Vault
- `Sensor` *(stretch goal)* — triggers an alert if entered without first being disabled

## 6. Player Actions & Turn Structure

The game is **turn-based**, not real-time. Each player action consumes one turn; guards then take theirs (advance one patrol step, re-evaluate detection). This is deliberate: it keeps the puzzle legible — no reflex pressure competing with spatial reasoning — and it means the backend can be the single authority on state with zero real-time latency to design around. Every move is a clean request/response, animated client-side after the fact.

Actions:
- **Move** — step into an adjacent, currently-connected room
- **Rotate** — turn a layer (axis + index + direction) 90°, valid whether or not the player is inside that layer
- **Wait** — pass a turn in place, e.g. to let a guard's patrol clear a path
- **Interact** — pick up a key/item, or use a key on a `Locked` room's door

## 7. Guards & Detection

Each guard has a fixed **patrol route**: an ordered list of connected rooms it cycles through, one step per turn. A rotation that breaks the connectivity a patrol route depends on strands the guard at its current cell — it stops advancing until a path along its route exists again. This is a natural second use for the same pathfinding module the backend already needs for the player.

**Detection (v1 model):** a guard's vision is graph-based, not raycast — it "sees" into its own room and into any room connected to it by a currently-aligned door in its facing direction. Detection escalates `Unaware → Suspicious → Alerted`; `Alerted` triggers the loss condition. This keeps detection exactly as complex as the connectivity graph the backend already tracks, instead of requiring a separate 3D vision-cone system for v1. Raycast sightlines are a reasonable stretch goal once the core loop is proven.

## 8. Win / Loss Conditions

- **Win** — reach the `Objective` room, pick up the item, then reach the Entrance/Exit cell.
- **Loss** — any guard reaches `Alerted`.
- Each level tracks the player's rotation + move count; comparing it against the backend pathfinder's own optimal solution (§10) gives a natural "par" score without inventing a second scoring system.

## 9. Level Structure & Progression

Each level is one fully-specified Vault: a starting arrangement of the 27 cells (door layouts, guard posts + patrol routes, objective, keys/locks, entrance cell). Difficulty scales through level design, not new mechanics — more guards, longer patrol routes, keys gated behind rooms that themselves take several rotations to reach, tighter par move-counts. Small, fixed rule-set; real room for a difficulty curve. This is also good for the portfolio narrative and for keeping the backend test suite finite.

## 10. Data Model Preview

Maps directly onto the backend structure already scaffolded:
- `VaultState` — the 27-cell array, player position, guard positions, key/lock state, turn counter
- `Room` — type, per-face contents (`Wall` / `Door` / `Boundary`), locked flag
- `Move` — one of `Rotate(axis, layer, direction)`, `Step(direction)`, `Wait`, `Interact`
- `matrix.py` owns the rotation transform (§4) and the connectivity recompute
- `pathfinding.py` owns both patrol-route repair (§7) and the optimal-solution solver (§8/§10) — one graph-search algorithm doing double duty as a guard-repair tool and a player-facing "par" calculator

Exact schemas get finalized when we build `models.py`.

## 11. MVP Scope vs. Stretch Goals

**MVP:** single-axis-at-a-time rotation, graph-based detection, 3–5 hand-authored levels, move/rotate/wait/interact actions, one guard type.

**Stretch:** raycast vision cones, multiple guard behaviors (roamer vs. stationary sentry), a level editor (pairs naturally with the Python backend as a standalone tool), procedurally generated Vaults, an in-game "ghost" replay of the backend's optimal solution after a win.

## 12. Open Design Decisions — Flag Anything You'd Change

The calls with the biggest downstream effect on the data model, worth an explicit look before `matrix.py` gets built:

1. **Turn-based, not real-time** — resolves the earlier architecture question cleanly; the backend can be fully authoritative with no latency concerns.
2. **Player and guards move with their room during a rotation**, rather than staying fixed in world space while only the structure moves around them.
3. **Connectivity requires door alignment on both sides of a shared face**, recomputed after every single turn — never cached, never lazily evaluated.
4. **Detection is graph/adjacency-based for v1**, not geometric raycasting — upgradeable later without touching the core loop.
5. **One boundary cell is a fixed Entrance/Exit**, anchored to the Vault's outer shell rather than to a rotating room-cell — otherwise a level could rotate its own exit out of reach with no way back in.
