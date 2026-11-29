class_name MenuDustMotes
extends Control

## Partículas leves de poeira dourada flutuando suavemente na luz solar do Rivals Café.

var active: bool = true
var _motes: Array[Dictionary] = []
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	for _i: int in range(26):
		_motes.append({
			"nx": rng.randf_range(0.28, 0.96),
			"ny": rng.randf_range(0.06, 0.82),
			"radius": rng.randf_range(1.3, 3.2),
			"speed_x": rng.randf_range(0.003, 0.009),
			"speed_y": rng.randf_range(-0.006, 0.005),
			"phase": rng.randf_range(0.0, TAU),
			"alpha": rng.randf_range(0.16, 0.44),
		})


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	for m: Dictionary in _motes:
		m["nx"] = fposmod(float(m["nx"]) + float(m["speed_x"]) * delta - 0.28, 0.68) + 0.28
		m["ny"] = fposmod(float(m["ny"]) + float(m["speed_y"]) * delta + sin(_time * 0.7 + float(m["phase"])) * 0.003 * delta - 0.05, 0.78) + 0.05
	queue_redraw()


func _draw() -> void:
	if not active or size.x <= 1.0 or size.y <= 1.0:
		return
	for m: Dictionary in _motes:
		var p := Vector2(float(m["nx"]) * size.x, float(m["ny"]) * size.y)
		var pulse: float = 0.55 + 0.45 * sin(_time * 1.4 + float(m["phase"]))
		var a: float = float(m["alpha"]) * pulse
		var r: float = float(m["radius"])
		draw_circle(p, r * 2.1, Color(1.0, 0.90, 0.62, a * 0.24))
		draw_circle(p, r, Color(1.0, 0.95, 0.78, a))
