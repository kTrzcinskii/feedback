## Fixture for tests/export_internal_test.gd: internal exports placed in and
## around native inspector groups, the way the plugin asks you not to.
extends Node2D

## A plain group lasts until the next group.
@export_group("Combat")
@export var damage := 10

## An empty group name returns to the script's category.
@export_group("")
@export var _verbose := false
@export var guard_speed := 2.0

@export_group("Block")
@export var block_chance := 0.5
@export var _block_fx := true

## The group ends here, which already closes the Internal section.
@export_group("")
@export var block_time := 0.3
@export var _alert := false
@export var alert_cooldown := 1.0

## A prefixed group lasts until a name outside the prefix, which ends it.
@export_group("Vision", "vision_")
@export var vision_range := 100.0
@export var _scout := false
@export var vision_debug := false
@export var health := 5
