# Friendly Pied Piper

Lead all ten rats out of Hameln and into the river. Rats scurry about on
their own until you play your pipe near them. Keep playing and stay close as
you lead them to the water. If you stop or outrun a rat, it settles where it
is until you play within range again. Each rat scores once.

## Run the game

Open [project.godot](project.godot) in Godot 4.8 stable (standard build,
Forward+) and press F5. Allow time for the first asset import.

- Move with WASD and look around with the mouse.
- Hold the left mouse button to play the pipe. You can walk and jump while playing.
- Press Space to jump.
- Press Esc to release the pointer and left-click to resume mouse look. That click does not play the pipe.
- Falling off the map returns you to the starting position with your score intact.

## Verify changes

From the repository root, using the Godot 4.8 console executable on your PATH:

```sh
godot --headless --import
godot --headless --max-fps 60 --script res://tests/gameplay.gd
godot --headless --fixed-fps 60 --script res://tests/pipe.gd
```

The first test runs the menu, volume controls, rat following, river scoring, fall
recovery, win screen and replay. The second covers the pipe, its tune and the
idle rats. After moving obstacles in the town, select
`NavigationRegion3D`, bake the navigation mesh again and save the scene.
The bake uses static colliders under the `town_geometry` group.

## Credits

The pipe model and its synthesized reed tone in `assets/piper` were generated
for this project. The tune in `scripts/pipe_tune.gd` is original.

[Rat Animated](https://sketchfab.com/3d-models/rat-animated-cba5c3b8a946499083b4adfbb6d568b8)
by [Lobbyvictor](https://sketchfab.com/Lobbyvictor), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
