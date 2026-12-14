extends Control

# Entry point: owns the data model + the character UI and forwards key input.

var state: CharState
var ui: CharUI


func _ready() -> void:
	state = CharState.new()
	ui = CharUI.new().setup(state)
	add_child(ui)


func _unhandled_key_input(event: InputEvent) -> void:
	if ui != null:
		ui.handle_key(event)
