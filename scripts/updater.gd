extends Node
## Atnaujinimai iš GitHub Releases: patikrina kartą per dieną ir per pauzės meniu.
## Windows: atsisiunčia naują zip, išpakuoja RoadsOfEurope.exe, pakeičia save ir pasileidžia iš naujo.
## Kitur atidaro atsisiuntimo puslapį. Siunčiama tik užklausa viešai versijų informacijai.

const REPO := "Vakajank-cy/europos-keliai"
const STATE := "user://updater.cfg"

signal checked(info: Dictionary)
signal progress(text: String)

var info := {}          # {newer, latest, current, notes, page, asset}
var busy := false


func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "9.0"))


static func newer_than(a: String, b: String) -> bool:
	var pa := a.trim_prefix("v").split(".")
	var pb := b.trim_prefix("v").split(".")
	for i in 3:
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


static func notes_of(body: String) -> String:
	var out := PackedStringArray()
	for l in body.replace("\r", "").split("\n"):
		var t := l.strip_edges()
		if t.begins_with("#") and (t.to_lower().contains("download") or t.to_lower().contains("files")):
			break
		if t.begins_with("|"):
			continue
		out.append(l.replace("**", ""))
	return "\n".join(out).strip_edges().left(500)


## Should the game look by itself? (once a day)
func due() -> bool:
	var cf := ConfigFile.new()
	cf.load(STATE)
	return Time.get_unix_time_from_system() - float(cf.get_value("u", "last", 0.0)) > 20 * 3600


func check() -> void:
	if busy:
		return
	busy = true
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var api := OS.get_environment("EK_UPDATE_API")   # for tests: a local copy of the GitHub answer
	if api == "":
		api = "https://api.github.com/repos/%s/releases/latest" % REPO
	var err := http.request(api,
		PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: RoadsOfEurope-updater"]))
	if err != OK:
		_done(http, {"error": "request %d" % err})
		return
	var res: Array = await http.request_completed
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		_done(http, {"error": "GitHub %d" % res[1]})
		return
	var j = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if typeof(j) != TYPE_DICTIONARY:
		_done(http, {"error": "bad answer"})
		return
	var latest := str(j.get("tag_name", "")).trim_prefix("v")
	var asset := ""
	if OS.get_name() == "Windows" or OS.get_environment("EK_UPDATE_ANY_OS") == "1":
		for a in j.get("assets", []):
			if str(a.get("name", "")) == "RoadsOfEurope-Windows.zip":
				asset = str(a.get("browser_download_url", ""))
	var cf := ConfigFile.new()
	cf.load(STATE)
	cf.set_value("u", "last", Time.get_unix_time_from_system())
	cf.save(STATE)
	_done(http, {"newer": newer_than(latest, current_version()), "latest": latest, "current": current_version(),
		"notes": notes_of(str(j.get("body", ""))), "page": str(j.get("html_url", "")), "asset": asset})


func _done(http: HTTPRequest, i: Dictionary) -> void:
	http.queue_free()
	info = i
	busy = false
	checked.emit(i)


## Windows: download, unpack, swap the running .exe and start the new one.
func install() -> void:
	if info.get("asset", "") == "":
		OS.shell_open(info.get("page", "https://github.com/%s/releases/latest" % REPO))
		return
	busy = true
	var zip_path := OS.get_user_data_dir().path_join("update.zip")
	var http := HTTPRequest.new()
	http.download_file = zip_path
	http.timeout = 600.0
	add_child(http)
	progress.emit(tr("Atsisiunčiamas atnaujinimas…"))
	http.request(info["asset"], PackedStringArray(["User-Agent: RoadsOfEurope-updater"]))
	var res: Array = await http.request_completed
	http.queue_free()
	busy = false
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		progress.emit(tr("Nepavyko atsisiųsti atnaujinimo"))
		return
	var zr := ZIPReader.new()
	if zr.open(zip_path) != OK or not zr.get_files().has("RoadsOfEurope.exe"):
		progress.emit(tr("Nepavyko atsisiųsti atnaujinimo"))
		return
	var data := zr.read_file("RoadsOfEurope.exe")
	zr.close()
	DirAccess.remove_absolute(zip_path)
	var exe := OS.get_executable_path()
	var next := exe + ".new"
	var old := exe + ".old"
	var f := FileAccess.open(next, FileAccess.WRITE)
	if f == null:
		# the game folder cannot be written: open the download page instead
		OS.shell_open(info["page"])
		return
	f.store_buffer(data)
	f.close()
	DirAccess.remove_absolute(old)
	if DirAccess.rename_absolute(exe, old) != OK:
		OS.shell_open(info["page"])
		return
	if DirAccess.rename_absolute(next, exe) != OK:
		DirAccess.rename_absolute(old, exe)
		OS.shell_open(info["page"])
		return
	OS.create_process(exe, [])
	get_tree().quit()


## Old files left by the last update.
func cleanup() -> void:
	if OS.has_feature("editor"):
		return
	var exe := OS.get_executable_path()
	DirAccess.remove_absolute(exe + ".old")
	DirAccess.remove_absolute(exe + ".new")
