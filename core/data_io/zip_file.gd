class_name ZipFile
extends RefCounted
## Grava e lê textos num arquivo ZIP.

## Bem acima de qualquer exportação do jogo.
const MAX_ZIP_BYTES := 100000000
## Formato do índice (PKWARE APPNOTE, 4.3.12 e 4.3.16).
const ENTRY_SIGNATURE := 0x02014b50
const ENTRY_SIZE := 46
const END_SIGNATURE := 0x06054b50
const END_SIZE := 22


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


## O texto de um arquivo do ZIP; "" se não der para ler ou se passar de `max_bytes`. O
## `ZIPReader` reserva a memória que o índice declara, por isso o tamanho é conferido antes.
static func read_text(path: String, name: String, max_bytes: int) -> String:
	var size := declared_size(path, name)
	if size < 0 or size > max_bytes:
		return ""
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return ""
	var text := reader.read_file(name).get_string_from_utf8()
	reader.close()
	return text


## Tamanho descomprimido que o índice do ZIP declara para `name`; -1 se não estiver nele.
static func declared_size(path: String, name: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_ZIP_BYTES:
		return -1
	var bytes := file.get_buffer(file.get_length())
	var at := index_entry(bytes, name)
	return bytes.decode_u32(at + 24) if at >= 0 else -1


## Posição da entrada de `name` no índice, que fica no fim do ZIP; -1 se não houver ou se o
## índice for ilegível.
static func index_entry(bytes: PackedByteArray, name: String) -> int:
	var end := bytes.size() - END_SIZE
	while end >= 0 and bytes.decode_u32(end) != END_SIGNATURE:
		end -= 1
	if end < 0:
		return -1
	var at := bytes.decode_u32(end + 16)
	for i in bytes.decode_u16(end + 10):
		if at + ENTRY_SIZE > end or bytes.decode_u32(at) != ENTRY_SIGNATURE:
			return -1
		var name_size := bytes.decode_u16(at + 28)
		if bytes.slice(at + ENTRY_SIZE, at + ENTRY_SIZE + name_size) == name.to_utf8_buffer():
			return at
		at += ENTRY_SIZE + name_size + bytes.decode_u16(at + 30) + bytes.decode_u16(at + 32)
	return -1
