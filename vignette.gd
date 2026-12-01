extends CanvasLayer
## Screen vignette. Darkens the edges of the view so the middle of the screen —
## where the suit lamp is pointing — is all you can really make out.
##
## Sits on layer 0, under the HUD (layer 1), so the readouts stay legible.

@export var inner_radius := 0.34   # radius (screen units) that stays clear
@export var outer_radius := 0.98   # radius where the darkening is full
@export var strength := 0.97       # how opaque the edges get
@export var aspect_scale := 0.78   # squashes the shape into a wide oval
@export var edge_tint := Color(0, 0, 0)


func _ready() -> void:
	var rect := ColorRect.new()
	rect.name = "VignetteRect"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(1, 1, 1, 1)

	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = preload("res://vignette.gdshader")
	shader_mat.set_shader_parameter("edge_color", edge_tint)
	shader_mat.set_shader_parameter("inner_radius", inner_radius)
	shader_mat.set_shader_parameter("outer_radius", outer_radius)
	shader_mat.set_shader_parameter("strength", strength)
	shader_mat.set_shader_parameter("aspect_scale", aspect_scale)
	rect.material = shader_mat

	add_child(rect)
