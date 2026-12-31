# The Silence of Hameln

Choose **Play** in the main menu to watch the 90-second opening in Godot 4.8.
Press **Esc** at any time to enter the market. The scene runs on each new
game. Opening the town directly still starts gameplay immediately.

For an isolated review, open [opening.tscn](opening.tscn) and press F6.
The standalone scene holds the final painting and **Enter** replays it.
Only [new_game.tscn](new_game.tscn) includes the live market dissolve.

## Timing and artwork

The [storyboard](../../docs/opening-storyboard.html) has nine shots across
fourteen panels. [opening.gd](../../scripts/cutscenes/opening.gd) follows the
soundtrack clock. Its captions use the [recorded lines](../../docs/cutscene/voices/dialogue/cues.csv),
including the Piper’s revised response to the mayor.

The stage is 1152 × 648. The opening bell uses the approved painted folklore
layers, with a separate pivot for the clapper. The same bell hangs still
during the request for silence. The grain store uses three articulated
[rat instances](store_rat.tscn). [panels.gd](../../scripts/cutscenes/panels.gd)
positions the remaining illustrations in a 960 × 540 field. Their textures
use 1.6 pixels per drawing unit, except for the full-frame market painting.
Refresh that painting if the starting camera or market layout changes.

## Sound and handoff

[opening.ogg](../../assets/cutscenes/opening/opening.ogg) mixes Bell-ringer C
and Piper H2 with stereo environmental effects. The bell strikes at 0.55 s.
The kernel hits wood at 19.75, 21.37 and 21.95 s, then the coin lands at
22 s. The cart push uses two steps at 35.64 and 36.34 s. The same steps
return at 82.19 and 82.89 s. There is no flute in the mix.

The town settles behind the opening with controls, rats, HUD and music
held. The last line starts at 82.87 s and enables 3D rendering. The image
dissolves from 88 to 90 s. Play resumes at 90 s while the birds continue
for another three seconds. Skipping stops the mix immediately. A held
pipe button must be released before it can start the tune.

## Checks

Run from the project root after importing assets.

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script res://tests/opening.gd
godot --headless --fixed-fps 60 --script res://tests/gameplay.gd
godot --headless --fixed-fps 60 --script res://tests/pipe.gd
```