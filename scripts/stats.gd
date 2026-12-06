extends Control
class_name Stats

@onready var illumination_lbl: Label = $IlluminationLabel
@onready var traffic_jam_lbl: Label = $TrafficJamLabel
@onready var energy_consumption_lbl: Label = $EnergyConsuptionLabel
@onready var energy_generation_lbl: Label = $EnergyGenerationLabel
@onready var hour_lbl: Label = $HourLabel

func update() -> void:
	illumination_lbl.text = "Уровень освещения: " + str(GameProcess.illumination)
	traffic_jam_lbl.text = "Пробки: " + str(GameProcess.traffic_jam)
	energy_consumption_lbl.text = "Потребеления энергии: " + str(GameProcess.energy_consumption)
	energy_generation_lbl.text = "Генерация энергии: " + str(GameProcess.energy_generation)
	hour_lbl.text = "Время: " + str(GameProcess.hour)
