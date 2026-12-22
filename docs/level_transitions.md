# Room transitions

Rooms can be linked without a central level list:

1. Add a `LevelStart` scene to a room and give it a unique `start_id`.
2. Add a `LevelExit` scene where the player should leave.
3. Set the exit's `destination_level` to a room scene and `destination_start_id` to a start marker in that scene.

The shared `LevelTransition` autoload changes the active scene. The destination room's `TestLevel` places its player at the requested marker, carries over HP, and resets movement, parry, and temporary effects. Existing rooms without transition markers continue to use their `SpawnPoint`.

The game starts in `scenes/ui/title_screen.tscn`; its Start button loads `scenes/levels/progression_room_01.tscn`, whose exit leads to `progression_room_02.tscn`, which in turn exits into `strike_dummy_intro.tscn`. Run the focused check with:

```text
godot --headless --path . -s res://tests/level_transition_test.gd
```

For future rooms, connect an exit to another scene and marker in the editor; no code change or central registry is needed.
