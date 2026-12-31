## Fixture for tests/export_internal_editor_test.gd: the example from the
## addon README, with the three kinds of internal exports.
extends CharacterBody2D

@export var speed := 200.0

@export var _mode := false

## Seconds the debug overlay stays up after a hit.
@export_range(0.0, 10.0, 0.5, "suffix:s")
var _draw_time := 1.0

@export_enum("Easy", "Normal", "Hard")
var _difficulty := 0

@export var health := 100
