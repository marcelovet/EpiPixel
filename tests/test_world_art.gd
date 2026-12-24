extends TestCase
## Atlas de pixel art e escolha do desenho de cada indivíduo e lugar.

const DB32 := ["222034", "45283c", "663931", "8f563b", "df7126", "d9a066", "eec39a", "fbf236", "99e550", "6abe30", "37946e",
	"4b692f", "524b24", "323c39", "3f3f74", "306082", "5b6ee1", "639bff", "5fcde4", "cbdbfc", "ffffff", "9badb7", "847e87",
	"696a6a", "595652", "76428a", "ac3232", "d95763", "d77bba", "8f974a", "8a6f30", "000000"]


func test_atlas_uses_only_the_palette() -> void:
	var img := WorldArt.atlas_image()
	assert_eq(img.get_size(), Vector2i(128, 128))
	var strange := {}
	for y in 128:
		for x in 128:
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and not c.to_html(false) in DB32:
				strange[c.to_html()] = true
	assert_eq(strange.keys(), [], "cores fora da DB32")


func test_no_empty_frames() -> void:
	var img := WorldArt.atlas_image()
	for look: String in WorldArt.LOOKS:
		for variant in WorldArt.LOOKS[look].size():
			for frame in WorldArt.FRAMES:
				var region := WorldArt.frame_region(look, variant, frame)
				assert_true(img.get_region(Rect2i(region)).get_used_rect().has_area(), "%s %d %d" % [look, variant, frame])
	for kind: String in WorldArt.PLACES:
		assert_true(img.get_region(WorldArt.PLACES[kind]).get_used_rect().size == Vector2i(24, 24), kind)


func test_look_of_each_species() -> void:
	var config := AbmConfig.new()
	assert_eq(WorldArt.look_for("human", config.profile(0)), "human")
	assert_eq(WorldArt.look_for("cattle", config.profile(0)), "cattle")
	assert_eq(WorldArt.look_for("", config.profile(0)), "human", "genérico no campo aberto")
	assert_eq(WorldArt.look_for("desconhecida", config.profile(0)), "human", "espécie sem desenho próprio")
	for pair in [[AbmConfig.Movement.CONFINED, "cattle"], [AbmConfig.Movement.HERD, "cattle"],
			[AbmConfig.Movement.TERRITORY, "dog"], [AbmConfig.Movement.NOCTURNAL, "wildlife"]]:
		config.movement = pair[0]
		assert_eq(WorldArt.look_for("", config.profile(0)), pair[1])


func test_frames_follow_the_movement() -> void:
	assert_true(WorldArt.frame_at(false, 3.7, 5) < 2, "parado")
	var seen := {}
	for k in 40:
		var f := WorldArt.frame_at(true, 0.1 * k * 5, 0)
		assert_true(f >= 2 and f < WorldArt.FRAMES, "andando")
		seen[f] = true
	assert_eq(seen.size(), 4, "passa pelos quatro quadros")


func test_ground_covers_every_map() -> void:
	for path in WorldMap.list_files():
		var map := WorldMap.load_file(path)
		var img := WorldArt.bake_ground(map, Vector2(1024, 576), 1024.0 / map.width)
		assert_eq(img.get_size(), Vector2i(1024, 576), map.id)
		assert_true(not img.detect_alpha(), "sem buracos: " + map.id)
	assert_eq(WorldArt.bake_ground(null, Vector2(1024, 576), 32.0).get_size(), Vector2i(1024, 576), "campo aberto")
