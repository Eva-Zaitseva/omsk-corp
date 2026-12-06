extends ProgrammbleObject
class_name Crosswalk

# Входные данные среды. Их задаёт GameProcess перед process().
var pedestrians: int = 0
var car_queue: int = 0
var car_flow: float = 0.0 # Поток машин: 0.0–1.0
var visibility: float = 1.0 # Видимость: 0.0–1.0
var rain: float = 0.0 # Дождь: 0.0–1.0

# Характеристики конкретного перехода.

var capacity: int = 8 
var road_width: float = 1.0
var road_importance: float = 1.0

# Команды, которые выставляет скрипт игрока.
var ENV_walk_signal: bool = false
var ENV_walk_duration: float = 0.0 # Доля часа, отведённая пешеходам: 0.0–1.0

func API_get_pedestrians_count() -> int:
	return pedestrians


func API_get_car_queue() -> int:
	return car_queue


func API_get_car_flow() -> float:
	return car_flow


func API_get_visibility() -> float:
	return visibility


func name() -> String:
	return "Пешеходный переход"


func description() -> String:
	return "Переход с очередью пешеходов и машин"


func prepare() -> void:
	# Тестовые значения. В рабочей игре их должен назначать GameProcess.
	pedestrians = randi_range(0, 12)
	car_queue = randi_range(0, 40)
	car_flow = randf_range(0.1, 1.0)
	visibility = randf_range(0.3, 1.0)
	rain = randf_range(0.0, 0.8)

	# Команды сбрасываются перед запуском пользовательского скрипта.
	ENV_walk_signal = false
	ENV_walk_duration = 0.0


func process() -> CharacteristicsDiff:
	var diff := CharacteristicsDiff.new()

	var duration := clampf(ENV_walk_duration, 0.0, 1.0)

	# Сколько пешеходов успеют пройти за эту фазу.
	var served_pedestrians := 0.0
	if ENV_walk_signal:
		served_pedestrians = minf(
			float(pedestrians),
			float(capacity) * duration
		)

	var waiting_pedestrians := maxf(
		0.0,
		float(pedestrians) - served_pedestrians
	)

	# Нормализованная нагрузка машин у перехода.
	# Значение постепенно насыщается: большие очереди важнее,
	# но не увеличивают эффект бесконечно.
	var queue_pressure := 1.0 - exp(-float(car_queue) / 20.0)

	# Машинная нагрузка перехода. Это вклад в пробки, а не количество машин.
	var vehicle_pressure := (
		queue_pressure
		* clampf(car_flow, 0.0, 1.0)
		* maxf(road_width, 0.1)
		* maxf(road_importance, 0.1)
	)

	# Доля часа, когда переходная фаза мешает потоку машин.
	var crossing_disruption := 0.0
	if ENV_walk_signal:
		crossing_disruption = duration * vehicle_pressure

	# Большое ожидание пешеходов может добавлять небольшой эффект:
	# скопление людей замедляет движение у перехода.
	var pedestrian_pressure := (
		waiting_pedestrians
		* (1.0 - clampf(visibility, 0.0, 1.0) * 0.5)
		* (1.0 + clampf(rain, 0.0, 1.0) * 0.25)
	)

	# Коэффициенты задают перевод локальной ситуации в пункты шкалы пробок.
	# Их нужно балансировать вместе с вкладом перекрёстков.
	var local_delta := (
		crossing_disruption * 0.08
		+ pedestrian_pressure * 0.003
	)

	diff.traffic_jam += local_delta
	return diff
