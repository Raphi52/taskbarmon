## Service en ligne (scripts/en_ligne/service_en_ligne.gd, autoload ServiceEnLigne) : faux local sans Steam.
extends "res://tests/cas_de_test.gd"

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")


func test_le_service_est_un_autoload_du_projet() -> void:
	verifier_egal(ProjectSettings.get_setting("autoload/ServiceEnLigne"), "*res://scripts/en_ligne/service_en_ligne.gd", "déclaré dans project.godot")
	var arbre: SceneTree = Engine.get_main_loop() as SceneTree
	verifier(arbre.root.get_node_or_null(^"ServiceEnLigne") != null, "présent dans l'arbre au lancement")


func test_le_faux_local_tire_avec_une_petite_chance() -> void:
	var service: Service = Service.new()
	verifier(service.chance_faux_local > 0.0 and service.chance_faux_local <= 0.1, "petite chance (%.3f)" % service.chance_faux_local)
	service.regler_graine(8)
	var recues: Array[Array] = []
	service.rare_obtenue.connect(func(espece: String, variante: int) -> void: recues.append([espece, variante]))
	for i: int in 4000:
		service.demander_tirage_rare()
	verifier_egal(service.tirages_demandes, 4000, "tirages comptés")
	var taux: float = recues.size() / 4000.0
	verifier(absf(taux - service.chance_faux_local) < 0.02, "taux %.3f pour une chance de %.3f" % [taux, service.chance_faux_local])
	var especes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/especes.json"))
	var ids: Array = (especes["especes"] as Array).map(func(e: Dictionary) -> String: return e["id"])
	for recue: Array in recues:
		verifier(ids.has(recue[0]), "espèce connue : %s" % recue[0])
		verifier(int(recue[1]) >= 1 and int(recue[1]) <= 3, "variante 1..3 : %d" % recue[1])
	service.free()


func test_chance_nulle_jamais_de_rare() -> void:
	var service: Service = Service.new()
	service.chance_faux_local = 0.0
	var recues: Array[int] = [0]
	service.rare_obtenue.connect(func(_e: String, _v: int) -> void: recues[0] += 1)
	for i: int in 500:
		service.demander_tirage_rare()
	verifier_egal(recues[0], 0, "aucune rare")
	service.free()
