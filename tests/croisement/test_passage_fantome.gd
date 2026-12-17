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
	effacer_partie_de_test()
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


func test_six_duels_gardent_les_cinq_derniers_meme_apres_chargement() -> void:
	var jeu := _monter()
	var c := jeu.croisement
	var p := jeu.partie
	var attendus := []
	for i: int in 6:
		verifier(c.commencer_passage(), "départ %d" % i)
		_jouer_jusqu_a(jeu, Croisement.Phase.DUEL, 40)
		var equipe := Croisement.EquipeFantome.resumer(p.creatures)
		p.creatures[0].niveau += 1
		p.ressources.recolte = p.reglages.plafond_stock - 0.25
		_jouer_jusqu_a(jeu, Croisement.Phase.RESULTAT, 40)
		verifier_egal(c.recompense.recolte, 0.25, "stock presque plein")
		attendus.push_front([c.ami.nom, equipe, c.ami.equipe.duplicate(true), c.resultat.vainqueur,
			c.resultat.manches.duplicate(true), c.recompense.duplicate()])
		c.recompense.clear()
		_jouer_jusqu_a(jeu, Croisement.Phase.ATTENTE, 60)
	verifier(c.commencer_passage(), "le passage suivant efface le résultat en direct")
	var chemin := "user://tests/duels.json"
	verifier(p.sauvegarder(chemin, 100.0), "duels sauvegardés")
	var relue := Jeu.Partie.new()
	relue.charger(chemin, 100.0)
	var donnees := relue.vers_dict()
	var historique: Array = donnees.get("duels", [])
	verifier_egal(historique.size(), 5, "cinq duels terminés dans la sauvegarde")
	for i: int in historique.size():
		var d: Dictionary = historique[i]
		verifier_egal([d.nom, d.joueur, d.fantome, d.vainqueur, d.manches, d.gains], attendus[i], "duel %d" % i)
	if historique.size() == 5:
		historique[0].manches[0].joueur = 99
		historique[1].fantome[0].espece = "inconnue"
		historique[2].gains.recolte = "?"
		relue.depuis_dict(donnees)
		verifier_egal(relue.duels.entrees.size(), 2, "seules les archives abîmées sont écartées")
	donnees.erase("duels")
	relue.depuis_dict(donnees)
	verifier(relue.duels.entrees.is_empty(), "ancienne sauvegarde sans duels")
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


func test_les_deux_equipes_suivent_la_vue_pendant_le_duel_et_le_retour() -> void:
	var jeu := _monter()
	verifier(jeu.partie.choisir_aventuriers([3]), "deux résidents au village")
	var ui := _bande.get_node("Interface") as Interface
	var c := jeu.croisement
	c._suivant = 1 # L’équipe locale de Plume comporte cinq visiteurs.
	ui.reglages.vue = "village"
	_bande.place_changee.emit(Vector2i(320, Bande.LIGNE))
	var resident := jeu.visuel(1)
	var taille_normale := resident.scale
	verifier(c.commencer_passage(), "arrivée de Plume")
	_jouer_jusqu_a(jeu, Croisement.Phase.DUEL, 10.0)
	verifier_egal(c.phase, Croisement.Phase.DUEL, "le duel a commencé")
	verifier_egal(c.visuels.size(), 5, "équipe complète")
	for vue: String in ["village", "aventure", "grand", "deux"]:
		ui.reglages.vue = vue
		var taille := Vector2i(320, 96 if vue == "deux" else 48)
		_bande.place_changee.emit(Vector2i(LARGEUR, Bande.HAUTEUR) if vue == "grand" else taille)
		c.avancer(0.0)
		for v: CreatureJeu in c.visuels:
			verifier(v.is_visible_in_tree() == (vue != "aventure"), "%s, visiteur %s à sa place" % [vue, v.espece_id])
		if vue != "aventure":
			verifier_egal(resident.scale, c.visuels[0].scale, "%s, les deux adversaires ont le même espace" % vue)
			verifier(resident.scale.x * CreatureJeu.HAUTEUR_IMAGE <= c._pas + 0.01, "portraits sans chevauchement")
	_jouer_jusqu_a(jeu, Croisement.Phase.DEPART, 20.0)
	verifier_egal(resident.scale, taille_normale, "le résident reprend sa taille en rejoignant le poste")
	_jouer_jusqu_a(jeu, Croisement.Phase.ATTENTE, 10.0)
	verifier(c.visuels.is_empty() and not resident._guidee, "retour normal au village")
	_demonter()


func test_un_classement_vide_repond_au_clic_droit() -> void:
	var jeu := _monter()
	var ui := _bande.get_node("Interface") as Interface
	var c := jeu.croisement
	var langue := TranslationServer.get_locale()
	ui.reglages.vue = "aventure"
	_bande.place_changee.emit(Vector2i(320, Bande.LIGNE))
	for code: String in Croisement.Langues.CODES:
		Croisement.Langues.choisir(code)
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_RIGHT
		clic.pressed = true
		clic.position = ui.centre_du_bouton()
		_bande.get_viewport().push_input(clic, true)
		c._sur_classement_recu([])
		c.avancer(0.1)
		var texte := Croisement.texte("CROISEMENT_SANS_SCORE")
		verifier(c.bandeau.scores.has_area() and Bande.cadre_jeu(320).encloses(c.bandeau.scores),
			code + " réponse visible au clic droit même sans score")
		verifier(c.bandeau.lignes.size() == 1 and c.bandeau.lignes[0].texte == texte and texte != "CROISEMENT_SANS_SCORE",
			code + " explication traduite")
		c.avancer(Croisement.CLASSEMENT_AU_CLIC)
		verifier(not c.bandeau.scores.has_area(), "fermeture automatique")
	TranslationServer.set_locale(langue)
	_demonter()


func test_gain_reel_d_un_duel_quand_les_stocks_sont_presque_pleins() -> void:
	var jeu := _monter()
	var c := jeu.croisement
	var p := jeu.partie
	var ui := _bande.get_node("Interface") as Interface
	ui.reglages.vue = "deux"
	_bande.place_changee.emit(Vector2i(320, 96))
	p.ressources.minerai = p.reglages.plafond_stock - 0.25
	p.ressources.recolte = p.reglages.plafond_stock - 0.003
	p.ressources.outils = p.reglages.plafond_stock - 1.5
	c.resultat = {"vainqueur": Croisement.Duel.VAINQUEUR_JOUEUR}
	var largeur := c._largeur_resultat()
	c._conclure()
	c.avancer(0.0)
	verifier_egal(c.recompense, {"minerai": 0.25, "recolte": 0.003, "outils": 1.5}, "gains plafonnés")
	var gains := c.recompense.values().map(Croisement._gain_duel)
	verifier_egal(gains, ["+0.25", "<0.01", "+1.50"], "même précision que dans le village")
	for gain: String in gains:
		largeur += c._largeur_texte(gain, 10) + 16
	verifier_egal(c.bandeau.passage.size.x, largeur, "la récompense réserve aussi la place des décimales")
	verifier(Bande.cadre_jeu(320).encloses(c.bandeau.passage), "la victoire tient dans le village")
	_demonter()


func test_les_textes_du_croisement_existent_en_trois_langues() -> void:
	var avant: String = TranslationServer.get_locale()
	for code: String in Croisement.Langues.CODES:
		Croisement.Langues.choisir(code)
		for cle: String in ["CROISEMENT_VICTOIRE", "CROISEMENT_EGALITE", "CROISEMENT_DEFAITE", "CROISEMENT_TOI"]:
			var rendu: String = Croisement.texte(cle)
			verifier(rendu != "" and rendu != cle, "%s en %s : « %s »" % [cle, code, rendu])
	TranslationServer.set_locale(avant)
