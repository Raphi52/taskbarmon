## Passage d'une équipe-fantôme sur la bande (scenes/bande.tscn, scripts/croisement/croisement.gd), sans Steam : les
## équipes d'exemple du service local entrent par la droite, le duel se joue, la récompense tombe, le classement des
## amis s'affiche, puis elles traversent jusqu'au bord gauche et l'équipe retourne au travail.
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const Croisement := preload("res://scripts/croisement/croisement.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const IMAGE := 1.0 / 15.0
const LARGEUR := 1920

var _bande: Node2D = null


func _monter() -> Jeu:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tests/sauvegarde.json"))
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	var jeu: Jeu = _bande.get_node("Jeu") as Jeu
	jeu._sur_place_changee(Vector2i(LARGEUR, Bande.HAUTEUR))  # sans écran, la zone utile n'a pas de taille
	return jeu


func _demonter() -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(_bande)
	_bande.free()


## Une image : les fantômes et l'équipe marchent, puis le croisement avance.
func _image(jeu: Jeu) -> void:
	var croisement: Croisement = jeu.croisement as Croisement
	for visuel: CreatureJeu in croisement.visuels:
		visuel._process(IMAGE)
	for enfant: Node in _bande.get_node("Creatures").get_children():
		if enfant is CreatureJeu:
			(enfant as CreatureJeu)._process(IMAGE)
	croisement.avancer(IMAGE)


func _jouer_jusqu_a(jeu: Jeu, phase: Croisement.Phase, secondes_max: float) -> float:
	var croisement: Croisement = jeu.croisement as Croisement
	var images: int = 0
	while croisement.phase != phase and images * IMAGE < secondes_max:
		_image(jeu)
		images += 1
	return images * IMAGE


func test_sans_steam_les_equipes_d_exemple_sont_la() -> void:
	var jeu: Jeu = _monter()
	var croisement: Croisement = jeu.croisement as Croisement
	verifier(croisement != null, "le croisement est sur la bande")
	var service: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"ServiceEnLigne")
	verifier_egal(service.get("mode"), "local", "sans Steam")
	verifier(croisement.fantomes.size() >= 2, "équipes d'exemple reçues du service : %d" % croisement.fantomes.size())
	for fantome: Dictionary in croisement.fantomes:
		verifier(str(fantome["nom"]) != "" and not (fantome["equipe"] as Array).is_empty(), "un nom et une équipe")
	var moi: Array[Dictionary] = croisement.classement.filter(func(l: Dictionary) -> bool: return bool(l["moi"]))
	verifier_egal(moi.size(), 1, "le joueur est dans le classement des amis")
	verifier_egal(croisement.classement.size(), croisement.fantomes.size() + 1, "les amis et le joueur")
	for i: int in croisement.classement.size():
		verifier_egal(int(croisement.classement[i]["rang"]), i + 1, "rangs dans l'ordre")
		if i > 0:
			verifier(int(croisement.classement[i - 1]["score"]) >= int(croisement.classement[i]["score"]), "scores décroissants")
	_demonter()


func test_un_fantome_traverse_la_bande_et_le_duel_donne_sa_recompense() -> void:
	var jeu: Jeu = _monter()
	verifier(jeu.partie.choisir_aventuriers([3]), "le champion 1 est résident et peut rejoindre la rencontre")
	var croisement: Croisement = jeu.croisement as Croisement
	var duels: Array[Dictionary] = []
	croisement.duel_joue.connect(func(r: Dictionary, gains: Dictionary) -> void: duels.append({"r": r, "gains": gains}))
	var finis: Array[int] = [0]
	croisement.passage_fini.connect(func() -> void: finis[0] += 1)
	verifier(croisement.commencer_passage(), "une équipe-fantôme entre")
	var nom: String = str(croisement.ami["nom"])
	verifier_egal(croisement.visuels.size(), (croisement.ami["equipe"] as Array).size(), "toute son équipe")
	for visuel: CreatureJeu in croisement.visuels:
		verifier(visuel.position.x > LARGEUR, "elle entre par la droite, hors de la bande")
		verifier(visuel.modulate.a < 1.0, "voile de fantôme")
	var zones: Array[Vector2] = croisement.intervalles_clic()
	verifier_egal(zones.size(), croisement.visuels.size() + 1, "seuls les fantômes et le nom de l'ami sont visibles")
	var ressources: Dictionary = jeu.partie.ressources.duplicate()
	# Une naissance réaffecte les postes pendant le passage (film du mode démo, éclosion à 6 s) : le jeu ne doit pas
	# rappeler au travail les créatures parties à la rencontre.
	jeu.partie.postes_changes.emit()

	var arrivee: float = _jouer_jusqu_a(jeu, Croisement.Phase.DUEL, 40.0)
	verifier_egal(croisement.phase, Croisement.Phase.DUEL, "arrivée au point de rencontre en %.1f s" % arrivee)
	var rencontre: float = croisement.point_rencontre()
	verifier(croisement.visuels[0].position.x > rencontre and croisement.visuels[0].position.x < rencontre + 40.0,
		"le fantôme de tête s'arrête à droite du point de rencontre")
	var champion: CreatureJeu = jeu.visuel(int(Croisement.EquipeFantome.choisir(jeu.partie.creatures)[0]["uid"]))
	verifier(champion != null and champion.position.x < rencontre and champion.position.x > rencontre - 40.0,
		"la meilleure créature du joueur lui fait face")
	var bandeau: Vector2 = croisement._bandeau()
	verifier(bandeau.x < rencontre and bandeau.y > rencontre, "le bandeau du duel est au-dessus de la rencontre")

	_jouer_jusqu_a(jeu, Croisement.Phase.RESULTAT, 10.0)
	verifier_egal(duels.size(), 1, "un duel joué, sans clic")
	if duels.size() == 1:
		var attendu: Dictionary = Croisement.Duel.jouer(Croisement.EquipeFantome.resumer(jeu.partie.creatures),
			croisement.ami["equipe"], croisement.reglages["duel"], 10)
		verifier_egal(duels[0]["r"], attendu, "le duel de la bande est celui des règles (déterministe)")
		var gains: Dictionary = duels[0]["gains"]
		verifier(not gains.is_empty(), "une petite récompense")
		# La partie n'avance pas dans ce test (seul le croisement avance) : la récompense est le seul gain.
		for ressource: String in gains:
			verifier_egal(float(jeu.partie.ressources[ressource]), float(ressources.get(ressource, 0.0)) + float(gains[ressource]),
				"%s versée à la partie" % ressource)
	verifier(croisement._bandeau().y > croisement._bandeau().x, "le résultat s'affiche")

	_jouer_jusqu_a(jeu, Croisement.Phase.DEPART, 15.0)
	verifier_egal(croisement.phase, Croisement.Phase.DEPART, "les fantômes repartent")
	if champion != null:
		verifier(not champion._guidee, "l'équipe retourne au travail")
	var queue: CreatureJeu = croisement.visuels[-1]
	_jouer_jusqu_a(jeu, Croisement.Phase.ATTENTE, 40.0)
	verifier_egal(finis[0], 1, "traversée finie")
	# fix-ok: un défaut réinjecté (fantômes qui ne repartent pas) laissait ce test vert : elles disparaissaient sur place.
	verifier(queue.position.x < 0.0, "même le dernier fantôme a traversé jusqu'au bord gauche (x = %d)" % int(queue.position.x))
	verifier(croisement.visuels.is_empty(), "plus de fantôme sur la bande")
	verifier(croisement.intervalles_clic().is_empty(), "aucune zone réservée après le passage")
	var prochain: bool = croisement.commencer_passage()
	verifier(prochain and str(croisement.ami["nom"]) != nom, "l'ami suivant passera la prochaine fois")
	_demonter()


func test_un_passage_vient_tout_seul_de_temps_en_temps() -> void:
	var jeu: Jeu = _monter()
	var croisement: Croisement = jeu.croisement as Croisement
	verifier(not croisement.demo, "partie normale")
	var regles: Dictionary = croisement.reglages["passage"]
	verifier(croisement.prochain_passage >= float(regles["intervalle_min_minutes"]) * 60.0
		and croisement.prochain_passage <= float(regles["intervalle_max_minutes"]) * 60.0,
		"premier passage dans %.0f min" % (croisement.prochain_passage / 60.0))
	croisement.avancer(croisement.prochain_passage - 1.0)
	verifier_egal(croisement.phase, Croisement.Phase.ATTENTE, "pas avant l'heure")
	croisement.avancer(1.5)
	verifier_egal(croisement.phase, Croisement.Phase.ARRIVEE, "puis l'équipe-fantôme entre, sans clic")
	_demonter()


func test_clic_droit_sur_la_patte_pour_le_classement_des_amis() -> void:
	var jeu: Jeu = _monter()
	var croisement: Croisement = jeu.croisement as Croisement
	_bande.place_changee.emit(Vector2i(LARGEUR, Bande.HAUTEUR))
	var ui := _bande.get_node("Interface") as Interface
	verifier(croisement.intervalles_clic().is_empty(), "aucun bouton de classement permanent")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = Vector2(LARGEUR - 94, Bande.SOL - 10.0)
	_bande.get_viewport().push_input(clic, true)
	verifier(not croisement.bandeau.scores.has_area(), "l'ancien emplacement n'ouvre plus le classement")
	clic.button_index = MOUSE_BUTTON_RIGHT
	clic.position = ui.centre_du_bouton()
	_bande.get_viewport().push_input(clic, true)
	verifier(not ui.panneau_ouvert(), "pas de panneau d'équipe au clic droit")
	var zones: Array[Vector2] = croisement.intervalles_clic()
	verifier_egal(zones.size(), 1, "seul le classement est visible")
	if zones.size() == 1:
		verifier(zones[0].y <= jeu.affichage.position.x and zones[0].y - zones[0].x > 60.0, "le classement reste au village")
	croisement.avancer(Croisement.CLASSEMENT_AU_CLIC + 0.1)
	verifier(croisement.intervalles_clic().is_empty(), "puis se referme tout seul")
	_demonter()


func test_les_textes_du_croisement_existent_en_trois_langues() -> void:
	var avant: String = TranslationServer.get_locale()
	for code: String in Croisement.Langues.CODES:
		Croisement.Langues.choisir(code)
		for cle: String in ["CROISEMENT_VICTOIRE", "CROISEMENT_EGALITE", "CROISEMENT_DEFAITE", "CROISEMENT_TOI"]:
			var rendu: String = Croisement.texte(cle)
			verifier(rendu != "" and rendu != cle, "%s en %s : « %s »" % [cle, code, rendu])
	TranslationServer.set_locale(avant)
