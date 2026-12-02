## La boucle de jeu montée sur la bande (scenes/bande.tscn, scripts/jeu/jeu.gd) : vraies créatures aux postes,
## rare reçue du service en ligne et montrée, sauvage qui traverse et se fait attraper, caresse, zones visibles.
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const IMAGE := 1.0 / 15.0

var _bande: Node2D = null


func _monter() -> Jeu:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tests/sauvegarde.json"))
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	var jeu: Jeu = _bande.get_node("Jeu") as Jeu
	jeu._sur_place_changee(Vector2i(1920, Bande.HAUTEUR))  # sans écran, la zone utile n'a pas de taille
	return jeu


func _demonter() -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(_bande)
	_bande.free()


func _visuels() -> Array[CreatureJeu]:
	var liste: Array[CreatureJeu] = []
	for enfant: Node in _bande.get_node("Creatures").get_children():
		if enfant is CreatureJeu and not enfant.is_queued_for_deletion():
			liste.append(enfant as CreatureJeu)
	return liste


func test_les_vraies_creatures_travaillent_chacune_a_son_poste() -> void:
	var jeu: Jeu = _monter()
	verifier_egal(jeu.chemin_sauvegarde, "user://tests/sauvegarde.json", "le banc n'écrit jamais la partie du joueur")
	var visuels: Array[CreatureJeu] = _visuels()
	verifier_egal(visuels.size(), 3, "l'équipe de départ sur la bande")
	for v: CreatureJeu in visuels:
		var creature: Dictionary = jeu.partie.trouver(v.uid)
		verifier(jeu.partie.especes.has(v.espece_id), "espèce de especes.json : %s" % v.espece_id)
		verifier_egal(str(creature["poste"]), jeu.partie.metier(creature), "%s à son métier" % v.espece_id)
		var zone: Vector2 = jeu.zone_du_poste(str(creature["poste"]))
		verifier(v.position.x >= zone.x and v.position.x <= zone.y, "%s dans la zone de son poste" % v.espece_id)
	_demonter()


func test_postes_et_couveuse_sont_visibles_donc_dans_la_region_de_la_fenetre() -> void:
	var jeu: Jeu = _monter()
	var zones: Array[Vector2] = jeu.intervalles_clic()
	verifier_egal(zones.size(), jeu.partie.postes().size() + 1, "une zone par poste, plus la couveuse")
	_bande._rect_bande = Rect2i(0, 0, 1920, Bande.HAUTEUR)
	_bande._mettre_a_jour_clics()
	var polygone: PackedVector2Array = _bande.get_window().mouse_passthrough_polygon
	for x: float in [jeu.centre_du_poste("mine"), jeu.centre_du_poste("cuisine"), jeu.centre_couveuse()]:
		verifier(Geometry2D.is_point_in_polygon(Vector2(x + 0.5, 32.5), polygone), "x = %d dans la région" % int(x))
	_demonter()


func test_une_rare_recue_du_service_apparait_sur_la_bande() -> void:
	var jeu: Jeu = _monter()
	var service: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"ServiceEnLigne")
	service.emit_signal("rare_obtenue", "capioche", 2)
	var rares: Array[CreatureJeu] = _visuels().filter(func(v: CreatureJeu) -> bool: return v.variante == 2)
	verifier_egal(rares.size(), 1, "la rare est montrée")
	if rares.size() == 1:
		verifier_egal(rares[0].espece_id, "capioche", "l'espèce reçue")
		verifier(absf(rares[0].position.x - jeu.centre_couveuse()) < 1.0, "elle naît à la couveuse")
		var normale: Color = CreatureJeu.Apparence.de("capioche", "mine")["couleur"]
		verifier(not rares[0].couleur.is_equal_approx(normale), "teinte de la variante, pas la normale")
	_demonter()


func test_une_sauvage_traverse_et_l_equipe_l_attrape() -> void:
	var jeu: Jeu = _monter()
	jeu.partie.reglages["capture"]["chance_min"] = 1.0
	var avant: int = jeu.partie.creatures.size()
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 2})
	verifier(jeu._sauvage != null, "elle entre sur la bande")
	verifier_egal(jeu.intervalles_clic().size(), jeu.partie.postes().size() + 2, "elle est visible pendant sa traversée")
	var images: int = 0
	while jeu._sauvage != null and images < 15 * 60:
		jeu._sauvage._process(IMAGE)
		jeu._process(IMAGE)
		images += 1
	verifier(jeu._sauvage == null, "traversée finie en %.1f s" % (images * IMAGE))
	verifier_egal(jeu.partie.creatures.size(), avant + 1, "attrapée par l'équipe, sans objet lancé")
	verifier_egal(str(jeu.partie.creatures[-1]["espece"]), "ornisoc", "elle rejoint l'équipe")
	var nouvelle: Array[CreatureJeu] = _visuels().filter(func(v: CreatureJeu) -> bool: return v.espece_id == "ornisoc")
	verifier_egal(nouvelle.size(), 1, "et travaille sur la bande")
	_demonter()


func test_une_caresse_aide_la_creature() -> void:
	var jeu: Jeu = _monter()
	var v: CreatureJeu = _visuels()[0]
	var creature: Dictionary = jeu.partie.trouver(v.uid)
	var xp: float = float(creature["xp"])
	var niveau: int = int(creature["niveau"])
	v.coup_de_pouce()
	verifier(float(creature["xp"]) > xp or int(creature["niveau"]) > niveau, "un peu d'XP")
	verifier(v._joie > 0.0, "un saut de joie")
	_demonter()


func test_l_enregistrement_a_la_fermeture() -> void:
	_monter()
	_demonter()
	verifier(FileAccess.file_exists("user://tests/sauvegarde.json"), "partie écrite en quittant")
