extends Node

var objects: Array[ProgrammbleObject] = [
	preload("res://resources/street_lamp.tres"),
	preload("res://resources/crosswalk.tres"),
	preload("res://resources/intersection.tres")
]
@export var scripts: Dictionary[String, String]

var illumination: float = 0
var traffic_jam: float = 0
var energy_consumption: float = 0
var energy_generation: float = 0
var hour = 12

const TRAFFIC_BY_HOUR: Dictionary[int, int] = {
	0: 0,
	1: 0,
	2: 0,
	3: 0,
	4: 0,
	5: 0,
	6: 0,
	7: 2,
	8: 4,
	9: 3,
	10: 2,
	11: 2,
	12: 2,
	13: 2,
	14: 2,
	15: 2,
	16: 3,
	17: 5,
	18: 5,
	19: 3,
	20: 1,
	21: 1,
	22: 1,
	23: 1,
}

func get_lua_state():
	var lua := LuaState.new()
	lua.open_libraries() 
	lua.do_string("""
    __stop_requested = false
    __instruction_count = 0
    __instruction_limit = 10000  
    __check_interval = 500      
    
    debug.sethook(function()
        __instruction_count = __instruction_count + __check_interval
        if __stop_requested or __instruction_count > __instruction_limit then
			error("Script stopped: instruction limit exceeded", 0)
        end
	end, "", __check_interval)
""") # Ограничение максимального количества инструкций
	
	#var captured_output: Array[String] = []s

	#lua.globals["print"] = func(...args):
		#var parts: Array[String] = []
		#for arg in args:
			#parts.append(str(arg))
		#captured_output.append(" ".join(parts))
	return lua
	
func apply_diff(diff: CharacteristicsDiff) -> void:
	illumination += diff.illumination
	traffic_jam += diff.traffic_jam
	energy_consumption += diff.energy_consumption
	energy_generation += diff.energy_generation
	
func update() -> void:
	illumination = 0
	traffic_jam = TRAFFIC_BY_HOUR[hour]
	energy_consumption = 0
	energy_generation = 5_000

	for obj in objects:
		for i in range(obj.count):
			obj.prepare()
			
			
			var lua = get_lua_state()
			var player_code: String = scripts.get(obj.get_class(), "")
		
			obj.prepare_lua(lua)

			var result = lua.do_string(player_code)
			
			obj.process_diff(lua)
				
			apply_diff(obj.process_diff(lua))
	
	if energy_consumption > energy_generation:
		illumination = 0
		
	if hour > 18 or hour < 9:
		traffic_jam += 1 - illumination * 0.01
		
	hour += 1
	if hour >= 23:
		hour = 0
