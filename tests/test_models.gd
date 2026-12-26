extends SceneTree
## Os modelos do Blender (assets/modelos/, Crafted): tudo o que o jogo procura
## pelo id existe, e as medidas que o código usa batem com as malhas.
##
## godot --headless --path . -s tests/test_models.gd

var _failures := 0


func _initialize() -> void:
	for tool in Catalog.tools():
		_check_model(Crafted.TOOLS + tool.id)
	for id: String in ["espada_enferrujada", "tocha_fincada"]:
		_check_model(Crafted.TOOLS + id)
	for recipe in Catalog.recipes():
		if recipe.drink:
			continue
		_check_model(Crafted.DISHES + recipe.model)
		_check(_box(Crafted.DISHES + recipe.model).position.y > -0.01, recipe.id + ": o prato fica em cima da mesa")
	for id: String in ["caneca", "espuma", "xicara", "cha"]:
		_check_model(Crafted.DISHES + id)
	for ingredient in Catalog.ingredients():
		_check_model(Crafted.ITEMS + ingredient.id)
	for mineral in Catalog.minerals():
		_check_model(Crafted.ITEMS + mineral.id)
	for armor in Catalog.armors():
		if armor.slot != ArmorData.Slot.SHIELD:
			_check_model(Crafted.ITEMS + armor.id)
	_check_model(Crafted.ITEMS + "receita")
	_check(absf(_box(Crafted.TOOLS + "vara_de_pesca").end.y - WildModels.ROD_TIP.y) < 0.03, "a linha sai da ponta da vara")
	_check(absf(_box(Crafted.TOOLS + "flecha_de_ferro").position.z + 0.4) < 0.03, "a ponta da flecha fica em z = -0.4")
	for id: String in ["arco_de_caca", "arco_de_bronze", "arco_de_ferro", "arco_de_prata"]:
		var tip: Vector3 = WildBow.TIPS[Catalog.tool(id).look]
		_check(_box(Crafted.TOOLS + id).grow(0.01).has_point(tip), id + ": a corda se prende na ponta da madeira")
	print("Modelos: %s" % ("tudo certo" if _failures == 0 else "%d falha(s)" % _failures))
	quit(0 if _failures == 0 else 1)


func _box(path: String) -> AABB:
	var mesh := Crafted.mesh(path)
	return mesh.get_aabb() if mesh != null else AABB()


func _check_model(path: String) -> void:
	_check(ResourceLoader.exists(Crafted.DIR + path + ".glb"), path + " existe")
	var mesh := Crafted.mesh(path)
	if mesh == null:
		return
	_check(mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0, path + " tem a cor nos vértices")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FALHOU: ", what)
