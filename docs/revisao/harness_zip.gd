extends SceneTree
## Abre cada ZIP da pasta DIR como experimento e mostra o erro, o beta lido, o tempo e o pico de memória (acumulado).
## DIR=pasta godot --headless --path . -s docs/revisao/harness_zip.gd

func _initialize() -> void:
	var dir := OS.get_environment("DIR")
	for f in DirAccess.get_files_at(dir):
		var t := Time.get_ticks_msec()
		var s := ExperimentFile.read(dir.path_join(f))
		print("Z ", f, ": ", s.error if s.error != "" else "aberto, beta = %s" % s.values.get("beta"), "; ", Time.get_ticks_msec() - t,
			" ms; pico ", OS.get_static_memory_peak_usage() / 1000000, " MB")
	quit()
