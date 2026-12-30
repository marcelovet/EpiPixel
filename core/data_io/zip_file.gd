class_name ZipFile
extends RefCounted
## Grava e lê textos num arquivo ZIP.

## Bem acima de qualquer exportação do jogo.
const MAX_ZIP_BYTES := 100000000
## Formato do ZIP (PKWARE APPNOTE, 4.3.7, 4.3.12 e 4.3.16).
const LOCAL_SIGNATURE := 0x04034b50
const LOCAL_SIZE := 30
const STORED := 0
const DEFLATED := 8
## Maior bloco sem compressão do deflate (16 bits).
const MAX_BLOCK := 65535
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


## O texto de um arquivo do ZIP; "" se não der para ler ou se passar de `max_bytes`. Lê só a
## entrada conferida e só até o tamanho que ela declara. O `ZIPReader` do Godot não serve para
## arquivos de fora: ele compara nomes e índices de outro jeito e reserva o tamanho declarado.
static func read_text(path: String, name: String, max_bytes: int) -> String:
	var entry := _entry(path, name)
	if entry.is_empty() or entry.decode_u32(24) > max_bytes:
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(entry.decode_u32(42))
	var local := file.get_buffer(LOCAL_SIZE)
	if local.size() < LOCAL_SIZE or local.decode_u32(0) != LOCAL_SIGNATURE:
		return ""
	var start := file.get_position() + local.decode_u16(26) + local.decode_u16(28)
	var packed_size := entry.decode_u32(20)
	if packed_size > max_bytes or start + packed_size > file.get_length():
		return ""
	file.seek(start)
	return _unpack(file.get_buffer(packed_size), entry).get_string_from_utf8()


## Tamanho descomprimido que o índice do ZIP declara para `name`; -1 se não estiver nele ou se
## o índice for ilegível.
static func declared_size(path: String, name: String) -> int:
	var entry := _entry(path, name)
	return -1 if entry.is_empty() else entry.decode_u32(24)


## O Godot não descomprime o deflate puro do ZIP, só dentro de um gzip (RFC 1952), que leva os
## mesmos CRC e tamanho e é recusado se eles não conferirem. Dados sem compressão passam pelo
## mesmo caminho, em blocos literais do deflate, para também terem o CRC conferido.
static func _unpack(data: PackedByteArray, entry: PackedByteArray) -> PackedByteArray:
	var size := entry.decode_u32(24)
	var method := entry.decode_u16(10)
	if size == 0 or method != STORED and method != DEFLATED:
		return PackedByteArray()
	var gzip := PackedByteArray([0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 255])
	gzip.append_array(data if method == DEFLATED else _literal_blocks(data))
	return (gzip + entry.slice(16, 20) + entry.slice(24, 28)).decompress(size, FileAccess.COMPRESSION_GZIP)


## `data` como deflate sem compressão (RFC 1951, 3.2.4): cada bloco leva a marca de último, o
## tamanho e o complemento dele.
static func _literal_blocks(data: PackedByteArray) -> PackedByteArray:
	var blocks := PackedByteArray()
	for at in range(0, data.size(), MAX_BLOCK):
		var block := data.slice(at, at + MAX_BLOCK)
		var header := PackedByteArray([1 if at + MAX_BLOCK >= data.size() else 0, 0, 0, 0, 0])
		header.encode_u16(1, block.size())
		header.encode_u16(3, MAX_BLOCK - block.size())
		blocks.append_array(header + block)
	return blocks


## O registro de `name` no índice; vazio se não estiver nele. O índice tem de ser o comum e
## acabar no registro final: não há suporte a ZIP64 nem a dados antes do ZIP.
static func _entry(path: String, name: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_ZIP_BYTES:
		return PackedByteArray()
	var tail_start := maxi(0, file.get_length() - TAIL_SIZE)
	file.seek(tail_start)
	var tail := file.get_buffer(TAIL_SIZE)
	var end := _last(tail, END_SIGNATURE, tail.size() - END_SIZE)
	if end < 0 or _last(tail, ZIP64_LOCATOR_SIGNATURE, tail.size() - 4) >= 0:
		return PackedByteArray()
	var index_size := tail.decode_u32(end + 12)
	var index_start := tail.decode_u32(end + 16)
	if index_start + index_size != tail_start + end:
		return PackedByteArray()
	file.seek(index_start)
	return _find(file.get_buffer(index_size), tail.decode_u16(end + 10), name)


static func _find(index: PackedByteArray, entries: int, name: String) -> PackedByteArray:
	var at := 0
	for i in entries:
		if at + ENTRY_SIZE > index.size() or index.decode_u32(at) != ENTRY_SIGNATURE:
			return PackedByteArray()
		var name_size := index.decode_u16(at + 28)
		if index.slice(at + ENTRY_SIZE, at + ENTRY_SIZE + name_size) == name.to_utf8_buffer():
			return index.slice(at, at + ENTRY_SIZE)
		at += ENTRY_SIZE + name_size + index.decode_u16(at + 30) + index.decode_u16(at + 32)
	return PackedByteArray()


## Última posição de `signature`, procurando de `from` para trás; -1 se não houver.
static func _last(bytes: PackedByteArray, signature: int, from: int) -> int:
	while from >= 0 and bytes.decode_u32(from) != signature:
		from -= 1
	return from if from >= 0 else -1
