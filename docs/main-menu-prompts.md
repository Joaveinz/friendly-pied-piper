# Friendly Pied Piper — main menu upgrade

Run one prompt per thread, in order. Start from the previous result. Keep the
game title, the existing menu theme and the current route into the game.
The player should arrive in Hameln curious about the town. Keep the double,
the bell-ringer's promise and the rat transformation secret.

## M01 — A title screen that belongs to Hameln

```text
Rework scenes/main.tscn as an illustrated title page. First capture the current menu and inspect the actual opening and market. Compose a warm morning view with the tower above the roofline, the covered well and striped stalls. Let the blue cloak and gold stitching inspire the trim. Use the project's own art, or capture a still from the town if the opening art is absent. Keep the main subject clear of the controls. Use one readable title, “Friendly Pied Piper”, and replace the old synopsis with “Hameln’s winter grain is disappearing. Follow the tracks.” Make Play the unmistakable first choice, followed by Options and Quit. Use a restrained painted or carved treatment, with clear hover and keyboard focus. Avoid a full-screen panel, oversized default buttons and decorative clutter. Use containers, anchors and a shared Theme. Keep the existing handlers and the Play, Options and Quit node paths working. Check framing and contrast on 1280×720, 1920×1080 and the 2880×1800 laptop display. Save before and after captures for review.
```

## M02 — Bring the square to life

```text
Add two small bits of movement to the approved menu composition. Let a pennant shift gently in the breeze and an occasional rat dart from one shelter to another. Use separate elements with convincing anchors, ground contact and occlusion. Keep the buildings, title and controls still. Avoid loading the playable town, navigation or cloth simulation just to display the menu. Keep the current music at the player's chosen volume. A silent bell and a flute resting at the Piper's side preserve the opening. Play should give immediate feedback, fade cleanly and enter the existing start scene exactly once even on a double click. Respect Escape during the opening and verify that clicking Play cannot start a flute note. Check frame pacing on the Intel integrated GPU and compare with M01.
```

## M03 — Options and controls

```text
Give scenes/options_menu.tscn the same art direction and shared Theme. Keep Volume and Back working. Show the actual master volume as a percentage, with zero muted, and retain the value after returning to the menu and restarting the game. Add a reduce-motion toggle for the menu animation. Store only these preferences under user:// with safe defaults when the file is missing or invalid. Add an uncluttered How to play view reachable from the title screen. Read the actual Input Map and explain walking, sprinting, jumping, camera zoom, playing, resting and right-click listening. Give one useful tip about coaxing rats through openings. Avoid late-game spoilers. Preserve keyboard focus and the music position when moving between views. Test muted startup, restoring volume, reduced motion, and returning from each view.
```

## M04 — Navigation and release checks

```text
Polish the full menu flow with mouse and keyboard. Start with Play focused. Verify Tab, Shift+Tab, arrow keys, Enter, Space and Escape, including focus restoration after Back. Make Quit deliberate with a small confirmation using the same theme and Cancel focused. Never close the running test process to check it. Confirm that playing starts exactly one game, menu audio stops, the cursor is captured only when appropriate, and returning to the menu does not duplicate music or handlers. Keep the false victory independent of the title menu. Add focused Godot tests under tests/ following the existing SceneTree style. Run them with gameplay and opening checks where available. Visually check all views at 720p, 1080p, 16:10 and ultrawide, including mute and keyboard focus. Report any clipping, missing assets, sound issues or remaining manual checks. Leave the changes local for review.
```
