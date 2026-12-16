## Scène principale et dessin des créatures par le code (scenes/bande.tscn, scripts/creature_provisoire.gd).
## Les vraies créatures du jeu (scripts/jeu/creature_jeu.gd) en héritent : tests/jeu/test_jeu_sur_la_bande.gd.
extends "res://tests/cas_de_test.gd"

const CreatureProvisoire := preload("res://scripts/creature_provisoire.gd")


func test_la_scene_principale_porte_la_boucle_de_jeu_et_plus_de_creature_provisoire() -> void:
	verifier_egal(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/demarrage.tscn", "première scène")
	var bande: Node = (load(preload("res://scripts/demarrage.gd").JEU) as PackedScene).instantiate()
	verifier(bande.get_node_or_null("Jeu") != null, "la boucle de jeu est sur la bande")
	verifier_egal(bande.get_node("Creatures").get_child_count(), 0, "plus de créature posée à la main : le jeu met les siennes")
	bande.free()


func test_une_creature_marche_puis_travaille_sans_sortir_de_la_bande() -> void:
	var creature: CreatureProvisoire = CreatureProvisoire.new()
	creature.graine = 5
	creature.position = Vector2(200, 0)
	creature._ready()
	creature.borner(40.0, 400.0, 58.0)
	var depart: Vector2 = creature.position
	var a_travaille: bool = false
	var angles: Dictionary = {}
	for i: int in 600:  # 40 s à 15 images par seconde
		creature._process(1.0 / 15.0)
		verifier(creature.position.x >= 40.0 and creature.position.x <= 400.0, "reste dans ses bornes")
		if creature._etat == CreatureProvisoire.Etat.TRAVAIL:
			a_travaille = true
			angles[snappedf(creature._angle_outil, 0.1)] = true
	verifier(creature.position != depart or a_travaille, "elle a bougé")
	verifier(a_travaille, "elle s'arrête pour travailler")
	verifier(angles.size() >= 5, "l'outil bouge pendant le travail (%d angles)" % angles.size())
	verifier_egal(creature.position.y, 58.0, "posée sur le sol de la bande")
	creature.free()


func test_l_animation_de_marche_rebondit_et_s_etire() -> void:
	var creature: CreatureProvisoire = CreatureProvisoire.new()
	creature._ready()
	creature.borner(40.0, 1000.0, 58.0)
	creature._cible_x = 1000.0
	var sauts: Array[float] = []
	var etirements: Array[float] = []
	for i: int in 30:
		creature._process(1.0 / 15.0)
		sauts.append(creature._saut)
		etirements.append(creature._etirement.y)
	verifier(sauts.max() > 3.0 and sauts.min() < 1.0, "rebond : %s à %s px" % [sauts.min(), sauts.max()])
	verifier(etirements.max() - etirements.min() > 0.1, "étirement visible")
	creature.free()


func test_un_clic_donne_un_coup_de_pouce() -> void:
	var creature: CreatureProvisoire = CreatureProvisoire.new()
	creature._ready()
	creature.borner(40.0, 400.0, 58.0)
	verifier(creature.contient(creature.position + Vector2(10, -20)), "clic sur la créature")
	verifier(not creature.contient(creature.position + Vector2(60, -20)), "clic à côté")
	creature.coup_de_pouce()
	creature._process(0.3)
	verifier(creature._saut > 5.0, "petit saut de joie")
	creature.free()
