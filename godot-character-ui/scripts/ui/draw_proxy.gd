class_name DrawProxy
extends Control

# Transparent Control that forwards its _draw() to a callback, so CharUI can
# keep drawing code in one file while still controlling z-order with children.

signal draw_requested(canvas: DrawProxy)


func _draw() -> void:
	draw_requested.emit(self)
