## Service en ligne (scripts/en_ligne/service_en_ligne.gd, autoload ServiceEnLigne) : jeu local sans Steam.
extends "res://tests/cas_de_test.gd"

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")


func test_le_service_est_un_autoload_du_projet() -> void:
	verifier_egal(ProjectSettings.get_setting("autoload/ServiceEnLigne"), "*res://scripts/en_ligne/service_en_ligne.gd", "déclaré dans project.godot")
	var arbre: SceneTree = Engine.get_main_loop() as SceneTree
	verifier(arbre.root.get_node_or_null(^"ServiceEnLigne") != null, "présent dans l'arbre au lancement")


func test_sans_steam_aucune_simulation_en_partie_normale() -> void:
	var service := Service.new()
	verifier(not service.demander_tirage_espece("tricopaga", true) and not service.has_signal("rare_obtenue"),
		"aucun tirage d'œuf ni attribution de secours sans Steam")
	verifier(not service.demander_tirage_boss("tricopaga", true), "pas de tirage local")
	verifier_egal(service.tirages_demandes, 0, "aucune demande acceptée")
	verifier(not service.etat_inventaire().fiable, "aucune propriété présumée")
	service.free()


func test_liens_absents_sans_steam() -> void:
	var service := Service.new()
	for marche: bool in [true, false]:
		verifier_egal(service.lien_steam(marche), "", "aucun lien sans configuration vérifiée")
		verifier(not service.ouvrir_page(marche), "ouverture refusée")
	service.free()


func test_pas_de_creation_de_shiny_local_hors_demo_ou_banc() -> void:
	var p := preload("res://scripts/jeu/partie.gd").new()
	var simulation: bool = ProjectSettings.get_setting(Service.REGLAGE_SANS_STEAM)
	ProjectSettings.set_setting(Service.REGLAGE_SANS_STEAM, false)
	var refus := p.ajouter_rare("tricopaga", 1)
	ProjectSettings.set_setting(Service.REGLAGE_SANS_STEAM, simulation)
	verifier(refus.is_empty() and p.creatures.is_empty(), "aucune création dans une partie normale")
	p.demonstration = true
	var exemple := p.ajouter_rare("tricopaga", 1)
	verifier(exemple.demo and not p.steam.liee(exemple.uid), "exemple de démo sans objet")
	verifier(not p.sauvegarder("user://tests/demo-interdite.json", 10), "aucune sauvegarde de démo")
