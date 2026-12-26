## Sauvages : première visite à 90 s de jeu ouvert, puis toutes les 20 à 40 min.
## L'équipe tente la capture seule avec une chance qui suit sa force, sans objet lancé.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func test_premiere_sauvage_a_90_secondes_de_jeu_ouvert_meme_apres_reprise() -> void:
	var partie := Partie.new()
	DepartTrio.nouvelle(partie)
	var vues: Array[Dictionary] = []
	partie.sauvage_apparue.connect(func(s: Dictionary) -> void: vues.append(s))
	partie.avancer(45.0, true)
	partie.depuis_dict(partie.vers_dict())
	partie.avancer(3600.0, false)
	partie.avancer(44.0, true)
	verifier(vues.is_empty(), "aucune visite à 89 secondes de jeu ouvert")
	partie.avancer(1.0, true)
	verifier_egal(vues.size(), 1, "une seule sauvage à 90 secondes")
	var suite := partie.prochain_sauvage
	verifier(suite >= 1200.0 and suite <= 2400.0, "la suivante attend 20 à 40 minutes")
	partie.depuis_dict(partie.vers_dict())
	verifier_egal(partie.prochain_sauvage, suite, "recharger ne redonne pas la visite de départ")


func test_une_sauvage_toutes_les_20_a_40_minutes_de_jeu_ouvert() -> void:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 2
	DepartTrio.nouvelle(partie)
	var regles: Dictionary = partie.reglages["sauvages"]
	verifier_egal([float(regles["intervalle_min_minutes"]), float(regles["intervalle_max_minutes"])], [20.0, 40.0], "réglage par défaut")
	for i: int in 200:
		partie.programmer_sauvage()
		verifier(partie.prochain_sauvage >= 20.0 * 60.0 and partie.prochain_sauvage <= 40.0 * 60.0,
			"intervalle %.0f s dans 20-40 min" % partie.prochain_sauvage)
	var vues: Array[Dictionary] = []
	partie.sauvage_apparue.connect(func(s: Dictionary) -> void: vues.append(s))
	partie.prochain_sauvage = 20.0 * 60.0
	var temps: float = 0.0
	var premiere: float = -1.0
	while temps < 4.0 * 3600.0:
		partie.avancer(10.0, true)
		temps += 10.0
		if premiere < 0.0 and not vues.is_empty():
			premiere = temps
	verifier_egal(premiere, 20.0 * 60.0, "la première passe à l'heure prévue")
	verifier(vues.size() >= 6 and vues.size() <= 12, "4 h de jeu ouvert : %d sauvages (6 à 12 attendues)" % vues.size())
	for sauvage: Dictionary in vues:
		verifier(partie.especes.has(str(sauvage["espece"])), "espèce de especes.json : %s" % sauvage["espece"])
		verifier(int(sauvage["niveau"]) >= 1, "niveau au moins 1")


func test_la_chance_suit_la_force_de_l_equipe_et_reste_bornee() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	var regles: Dictionary = partie.reglages["capture"]
	var faible: float = partie.chance_capture(5)
	for creature: Dictionary in partie.creatures:
		creature["niveau"] = 8
	var forte: float = partie.chance_capture(5)
	verifier(forte > faible, "équipe plus forte, chance plus grande (%.2f > %.2f)" % [forte, faible])
	verifier(partie.chance_capture(1) > partie.chance_capture(20), "sauvage plus forte, chance plus petite")
	for creature: Dictionary in partie.creatures:
		creature["niveau"] = 30
	verifier_egal(partie.chance_capture(1), float(regles["chance_max"]), "jamais sûre : plafond")
	partie.creatures.clear()
	verifier_egal(partie.chance_capture(30), float(regles["chance_min"]), "jamais impossible : plancher")


func test_l_equipe_attrape_seule_et_la_sauvage_la_rejoint() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	partie.reglages["capture"]["chance_min"] = 1.0
	var issues: Array[bool] = []
	partie.sauvage_resolue.connect(func(_s: Dictionary, capturee: bool) -> void: issues.append(capturee))
	var origines: Array[String] = []
	partie.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: origines.append(origine))
	verifier(partie.tenter_capture({"espece": "ornisoc", "niveau": 4}), "attrapée")
	var nouvelle: Dictionary = partie.creatures[-1]
	verifier_egal([nouvelle["espece"], int(nouvelle["niveau"]), int(nouvelle["variante"])], ["ornisoc", 4, 0],
		"elle rejoint l'équipe à son niveau, jamais rare")
	verifier_egal(",".join(origines), "capture", "origine de l'arrivée")
	verifier_egal(issues.size(), 1, "issue annoncée une fois")
	verifier(issues.size() == 1 and issues[0], "issue : attrapée")


func test_une_sauvage_ratee_repart() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	partie.reglages["capture"]["chance_max"] = 0.0
	partie.reglages["capture"]["chance_min"] = 0.0
	verifier(not partie.tenter_capture({"espece": "ornisoc", "niveau": 4}), "ratée")
	verifier_egal(partie.creatures.size(), 3, "l'équipe ne change pas")


func test_sur_beaucoup_de_tentatives_le_taux_suit_la_chance() -> void:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 99
	DepartTrio.nouvelle(partie)
	var chance: float = partie.chance_capture(3)
	var reussites: int = 0
	for i: int in 2000:
		if partie.tenter_capture({"espece": "baobo", "niveau": 3}):
			reussites += 1
			partie.creatures.pop_back()
			partie.affecter()
	var taux: float = reussites / 2000.0
	verifier(absf(taux - chance) < 0.04, "taux mesuré %.3f pour une chance de %.3f" % [taux, chance])


# --- Sauvages vigoureuses --------------------------------------------------------------------------------------------

## Les passages d'une même graine, avec ou sans le trait. Le tirage du trait a sa propre graine.
func _passages(chance: float, graine_vigueur: int, nombre := 60) -> Array:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	p.hasard_vigueur.seed = graine_vigueur
	p.reglages.sauvages.vigoureuse.chance = chance
	DepartTrio.nouvelle(p)
	var vus := []
	for i: int in nombre:
		p.programmer_sauvage()
		var s := p._nouvelle_sauvage()
		vus.append([p.prochain_sauvage, s, p.chance_capture(s.niveau), p.hasard.state])
	return vus


func test_le_trait_ne_decale_ni_rythme_ni_espece_ni_niveau_ni_chance() -> void:
	var sans := _passages(0.0, 1)
	for graine: int in 5:
		var avec := _passages(0.35, graine)
		for i: int in sans.size():
			var s: Dictionary = avec[i][1]
			verifier_egal([avec[i][0], s.espece, s.niveau, avec[i][2], avec[i][3]],
				[sans[i][0], sans[i][1].espece, sans[i][1].niveau, sans[i][2], sans[i][3]], "passage %d, graine 13 intacte" % i)


func test_potentiel_minimum_et_part_des_vigoureuses() -> void:
	var regles: Dictionary = Partie.new().reglages.sauvages.vigoureuse
	var minimum := int(regles.potentiel_min)
	var vues := _passages(regles.chance, 7, 2000)
	verifier(not vues[0][1].has("vigoureuse"), "la première sauvage reste ordinaire")
	var vigoureuses := vues.filter(func(v: Array) -> bool: return v[1].has("vigoureuse"))
	var part := vigoureuses.size() / 2000.0
	verifier(absf(part - float(regles.chance)) < 0.04, "part mesurée %.3f" % part)
	var bas := 100
	for v: Array in vigoureuses:
		verifier_egal(v[1].potentiel.keys(), Partie.Caracteristiques.APTITUDES, "cinq aptitudes")
		bas = mini(bas, v[1].potentiel.values().min())
	verifier_egal(bas, minimum, "le minimum est atteint, jamais dépassé vers le bas")
	var ordinaire := 100
	for uid: int in range(1, 300):
		ordinaire = mini(ordinaire, Partie.Caracteristiques.potentiel(uid, "ornisoc").values().min())
	verifier(ordinaire < 5 and minimum >= 50, "une naissance ordinaire descend à %d, une vigoureuse à %d" % [ordinaire, minimum])


func test_vigoureuse_attrapee_gardee_et_jamais_rare() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.reglages.capture.chance_min = 1.0
	var anciens: Array = p.vers_dict().creatures
	var potentiel := {"combat": 60, "mine": 71, "ferme": 82, "atelier": 93, "cuisine": 100}
	verifier(p.tenter_capture({"espece": "ornisoc", "niveau": 4, "vigoureuse": true, "potentiel": potentiel}), "attrapée")
	var mon: Dictionary = p.creatures[-1]
	verifier_egal([mon.vigoureuse, mon.potentiel, mon.variante, mon.niveau], [true, potentiel, 0, 4], "son trait, jamais une rare")
	verifier(p.steam.fiches().is_empty(), "rien pour le marché Steam")
	verifier_egal(p.vers_dict().creatures.slice(0, 3), anciens, "les Mons déjà là ne changent pas")
	p.tenter_capture({"espece": "ornisoc", "niveau": 4})
	verifier(not p.creatures[-1].has("vigoureuse"), "une ordinaire n'a pas le trait")
	verifier_egal(p.creatures[-1].potentiel, Partie.Caracteristiques.potentiel(p.creatures[-1].uid, "ornisoc"), "ni son potentiel")
	var relue := Partie.new()
	relue.depuis_dict(p.vers_dict())
	verifier_egal(relue.vers_dict().creatures, p.vers_dict().creatures, "trait et potentiel relus")


func test_recharger_ne_retire_pas_le_trait_suivant() -> void:
	var chemin := "user://tests/vigueur-%d.json" % Time.get_ticks_usec()
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p._nouvelle_sauvage()
	p.sauvegarder(chemin, 0.0)
	var suite := []
	for i: int in 10:
		suite.append(p._nouvelle_sauvage())
	var relue := Partie.new()
	relue.charger(chemin, 0.0)
	for i: int in 10:
		verifier_egal(relue._nouvelle_sauvage(), suite[i], "même passage après relance")
	for fichier: String in [chemin, chemin + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))


func test_la_vigoureuse_se_voit_sur_la_bande_et_dans_sa_fiche() -> void:
	var langue := TranslationServer.get_locale()
	effacer_partie_de_test()
	var bande: Node = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	var jeu = bande.get_node("Jeu")
	var ui = bande.get_node("Interface")
	jeu.facteur_temps = 0.0
	var trait_ := {"espece": "ornisoc", "niveau": 4, "vigoureuse": true,
		"potentiel": {"combat": 60, "mine": 60, "ferme": 60, "atelier": 60, "cuisine": 60}}
	jeu.partie.sauvage_apparue.emit(trait_)
	for vue: Array in [["village", 320, 48], ["aventure", 320, 48], ["deux", 320, 96], ["grand", 1200, 64]]:
		ui.reglages.vue = vue[0]
		bande.poser(Rect2i(0, 0, vue[1], vue[2]))
		jeu._alerte_vigueur = jeu.DUREE_ALERTE_VIGUEUR
		for code: String in ["en", "fr", "zh_CN"]:
			ui.Langues.choisir(code)
			jeu._process(0.01)
			var cadre: Rect2 = jeu.cadre_vigueur()
			if vue[0] == "aventure":
				verifier(jeu.affichage.alerte_vigoureuse and jeu.affichage.annonce_vigueur and not cadre.has_area(), "annonce dans le titre")
				continue
			verifier(cadre.has_area() and cadre.end.x <= jeu.fin_postes() and cadre.end.y <= 48, "annonce %s %s : %s" % [vue[0], code, cadre])
			verifier(cadre.position.x >= jeu._sauvage.position.x, "elle ne couvre pas la sauvage")
			for stock: Rect2 in jeu.cadres_stocks():
				verifier(not cadre.intersects(stock), "les stocks restent lisibles")
			if vue[0] == "grand":
				verifier(jeu.intervalles_clic().any(func(z: Vector2) -> bool: return z.x <= cadre.position.x and z.y >= cadre.end.x), "dans la région de la fenêtre")
	jeu._suivre_sauvage(jeu.DUREE_ALERTE_VIGUEUR)
	verifier(not jeu.cadre_vigueur().has_area(), "l'annonce est brève")
	verifier(ui._montrer_infobulle(jeu._sauvage), "survol")
	verifier_egal(ui.infobulle().lignes()[-1], ui.Langues.texte("INFOBULLE_SAUVAGE") + " · " + ui.Langues.texte("SAUVAGE_VIGOUREUSE"), "infobulle")
	jeu.partie.reglages.capture.chance_min = 1.0
	jeu.partie.tenter_capture(trait_)
	ui.ouvrir_panneau()
	var fiche = ui.panneau().fiche_mon
	ui.panneau().voir_au_village(jeu.partie.creatures[-1].uid)
	verifier(fiche._detail.text.contains(ui.Langues.texte("SAUVAGE_VIGOUREUSE")) and fiche._detail.tooltip_text.contains("60/100"), "fiche : " + fiche._detail.text)
	ui.panneau().voir_au_village(1)
	verifier(not fiche._detail.text.contains(ui.Langues.texte("SAUVAGE_VIGOUREUSE")) and fiche._detail.tooltip_text.is_empty(), "un Mon ordinaire")
	ui.fermer_panneau()
	bande.free()
	effacer_partie_de_test()
	TranslationServer.set_locale(langue)
