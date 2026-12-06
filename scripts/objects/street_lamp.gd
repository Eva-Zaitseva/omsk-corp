extends ProgrammbleObject
class_name StreetLamp

# Внутренние параметры объекта. Lua напрямую их не видит.
var coverage: float = 1.0
var efficiency: float = 1.0
var condition: float = 1.0

# Условия среды. Lua читает их через API-функции.
var ambient_light: float = 0.0
var pedestrian_flow: float = 0.0
var weather_darkness: float = 0.0
var grid_load: float = 0.0

# Команды, которые Lua-скрипт может менять.
var ENV_turn_on: bool = false
var ENV_brightness: float = 1.0


## Возвращает естественную освещённость участка в диапазоне от 0.0 до 1.0.
func API_get_ambient_light() -> float:
	return ambient_light


## Возвращает интенсивность пешеходного потока в диапазоне от 0.0 до 1.0.
func API_get_pedestrian_flow() -> float:
	return pedestrian_flow


## Возвращает уровень темноты из-за погоды в диапазоне от 0.0 до 1.0.
func API_get_weather_darkness() -> float:
	return weather_darkness


## Возвращает текущую нагрузку на электросеть в диапазоне от 0.0 до 1.0.
func API_get_grid_load() -> float:
	return grid_load


## Возвращает номинальную мощность фонаря.
func API_get_power() -> float:
	return power


## Возвращает площадь покрытия фонаря.
func API_get_coverage() -> float:
	return coverage


## Подготавливает фонарь к ходу и сбрасывает управляющие команды.
func prepare() -> void:
	ENV_turn_on = false
	ENV_brightness = 1.0


## Рассчитывает вклад фонаря в освещённость и энергопотребление за ход.
func process() -> CharacteristicsDiff:
	var diff := CharacteristicsDiff.new()

	if not ENV_turn_on:
		return diff

	var brightness := clampf(ENV_brightness, 0.0, 1.0)
	var darkness := clampf(
		1.0 - ambient_light + weather_darkness * 0.3,
		0.0,
		1.0
	)

	var wear_penalty := 1.0 + (1.0 - condition) * 0.25

	diff.illumination += (
		brightness
		* efficiency
		* condition
		* coverage
		* darkness
	)
	diff.energy_consumption += power * brightness * wear_penalty

	return diff


## Возвращает отображаемое название объекта.
func name() -> String:
	return "Уличный фонарь"


## Возвращает краткое описание объекта.
func description() -> String:
	return "Освещает участок улицы и потребляет энергию"
