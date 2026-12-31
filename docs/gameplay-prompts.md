# Friendly Pied Piper — development prompts

Use one prompt per thread, in order. Keep 10 rats through prompt 08. Prompt 09 moves the game and story milestones to 20.

## 01 — Build one playable neighbourhood

```text
Extend Hameln’s colourful market with a residential courtyard, a winding alley and a shortcut back to the square. Give the player a choice between an exposed road to the Weser and a sheltered detour. Preserve the opening cutscene’s market view. Rebake navigation with tools/bake_navigation.gd and verify that the Piper and a group of rats can take both routes.
```

## 02 — Create hiding places and rat passages

```text
Add reusable hiding places under stalls, carts and fences. Connect two hideouts through a building foundation so rats can enter from the street and emerge in a courtyard. Make the entrances recognisable from both Piper and rat height. Test that rats can traverse the passage, the Piper must go around and neither gets stuck.
```

## 03 — Make rats wary of the player

```text
Extend scripts/rat.gd with alert, flee, hide and peek behaviours. Walking close should make a rat look up. Running or landing beside it should send it to reachable shelter. Let it relax and peek out when the player stands still. Keep the first market rat approachable. Verify that frightened rats avoid the river and eventually become catchable again.
```

## 04 — Make the flute earn a rat’s trust

```text
Replace instant following with gradual enchantment. Start with curiosity at 5–8 m, normal enchantment within 5 m and a stronger pull within 2 m. Use posture and movement to show listening, approaching and following. Let the player coax hidden rats out through an opening. Solid walls must block the song. Test an open doorway and the same distance through a wall.
```

## 05 — Make large processions harder to lead

```text
Have rats follow a loose trail of the Piper’s recent footsteps instead of all targeting his feet. Let stragglers catch up when he slows or waits. Give followers a short grace period around corners. Make groups of 1–3 easy to lead and 6+ demanding without a hard cap. Test both groups through the courtyard, a tight turn and the river approach.
```

## 06 — Add breathing and enchantment decay

```text
Give the Piper about 12 seconds of continuous playing, a 2-second forced breath and full recovery after 3 seconds of voluntary rest. Signal fatigue through posture and sound. Give rats 3 seconds of grace before enchantment fades, returning them to normal after roughly 10 seconds out of earshot. Verify a normal breath keeps the group and a long absence lets stragglers escape.
```

## 07 — Give rats distinct personalities

```text
Try five tunable rat personalities with the existing 10 rats: common, timid, greedy, stubborn and black. Start with charm times of 1.5, 3, 2, 5 and 6 seconds respectively. Make timid rats startle, greedy rats divert to food, stubborn rats resist competing music once charmed and black rats exploit passages. Use subtle visual differences. Playtest whether each rewards a different approach.
```

## 08 — Expand the town around the proven routes

```text
Expand Hameln into five connected districts: Market Square, Residential Quarter, Craftsmen’s Quarter, Old Quarter and Riverside. Aim for roughly twice the town footprint, 30–45 buildings total, 3–4 river routes and 6–10 rat passages. Prioritise dense looping streets over longer walks. Keep the tower visible from key crossings. Rebake navigation and check routes at both camera heights.
```

## 09 — Distribute 20 rats and make them discoverable

```text
Place 4 market, 5 residential, 4 craftsmen’s, 4 old-quarter and 3 riverside rats. Use 7 common, 5 timid, 3 greedy, 3 stubborn and 2 black rats. Mix roaming rats with nests that emerge as the day advances. Add tracks, gnawed food and right-click listening for directional clues. Reserve the final rat for the square at 19. Update scoring, completion and tests. Verify all 20 are reachable and the player cannot clear town in one sweep.
```

## 10 — Pace the changing atmosphere

```text
Adapt docs/story-and-gameplay.md and the game to 20 rats. Build a previewable atmosphere controller: warm morning, faint echo at 5, unfinished phrase answered at 8, birds silent at 10, mist at 11, distant double at 12, golden hour at 15, stillness at 19 and the bell at 20. Preserve the colourful town and grounded opening. Queue essential encounters when several rats score together. Test grouped deliveries.
```

## 11 — Make the other Piper compete

```text
Implement Act II from docs/story-and-gameplay.md. Have the distant double mirror the player, distract one follower at 13 and draw exposed rats away from 14 onward. Telegraph each reply with a breath and rat head turns. Reuse wall cover and let players reclaim rats between phrases. Add clues to previous Pipers along detours. At 19, end the contest and give the last rat a quiet walk to the river.
```

## 12 — Stage the false victory and transformation

```text
Implement the false victory and five-shot transformation from docs/story-and-gameplay.md after the twentieth rat sinks. Reuse the opening’s bell, rye kernel, footsteps and gold-stitched hem. Let “Hameln is saved” become “Hameln is hungry.” Return mouse look at the puddle and movement beneath the grain stall. Verify the player controls a rat when “Escape Hameln” appears.
```

## 13 — Make the escape playable

```text
Build Act III’s rat escape from the grain stall past the well and baker’s cart to the gap on the valley road. Add sprinting, sneaking and contextual squeezing, climbing and hiding. Have the new Piper calmly gather rats. Use the same tune, solid cover and breath cues. At full influence, allow a two-second escape during his breath. Test escape and river failure with recovery at the last safe hideout.
```

## 14 — Finish The Cycle and playtest

```text
Implement The Cycle as the sole ending using the narration in docs/story-and-gameplay.md. Restore the sparrows at sunrise, reveal the stranger on the valley road and return to the menu. Run the relevant Godot checks and play through all three acts. Aim for 30–45 minutes. Check for easy mass captures, tedious searches, skipped encounters and unfair captures. Report what you verified and what still needs human playtesting.
```
