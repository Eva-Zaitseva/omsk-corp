@abstract
extends Resource
class_name ProgrammbleObject


@export var count: int
@export var power: int 

const API_PREFIX: String = "API_"
const ENV_PREFIX: String = "ENV_"


var os_globals: Dictionary = {}

func set_os_globals() -> void:	
	os_globals["lol"] = func(...args): print("smoke")
	for method in get_script().get_script_method_list():
		var method_name: String = method["name"]
		
		if method_name.begins_with(API_PREFIX):
			os_globals[method_name.replace(API_PREFIX, "")] = func(...args): print(method_name)
	
	for property in get_script().get_script_property_list():
		var property_name: String = property["name"]
		
		if property_name.begins_with(ENV_PREFIX):
			os_globals[property_name.replace(ENV_PREFIX, "")] = get(property_name)
func get_help() -> String:
	var text: PackedStringArray = get_script().source_code.split("\n")
	
	var help_text = ""
	for index in range(len(text)):
		var line = text[index]
		if line.begins_with("##"):
			var next_line = text[index + 1]
			var words = next_line.split(" ")
			for word in words:
				if word.begins_with(API_PREFIX) or word.begins_with(ENV_PREFIX):
					help_text += "# " +  word.replace(API_PREFIX, "") + " - " + line.replace("## ", "") + "\n"
	return help_text
	
func get_os_globals(globals) -> void:
	for property in get_script().get_script_property_list():
		var property_name: String = property["name"]
		
		if property_name.begins_with(ENV_PREFIX):
			set(property_name, globals[property_name.replace(ENV_PREFIX, "")])


func prepare_lua(lua: LuaState) -> void:
	set_os_globals()
	for key in os_globals.keys():
		lua.globals[key] = os_globals[key]
	
	lua.globals["help"] = func(): lua.globals["print"].call(get_help())
	lua.globals["hour"] = GameProcess.hour
	
func process_diff(lua: LuaState) -> CharacteristicsDiff:
	get_os_globals(lua.globals)
	return process()

@abstract
func name() -> String

@abstract
func description() -> String

@abstract
func process() -> CharacteristicsDiff

@abstract
func prepare() -> void
