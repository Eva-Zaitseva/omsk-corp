extends Node2D
class_name RoadLightsOverlay

const LIGHT_LOW_DENSITY := 0.10
const LIGHT_MEDIUM_DENSITY := 0.40
const LIGHT_HIGH_DENSITY := 1.0

# Дорожные фонари
const ROAD_LIGHT_COLOR := Color("#FFD36A")
const ROAD_GLOW_COLOR := Color("#FFB83F")

# Внутриквартальное освещение
const OFFROAD_LIGHT_COLOR := Color("#F6D59A")
const OFFROAD_GLOW_COLOR := Color("#E9B96F")

var districts: Array[Dictionary] = []
var lights_enabled: bool = false
var light_size: float = 3.0


func configure(
	district_data: Array[Dictionary],
	enabled: bool,
	size: float
) -> void:
	districts = district_data
	lights_enabled = enabled
	light_size = size
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _get_light_density(level: String) -> float:
	match level:
		"low":
			return LIGHT_LOW_DENSITY
		"medium":
			return LIGHT_MEDIUM_DENSITY
		"high":
			return LIGHT_HIGH_DENSITY
		_:
			return 0.0


func _draw() -> void:
	if not lights_enabled:
		return

	for district in districts:
		var density := _get_light_density(
			str(district.get("lighting_level", "unknown"))
		)

		if density <= 0.0:
			continue

		for light in district["lights"]:
			if float(light["threshold"]) > density:
				continue

			var point: Vector2 = light["position"]
			var size: float = float(light["size"]) * light_size
			var brightness: float = float(light["brightness"])
			var light_type := str(light.get("type", "road"))

			if light_type == "offroad":
				_draw_offroad_light(point, size, brightness)
			else:
				_draw_road_light(point, size, brightness)


func _draw_road_light(
	point: Vector2,
	size: float,
	brightness: float
) -> void:
	var glow := ROAD_GLOW_COLOR
	glow.a = 0.20 * brightness
	draw_circle(point, size * 3.0, glow)

	var middle := ROAD_LIGHT_COLOR
	middle.a = 0.40 * brightness
	draw_circle(point, size * 1.7, middle)

	var core := ROAD_LIGHT_COLOR
	core.a = brightness
	draw_circle(point, size, core)


func _draw_offroad_light(
	point: Vector2,
	size: float,
	brightness: float
) -> void:
	# Широкое, мягкое свечение
	var outer_glow := OFFROAD_GLOW_COLOR
	outer_glow.a = 0.10 * brightness
	draw_circle(point, size * 7.0, outer_glow)

	var inner_glow := OFFROAD_GLOW_COLOR
	inner_glow.a = 0.18 * brightness
	draw_circle(point, size * 4.0, inner_glow)

	# Более крупный, но приглушённый центр
	var middle := OFFROAD_LIGHT_COLOR
	middle.a = 0.32 * brightness
	draw_circle(point, size * 2.0, middle)

	var core := OFFROAD_LIGHT_COLOR
	core.a = 0.75 * brightness
	draw_circle(point, size * 1.15, core)
