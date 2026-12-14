# The relay pipeline (how the seven engines built this game)

`orchestrator.py` runs the same 8-stage relay that produced the hero you carry in
the game. Each stage is a real run of a different engine; the hand-off is
`relay-state.json`.

```bash
./run_all.sh        # run every stage from scratch (~90s, needs the engines installed)
python3 orchestrator.py 3   # rerun only stage 3 (Godot arena)
```

| # | engine | stage | what it really did |
|---|---|---|---|
| 1 | Ren'Py 8.4.1 | opening | wrote and linted the opening scene (+3 hp) |
| 2 | .NET 8 | stats | compiled C# that computed power=108, fate=4 |
| 3 | Godot 4.8 | arena | GDScript arena + physics + screenshot |
| 4 | Redot 26.3 | boss | same arena on the Godot fork → boss room |
| 5 | LÖVE 11.5 | fight | Lua duel maths → this is the engine the game runs on |
| 6 | Defold 1.14.2 | bundle | bob.jar packaged an x86_64-linux archive |
| 7 | MonoGame / C# | map | generated the 16×7 world grid |
| 8 | manifest | finale | `manifest.json` collects everything |

`relay-state.json` is the state consumed by the game at boot
(`game/src/state.lua`), and `manifest.json` is what the "THE RELAY" screen shows.
