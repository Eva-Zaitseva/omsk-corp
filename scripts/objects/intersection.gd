extends ProgrammbleObject
class_name Intersection

var cars_count = 0

const ROUTE_CONFLICTS = {
	"ws": ["en", "ew", "ns", "ne"],
	"we": ["sn", "ns", "ew", "sw"],
	"wn": ["es", "ew", "sn", "se"],

	"es": ["wn", "we", "ns", "nw"],
	"ew": ["sn", "ns", "we", "sw"],
	"en": ["ws", "we", "sn", "sw"],

	"ns": ["we", "ew", "ws", "es"],
	"nw": ["es", "ew", "sw", "se"],
	"ne": ["ws", "we", "se", "sw"],

	"sn": ["we", "ew", "wn", "en"],
	"sw": ["we", "ew", "ne", "nw"],
	"se": ["wn", "en", "nw", "ne"],
}


var cars_queue: Dictionary[String, int] = {
	"ws": 0,
	"we": 0,
	"wn": 0,
	"es": 0,
	"ew": 0,
	"en": 0,
	"ns": 0,
	"nw": 0,
	"ne": 0,
	"sn": 0,
	"sw": 0,
	"se": 0,
}

var signals: Dictionary[String, int] = {
	"ws": 0,
	"we": 0,
	"wn": 0,
	"es": 0,
	"ew": 0,
	"en": 0,
	"ns": 0,
	"nw": 0,
	"ne": 0,
	"sn": 0,
	"sw": 0,
	"se": 0,
}

## Задет сигнал светофора в конретном направлении, 0 - красный, 1 - зеленый
func API_set_signal(direction: String, sig: int) -> void:
	if direction in signals:
		if sig in [0, 1]:
			signals[direction] = sig 

## Возвращает таблицу, где ключом является буквенное обозначение направления движения ("ns" - с севера на юг)
func API_get_cars_queue() -> Dictionary[String, int]:
	return cars_queue

func _random_direction(except: String = "") -> String:
	var directions = ["n", "s", "w", "e"]
	if except in directions:
		directions.remove_at(directions.find(except))
	
	return directions.pick_random()

func prepare() -> void:
	cars_queue = {
		"ws": 0,
		"we": 0,
		"wn": 0,
		"es": 0,
		"ew": 0,
		"en": 0,
		"ns": 0,
		"nw": 0,
		"ne": 0,
		"sn": 0,
		"sw": 0,
		"se": 0,
	}
	signals = {
		"ws": 0,
		"we": 0,
		"wn": 0,
		"es": 0,
		"ew": 0,
		"en": 0,
		"ns": 0,
		"nw": 0,
		"ne": 0,
		"sn": 0,
		"sw": 0,
		"se": 0,
	}
	
	cars_count = 10
	for car in range(cars_count):
		var from = _random_direction()
		var to = _random_direction(from)
		

		cars_queue[from + to] += 1

func process() -> CharacteristicsDiff:
	var diff := CharacteristicsDiff.new()
	
	var green_light_directions = []
	
	for dir in signals.keys():
		if signals[dir] == 1:
			green_light_directions.append(dir)
	for dir in green_light_directions:
		var efficiency = 1
		for route in ROUTE_CONFLICTS[dir]:
			if route in green_light_directions:
				efficiency -= 0.2
		
		cars_count -= cars_queue[dir] * efficiency
	diff.traffic_jam += cars_count * 0.005

	return diff


## Возвращает отображаемое название объекта.
func name() -> String:
	return "Перекрёсток"


## Возвращает краткое описание объекта.
func description() -> String:
	return "Распределяет потоки машин и пешеходов между направлениями"
