class_name GameSettings

## Player preferences, kept between runs.

const _SECTION := "accessibility"

## Tests point this elsewhere so they never touch the player's file.
static var path: String = "user://settings.cfg"

## Ring that closes in around an enemy while it winds up an attack.
static var attack_warning_rings: bool = true


static func _static_init() -> void:
	load_from_disk()


static func load_from_disk() -> void:
	var file := ConfigFile.new()
	file.load(path)  # A missing or broken file leaves the defaults
	attack_warning_rings = bool(file.get_value(_SECTION, "attack_warning_rings", true))


static func save_to_disk() -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value(_SECTION, "attack_warning_rings", attack_warning_rings)
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save settings: %s" % error_string(error))
