extends SceneTree
## Harness da análise geral: arquivo de experimento com `site` numérico escapa da validação (A35).
func _init() -> void:
	var s := Scenario.new("sir"); s.actions.append(Intervention.new(Intervention.Kind.MASK))
	for site in ["", 0]:
		var d: Dictionary = Scenario.decode(JSON.parse_string(s.to_json()))
		d["actions"][0]["efficacy"] = 50.0; d["actions"][0]["site"] = site
		var r := ExperimentFile.parse(JSON.stringify({"game": "EpiPixel", "format": 1, "scenario": d}))
		print("site=", var_to_str(site), " eficácia 50 -> erro='", r.error, "' eficácia lida=", r.actions[0].efficacy if not r.actions.is_empty() else "-")
	quit()
