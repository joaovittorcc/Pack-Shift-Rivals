class_name TrackData
extends Resource

## Dados de uma pista fechada para a simulação lógica e geração do traçado 3D.

enum LayoutShape {
	OVAL,
	SPEEDWAY,
	TECHNICAL,
	CHAMPIONSHIP_ARENA,
}

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var layout_shape: LayoutShape = LayoutShape.OVAL
@export_range(1, 20, 1) var total_laps: int = 2
@export_range(50.0, 5000.0, 1.0) var lap_length: float = 240.0
@export_range(5.0, 18.0, 0.5) var track_width: float = 7.0

## Segmentos de curva expressos em fração normalizada da volta [0.0, 1.0).
## Cada Vector3 representa: x = início, y = fim, z = intensidade da curva (0.0 a 1.0).
@export var curve_zones: Array[Vector3] = []

@export var ground_color: Color = Color(0.24, 0.29, 0.26, 1.0)
@export var road_color: Color = Color(0.18, 0.19, 0.22, 1.0)


func get_curvature_at_ratio(lap_ratio: float) -> float:
	var normalized: float = fposmod(lap_ratio, 1.0)
	var max_curvature: float = 0.0
	for zone: Vector3 in curve_zones:
		if normalized >= zone.x and normalized <= zone.y:
			max_curvature = maxf(max_curvature, clampf(zone.z, 0.0, 1.0))
	return max_curvature
