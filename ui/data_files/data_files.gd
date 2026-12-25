class_name DataFiles
extends Node
## Janelas de gravar dados e de abrir experimento. No navegador, gravar é baixar o ZIP.

signal experiment_opened(scenario: Scenario)

const README := "LEIA-ME.txt"
## O seletor de arquivos do Godot só vê as pastas internas da página; este é o do navegador.
const WEB_PICKER := """(done) => {
	const input = document.createElement('input');
	input.type = 'file';
	input.accept = '.zip,.json';
	input.onchange = async () => done(input.files[0].name, await input.files[0].arrayBuffer());
	input.click();
}"""

var _dialog: FileDialog
var _message: AcceptDialog
## Precisa ficar guardada enquanto o navegador puder chamá-la.
var _web_picked: JavaScriptObject


## `files`: nome → texto; `summary`: o que há nele, para a mensagem final.
func save(files: Dictionary, base_name: String, summary: String) -> void:
	var name := "%s_%s.zip" % [base_name, Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	if OS.has_feature("web"):
		var temp := "user://" + name
		if write(files, temp, summary):
			JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(temp), name, "application/zip")
			DirAccess.remove_absolute(temp)
		return
	_open_dialog(FileDialog.FILE_MODE_SAVE_FILE, PackedStringArray(["*.zip"]), func(path: String) -> void:
		write(files, path if path.get_extension().to_lower() == "zip" else path + ".zip", summary))
	_dialog.current_file = name


## Grava e diz o que aconteceu.
func write(files: Dictionary, path: String, summary: String) -> bool:
	var all := files.duplicate()
	all[README] = tr("EXPORT_README")
	var err := ZipFile.write(path, all)
	_say(tr("EXPORT_DONE") % [path.get_file(), summary] if err == OK else tr("EXPORT_FAILED") % error_string(err))
	return err == OK


func ask_experiment() -> void:
	if OS.has_feature("web"):
		_web_picked = JavaScriptBridge.create_callback(_open_web_file)
		JavaScriptBridge.eval("window.epipixelPick = " + WEB_PICKER, true)
		JavaScriptBridge.get_interface("window").epipixelPick(_web_picked)
		return
	_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, PackedStringArray(["*.zip", "*.json"]), open)


func open(path: String) -> void:
	var s := ExperimentFile.read(path)
	if s.error != "":
		_say(tr("OPEN_FAILED") % s.error)
		return
	experiment_opened.emit(s)
	if not ExperimentFile.made_here(path):
		_say(tr("OPEN_OTHER_SYSTEM"))


## `args`: nome do arquivo e conteúdo (ArrayBuffer).
func _open_web_file(args: Array) -> void:
	var temp := "user://aberto." + ("json" if str(args[0]).get_extension().to_lower() == "json" else "zip")
	var file := FileAccess.open(temp, FileAccess.WRITE)
	file.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(args[1]))
	file.close()
	open(temp)
	DirAccess.remove_absolute(temp)


func last_message() -> String:
	return _message.dialog_text if _message != null else ""


func _open_dialog(mode: FileDialog.FileMode, filters: PackedStringArray, on_pick: Callable) -> void:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.file_mode = mode
	_dialog.filters = filters
	_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	_dialog.file_selected.connect(on_pick)
	add_child(_dialog)
	_dialog.popup_centered_ratio(0.7)


func _say(text: String) -> void:
	if _message == null:
		_message = AcceptDialog.new()
		_message.title = tr("EXPORT_TITLE")
		_message.dialog_autowrap = true
		_message.min_size = Vector2i(460, 0)
		add_child(_message)
	_message.dialog_text = text
	if DisplayServer.get_name() != "headless":
		_message.popup_centered()
