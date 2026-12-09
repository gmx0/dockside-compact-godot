# Dockside Compact

A short 2D real-time tactics game set on a derelict docking station. Recover a power core with two vehicles, spend the reward on one contractor, then get the core out before the station undocks. The surviving crew keeps its remaining hull between encounters.

## Play

Open `project.godot` in **Godot 4.6.3** and press F6 or F5. The project uses the Compatibility renderer. No additional libraries or asset downloads are needed.

- **1–3**, click a crew card, or click a vehicle to select it.
- **Right-click a marked ring** to order a route along the station rails. You can give orders while paused. An unreachable destination doesn't replace an existing order.
- **Space** pauses/resumes. Both encounters start paused.
- **Q** starts work when the hired specialist is stopped at their console. Hold position until the bar fills. The Cutter automatically fires on nearby sentries.
- **R** restarts the current layout. **N** after a win/loss starts the next layout. Two sentry layouts alternate, starting with contract **2517**.

**Recovery:** Move the Cutter to the Salvage Pad first to clear the sentry, then bring the Hauler to the pad. Only the Hauler can recover and extract the core.

**Intermission:** Click a card or press **1/2** to spend all four credits on one hire. The Welder restores the short lift route from the Lift Console; escort them with the Cutter. The Surveyor opens the northern connection from the Survey Beacon. That route is longer but skips the inner sentry. Each route still meets the outer sentry, so lead with the Cutter and bring the Hauler through to Extraction.

## Exports and tests

For a Web export, install the Godot 4.6.3 export templates, then use the **Web** preset and export to `index.html`. Serve the files over HTTP; opening the HTML directly may not work. For Linux x86-64, use the **Linux** preset. Both exports bundle Godot notices. There is no public hosted build or Windows export.

```sh
godot --headless --editor --import --quit
godot --headless --script res://tools/smoke.gd
```

The smoke test drives real key and mouse events and checks both hires, the blocked route, service interruption, both layout seeds, battle, timeout, and restart. To test an exported pack, run the same script by absolute path with the matching engine's `--main-pack`.

## Credits

Original scenarios, interface, vector artwork and game logic. Generic project/export setup reused from the earlier **Salt Covenant** prototype only. Uses Godot's bundled font; the engine and third-party notices are in `GODOT_NOTICES.txt`. No third-party game files or assets. The between-encounter recruitment idea was inspired by [Tabletop Tavern](https://store.steampowered.com/app/3337380/Tabletop_Tavern/); this is a separate, unaffiliated game.
