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
const ZIP64_LOCATOR_SIGNATURE := 0x07064b50
## O registro final está nos últimos bytes: depois dele só cabe um comentário de 65535.
const TAIL_SIZE := END_SIZE + 65535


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


## Tamanho descomprimido que o índice do ZIP declara para `name`; -1 se não estiver nele ou se
## o índice for ilegível. O índice tem de ser o comum e acabar no registro final: o `ZIPReader`
## também aceita índices deslocados e ZIP64, e leria um tamanho diferente do conferido aqui.
static func declared_size(path: String, name: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_ZIP_BYTES:
		return -1
	var tail_start := maxi(0, file.get_length() - TAIL_SIZE)
	file.seek(tail_start)
	var tail := file.get_buffer(TAIL_SIZE)
	var end := _last(tail, END_SIGNATURE, tail.size() - END_SIZE)
	if end < 0 or _last(tail, ZIP64_LOCATOR_SIGNATURE, tail.size() - 4) >= 0:
		return -1
	var index_size := tail.decode_u32(end + 12)
	var index_start := tail.decode_u32(end + 16)
	if index_start + index_size != tail_start + end:
		return -1
	file.seek(index_start)
	return _size_in_index(file.get_buffer(index_size), tail.decode_u16(end + 10), name)


static func _size_in_index(index: PackedByteArray, entries: int, name: String) -> int:
	var at := 0
	for i in entries:
		if at + ENTRY_SIZE > index.size() or index.decode_u32(at) != ENTRY_SIGNATURE:
			return -1
		var name_size := index.decode_u16(at + 28)
		if index.slice(at + ENTRY_SIZE, at + ENTRY_SIZE + name_size) == name.to_utf8_buffer():
			return index.decode_u32(at + 24)
		at += ENTRY_SIZE + name_size + index.decode_u16(at + 30) + index.decode_u16(at + 32)
	return -1


## Última posição de `signature`, procurando de `from` para trás; -1 se não houver.
static func _last(bytes: PackedByteArray, signature: int, from: int) -> int:
	while from >= 0 and bytes.decode_u32(from) != signature:
		from -= 1
	return from if from >= 0 else -1
