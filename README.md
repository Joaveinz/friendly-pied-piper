# Friendly Pied Piper

Lead all ten rats out of Hameln and into the river that runs along the east
side of the valley. The dirt paths east of the town square lead to it. Walk near a rat to
attract it automatically. Stay close as you lead it to the water. If you
outrun it, go back within range to pick it up again. Each rat scores once.

## Run the game

Open [project.godot](project.godot) in Godot 4.8 stable (standard build,
Forward+) and press F5. Allow time for the first asset import.

- Move with WASD and look around with the mouse.
- Press Space to jump.
- Press Esc to release the pointer and left-click to resume mouse look.
- You can wade through the river, but rats that touch the water drown and score.
- Cliffs enclose the valley. If you ever fall through the world, you return to
  the starting position with your score intact.

## Verify changes

From the repository root, using the Godot 4.8 console executable on your PATH:

```sh
godot --headless --import
godot --headless --max-fps 60 --script res://tests/gameplay.gd
godot --headless --max-fps 60 --script res://tests/terrain.gd
```

The gameplay test runs the menu, volume controls, rat following, river scoring,
fall recovery, win screen and replay. The terrain test checks the ground, the
paths to the river and that players cannot leave the valley. It takes about a minute.

## Edit the valley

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

Both scripts can print renderer or physics errors in headless mode. They succeeded
if the last lines say `Terrain generated` or `Navigation polygons`.

## Credits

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
