## Vraie scène, horloge manuelle et partie jetable. Les mesures Win32 se rejouent avec pilote_bande.gd.
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")

var bande: Bande
var jeu: Jeu
var ui: Interface
var chemin: String
var original: String
var fenetre_initiale: Rect2i
var taille_logique: Vector2i


func _monter() -> void:
	var racine := (Engine.get_main_loop() as SceneTree).root
	fenetre_initiale = Rect2i(racine.position, racine.size)
	taille_logique = racine.content_scale_size
	original = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	chemin = "user://tests/bande-%d" % Time.get_ticks_usec()
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, chemin.path_join("partie.json"))
	bande = load("res://scenes/bande.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	jeu = bande.get_node("Jeu")
	ui = bande.get_node("Interface")
	verifier_egal(ui.reglages.vue, "aventure", "vue initiale")
	verifier_egal(ui.reglages.largeur, 365, "largeur initiale")
	# La première capture fournit un résident à échanger avec le trio.
	for i: int in 600:
		if not jeu.partie.aventure.boss_vaincus.is_empty():
			break
		jeu.partie.avancer(1.0, true)
	verifier(not jeu.partie.aventure.boss_vaincus.is_empty(), "première capture réelle")
	verifier(jeu.partie.choisir_aventuriers([1, 2, 3]), "les trois vrais Mons")
	_vue("aventure")


func _demonter() -> void:
	bande.free()
	var racine := (Engine.get_main_loop() as SceneTree).root
	racine.content_scale_size = taille_logique
	racine.size = fenetre_initiale.size
	racine.position = fenetre_initiale.position
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, original)
	for fichier: String in ["partie.json", "reglages.cfg", "collection.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin.path_join(fichier)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))


func _vue(nom: String, largeur := 365) -> void:
	ui.reglages.vue = nom
	ui.reglages.largeur = largeur
	bande.poser(Rect2i(154, 0, largeur, 96 if nom == "deux" else 48))


func _clic(point: Vector2, bouton := MOUSE_BUTTON_LEFT) -> void:
	for appui: bool in [true, false]:
		var evt := InputEventMouseButton.new()
		evt.position = point
		evt.global_position = point
		evt.button_index = bouton
		evt.pressed = appui
		bande.get_viewport().push_input(evt, true)


func _garde(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, bande.get_window().mouse_passthrough_polygon)


func test_trio_anime_face_aux_trois_cibles_et_progression_village_cache() -> void:
	_monter()
	var vue := jeu.affichage
	var p := jeu.partie
	var a := p.aventure
	# La carte suivante est déjà ouverte pendant le bilan de la capture.
	p.avancer(float(a.repos), true)
	verifier(a.rejouer(2), "niveau 2 débloqué")
	verifier_egal([a.repos, a.etape, a.niveau], [0, 0, 2], "premier combat après le repos")
	var revenus := p.ressources.duplicate()
	verifier(jeu.visuel(4) != null and not jeu.visuel(4).is_visible_in_tree(), "résident hors de l’aventure")
	var resident := p.trouver(4)
	var produit := p.ressource_du_poste(resident.poste)
	var xp: float = resident.xp
	jeu._process(1.0)
	verifier(a.dernier_gain.is_empty() and resident.xp > xp and p.ressources[produit] > revenus[produit],
		"le résident masqué produit et progresse avant tout butin")
	for largeur: int in [320, 349, 353, 355, 357, 365, 480]:
		_vue("aventure", largeur)
		var precedentes := {}
		var especes := {}
		for image: int in 2:
			vue.animer(0.25)
			var droite := vue.adversaire.global_position.x
			for uid: int in vue.heros:
				var v: Jeu.CreatureJeu = vue.heros[uid]
				especes[v.espece_id] = true
				verifier(v.is_visible_in_tree() and v.position.x > Bande.POIGNEE + 10, "membre visible")
				verifier(droite - v.position.x >= 24, "corps distincts à %d px" % largeur)
				droite = v.position.x
				if image > 0:
					verifier(precedentes[uid] != v.position, "membre animé")
				precedentes[uid] = v.position
		verifier_egal(especes.size(), 3, "trois espèces")
		verifier(vue.position.x + vue.largeur < jeu.croisement._zone_coupe().x, "cartel avant la coupe")
	var cibles := {}
	for i: int in 240:
		jeu._process(1.0)
		if a.repos > 0:
			break
		cibles[a.cible.type] = true
		verifier_egal(vue.adversaire.is_visible_in_tree(), a.cible.type != "ressource", "cible réelle ou gisement")
	verifier_egal(cibles.size(), 3, "combat, récolte, boss")
	verifier(not a.dernier_gain.is_empty() and a.dernier_gain.quantite > 0, "gain de la partie")
	verifier(p.ressources != revenus, "ressources créditées")
	_demonter()


func test_gain_traduit_avec_experience_dans_la_bande_ajustee() -> void:
	_monter()
	var vue := jeu.affichage
	var langue := TranslationServer.get_locale()
	var gain := {"poste": "mine", "quantite": 7, "xp": 4}
	var attendus := {"fr": "Reçu +7 Minerai", "en": "Got +7 Ore · +4 XP", "zh_CN": "已得 +7 矿石"}
	for code: String in attendus:
		Reglages.Langues.choisir(code)
		for largeur: int in [349, 357]:
			_vue("aventure", largeur)
			var place := vue.largeur - vue._terrain - 6
			verifier_egal(vue._texte_gain(gain, place), attendus[code], "%s à %d px" % [code, largeur])
			var xp := Reglages.Langues.texte("AVENTURE_XP", [4])
			verifier(vue._texte_gain(gain, place).ends_with(xp) or vue._entete_gain(gain, 53).ends_with(xp),
				"%s à %d px : expérience visible une fois le gain identifié" % [code, largeur])
	Reglages.Langues.choisir("fr")
	verifier_egal(vue._texte_gain(gain, 60), "Reçu +7 Minerai", "priorité à la quantité reçue")
	gain.poste = "atelier"
	gain.quantite = 1
	verifier_egal(vue._texte_gain(gain, 90), "Reçu +1 Outil", "un outil au singulier")
	gain.quantite = 2
	verifier_egal(vue._texte_gain(gain, 90), "Reçu +2 Outils", "deux outils au pluriel")
	TranslationServer.set_locale(langue)
	_demonter()


func test_remplacement_du_milieu_sur_les_deux_formats_compacts() -> void:
	_monter()
	var p := jeu.partie
	var captif: int = p.aventure.boss_vaincus.tricopaga
	verifier(p.remplacer_aventurier(2, captif), "remplacer le deuxième Mon par le boss")
	for mode: String in ["aventure", "deux"]:
		_vue(mode, 349)
		verifier_egal(jeu.affichage.heros.keys(), [1, captif, 3], "le remplaçant garde la place du milieu")
		var centre: Jeu.CreatureJeu = jeu.affichage.heros[captif]
		verifier(centre.position.x < jeu.affichage.heros[1].position.x and centre.position.x > jeu.affichage.heros[3].position.x,
			"le nouveau portrait est entre les deux autres")
		verifier(centre.visible and jeu.visuel(captif) == null and jeu.visuel(2) != null, "un seul corps par Mon")
		verifier(_garde(ui._cadre_equipe().get_center()), "le texte Équipe reste cliquable")
		_clic(ui._cadre_equipe().get_center())
		verifier(ui.panneau_ouvert() and ui.panneau().expedition.equipe == p.aventuriers, "l’équipe de la patte est celle de la bande")
		ui.fermer_panneau()
	_demonter()


func test_changement_vue_et_clics_separes_sur_les_deux_lignes() -> void:
	_monter()
	var vue := jeu.affichage
	var hero: Jeu.CreatureJeu = vue.heros[2]
	var p := jeu.partie
	_clic(hero.position - Vector2(0, 8))
	verifier(jeu._derniers_coups.has("c2"), "caresse sur le bon Mon")
	verifier_egal(jeu._derniers_coups.size(), 1, "aucun poste invisible")
	verifier(jeu._effets.any(func(e: Dictionary) -> bool: return e.genre == "caresse" and e.uid == 2),
		"le cœur suit le Mon caressé dans la vue aventure")
	_clic(Vector2(50, 20), MOUSE_BUTTON_WHEEL_DOWN)
	verifier_egal(ui.reglages.vue, "village", "molette")
	var relus := Reglages.new()
	relus.charger(chemin.path_join(Reglages.FICHIER))
	verifier_egal(relus.vue, "village", "vue enregistrée")
	_vue("village")
	verifier(not hero.is_visible_in_tree() and not vue.is_visible_in_tree(), "aventuriers cachés")
	verifier(ui.creature_sous(hero.position) != hero, "pas d’infobulle cachée")
	var niveau := p.aventure.niveau
	_clic(vue.position + vue._bouton().get_center())
	verifier_egal(p.aventure.niveau, niveau, "pas de rejeu à travers le village")
	_vue("deux")
	verifier(hero.is_visible_in_tree() and hero.position.y > 48, "aventure en bas")
	verifier(jeu.visuel(4).is_visible_in_tree() and jeu.visuel(4).position.y < 48, "village en haut")
	_clic(jeu.cadres_stocks()[0].get_center())
	verifier(jeu._derniers_coups.has("pmine"), "compteur de la mine")
	_clic(vue.position + vue._bouton().get_center())
	verifier_egal(p.aventure.niveau, niveau - 1, "rejeu en bas seulement")
	jeu._process(1.0)
	verifier(not jeu._effets.any(func(e: Dictionary) -> bool: return e.genre == "caresse"), "le cœur s'efface")
	verifier(not _garde(Vector2(331, 23)), "vide au-dessus de la patte")
	verifier(_garde(ui.centre_du_bouton()), "patte visible")
	verifier(not _garde(Vector2(15, 27)) and not _garde(Vector2(313, 72)), "interstices traversants")
	_demonter()


func test_masquage_aucun_clic_invisible_et_le_jeu_avance() -> void:
	_monter()
	ui.reglages.bande_masquee = true
	ui._sur_reglage_change("bande_masquee")
	var hero: Jeu.CreatureJeu = jeu.affichage.heros[1]
	var a := jeu.partie.aventure
	var avant := a.vers_dict()
	for point: Vector2 in [hero.position, Vector2(7, 24), Vector2(358, 24), Vector2(298, 24), Vector2(332, 2)]:
		verifier(not _garde(point), "hors de la patte : %s" % point)
		_clic(point)
	verifier(_garde(ui.centre_du_bouton()), "patte seule")
	verifier(jeu._derniers_coups.is_empty() and jeu.croisement._classement_au_clic == 0, "aucune action cachée")
	verifier_egal(a.vers_dict(), avant, "aucun rejeu")
	jeu._process(1.0)
	verifier(a.vers_dict() != avant, "l’aventure tourne")
	bande._masquer(true)
	_clic(ui.centre_du_bouton())
	verifier(not ui.panneau_ouvert(), "pas de panneau en plein écran")
	bande._masquer(false)
	_clic(ui.centre_du_bouton())
	verifier(ui.panneau_ouvert(), "la patte répond au retour")
	ui.fermer_panneau()
	_demonter()


func test_stocks_alerte_classement_et_reprise() -> void:
	_monter()
	_vue("deux", 320)
	var c := jeu.croisement
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 3})
	var cadres := jeu.cadres_stocks()
	var alerte := jeu.cadre_alerte(cadres)
	verifier_egal(cadres.size(), 4, "quatre stocks")
	for i: int in cadres.size():
		verifier(not cadres[i].intersects(alerte), "alerte hors du stock")
		if i:
			verifier(cadres[i].position.x > cadres[i - 1].end.x, "compteurs distincts")
	_clic(c._centre_coupe())
	verifier(c.bandeau.scores.has_area() and jeu.cadres_stocks().is_empty(), "créneau réservé au classement")
	verifier(not c.bandeau.scores.intersects(alerte), "pas de classement sur l'alerte")
	verifier(c.bandeau.scores.position.x > Bande.POIGNEE, "poignée dégagée")
	c.avancer(7.0)
	verifier_egal(jeu.cadres_stocks().size(), 4, "stocks revenus")
	ui.reglages.decalage = 215
	ui.reglages.au_dessus = true
	ui._sur_reglage_change("au_dessus")
	var relus := Reglages.new()
	relus.charger(chemin.path_join(Reglages.FICHIER))
	verifier_egal([relus.vue, relus.largeur, relus.decalage, relus.au_dessus], ["deux", 320, 215, true], "relus ensemble")
	_demonter()
