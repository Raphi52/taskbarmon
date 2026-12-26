## Vraie scène, horloge manuelle et partie jetable. Les mesures Win32 se rejouent avec pilote_bande.gd.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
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


func _monter_neuve() -> void:
	var racine := (Engine.get_main_loop() as SceneTree).root
	fenetre_initiale = Rect2i(racine.position, racine.size)
	taille_logique = racine.content_scale_size
	original = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	chemin = "user://tests/bande-%d" % Time.get_ticks_usec()
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, chemin.path_join("partie.json"))
	_charger_scene()
	# Ces parcours visitent toutes les pages. Leur arrivée une à une a son test : test_onglets_progressifs.gd.
	jeu.partie.onglets.tout_ouvrir()
	verifier_egal(ui.reglages.vue, "aventure", "vue initiale")
	verifier_egal(ui.reglages.largeur, 365, "largeur initiale")


func _charger_scene() -> void:
	bande = load("res://scenes/bande.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	jeu = bande.get_node("Jeu")
	ui = bande.get_node("Interface")


func _monter() -> void:
	_monter_neuve()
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
	for fichier: String in ["partie.json", "partie.json.bak", "reglages.cfg", "collection.json", "collection.json.bak"]:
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
		verifier_egal(ui._cadre_equipe().position.x - (vue.position.x + vue.largeur), 2.0,
			"deux pixels libres entre l’aventure et la patte à %d px" % largeur)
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


## Lire l'encre dans les textures utilisées par draw_string, y compris la police
## de secours. La hauteur de ligne inclut du blanc et ne mesure pas le « /5 ».
func _encre_du_titre(texte: String, taille: int) -> Rect2i:
	var ligne := TextLine.new()
	ligne.add_string(texte, Bande.police(), taille)
	var serveur := TextServerManager.get_primary_interface()
	var cle := Vector2i(taille, 0)
	var encre := Rect2i()
	for glyphe: Dictionary in serveur.shaped_text_get_glyphs(ligne.get_rid()):
		var fonte: RID = glyphe.font_rid
		var index: int = glyphe.index
		var uv := Rect2i(serveur.font_get_glyph_uv_rect(fonte, cle, index))
		if not uv.has_area():
			continue
		var atlas := serveur.font_get_texture_image(fonte, cle, serveur.font_get_glyph_texture_idx(fonte, cle, index))
		var trace := atlas.get_region(uv).get_used_rect()
		trace.position += Vector2i(serveur.font_get_glyph_offset(fonte, cle, index) + glyphe.offset)
		encre = encre.merge(trace) if encre.has_area() else trace
	return encre


func test_marge_du_niveau_dans_le_lisere_dore() -> void:
	_monter()
	var langue := TranslationServer.get_locale()
	var vue := jeu.affichage
	var taille := vue.TAILLE_TITRE_COMPACT
	verifier_egal(taille, 10, "corps du niveau compact")
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 3})
	for code: String in Reglages.Langues.CODES:
		Reglages.Langues.choisir(code)
		# La pointe du 7 descend encore un pixel sous le 5.
		var texte := Reglages.Langues.texte("AVENTURE_NIVEAU", [7]) + "  1/5"
		var encre := _encre_du_titre(texte, taille)
		verifier(encre.has_area(), code + " : glyphes du niveau")
		for largeur: int in range(320, 481):
			_vue("aventure", largeur)
			var bouton := vue._bouton()
			var cadre := vue._cadre_titre(texte, bouton.position.x - vue.MARGE_OBJECTIF)
			var zone := vue._zone_titre(cadre)
			var base := vue._ligne_de_base(zone, taille)
			var interieur := cadre.grow(-2) # Encre extérieure et liseré de Bande.cuir.
			var haut := base + encre.position.y - interieur.position.y
			var bas := interieur.end.y - base - encre.end.y
			var cas := "%s à %d px" % [texte, largeur]
			verifier(vue._hauteur == 48 and vue._mesure(texte, taille) <= zone.size.x, cas + " : taille inchangée")
			verifier(vue.alerte and cadre.end.x < bouton.position.x, cas + " : place pour le rejeu et l'alerte")
			for mon: Jeu.CreatureJeu in vue.heros.values():
				var sommet := mon.position.y - vue.position.y - mon.scale.y * Jeu.CreatureJeu.HAUTEUR_IMAGE
				verifier(sommet >= cadre.end.y, cas + " : personnage sous le cadre")
			if haut < 1 or bas < 1:
				verifier(false, "%s : marges haut/bas %d/%d px" % [cas, haut, bas])
				break
	TranslationServer.set_locale(langue)
	_demonter()


func test_la_bande_distingue_le_palier_vise_du_niveau_paye() -> void:
	_monter()
	var langue := TranslationServer.get_locale()
	var p := jeu.partie
	DepartTrio.nouvelle(p)
	var vue := jeu.affichage
	ui._actualiser_objectif()
	for code: String in Reglages.Langues.CODES:
		Reglages.Langues.choisir(code)
		# Le banc synchrone ne rend pas la main au moteur entre deux langues.
		ui.notification(Node.NOTIFICATION_TRANSLATION_CHANGED)
		var nom := Reglages.Langues.texte("BATIMENT_MINE")
		verifier_egal(vue.objectif, nom + " → 2 · 0/12", code + " objectif traduit sans attendre un gain")
		verifier_egal(vue.unite_objectif, Reglages.Langues.ressource("minerai"), code + " unité traduite")
	Reglages.Langues.choisir("fr")
	p.avancer(11.9, true)
	ui._process(0.1)
	verifier_egal(vue.objectif, "Mine → 2 · 1/12", "avant le dernier coup sur le filon")
	_clic(ui.centre_du_bouton())
	var panneau := ui.panneau()
	verifier(panneau.aventure.is_visible_in_tree(), "la patte ouvre le combat en cours")
	panneau._boutons_onglets[panneau.Onglet.EXPEDITION].pressed.emit()
	verifier(panneau.expedition.is_visible_in_tree(), "les choix d'expédition sont visibles")
	panneau._process(0.1)
	# Le jeu crédite le filon entre deux rafraîchissements périodiques du panneau.
	jeu._process(0.1)
	ui._process(0.1)
	panneau._process(0.1)
	verifier_egal([p.aventure.dernier_gain.credite, p.ressources.minerai], [14.0, 15.0], "14 reçus avec 1 en stock")
	verifier_egal(vue.objectif, "Mine → 2 · Prêt", "la bande suit le reçu dès la même image")
	verifier_egal(panneau.expedition._textes.stock.text, "Minerai 15 / 12 · Prêt", "même disponibilité dans le panneau")
	panneau.expedition._boutons.village.pressed.emit()
	verifier(panneau.fiche_mon.village.lignes.mine.hausse.is_visible_in_tree(), "paiement proposé au village")
	panneau.fiche_mon.village.lignes.mine.hausse.pressed.emit()
	verifier_egal(p.village.niveaux.mine, 2, "premier paiement possible")
	verifier_egal(vue.objectif, "Mine → 3 · 3/45", "niveau 2 payé, prochain palier 3")
	ui.fermer_panneau()
	p.avancer(42, true)
	verifier_egal(p.aventure.niveau, 2, "le bouton de rejeu prend sa place")
	ui._actualiser_objectif()
	_verifier_objectif_sur_la_bande("Mine → 3 · 3/45", "après paiement")
	TranslationServer.set_locale(langue)
	_demonter()


func _verifier_objectif_sur_la_bande(attendu: String, cas: String) -> void:
	var vue := jeu.affichage
	for largeur: int in [320, 349, 353, 355, 357, 365, 480]:
		_vue("aventure", largeur)
		var bouton := vue._bouton()
		var place := bouton.position.x - 7 # Origine 2, bordures 2 + 2, espacement 1.
		var titre := vue._objectif_compact(place)
		var contexte := "%s à %d px, alerte %s" % [cas, largeur, vue.alerte]
		verifier(titre in [attendu, attendu.replace(" · ", " ").replace(" → ", "→")],
			"%s : lu « %s », attendu « %s »" % [contexte, titre, attendu])
		verifier(vue._mesure(titre, vue.TAILLE_MIN) <= place,
			contexte + " : texte entier avant Rejouer")
		var rejeu := Reglages.Langues.texte("AVENTURE_REJOUER", [jeu.partie.aventure.niveau - 1])
		verifier(vue._mesure(rejeu, vue.TAILLE_MIN) <= bouton.size.x - 4, contexte + " : rejeu entier")


func _verifier_quatre_objectifs(niveau: int, pret: bool) -> void:
	var p := jeu.partie
	for code: String in Reglages.Langues.CODES:
		Reglages.Langues.choisir(code)
		for poste: String in ["mine", "atelier", "ferme", "cuisine"]:
			ui.reglages.objectif = poste
			ui._actualiser_objectif()
			var nom := Reglages.Langues.texte("BATIMENT_" + poste.to_upper())
			var etat := Reglages.Langues.texte("EXP_PRET") if pret else "%d/45" % p.ressources[p.ressource_du_poste(poste)]
			_verifier_objectif_sur_la_bande("%s → %d · %s" % [nom, niveau, etat], code + " " + poste)


func test_etat_des_quatre_batiments_avec_butin_rejeu_et_alerte() -> void:
	_monter()
	var langue := TranslationServer.get_locale()
	var p := jeu.partie
	p.hasard.seed = 35
	DepartTrio.nouvelle(p)
	# Le second gisement de la Baie paie les plats, après le premier
	# combat de cuisine. S'arrêter au paiement, quel que soit le chrono.
	jusqu_au_boss(p, 2)
	var plats_avant := 0.0
	for seconde: int in 180:
		plats_avant = p.ressources.plats
		p.avancer(1, true)
		if p.aventure.dernier_gain.poste == "cuisine" and p.aventure.dernier_gain.type == "ressource":
			break
	verifier_egal(p.aventure.niveau, 3, "la carte a changé sans achat")
	verifier_egal(plats_avant, 1.0, "plat du combat précédent")
	verifier_egal(p.ressources.plats, plats_avant + p.aventure.dernier_gain.credite, "dernier reçu distinct du stock")
	verifier_egal(jeu.affichage.heros.size(), 3, "les trois membres sur la bande")
	_verifier_quatre_objectifs(2, true)
	for poste: String in ["mine", "atelier", "ferme", "cuisine"]:
		verifier(p.ameliorer(poste), "paiement du niveau 2 de " + poste)
	_verifier_quatre_objectifs(3, false)
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 3})
	_vue("aventure")
	verifier(jeu.affichage.alerte, "alerte réelle pendant la progression")
	_verifier_quatre_objectifs(3, false)
	for res: String in p.ressources:
		p.crediter(res, 45 - p.ressources[res])
	_verifier_quatre_objectifs(3, true)
	Reglages.Langues.choisir("en")
	ui.reglages.objectif = "atelier"
	ui._actualiser_objectif()
	_vue("aventure", 320)
	var vue := jeu.affichage
	var point := vue.position + vue._bouton().get_center()
	verifier(_garde(point), "le bouton décalé reste dans la zone cliquable")
	_clic(point)
	verifier_egal(p.aventure.niveau, 2, "Replay 2 reste cliquable à côté de Workshop et de l’alerte")
	TranslationServer.set_locale(langue)
	_demonter()


func test_gain_traduit_avec_experience_dans_la_bande_ajustee() -> void:
	_monter()
	var vue := jeu.affichage
	var langue := TranslationServer.get_locale()
	var gain := {"poste": "mine", "quantite": 7, "xp": 4}
	var attendus := {"fr": "Reçu +7 Minerai", "en": "Got +7 Ore · +4 XP", "zh_CN": "已得 +7 矿石 · +4经验"}
	for code: String in attendus:
		Reglages.Langues.choisir(code)
		for largeur: int in [349, 357]:
			_vue("aventure", largeur)
			var place := vue.largeur - vue._terrain - 6
			var xp := Reglages.Langues.texte("AVENTURE_XP", [4])
			var recu := vue._texte_gain(gain, place)
			verifier_egal(recu, attendus[code], "%s à %d px" % [code, largeur])
			verifier_egal(vue._xp_a_part(gain, recu), "" if recu.ends_with(xp) else xp,
				"%s à %d px : expérience visible une seule fois sans prendre la place du but" % [code, largeur])
	verifier_egal(vue._texte_gain(gain, 60), "已得 +7 矿石", "en chinois aussi, l'expérience cède sa place à la quantité")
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


func test_le_titre_du_grand_format_ne_caresse_pas_un_aventurier() -> void:
	_monter()
	ui.reglages.vue = "grand"
	bande.poser(Rect2i(0, 0, 1920, Bande.HAUTEUR))
	var mon: Jeu.CreatureJeu = jeu.affichage.heros[3]
	var titre := Vector2(mon.position.x, 8)
	ui.survoler(titre)
	verifier(not ui.infobulle_visible(), "pas d’infobulle dans le titre")
	_clic(titre)
	verifier(jeu._derniers_coups.is_empty(), "pas de caresse à travers le titre")
	var portrait := mon.position - Vector2(0, 12)
	ui.survoler(portrait)
	verifier(ui.infobulle_visible(), "le portrait garde son infobulle")
	_clic(portrait)
	verifier(jeu._derniers_coups.has("c3"), "le portrait reste cliquable")
	_demonter()


## Raphaël, 2026-12-25 : les talents d'un Mon se consultent partout où on le voit, bande comprise.
func test_clic_droit_sur_un_mon_de_la_bande_ouvre_ses_competences() -> void:
	_monter()
	var mon: Jeu.CreatureJeu = jeu.affichage.heros[2]
	var point := mon.position - Vector2(0, 8)
	ui.survoler(point)
	verifier(Interface.Langues.texte("COMP_CLIC_DROIT") in ui.infobulle().lignes(), "l'infobulle dit le geste")
	_clic(point, MOUSE_BUTTON_RIGHT)
	verifier(ui.panneau_ouvert() and ui.panneau().fiche_mon.arbre != null, "ses compétences ouvertes")
	verifier_egal(ui.panneau().fiche_mon.uid, 2, "le bon Mon")
	verifier(jeu._derniers_coups.is_empty(), "le clic droit ne caresse pas")
	ui.fermer_panneau()
	_clic(Vector2(15, 27), MOUSE_BUTTON_RIGHT)
	verifier(not ui.panneau_ouvert(), "à côté d'un Mon, rien ne s'ouvre")
	_demonter()


func test_infobulle_sous_un_pointeur_immobile() -> void:
	_monter()
	var mon: Jeu.CreatureJeu = jeu.affichage.heros[2]
	var point := mon.position - Vector2(0, 8)
	ui.survoler(point)
	verifier(ui.infobulle_visible(), "survol initial")
	var fiche := jeu.partie.trouver(mon.uid)
	jeu.partie.gagner_xp(fiche, jeu.partie.xp_pour_niveau(fiche.niveau))
	ui._process(0.0)
	var niveau := Interface.Langues.texte("INFOBULLE_NIVEAU", [fiche.niveau])
	verifier(ui.infobulle().lignes()[1].begins_with(niveau), "nouveau niveau sans bouger la souris")
	var depart := mon.position
	mon.position.x += 120
	ui._process(0.0)
	verifier(not ui.infobulle_visible(), "l’infobulle disparaît quand le Mon s’éloigne")
	mon.position = depart
	ui._process(0.0)
	verifier(ui.infobulle_visible(), "le Mon repasse sous la souris")
	ui.survoler(Vector2(-1, -1))
	ui._process(0.0)
	verifier(not ui.infobulle_visible(), "aucun retour après la sortie de la souris")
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
	_clic(ui.centre_du_bouton(), MOUSE_BUTTON_RIGHT)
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


## Un Bureau à distance en plein écran sur le PC, au premier plan.
class SondePleinEcran extends "res://scripts/plein_ecran.gd":
	func interroger() -> Dictionary:
		return {"quns": 5, "fenetre": [0, 0, 1920, 1080], "ecran": [0, 0, 1920, 1080], "principal": true,
			"barre_titre": false, "classe": "TscShellContainerClass"}


func test_le_plein_ecran_du_pc_masque_la_bande_en_jeu_mais_pas_au_banc() -> void:
	_monter_neuve()
	bande._sonde.arreter()
	bande._sonde = SondePleinEcran.new()
	bande._process(Bande.PERIODE_SURVEILLANCE)
	verifier(not bande._masquee, "au banc, le bureau de l’utilisateur ne décide de rien")
	ProjectSettings.set_setting(Bande.REGLAGE_IGNORER_PLEIN_ECRAN, false)
	bande._process(Bande.PERIODE_SURVEILLANCE)
	verifier(bande._masquee, "en jeu, la bande se masque")
	ProjectSettings.set_setting(Bande.REGLAGE_IGNORER_PLEIN_ECRAN, true)
	bande._process(Bande.PERIODE_SURVEILLANCE)
	verifier(not bande._masquee, "de retour au banc")
	_demonter()


func test_une_alerte_ne_prend_pas_le_bouton_de_rejeu() -> void:
	_monter()
	var vue := jeu.affichage
	var a := jeu.partie.aventure
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 3})
	for largeur: int in [320, 349, 353, 355, 357, 365, 480]:
		_vue("aventure", largeur)
		verifier(a.rejouer(2) and vue.alerte, "alerte et carte 2 à %d px" % largeur)
		var point := vue.position + vue._bouton().get_center()
		verifier(_garde(point), "raccourci cliquable")
		_clic(point)
		verifier_egal(a.niveau, 1, "le rejeu reste disponible pendant une alerte à %d px" % largeur)
		verifier_egal(vue.heros.keys(), [1, 2, 3], "le trio reste en place")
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
	var ancien_bouton := Vector2(320 - 67, 72)
	verifier(Bande.cadre_jeu(320, 48).has_point(ancien_bouton), "l’aventure occupe l’ancienne place du trophée")
	_clic(ancien_bouton)
	verifier(not c.bandeau.scores.has_area(), "aucun raccourci invisible sur le jeu")
	_clic(ui.centre_du_bouton(), MOUSE_BUTTON_RIGHT)
	verifier(not ui.panneau_ouvert(), "le clic droit n’ouvre pas l’équipe")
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


## Hauteur dessinée du plus petit membre du trio, en pixels de bande.
func _plus_petit_heros() -> float:
	var hauteur := INF
	for v: Jeu.CreatureJeu in jeu.affichage.heros.values():
		hauteur = minf(hauteur, v.scale.y * Jeu.CreatureJeu.HAUTEUR_IMAGE)
	return hauteur


func _survoler(point: Vector2) -> void:
	var evt := InputEventMouseMotion.new()
	evt.position = point
	evt.global_position = point
	bande.get_viewport().push_input(evt, true)


## Bande par défaut (365 × 48) : la rangée du titre plafonnait les Mons à 21,4 px. Elle ne descend plus que sur un
## événement ou sous le pointeur ; le reste du temps, les Mons prennent la hauteur de la bande.
func test_hors_evenement_le_titre_se_range_et_les_mons_prennent_la_hauteur() -> void:
	_monter()
	var vue := jeu.affichage
	var a := jeu.partie.aventure
	verifier(a.rejouer(2), "carte 2, avec son rejeu")
	_vue("aventure")
	verifier(vue.titre_affiche(), "la carte qui change pose le titre")
	var sous_le_titre := _plus_petit_heros()
	verifier(sous_le_titre <= 21.5, "sous le titre : %.1f px" % sous_le_titre)
	for i: int in 55:
		vue.animer(0.1)
	verifier(not vue.titre_affiche(), "titre rangé cinq secondes après la carte")
	# À trois, la largeur borne la taille : le pas entre Mons et la zone de clic du dernier, gardée hors de la poignée.
	var libre := _plus_petit_heros()
	verifier(libre >= 27.0, "trio plus grand hors titre : %.1f px au lieu de %.1f" % [libre, sous_le_titre])
	for v: Jeu.CreatureJeu in vue.heros.values():
		var sommet := v.position.y - vue.position.y - v.scale.y * Jeu.CreatureJeu.HAUTEUR_IMAGE
		verifier(sommet >= vue.PLAFOND_LIBRE - 0.01, "tête dans la bande : %.1f px" % sommet)
		verifier(v.intervalle_clic().x >= vue.position.x, "clic du Mon hors de la poignée")
	verifier(jeu.partie.choisir_aventuriers([1]), "un seul Mon en aventure")
	for i: int in 3:
		vue.animer(0.1)
	verifier(not vue.titre_affiche() and _plus_petit_heros() >= 36.0,
		"seul, le Mon prend la hauteur de la bande : %.1f px" % _plus_petit_heros())
	verifier(jeu.partie.choisir_aventuriers([1, 2, 3]), "le trio revient")
	for i: int in 3:
		vue.animer(0.1)
	var rejeu := vue.position + vue._bouton().get_center()
	_clic(rejeu)
	verifier_egal(a.niveau, 2, "aucun rejeu sous un titre rangé")
	_survoler(rejeu)
	verifier(vue.survol and vue.titre_affiche(), "le pointeur ramène le titre")
	for i: int in 3:
		vue.animer(0.1)
	verifier(_plus_petit_heros() <= 21.5, "les Mons se baissent sous le titre revenu")
	_clic(rejeu)
	verifier_egal(a.niveau, 1, "le rejeu sous le pointeur")
	_survoler(Vector2(vue.position.x + vue.largeur + 30, 20))
	verifier(not vue.survol, "pointeur sorti de la vue")
	_demonter()


## Le titre « Mine → 2 · Prêt » restait affiché sans rien faire : il descend quand le bâtiment devient prêt,
## et un clic dessus paie l'amélioration, comme le bouton du village.
func test_un_clic_sur_le_titre_pret_paie_le_batiment_suivi() -> void:
	_monter()
	var vue := jeu.affichage
	var p := jeu.partie
	ui.reglages.objectif = "mine"
	var cout: Dictionary = p.village.amelioration("mine").cout
	for res: String in cout:
		p.ressources[res] = float(cout[res]) - 1.0
	ui._actualiser_objectif()
	_vue("aventure")
	verifier(not vue.objectif_pret and not p.peut_payer(cout), "la mine n'est pas encore payable")
	var titre := vue.position + Vector2(24, 9)
	_survoler(titre)
	_clic(titre)
	verifier_egal(p.village.niveaux.mine, 1, "un titre pas prêt ne paie rien")
	_survoler(Vector2(-1, -1))
	for i: int in 55:
		vue.animer(0.1)
	verifier(not vue.titre_affiche(), "titre rangé")
	for res: String in cout:
		p.ressources[res] = float(cout[res])
	ui._process(0.1)
	verifier(vue.objectif_pret and vue.objectif.ends_with(Reglages.Langues.texte("EXP_PRET")), "la mine devient prête")
	vue.animer(0.1)
	verifier(vue.titre_affiche(), "un bâtiment prêt pose le titre sans pointeur")
	_clic(titre)
	verifier_egal(p.village.niveaux.mine, 2, "un clic sur « Prêt » paie la mine")
	verifier(not p.peut_payer(cout) and not vue.objectif_pret, "prix payé, palier suivant visé")
	verifier(vue.objectif.contains("→ 3"), "le titre vise le niveau 3 : " + vue.objectif)
	_demonter()


## Le grand moment d'une naissance : au-dessus de la bande, sans clic, sans focus, et il s'en va seul.
func test_une_naissance_surgit_au_dessus_de_la_bande_puis_s_efface_seule() -> void:
	_monter()
	verifier(ui._fenetre_apparition == null, "rien au repos : aucune fenêtre ni image en plus")
	var cadence := Engine.max_fps
	jeu.affichage.reveler("baobo", 2, true)
	jeu.affichage.reveler("baobo", 3, true)
	ui._montrer_apparition() # Ce que l'interface fait d'elle-même à l'image suivante ; ce banc n'en laisse pas passer.
	var fenetre: Window = ui._fenetre_apparition
	verifier(fenetre != null and fenetre.visible and not ui.panneau_ouvert(), "la scène part seule, le panneau reste fermé")
	verifier(fenetre.unfocusable and fenetre.mouse_passthrough, "ni focus ni clic pris")
	var scene: Control = fenetre.get_child(0)
	verifier_egal(scene.portrait.variante, 2, "la première découverte d'abord")
	scene._process(scene.DUREE * 0.5)
	verifier(scene.portrait.visible and scene.modulate.a == 1.0, "le Mon en grand au milieu de la scène")
	scene._process(scene.DUREE * 0.6)
	verifier(ui._fenetre_apparition != null and ui._fenetre_apparition != fenetre, "la suivante prend sa place")
	scene = ui._fenetre_apparition.get_child(0)
	verifier_egal(scene.portrait.variante, 3, "la seconde découverte")
	scene._process(scene.DUREE + 0.1)
	verifier(ui._fenetre_apparition == null and ui._a_montrer.is_empty(), "tout est parti sans un clic")
	verifier_egal(Engine.max_fps, ui.FPS_REPOS, "cadence de repos rendue")
	verifier_egal(ui._decouvertes.size(), 2, "les deux restent à lire sous la patte")
	jeu.affichage.reveler("baobo", 1, true)
	ui._montrer_apparition()
	verifier(ui._fenetre_apparition != null, "une autre naissance")
	ui.ouvrir_panneau()
	verifier(ui._fenetre_apparition == null, "le panneau ouvert prend la place")
	jeu.affichage.reveler("baobo", 1, true)
	ui._montrer_apparition()
	verifier(ui._fenetre_apparition == null, "aucune scène par-dessus le panneau")
	ui.fermer_panneau()
	Engine.max_fps = cadence
	_demonter()
