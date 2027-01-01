# Architecture

```mermaid
flowchart TD
    subgraph app [App shell: scripts/app, scripts/ui]
        App --> AppFlow
        App --> Screens
        App --> AppSettings
        App --> SaveStore
        App --> ScoreStore
    end
    subgraph show [Presentation: scripts]
        Main --> VaultView
        Main --> OrbitRig
        Main --> Hud
        Main --> QualityManager
        SoundBoard
    end
    App --> Main
    App --> SoundBoard
    Main --> GameSession
    SaveStore --> GameSession
    GameSession --> VaultGame
    subgraph rules [Rules: rules, frozen]
        VaultGame --> VaultTurn
        VaultTurn --> VaultMatrix
        Levels[(data/levels.json)] --> VaultGame
    end
    VaultView -. told, moment .-> SoundBoard
    GameSession -. game_started, turn_played .-> Main
    Python[Python reference engine] -. exports levels and goldens .-> Levels
```

Solid arrows are calls, dotted ones are signals or exports. Arrows only point down: the rules know nothing about the session, the session nothing about the picture, and the game nothing about the menus.

## The seams

| Seam | What crosses it |
| --- | --- |
| `VaultGame.play_move(state, move)` | A state and a move go in. A new state, sentences about what happened, and everything a view needs (legal steps, open doorways, what each guard sees) come out. Nothing is changed in place |
| `GameSession` | The only way to play. It keeps the current view and the list of accepted moves |
| `VaultView.play_turn(move, view)` | Plays from the state on screen to the next one. Its last pose must equal the next state's pose, which tests check |
| `Main` | The game without menus. `main.tscn` runs on its own, which is how most tests use it |
| `AppFlow` | One table of every way from one screen to another. It has no nodes |

## One move

```mermaid
sequenceDiagram
    participant P as Player
    participant M as Main
    participant S as GameSession
    participant R as Rules
    participant A as App
    participant V as VaultView
    P->>M: key
    M->>S: play(move)
    S->>R: play_move(state, move)
    R-->>S: new view, or a refusal
    S-->>V: turn_played, through Main
    S-->>A: turn_played
    A->>A: save on another thread
    V->>V: beats: action, guards, arrest
    V-->>M: done
    M-->>A: turn_finished
```

The outcome is known before the first frame of the animation. The run is saved at once, so closing the game in the middle of a beat loses nothing.

## One save

Writing: moves → JSON → `level-01.json.tmp` → read back and check → the old file becomes `.bak` → the new one takes its place.

Loading: file, or `.bak` if the file is bad → at most 2 MB of plain text → every field and every move checked → the level's fingerprint compared → all moves played through the rules → the view runs the same turns without animation while the screen is black.

Loading never uses `load()` or Godot's own object format, because those can run code from a file.

| File in `%APPDATA%\TesseractVault` | Holds |
| --- | --- |
| `settings.cfg` | Settings. Each value is checked. A bad one becomes its default |
| `saves/level-0N.json`, `.bak` | The run in progress of each level |
| `scores.json`, `.bak` | The fewest turns for each level, with the moves that prove it |
| `logs/` | Godot's logs |

`--data-dir=<folder>` moves the first three somewhere else. Every test uses it.
