extends ProgrammbleObject
class_name Intersection

# Внутренние параметры перекрёстка. Lua напрямую их не меняет.
var capacity_ns: float = 60.0 # Пропускная способность оси за ход
var capacity_ew: float = 60.0
var importance: float = 1.0 # Значимость перекрёстка в дорожной сети

# Условия среды. Их задаёт GameProcess перед запуском скрипта.
var demand_ns: float = 0.0 # Спрос на проезд по оси север–юг
var demand_ew: float = 0.0 # Спрос на проезд по оси восток–запад
var queue_ns: float = 0.0 # Очередь на оси север–юг
var queue_ew: float = 0.0
var pedestrian_demand: float = 0.0 # Запрос на пешеходную фазу: 0.0–1.0

# Команды, которые Lua-скрипт может менять.
# Доли времени должны в сумме давать не больше 1.0.
var ENV_green_ns: float = 0.5
var ENV_green_ew: float = 0.5
var ENV_pedestrian_phase: bool = false


## Возвращает спрос на проезд по оси север–юг за ход.
func API_get_demand_ns() -> float:
	return demand_ns


## Возвращает спрос на проезд по оси восток–запад за ход.
func API_get_demand_ew() -> float:
	return demand_ew


## Возвращает размер очереди на оси север–юг.
func API_get_queue_ns() -> float:
	return queue_ns


## Возвращает размер очереди на оси восток–запад.
func API_get_queue_ew() -> float:
	return queue_ew


## Возвращает уровень запроса на пешеходную фазу от 0.0 до 1.0.
func API_get_pedestrian_demand() -> float:
	return pedestrian_demand


## Возвращает пропускную способность оси север–юг за полный ход.
func API_get_capacity_ns() -> float:
	return capacity_ns


## Возвращает пропускную способность оси восток–запад за полный ход.
func API_get_capacity_ew() -> float:
	return capacity_ew


func prepare() -> void:
	ENV_green_ns = 0.0
	ENV_green_ew = 0.0
	ENV_pedestrian_phase = false


func process() -> CharacteristicsDiff:
	var diff := CharacteristicsDiff.new()

	var green_ns := clampf(ENV_green_ns, 0.0, 1.0)
	var green_ew := clampf(ENV_green_ew, 0.0, 1.0)

	# Если игрок выделил больше времени, чем доступно,
	# пропорционально уменьшаем обе доли.
	var pedestrian_time := 0.0
	if ENV_pedestrian_phase:
		pedestrian_time = 0.2

	var available_time := 1.0 - pedestrian_time
	var green_total := green_ns + green_ew

	if green_total > available_time and green_total > 0.0:
		green_ns = green_ns / green_total * available_time
		green_ew = green_ew / green_total * available_time

	# Сколько машин может обслужить каждая ось при выбранных фазах.
	var served_ns := minf(demand_ns, capacity_ns * green_ns)
	var served_ew := minf(demand_ew, capacity_ew * green_ew)

	# Накопившаяся очередь плюс спрос, который светофор не обслужил.
	var remaining_ns := queue_ns + maxf(0.0, demand_ns - served_ns)
	var remaining_ew := queue_ew + maxf(0.0, demand_ew - served_ew)

	var total_capacity := maxf(capacity_ns + capacity_ew, 1.0)
	var congestion_pressure := 1.0 - exp(
		-(remaining_ns + remaining_ew) / total_capacity
	)

	# Масштаб под 100 перекрёстков: при максимальной нагрузке
	# каждый добавляет около 0.03, а все вместе — около 3 пунктов.
	var intersection_impact := 0.03 * maxf(importance, 0.1)

	diff.traffic_jam += congestion_pressure * intersection_impact

	return diff


## Возвращает отображаемое название объекта.
func name() -> String:
	return "Перекрёсток"


## Возвращает краткое описание объекта.
func description() -> String:
	return "Распределяет потоки машин и пешеходов между направлениями"
