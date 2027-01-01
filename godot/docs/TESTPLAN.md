# Manual test plan

For the packed game, unless a case says otherwise. "Covered by" names the runners that already check part of it. "-" means nobody has checked it yet, so start with those.

| Id | Area | Steps | Expected | Covered by | Result |
| --- | --- | --- | --- | --- | --- |
| T01 | Install | Unpack the zip, start TesseractVault.exe | Menu appears, in a window that fits the screen | release | |
| T02 | Install | Right-click the program, Properties, Details | Name "The Tesseract Vault", version 0.1.0.0, the vault icon | release | |
| T03 | Install | Download the zip with a browser, then start it | SmartScreen warns once. "More info", "Run anyway" works | - | |
| T04 | Install | Start it from a folder with spaces and accents in its name | Starts as usual | - | |
| T05 | Install | Scan the folder with your antivirus | Nothing found. Note it here if something is | - | |
| T06 | Window | Settings, Window: Borderless | Fills the screen. The question counts down from 10 | settings | |
| T07 | Window | Change it again and do nothing for 10 s | Goes back by itself | settings, ui | |
| T08 | Window | Window: Fullscreen, keep it, restart the game | Starts in fullscreen | settings | |
| T09 | Window | Try every size in the list | Window has that size, is centred, nothing is cut off | settings, ui | |
| T10 | Window | Drag the window's edge to all shapes | Nothing overlaps. It stops at 1280x720 | ui | |
| T11 | Window | F11 in the menu and in a level | Fullscreen on and off | - | |
| T12 | Window | Move the window to a second screen, if you have one | Keeps working at the same sharpness | - | |
| T13 | Scaling | Windows display scaling at 125%, start the game | Text is sharp, and the window fits | - | |
| T14 | Scaling | The same at 150% | The same. The window may be smaller than 1280x720 | - | |
| T15 | Scaling | Interface size 130% in a level | Larger text, smaller vault, no key list, nothing covered | ui | |
| T16 | Windows | Alt-tab away during a turn and back | The turn goes on. No key is stuck | - | |
| T17 | Windows | Minimise for a minute, restore | Picture and sound are back | - | |
| T18 | Windows | Let the laptop sleep in a level, wake it | The game still runs | - | |
| T19 | Play | Win level 1 | "You escaped" after the last move, turns and best shown | play, ui | |
| T20 | Play | Get caught | The guard walks over and takes hold, then the result | play, ui | |
| T21 | Play | Win all four levels | Each can be won. Completed on every card | - | |
| T22 | Play | Look around with the mouse, then step with W A S D | You go where the compass says | orbit | |
| T23 | Play | Press keys as fast as you can during a turn | Ignored until the turn is over, no jump | smoke | |
| T24 | Play | Walk into a wall, press E without a layer | A short "no" and a line under Events | audio | |
| T25 | Pause | Esc in the middle of a turn | Pauses. The turn ends correctly | ui | |
| T26 | Pause | T after a few turns | Asks before it restarts | ui | |
| T27 | Save | Play 5 turns, quit to the menu, Continue | Everything as you left it | ui, save | |
| T28 | Save | Play 5 turns, close the window, start again, Continue | Everything as you left it | save | |
| T29 | Save | Close the window in the middle of a turn, Continue | The turn has happened | save | |
| T30 | Save | End the process in Task Manager during play, Continue | At most the last turn is missing | save | |
| T31 | Save | Choose a level with a run in progress | "Resume or restart?" Both do what they say | ui | |
| T32 | Save | Write rubbish into saves\level-01.json and delete level-01.json.bak | The card says "Save damaged". Choosing it gives the reason and offers to discard | save | |
| T33 | Save | Rubbish in level-01.json only | The run from one turn earlier loads | save | |
| T34 | Scores | Win with fewer turns than before, then with more | "New best" the first time only. The best stays | save | |
| T35 | Scores | Lower "turn_count" in scores.json by hand | That best is gone, the others stay | save | |
| T36 | Settings | Change every setting, restart the game | All as you set them | settings | |
| T37 | Settings | Reset to defaults | High, windowed, sounds at 80, 80, 70, 70 | settings | |
| T38 | Settings | Reduce motion on | Lamps and dust are still. Turns still move | settings | |
| T39 | Settings | Pace at Fast and at Relaxed, a few turns each | Comfortable, nothing jumps | settings | |
| T40 | Quality | Low, Medium, High in a level | The change is at once. Everything stays easy to tell apart | quality, readability | |
| T41 | Sound | scenes/dev/sound_test.tscn from the editor, every button | Each fits its name. Suspicious, alerted and arrest are easy to tell apart | - | |
| T42 | Sound | Play a level with your eyes half on the screen | Nothing is annoying, too loud or late. The room tone has no seam | - | |
| T43 | Sound | Each volume at 0, then Mute | Only that group falls silent. Mute silences all | audio | |
| T44 | Sound | Unplug headphones while playing | Sound moves to the speakers | - | |
| T45 | Power | Play on battery below 20% | Playable. About 60 fps is normal on this laptop | - | |
