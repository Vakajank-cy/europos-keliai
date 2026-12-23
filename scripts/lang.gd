extends Node
## Language: Lithuanian (the texts in the code), English (data/en.json) or Russian (data/ru.json).
## Switch with Lang.set_lang("en" / "lt" / "ru"); the choice is kept in user://settings.cfg.

const SETTINGS := "user://settings.cfg"
var lang := "lt"
var _tr: Translation


func _load_table(code: String) -> void:
	var t := Translation.new()
	t.locale = code
	var f := FileAccess.open("res://data/%s.json" % code, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			for k in d:
				# the table keeps "\n" as written in the code
				t.add_message(String(k).replace("\\n", "\n"), String(d[k]).replace("\\n", "\n"))
	TranslationServer.add_translation(t)
	if code == "en":
		_tr = t


## The game was called "Europos Keliai" before 9.4: bring the saves and settings over once.
func _bring_old_data() -> void:
	if FileAccess.file_exists("user://europos_keliai.cfg"):
		return
	var here := OS.get_user_data_dir()
	var old := here.get_base_dir().path_join("Europos Keliai")
	if old == here or not DirAccess.dir_exists_absolute(old):
		return
	for n in DirAccess.get_files_at(old):
		if n.ends_with(".cfg") and not FileAccess.file_exists("user://" + n):
			DirAccess.copy_absolute(old.path_join(n), here.path_join(n))


func _ready() -> void:
	_bring_old_data()
	_load_table("en")
	_load_table("ru")
	var cf := ConfigFile.new()
	var saved := ""
	if cf.load(SETTINGS) == OK:
		saved = str(cf.get_value("ui", "lang", ""))
	if saved == "":
		var sys := OS.get_locale_language()
		saved = "lt" if sys == "lt" else ("ru" if sys in ["ru", "uk", "be"] else "en")
	set_lang(saved, false)


var world                    # world_data, for city names
var _city_en := {}
var _city_ru := {}


## City, airport and port names in the chosen language (the ids stay the same).
func apply_city_names(w = null) -> void:
	if w != null:
		world = w
	if world == null:
		return
	if _city_en.is_empty():
		_city_en = _read_json("res://data/cities_en.json")
		_city_ru = _read_json("res://data/cities_ru.json")
	for list in [world.cities, world.airports, world.ports]:
		for c in list:
			if not c.has("name_lt"):
				c["name_lt"] = c["name"]
			if lang == "en":
				c["name"] = _city_en.get(c["id"], c["name_lt"])
			elif lang == "ru":
				c["name"] = _city_ru.get(c["id"], _city_en.get(c["id"], c["name_lt"]))
			else:
				c["name"] = c["name_lt"]


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			return d
	return {}


func set_lang(l: String, save := true) -> void:
	lang = l if l in ["lt", "en", "ru"] else "en"
	l = lang
	TranslationServer.set_locale(l)
	apply_city_names()
	if save:
		var cf := ConfigFile.new()
		cf.load(SETTINGS)
		cf.set_value("ui", "lang", l)
		cf.save(SETTINGS)


func en() -> bool:
	return lang == "en"


## Thousands separator: 12 345 in Lithuanian and Russian, 12,345 in English.
func sep() -> String:
	return "," if lang == "en" else " "


## The next language in the pause menu: lietuvių → English → русский → lietuvių.
func next_lang() -> String:
	return {"lt": "en", "en": "ru", "ru": "lt"}.get(lang, "lt")


## Names that come from game data (cargo, paint, vehicles, achievements).
func name(s: String) -> String:
	if s.begins_with("Keleiviai ("):
		return tr("Keleiviai (%d)") % int(s.get_slice("(", 1))
	return tr(s)
