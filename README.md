# Friendly Pied Piper

Lead all ten rats out of Hameln and into the river. Walk near a rat to
attract it automatically. Stay close as you lead it to the water. If you
outrun it, go back within range to pick it up again. Each rat scores once.

## Run the game

Open [project.godot](project.godot) in Godot 4.8 stable (standard build,
Forward+) and press F5. Allow time for the first asset import.

- Move with WASD and look around with the mouse.
- Press Space to jump.
- Press Esc to release the pointer and left-click to resume mouse look.
- Falling off the map returns you to the starting position with your score intact.

## Verify changes

From the repository root, using the Godot 4.8 console executable on your PATH:

```sh
godot --headless --import
godot --headless --max-fps 60 --script res://tests/gameplay.gd
```

The test runs the menu, volume controls, rat following, river scoring, fall
recovery, win screen and replay. After moving obstacles in the town, select
`NavigationRegion3D`, bake the navigation mesh again and save the scene.
The bake uses static colliders under the `town_geometry` group.

## Credits

[Rat Animated](https://sketchfab.com/3d-models/rat-animated-cba5c3b8a946499083b4adfbb6d568b8)
by [Lobbyvictor](https://sketchfab.com/Lobbyvictor), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
