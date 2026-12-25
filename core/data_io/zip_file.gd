class_name ZipFile
extends RefCounted
## Grava e lê textos num arquivo ZIP.


static func write(path: String, files: Dictionary) -> Error:
	var packer := ZIPPacker.new()
	var err := packer.open(path)
	if err != OK:
		return err
	for name: String in files:
		for step: Callable in [packer.start_file.bind(name), packer.write_file.bind((files[name] as String).to_utf8_buffer()),
				packer.close_file]:
			err = step.call()
			if err != OK:
				packer.close()
				return err
	return packer.close()


## O texto de um arquivo do ZIP; "" se não der para ler.
static func read_text(path: String, name: String) -> String:
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return ""
	var text := reader.read_file(name).get_string_from_utf8() if reader.file_exists(name) else ""
	reader.close()
	return text
