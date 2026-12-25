extends SceneTree
## Escreve num arquivo só as licenças que acompanham os programas.
## Uso: godot --headless --path . -s res://tools/licencas.gd -- caminho/LICENCAS.txt


func _init() -> void:
	var parts: PackedStringArray = [
		"EPIPIXEL (código / code)\n\n" + FileAccess.get_file_as_string("res://LICENSE"),
		"EPIPIXEL (arte e textos / art and texts)\n\nCC BY 4.0 - https://creativecommons.org/licenses/by/4.0/",
		"DEJAVU SANS\n\n" + FileAccess.get_file_as_string("res://assets/fontes/DejaVuSans-LICENSE.txt"),
		"GODOT ENGINE\n\n" + Engine.get_license_text(),
	]
	var used := PackedStringArray()
	for item: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in item["parts"]:
			used.append("%s\n  (c) %s\n  %s" % [item["name"], "\n  (c) ".join(part["copyright"]), part["license"]])
	parts.append("COMPONENTES DO GODOT / GODOT COMPONENTS\n\n" + "\n\n".join(used))
	var licenses := Engine.get_license_info()
	for id: String in licenses:
		parts.append(id + "\n\n" + licenses[id])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(("\n\n" + "=".repeat(72) + "\n\n").join(parts) + "\n")
	quit()
