# Friendly Pied Piper

Lead all twenty rats out of Hameln and into the river that runs along the east
side of the valley. From the covered well, follow the blue River sign past the
striped stalls and through the pennants to the riverside trail. For a more
sheltered route, turn south past the bench into the courtyard behind the
bakery. Follow the washing line to the second River sign and wind through the
alley, or take the gap beside the bakery back to the square.

The other two river routes run past the dyers' cloth north of the tower
and past the riverside hoist east of the bakery. West of the market, the
lane by the old well loops back through the inn yard.

Twelve rats roam at first. As you make deliveries, eight more emerge from
nests. Look for gnawed apples and muddy tracks. Search Market Square (4),
the Residential Quarter (5), the Craftsmen's Quarter (4), the Old Quarter (4)
and Riverside (3). At 19, return to the square for the last rat.

Walk up to a rat and it will look up. Sprinting or landing beside it can
send it into hiding. Stand still and give it time to peek out before you
lead it away.

Blue paw signs mark hiding places under stalls, carts and fences. Play toward
the opening to coax a hidden rat out. Solid walls block the tune. The two
openings under the bakery connect the street to the courtyard. Play close to
one end to draw nearby rats through from the other side. The Piper has to go
around. Rats finish crossing even if you stop playing midway.

Play within eight metres to get a rat's attention. Watch for a raised nose,
then a tentative approach. A rat needs to come within five metres to start
following. It trusts the tune twice as quickly within two metres.

| Rat | Time to charm at 2–5 m | How to approach |
| --- | --- | --- |
| Common | 1.5 s | Play steadily while it approaches. |
| Timid | 3 s | Stop short and let it come to you. |
| Greedy | 2 s | Play within two metres to interrupt a meal. |
| Stubborn | 5 s | Stay close and let it hear the whole phrase. |
| Black | 6 s | Check both ends of nearby passages. |

Rats follow your footsteps. A long line needs more room to turn, so pause
after a corner and let the last few catch up. Lead them into the water until
the tail of the line reaches the river. Each rat scores once.

Watch the Piper's shoulders and listen for a wavering note. After twelve
seconds he takes a two-second breath, then resumes if you keep holding the
button. Release it early and rest for three seconds to recover fully. Rats
keep their trust for three seconds out of earshot. After about ten seconds
away, you'll need to win them over again.

After the thirteenth delivery, watch the back of your line. A sharp breath
and raised noses warn of a reply from across the Weser. Get the last rat
behind a wall before the reply. If one breaks away, wait for a gap, get
within two metres and play to win it back. A recovered rat has six seconds
to rejoin before the next distraction. At nineteen, the square falls quiet.
The last rat follows on the first note it hears.

## Run the game

Open [project.godot](project.godot) in Godot 4.8 stable (standard build,
Forward+) and press F5. Allow time for the first asset import.

- Move with WASD (5 m/s). Hold Shift to run (8 m/s).
- Look around with the mouse. Scroll up to zoom in and down to zoom out.
- Lower the pipe and hold the right mouse button to listen. Turn toward
  the scratching. The caption gives its direction relative to the camera.
- Hold the left mouse button to play the pipe. While playing you move at the
  rats' pace (4 m/s), even if you hold Shift. You can still jump.
- Press Space to jump.
- Press Esc to release the pointer and left-click to resume mouse look. That click does not play the pipe.
- You can wade through the river. Rats score on contact, then splash and sink.
  A distracted rat waits for you on the bank.
- Stay through the victory screen. Move the mouse at the puddle. When
  **Escape Hameln** appears, use WASD and mouse look at rat height.
  Esc shows Back to Start. Press Esc again to resume. This build ends
  with free movement in the town. The hunt and escape are still to come.
- Cliffs enclose the valley. If you ever fall through the world, you return to
  the starting position with your score intact.

## Verify changes

Use these previews to check the story without a full playthrough.
In the atmosphere preview, use Left and Right for the score, Tab for the
bank or square, Space for camera height and Esc to exit. The ending preview
starts at the last delivery and continues into playable rat controls.

```sh
godot --script res://tools/preview_atmosphere.gd
godot --script res://tools/preview_ending.gd
```

From the repository root, using the Godot 4.8 console executable on your PATH:

```sh
godot --headless --import
godot --headless --max-fps 60 --script res://tests/gameplay.gd
godot --headless --max-fps 60 --script res://tests/terrain.gd
godot --headless --fixed-fps 60 --script res://tests/pipe.gd
godot --headless --fixed-fps 60 --script res://tests/score.gd
godot --headless --fixed-fps 60 --script res://tests/neighbourhood.gd
godot --headless --fixed-fps 60 --script res://tests/shelters.gd
godot --headless --fixed-fps 60 --script res://tests/wary_rats.gd
godot --headless --fixed-fps 60 --script res://tests/enchantment.gd
godot --headless --fixed-fps 60 --script res://tests/breath.gd
godot --headless --fixed-fps 60 --script res://tests/personalities.gd
godot --headless --fixed-fps 60 --script res://tests/districts.gd
godot --headless --fixed-fps 60 --script res://tests/clues.gd
godot --headless --fixed-fps 60 --script res://tests/atmosphere.gd
godot --headless --fixed-fps 60 --script res://tests/rival.gd
godot --headless --fixed-fps 60 --script res://tests/ending.gd
godot --headless --fixed-fps 60 --script res://tests/transformation.gd
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd
```

The gameplay test runs the menu, volume controls, rat following, river scoring,
fall recovery, win screen and replay. The terrain test checks the ground, the
paths to the river and that players cannot leave the valley. It takes about a minute.
The pipe test covers the pipe, its tune and the idle rats. The neighbourhood test
checks cover from the far bank and leads groups along all four river routes.
The shelter test checks the hiding places, both directions of all seven passages
and the Piper's detour. The wary rat test covers walking, sprinting, landing,
cover, river avoidance and recovery. The enchantment test checks listening,
approach, walls and openings. The breath test covers fatigue, recovery and
how long rats remember the tune. The personality test compares the five
charm times and reactions. The district test checks loops and tower sightlines.
The clue test checks tracks, food placement and directional listening.
The atmosphere and rival tests check grouped deliveries, the delayed reply,
cover, lost followers and the final walk. The ending test checks the three
tolls, five shots, reflection and handoff. The playthrough leads all twenty
rats to the river with the real controls and walks out of the grain stall.

The 3D view uses FSR with a default **Render Scale** of 67% on the town scene.
On integrated graphics the game targets 1600×900 internally, between 50% and
the configured scale. It uses FXAA and two shadow cascades out to 55 metres.
The interface and Terrain3D's picking viewport keep their native resolution.

The project uses Jolt Physics for reliable movement along wall corners. Restart
Godot after switching from an older version of the project so it loads Jolt and
the Terrain3D extension.

The player uses the idle, walking, running and jumping clips from `RiverRoad.glb`.
`PipePose` raises the arms while playing. At runtime `scripts/cape.gd` adds a
SoftBody3D mantle pinned to the upper spine, with a free hem and a gold-trimmed
cloth shader. The original skinned mantle is hidden to avoid drawing two capes.

## Edit the town and valley

`assets/town/market.tscn` contains the buildings, well, stalls and props. Move
each top-level object to move its collider with it. The square and streets are
part of `HighStreet` in the level scene, using `assets/town/paving.gdshader`.

`tools/build_market.gd` assembles the building meshes from the selected parts
in `assets/town/modules.glb` and lays out the market. Run it only to rebuild
the town: **it overwrites the generated meshes and market.tscn**, including
manual placement edits. Rebake navigation after changing the layout.

```sh
godot --headless --script res://tools/build_market.gd
```

The valley is a [Terrain3D](https://github.com/TokisanGames/Terrain3D) node in
`scenes/Medieval_Town_1.tscn`. Select it to sculpt and paint in the editor. Its
data is in `assets/terrain/data`. After sculpting or moving obstacles, save the
scene and rebake the navigation mesh:

```sh
godot --headless --script res://tools/bake_navigation.gd
```

Use this script instead of the editor's bake button. It keeps rats off low props
and includes the terrain, which has no collision shapes in the editor.

`tools/generate_terrain.gd` rebuilds the whole valley from a fixed seed: terrain,
river, rocks, plants and boundary walls. **It overwrites hand edits** to the
generated files in `assets/terrain`. Rebake the navigation mesh afterwards.

```sh
godot --headless --script res://tools/generate_terrain.gd
```

Append `-- --terrain-only` to update just the terrain and its vegetation when
changing the paths. A successful navigation bake prints `Navigation polygons`.

## Credits

- [Medieval Village MegaKit Standard](https://store.godotengine.org/asset/quaternius/medieval-village-megakit/)
  by Quaternius, [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
  Selected parts combined into `modules.glb`, with resized textures and custom
  materials. The market also uses the original `MedievalAssets` props and huts.
- [Cobblestone Floor 08](https://polyhaven.com/a/cobblestone_floor_08) from
  Poly Haven, [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

The pipe model and its synthesized reed tone in `assets/piper` were generated
for this project. The tune in `scripts/pipe_tune.gd` is original.

The original gameplay score in `assets/music/hameln` uses isolated harp and
bowed string samples from [VS Chamber Orchestra Community Edition](https://github.com/sgossner/VSCO-2-CE)
by Sam Gossner and Simon Dalzell ([CC0](https://creativecommons.org/publicdomain/zero/1.0/)).
The three string loops each span 32 bars (45.12 seconds). The plucked strings
and synthesised frame drum follow the player's actual notes in `scripts/score.gd`.
The [gameplay recording](docs/music/Hameln.mp3) compresses the day's events
into 56 seconds. The [editable MIDI](docs/music/Hameln.mid) plays the jig
twice without breath breaks. Raise the three Far bank tracks from zero and
fade out Ground and Hearth to audition the later arrangement.

[Rat Animated](https://sketchfab.com/3d-models/rat-animated-cba5c3b8a946499083b4adfbb6d568b8)
by [Lobbyvictor](https://sketchfab.com/Lobbyvictor), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

[Terrain3D](https://github.com/TokisanGames/Terrain3D) 1.1.0 by Cory Petkovsek,
Roope Palmroos and contributors, [MIT licence](addons/terrain_3d/LICENSE.txt).
Only the Windows, Linux and macOS libraries are included.

Terrain textures, all [CC0](https://creativecommons.org/publicdomain/zero/1.0/),
packed for Terrain3D with height and roughness in the alpha channels:

- [Rock030](https://ambientcg.com/view?id=Rock030),
  [Grass004](https://ambientcg.com/view?id=Grass004) and
  [Ground037](https://ambientcg.com/view?id=Ground037) from ambientCG
- [Grass Path 2](https://polyhaven.com/a/grass_path_2) and
  [Ganges River Pebbles](https://polyhaven.com/a/ganges_river_pebbles) from Poly Haven

The pines, grass and water were made for this project.
