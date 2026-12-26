## L'interface montée sur la bande (scenes/bande.tscn) : le bouton ouvre et ferme le panneau, les clics hors de la
## bande et entre ses zones passent toujours, la bande masquée rend ses clics, l'infobulle dit nom / niveau / métier,
## les réglages ont leurs valeurs par défaut et s'enregistrent, le démarrage avec Windows passe par reg.exe.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")

const LARGEUR := 1920

var _bande: Node2D = null


func _monter() -> Interface:
	effacer_partie_de_test()
	for fichier: String in ["reglages.cfg", "collection.json", "collection.json.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tests/" + fichier))
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	DepartTrio.completer(_bande.get_node("Jeu").partie)
	# Sans écran, la zone utile n'a pas de taille : la bande est posée à la main.
	_bande._rect_bande = Rect2i(0, 0, LARGEUR, Bande.HAUTEUR)
	_bande.place_changee.emit(Vector2i(LARGEUR, Bande.HAUTEUR))
	return _bande.get_node("Interface") as Interface


func _demonter() -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(_bande)
	_bande.free()


func _jeu() -> Jeu:
	return _bande.get_node("Jeu") as Jeu


## Clic gauche poussé dans la fenêtre de la bande, comme Windows le donnerait : tous les nœuds le voient passer.
func _cliquer(point: Vector2) -> void:
	for appuye: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appuye
		clic.position = point
		clic.global_position = point
		_bande.get_viewport().push_input(clic)


func _polygone() -> PackedVector2Array:
	_bande._mettre_a_jour_clics()
	return _bande.get_window().mouse_passthrough_polygon


func _garde(polygone: PackedVector2Array, x: float) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(x + 0.5, 32.5), polygone)


func test_la_bande_etroite_garde_la_ressource_et_le_titre_du_butin() -> void:
	var ui := _monter()
	var jeu := _jeu()
	var p := jeu.partie
	var vue := jeu.affichage
	var langue := TranslationServer.get_locale()
	p.avancer(90.0, true)
	verifier(p.aventure.niveau > 1 and not p.aventure.dernier_gain.is_empty() and not p.aventure.dernier_gain.defaite,
		"reçu et bouton Rejouer présents")
	ui.reglages.vue = "aventure"
	# Comme dans _monter, simuler la taille sans déplacer la fenêtre commune du banc.
	_bande.place_changee.emit(Vector2i(320, Bande.LIGNE))
	verifier(vue.compacte and jeu._largeur == 320.0, "disposition compacte de 320 px")
	vue.alerte = true
	p.village.niveaux.mine = 9
	ui.reglages.objectif = "mine"
	for code: String in Langues.CODES:
		Langues.choisir(code)
		p.ressources.minerai = 26999.0
		p.ressources.outils = 7199.0
		ui._actualiser_objectif()
		for res: String in ["minerai", "outils"]:
			var stock: float = p.ressources[res]
			var unite := Langues.ressource(res)
			# Montée et baisse dans la même unité, sans forcer le rafraîchissement.
			var petit_stock := 0.01 if res == "minerai" else 1000.01 # À 0 outil, le rapport 0/7200 tient.
			for valeur: float in [stock, stock + 0.75, stock + 0.99, stock + 0.75, stock + 0.99999, stock, petit_stock]:
				p.ressources[res] = valeur
				ui._process(0.1)
				var offre := p.besoin_amelioration("mine")
				var bouton := vue._bouton()
				var place := bouton.position.x - vue.MARGE_OBJECTIF
				var titre := vue._objectif_compact(place)
				var zone := vue._zone_titre(vue._cadre_titre(titre, place))
				var largeur := vue._mesure(titre, vue.TAILLE_MIN)
				var cas := "%s %s %s → %s" % [code, res, valeur, titre]
				verifier(largeur <= zone.size.x, "%s : %d px pour %d disponibles" % [cas, largeur, zone.size.x])
				# La forme la plus complète qui tient : le rapport « 7199/7200 », sinon ce qui manque.
				var manque := "−" + Langues.serrer(Panneau.Expedition._quantite(offre.manque, true))
				var rapport := "%d/%d" % [offre.stock, offre.cout[res]]
				verifier(titre.begins_with(manque) or titre.begins_with(rapport), "%s attendu %s ou %s" % [cas, manque, rapport])
				if titre.begins_with(manque):
					for plus_complete: String in vue.besoin_objectif:
						if plus_complete.begins_with(rapport):
							verifier(vue._mesure(plus_complete, vue.TAILLE_MIN) > place, cas + " alors que tient " + plus_complete)
				verifier(titre.contains(unite if valeur == stock else unite.left(3)), cas + " unité identifiable")
				verifier_egal(titre.ends_with("…"), res == "minerai", "signal du second manque : " + cas)
				if valeur == stock:
					verifier(vue.besoin_objectif[2].begins_with("−1 " + unite), "il manque exactement une unité : " + vue.besoin_objectif[2])
				verifier(vue._objectif_compact(1.0).begins_with(manque), cas + " à l'étroit, attendu " + manque)
				var rejeu := Langues.texte("AVENTURE_REJOUER", [p.aventure.niveau - 1])
				verifier(vue._mesure(rejeu, vue.TAILLE_MIN) <= bouton.size.x - 4, cas + " rejeu entier")
				verifier(bouton.end.x + 16 <= vue._terrain, "Rejouer et l'alerte laissent le titre du butin lisible : " + cas)
				verifier(not ui._stock_objectif_change(), cas + " stock mémorisé")
			p.ressources[res] = stock + 1.0
		ui._process(0.1)
		var rejeu_pret := vue._bouton()
		var pret := vue._objectif_compact(rejeu_pret.position.x - vue.MARGE_OBJECTIF)
		verifier(pret.contains(Langues.texte("EXP_PRET")), code + " prêt quand les deux stocks suffisent")
		verifier(rejeu_pret.end.x + 16 <= vue._terrain, code + " prêt sans empiéter sur le butin")
	_demonter()
	TranslationServer.set_locale(langue)


func test_la_bande_suit_le_stock_secondaire_sans_changement_de_minerai() -> void:
	var ui := _monter()
	var p := _jeu().partie
	var vue := _jeu().affichage
	var langue := TranslationServer.get_locale()
	p.village.niveaux.mine = 4
	ui.reglages.objectif = "mine"
	p.ressources.minerai = 450.0
	for code: String in Langues.CODES:
		Langues.choisir(code)
		p.ressources.outils = 0.0
		ui._actualiser_objectif()
		for outils: int in [0, 149, 150, 149]:
			p.ressources.outils = float(outils)
			ui._process(0.1)
			var pret := Langues.texte("EXP_PRET")
			verifier_egal(vue.objectif.contains(pret), outils == 150, "%s à %d outils" % [code, outils])
			if outils < 150:
				verifier(vue.objectif.contains("%d/150" % outils) and vue.objectif.contains(Langues.ressource("outils")),
					"les outils restent identifiables même avec un reçu : " + vue.objectif)
			verifier_egal(p.ressources.minerai, 450.0, "minerai constant")
	p.village.niveaux.mine = p.village.niveau_max()
	ui._actualiser_objectif()
	verifier(vue.objectif.contains(Langues.texte("VILLAGE_MAX")) and vue.unite_objectif.is_empty(), "niveau max")
	_demonter()
	TranslationServer.set_locale(langue)


func test_le_bouton_ouvre_et_ferme_le_panneau() -> void:
	var interface: Interface = _monter()
	verifier(not interface.panneau_ouvert(), "fermé au lancement")
	var bouton: Vector2 = interface.centre_du_bouton()
	verifier(absf(bouton.x - (LARGEUR - Interface.RETRAIT_BOUTON)) < 0.5, "bouton au bout droit de la bande")
	_cliquer(bouton)
	verifier(interface.panneau_ouvert(), "un clic sur le bouton ouvre le panneau")
	if interface.panneau_ouvert():
		var fenetre: Window = interface.fenetre_panneau()
		verifier(fenetre != _bande.get_window(), "le panneau a sa propre fenêtre, pas celle de la bande")
		verifier_egal(fenetre.size, Panneau.TAILLE, "petit panneau")
		verifier(fenetre.visible, "fenêtre montrée")
		verifier_egal(Panneau.Onglet.keys()[interface.panneau().onglet], "EXPEDITION", "la patte ouvre directement l’expédition")
	_cliquer(bouton)
	verifier(not interface.panneau_ouvert(), "un second clic le referme")
	_cliquer(bouton)
	verifier(interface.panneau_ouvert(), "rouvert")
	if interface.panneau_ouvert():
		# Le bouton × lui-même (un vrai clic Godot exige aussi un survol, que le banc sans écran n'a pas).
		interface.panneau()._fermer.pressed.emit()
		verifier(not interface.panneau_ouvert(), "le bouton × le referme")
	_cliquer(Vector2(LARGEUR * 0.2, 30.0))
	verifier(not interface.panneau_ouvert(), "un clic ailleurs sur la bande ne l'ouvre pas")
	_demonter()


func test_les_clics_hors_de_la_bande_et_entre_ses_zones_passent() -> void:
	var interface: Interface = _monter()
	var avant: PackedVector2Array = _polygone()
	var bouton: float = interface.centre_du_bouton().x
	verifier(_garde(avant, bouton), "le bouton garde ses clics")
	var vue := _jeu().affichage
	var entre_jeu_et_patte := (vue.position.x + vue.largeur + interface._cadre_equipe().position.x) / 2.0
	var vides: Array[float] = [_jeu().centre_couveuse() + 70.0, entre_jeu_et_patte, 10.0]
	for x: float in vides:
		verifier(not _garde(avant, x), "vide en x = %d : le clic passe" % int(x))
	interface.ouvrir_panneau()
	verifier_egal(_polygone(), avant, "panneau ouvert : la région de la bande ne grandit pas")
	for x: float in vides:
		verifier(not _garde(_polygone(), x), "panneau ouvert, vide en x = %d : le clic passe" % int(x))
	interface.fermer_panneau()
	_demonter()


## Le panneau se pose contre la bande, jamais dessus : au-dessus (barre en bas), en dessous (barre en haut), dans
## la largeur de la bande.
func test_le_panneau_se_pose_au_dessus_de_la_bande() -> void:
	var ecran := Rect2i(0, 0, 1920, 1080)
	var bande := Rect2i(0, 968, 1920, 64)
	var taille: Vector2i = Panneau.TAILLE
	var p: Vector2i = Interface.position_hors_bande(bande, ecran, 1912 - taille.x, taille)
	verifier_egal(p.y + taille.y, bande.position.y - Interface.ECART, "juste au-dessus de la bande")
	verifier_egal(p.x + taille.x, 1912, "calé à droite sur le bouton")
	var haut := Rect2i(0, 48, 1920, 64)
	verifier_egal(Interface.position_hors_bande(haut, ecran, 100, taille).y, haut.end.y + Interface.ECART, "barre en haut : en dessous")
	var etroite := Rect2i(2000, 968, 300, 64)
	var q: Vector2i = Interface.position_hors_bande(etroite, Rect2i(1920, 0, 1280, 1032), -50, taille)
	verifier_egal(q.x, 1950, "le panneau plus large que la bande peut en dépasser à gauche, dans l’écran")
	verifier(q.y + taille.y <= etroite.position.y, "jamais par-dessus la bande")
	var droite := Rect2i(2835, 936, 365, 96)
	var utile := Rect2i(1920, 0, 1280, 1032)
	var coin := Interface.position_hors_bande(droite, utile, 340, taille)
	var panneau := Rect2i(coin, taille)
	verifier(utile.encloses(panneau) and not panneau.intersects(droite), "panneau dans l’écran à droite des deux rangées")


func test_le_panneau_et_l_infobulle_restent_hors_des_grandes_barres_windows() -> void:
	var ecran := Rect2i(1920, 0, 1280, 720)
	var reglages := Reglages.new()
	for dpi: int in [144, 192]:
		var hauteur := dpi >> 1
		var utile_haut := ecran.grow_side(SIDE_TOP, -hauteur)
		var en_haut := Rect2i(ecran.position, Vector2i(365, Bande.LIGNE))
		verifier_egal(Interface.position_hors_bande(en_haut, utile_haut, 0, Panneau.TAILLE).y,
			utile_haut.position.y, "panneau au bord de la grande barre du haut")
		var utile := Rect2i(ecran.position, ecran.size - Vector2i(0, hauteur))
		var barre := {"dpi": dpi, "hauteur": hauteur, "occupes": [[0, 150], [720, 1280]]}
		var bande := Bande.position_compacte(utile, ecran, barre, reglages, dpi)
		verifier_egal(bande.end.y, ecran.end.y, "la bande tient sur la barre")
		for taille: Vector2i in [Panneau.TAILLE, Vector2i(125, 68)]:
			var coin := Interface.position_hors_bande(bande, utile, -600, taille)
			var fenetre := Rect2i(coin, taille)
			verifier(utile.encloses(fenetre) and not bande.intersects(fenetre),
				"%d ppp, fenêtre de %s hors de la barre des tâches" % [dpi, taille])


func test_masquer_la_bande_cache_les_creatures_et_rend_leurs_clics() -> void:
	var interface: Interface = _monter()
	var creature: CreatureJeu = _bande.get_node("Creatures").get_child(0) as CreatureJeu
	var x_creature: float = creature.position.x
	var x_mine: float = _jeu().centre_du_poste("mine")
	verifier(_garde(_polygone(), x_mine), "la mine garde ses clics")
	interface.ouvrir_panneau()
	interface.panneau().montrer_onglet(Panneau.Onglet.REGLAGES)
	interface.panneau()._case_masquer.button_pressed = true
	verifier(interface.reglages.bande_masquee, "réglage noté")
	verifier(not _jeu().visible and not _bande.get_node("Creatures").visible, "postes et créatures cachés")
	var masquee: PackedVector2Array = _polygone()
	verifier(not _garde(masquee, x_creature), "créature cachée : son clic passe")
	verifier(not _garde(masquee, x_mine), "mine cachée : son clic passe")
	verifier(_garde(masquee, interface.centre_du_bouton().x), "le bouton reste, pour revenir")
	var relus: Reglages = Reglages.new()
	relus.charger("user://tests/reglages.cfg")
	verifier(relus.bande_masquee, "réglage enregistré")
	interface.panneau()._case_masquer.button_pressed = false
	verifier(_jeu().visible and _garde(_polygone(), x_mine), "bande revenue")
	_demonter()


func test_l_infobulle_dit_nom_niveau_et_metier() -> void:
	var interface: Interface = _monter()
	interface.reglages.langue = "fr"
	interface.reglages.appliquer()
	var creature: CreatureJeu = _bande.get_node("Creatures").get_child(0) as CreatureJeu
	var fiche: Dictionary = _jeu().partie.trouver(creature.uid)
	interface.survoler(creature.global_position)
	verifier(interface.infobulle_visible(), "survol d'une créature : infobulle")
	if interface.infobulle_visible():
		var lignes: Array[String] = interface.infobulle().lignes()
		verifier_egal(lignes[0], Langues.nom_espece(_jeu().partie.especes[creature.espece_id]), "son nom")
		verifier_egal(lignes[1], "Niveau %d · %s" % [int(fiche["niveau"]), Langues.metier(_jeu().partie.metier(fiche))], "niveau et métier")
	interface.survoler(Vector2(-1.0, -1.0))
	verifier(not interface.infobulle_visible(), "souris sortie : plus d'infobulle")
	# Une sauvage qui traverse : son niveau vient de la partie.
	_jeu().partie.sauvage_apparue.emit({"espece": "ornisoc", "niveau": 3})
	var sauvage: CreatureJeu = null
	for enfant: Node in _jeu().get_children():
		if enfant is CreatureJeu:
			sauvage = enfant
	verifier(sauvage != null, "la sauvage est sur la bande")
	if sauvage != null:
		sauvage.position.x = 300.0  # elle entre par la gauche, hors de la bande : on la prend en chemin
		interface.survoler(sauvage.global_position)
		var lignes: Array[String] = interface.infobulle().lignes()
		verifier_egal(lignes, ["Plowpus", "Niveau 3 · Fermier", "Sauvage"], "infobulle de la sauvage")
	_demonter()


func test_la_collection_suit_la_partie() -> void:
	var interface: Interface = _monter()
	interface.reglages.langue = "en"
	interface.reglages.appliquer()
	interface.ouvrir_panneau()
	var panneau: Panneau = interface.panneau()
	panneau.montrer_onglet(Panneau.Onglet.COLLECTION)
	verifier_egal(panneau._grille.get_child_count(), _jeu().partie.especes.size(), "une carte par espèce")
	verifier_egal(panneau._resume[1].text + " " + panneau._resume[3].text, "3/%d Caught" % _jeu().partie.especes.size(), "l'équipe de départ est obtenue")
	var carte_ornisoc: Node = panneau._grille.get_node("Carte_ornisoc")
	verifier_egal((carte_ornisoc.find_child("Nom", true, false) as Label).text, "???", "pas encore vue")
	_jeu().partie.sauvage_apparue.emit({"espece": "ornisoc", "niveau": 2})
	carte_ornisoc = panneau._grille.get_node("Carte_ornisoc")
	verifier_egal((carte_ornisoc.find_child("Nom", true, false) as Label).text, "Plowpus", "vue en liberté : son nom")
	verifier(not interface.collection.est_obtenue("ornisoc"), "vue, pas obtenue")
	var locale := _jeu().partie.ajouter_rare("capioche", 2)
	verifier(not _jeu().partie.steam.confirmee(locale.uid), "historique distinct de la possession Steam")
	verifier(interface.collection.a_la_rare("capioche", 2), "la rare est notée")
	verifier_egal(panneau._resume[2].text, "Rare: 1/%d" % (_jeu().partie.especes.size() * 3), "compte des rares")
	_demonter()
	var relue := preload("res://scripts/interface/collection.gd").new()
	relue.relire("user://tests/collection.json")
	verifier(relue.est_vue("ornisoc") and relue.a_la_rare("capioche", 2), "collection enregistrée à côté de la partie")


func test_le_panneau_enregistre_les_choix_sur_la_bande_sans_attendre() -> void:
	var interface := _monter()
	var jeu := _jeu()
	var p := jeu.partie
	# Une pièce gagnée en chemin occupe déjà le premier numéro de l'inventaire.
	p.butin_actif = true
	p.hasard_butin.seed = 471
	for i: int in 150:
		if p.aventure.boss_vaincus.has("tricopaga"):
			break
		p.avancer(1.0, true)
	var uid: int = p.aventure.boss_vaincus.tricopaga
	interface.ouvrir_panneau()
	var panneau := interface.panneau()
	panneau.voir_au_village(uid)
	panneau.fiche_mon.village.cibles.mine.pressed.emit()
	verifier(jeu._occupants.mine.has(uid) and not jeu._occupants.has("atelier"), "la bande suit la fiche")
	panneau.montrer_onglet(Panneau.Onglet.RESSOURCES)
	var rythme: Label = panneau._lignes_ressources.minerai.rythme
	verifier_egal(rythme.text, Langues.texte("RESSOURCES_PAR_HEURE", [Langues.taux(p.revenus().mine)]), "taux de la mine")
	var butin := p.atelier.pieces.duplicate()
	verifier(not butin.is_empty(), "butin naturel reçu avant la commande")
	panneau.montrer_onglet(Panneau.Onglet.ATELIER)
	panneau.atelier.fabriquer.pressed.emit()
	verifier_egal(p.atelier.file.size(), 1, "une seule commande payée")
	if p.atelier.file.is_empty():
		_demonter()
		return
	var brassard: int = p.atelier.file.front().id
	verifier(not butin.has(brassard), "la commande réserve un autre numéro")
	var relue := Jeu.Partie.new()
	relue.depuis_dict(Jeu.Partie.lire_json(jeu.chemin_sauvegarde))
	verifier_egal(relue.vers_dict(), p.vers_dict(), "paiement et file enregistrés ensemble avant fermeture")
	p.avancer(p.atelier.recettes.brassard.secondes, true)
	panneau._process(1.0)
	panneau.montrer_onglet(Panneau.Onglet.INVENTAIRE)
	panneau.inventaire.ouvrir(3, "corps")
	panneau.inventaire.cases[0].pressed.emit()
	verifier_egal(panneau.inventaire.piece, brassard, "le filtre Corps sélectionne le brassard fabriqué")
	panneau.inventaire.equiper.pressed.emit()
	relue.depuis_dict(Jeu.Partie.lire_json(jeu.chemin_sauvegarde))
	verifier_egal(relue.trouver(uid).poste, "mine", "boss toujours à la mine")
	verifier_egal([relue.atelier.pieces.get(brassard), relue.porteur(brassard)], ["brassard", 3],
		"brassard relu sur le troisième Mon sans sauvegarde périodique")
	for id: int in butin:
		verifier_egal([relue.atelier.pieces.get(id), relue.porteur(id)], [butin[id], 0], "butin conservé dans le sac")
	verifier_egal(relue.vers_dict(), p.vers_dict(), "toute la partie rejouable")
	_demonter()


func test_les_etoiles_de_collection_survivent_a_une_coupure() -> void:
	var ui := _monter()
	var chemin := ui.collection.chemin
	_jeu().partie.ajouter_rare("capioche", 2)
	ui.collection.noter_vue("ornisoc")
	_demonter()
	var fichier := FileAccess.open(chemin, FileAccess.WRITE)
	fichier.store_string('{"vues":')
	fichier.close()
	var relue := Interface.Collection.new()
	relue.relire(chemin)
	verifier(relue.a_la_rare("capioche", 2), "étoile historique retrouvée sans possession Steam")
	verifier(relue.est_obtenue("capioche"), "espèce conservée dans la vitrine")


func test_la_collection_reunit_les_decouvertes_des_deux_copies() -> void:
	var ui := _monter()
	var chemin := ui.collection.chemin
	_jeu().partie.ajouter_rare("capioche", 2)
	ui.collection.noter_vue("ornisoc")
	_demonter()
	var fichier := FileAccess.open(chemin, FileAccess.WRITE)
	fichier.store_string('{"vues":["ornisoc"],"obtenues":["bouloche"]}')
	fichier.close()
	var relue := Interface.Collection.new()
	relue.relire(chemin)
	verifier(relue.est_vue("ornisoc"), "dernière rencontre conservée")
	verifier(relue.a_la_rare("capioche", 2), "étoile de la copie de secours retrouvée")
	verifier(relue.enregistrer(), "les deux historiques sont réunis")
	var sauvee := Jeu.Partie.lire_json(chemin)
	verifier("capioche:2" in sauvee.get("rares", []) and "ornisoc" in sauvee.get("vues", []),
		"le fichier réparé contient les deux découvertes")


func test_les_commandes_de_sortie_et_les_notices_sont_accessibles() -> void:
	var ui := _monter()
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	for nom: String in ["Quitter", "Licences"]:
		var bouton := panneau.find_child(nom, true, false) as Button
		verifier(bouton != null and bouton.is_visible_in_tree(), nom + " accessible depuis les réglages")
	panneau._licences.pressed.emit()
	var texte := panneau._notices.text
	for extrait: String in ["Godot Engine contributors", "GP Garcia", "2014-2021 Adobe", "SIL OPEN FONT LICENSE"]:
		verifier(texte.contains(extrait), "notice affichée " + extrait)
	panneau._licences.pressed.emit()
	verifier(panneau._options.is_visible_in_tree(), "retour aux options")
	_demonter()


func test_alerte_de_sauvegarde_annonce_la_reprise_sans_clic() -> void:
	var ui := _monter()
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	var reprise := {"en": "retry automatically", "fr": "réessaiera automatiquement", "zh_CN": "自动重试"}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		panneau.etat_sauvegarde(true)
		var alerte := panneau._etat_sauvegarde
		verifier(alerte.is_visible_in_tree() and alerte.text.contains(reprise[code]),
			"nouvel essai automatique annoncé en %s : %s" % [code, alerte.text])
		panneau.etat_sauvegarde(false)
		verifier_egal(alerte.text, Langues.texte("SAUVEGARDE_AUTO"), "fin de l’alerte en " + code)
	_demonter()
	Langues.choisir("en")


func test_sortie_refusee_si_la_partie_vient_de_changer_sur_disque() -> void:
	var ui := _monter()
	var jeu := _jeu()
	verifier(jeu.enregistrer(), "première sauvegarde de la session")
	ui.ouvrir_panneau()
	ui.panneau().montrer_onglet(Panneau.Onglet.REGLAGES)
	ui.panneau()._licences.pressed.emit()
	var autre := Jeu.Partie.new()
	autre.charger(jeu.chemin_sauvegarde, Time.get_unix_time_from_system())
	autre.crediter("outils", 70)
	verifier(autre.sauvegarder(jeu.chemin_sauvegarde, Time.get_unix_time_from_system()), "autre session")
	var chemin := jeu.chemin_sauvegarde
	var reference := FileAccess.get_sha256(chemin)
	verifier(not jeu.preparer_sortie(), "la première demande de sortie prévient du conflit")
	verifier(ui.panneau_ouvert() and ui.panneau()._etat_sauvegarde.is_visible_in_tree(), "alerte visible")
	if ui.panneau_ouvert():
		verifier_egal(ui.panneau()._quitter.text, "Quit without saving", "choix explicite après alerte")
	_demonter()
	verifier_egal(FileAccess.get_sha256(chemin), reference, "la fermeture respecte le fichier plus récent")


func test_sortie_apres_modification_du_jeu_garde_le_secours_distinct() -> void:
	_monter()
	var jeu := _jeu()
	var chemin := jeu.chemin_sauvegarde
	verifier(jeu.enregistrer(), "point de reprise")
	var empreinte := FileAccess.get_sha256(chemin)
	jeu.partie.crediter("outils", 70)
	verifier(jeu.preparer_sortie(), "sortie préparée")
	_demonter()
	verifier_egal(Jeu.Partie.lire_json(chemin).ressources.outils, 70.0, "gain de dernière seconde")
	verifier_egal(FileAccess.get_sha256(chemin + ".bak"), empreinte, "aucune écriture en double à la fermeture")


func test_le_guide_ouvre_le_carnet_sans_changer_le_parcours() -> void:
	var ui := _monter()
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	var aide := panneau.find_child("Guide", true, false) as Button
	verifier(aide != null and aide.is_visible_in_tree(), "guide accessible depuis le premier écran")
	if aide != null:
		var avant := _jeu().partie.vers_dict()
		aide.pressed.emit()
		var carnet := panneau.find_child("GuideCarnet", true, false) as Button
		verifier(carnet != null and carnet.is_visible_in_tree(), "action vers le prochain tampon")
		if carnet != null:
			carnet.pressed.emit()
			verifier(panneau.expedition.carnet.is_visible_in_tree(), "la carte est affichée")
		var apres := _jeu().partie.vers_dict()
		verifier("expedition" in avant.onglets.fermes and "expedition" not in apres.onglets.fermes,
			"partie neuve : le raccourci laisse l'onglet Expédition ouvert")
		avant.erase("onglets")
		apres.erase("onglets")
		verifier_egal(apres, avant, "le guide ne dépense rien et ne change pas le trajet")
	_demonter()


func test_activer_le_son_joue_un_signal_et_couper_l_arrete() -> void:
	var ui := _monter()
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	panneau._case_son.button_pressed = true
	var lecteur := ui.get_node_or_null("Sons") as AudioStreamPlayer
	verifier(lecteur != null and lecteur.playing, "un signal sonore confirme l'activation")
	if lecteur != null:
		var apercu := lecteur.stream as AudioStreamWAV
		verifier(apercu != null and apercu.get_length() > 0.1 and apercu.data.count(0) < apercu.data.size(),
			"signal non silencieux")
		_jeu().partie.ajouter_creature("capioche", 1, 0, "eclosion")
		verifier(lecteur.stream != apercu, "motif d'éclosion distinct")
		panneau._case_son.button_pressed = false
		_jeu().partie.ajouter_creature("bouloche", 1, 0, "capture")
		verifier(not lecteur.playing, "aucun son après désactivation")
	_demonter()


func test_reglages_par_defaut_son_coupe_et_langue_enregistree() -> void:
	Langues.choisir("fr")
	var interface: Interface = _monter()
	verifier_egal(interface.reglages.langue, "en", "anglais au premier lancement")
	verifier_egal(TranslationServer.get_locale(), "en", "la scène démarre en anglais")
	var cible: String = _jeu().partie.aventure.cible.espece
	verifier_egal(Langues.nom_espece(_jeu().partie.especes[cible]), "Pandarine", "nom du premier adversaire")
	verifier(not interface.reglages.son, "son coupé par défaut")
	verifier(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")), "le moteur est muet")
	verifier(not interface.reglages.bande_masquee, "bande visible par défaut")
	interface.ouvrir_panneau()
	var panneau: Panneau = interface.panneau()
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	verifier_egal(panneau._boutons_onglets[Panneau.Onglet.REGLAGES].nom, "Settings", "réglages en anglais")
	panneau._case_son.button_pressed = true
	verifier(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")), "son remis")
	(panneau._boutons_langues["zh_CN"] as Button).emit_signal("pressed")
	verifier_egal(TranslationServer.get_locale(), "zh_CN", "chinois choisi")
	verifier_egal(panneau._boutons_onglets[0].nom, "图鉴", "le panneau se retraduit aussitôt")
	var relus: Reglages = Reglages.new()
	relus.charger("user://tests/reglages.cfg")
	verifier(relus.son and relus.langue == "zh_CN", "réglages enregistrés à côté de la partie")
	panneau._case_son.button_pressed = false
	verifier(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")), "son recoupé")
	_demonter()
	Langues.choisir("en")


func test_demarrage_avec_windows_par_le_registre() -> void:
	var registre: Dictionary = {}
	var appels: Array[PackedStringArray] = []
	var demarrage: DemarrageWindows = DemarrageWindows.new()
	demarrage.executeur = func(arguments: PackedStringArray) -> int:
		appels.append(arguments)
		match arguments[0]:
			"add":
				registre[arguments[3]] = arguments[7]
				return 0
			"delete":
				return 0 if registre.erase(arguments[3]) else 1
			"query":
				return 0 if registre.has(arguments[3]) else 1
		return 1
	if not DemarrageWindows.disponible():
		verifier(not demarrage.activer(true), "hors Windows : rien")
		return
	verifier(not demarrage.est_actif(), "pas inscrit au départ")
	verifier(demarrage.activer(true), "inscrit")
	verifier(demarrage.est_actif(), "le registre le dit")
	var ajout: PackedStringArray = appels.filter(func(a: PackedStringArray) -> bool: return a[0] == "add")[0]
	verifier_egal(ajout[1], DemarrageWindows.CLE_RUN, "clé Run de l'utilisateur")
	verifier_egal(ajout[3], DemarrageWindows.VALEUR, "valeur du jeu")
	verifier_egal(ajout[7], DemarrageWindows.donnee_reg(DemarrageWindows.commande()), "la commande du jeu")
	verifier(demarrage.activer(false) and not demarrage.est_actif(), "retiré")
	# Guillemets échappés : reg.exe reçoit la commande entière, pas coupée au premier guillemet.
	verifier_egal(DemarrageWindows.donnee_reg("\"C:\\A B\\jeu.exe\" --path \"D:\\X\""), "\\\"C:\\A B\\jeu.exe\\\" --path \\\"D:\\X\\\"", "échappement")
	verifier(not DemarrageWindows.commande().contains("/"), "chemins Windows")
	verifier(DemarrageWindows.commande().begins_with("\""), "exécutable entre guillemets")


## Retour de RDP : Godot reste figé à 200 % alors que l'écran est repassé à 100 %. Un geste sur la poignée pendant
## l'écart ne doit rien enregistrer (la largeur 1019 au lieu de 379 venait de là), puis le jeu se relance seul.
func test_ecart_d_echelle_bloque_la_largeur_puis_relance_proprement() -> void:
	var ui := _monter()
	ui.reglages.largeur = 379
	ui.reglages.enregistrer(ui._chemin_reglages)
	# Geste commencé avant l'écart, puis largeur faussée par les coordonnées doublées.
	ui._geste = 1
	ui._largeur_avant_geste = 379
	ui._largeur_manuelle_avant_geste = ui.reglages.largeur_manuelle
	ui._decalage_avant_geste = ui.reglages.decalage
	ui.reglages.largeur = 1019
	var relances: Array = []
	_bande._lanceur_relance = func(exe: String, args: PackedStringArray) -> int:
		relances.append([exe, args])
		return 4242
	var etat := {"dpi_principal": 96}
	verifier(not _bande._suivre_echelle(etat, 192), "un seul sondage décalé : on attend la fin de la reconnexion")
	verifier(_bande.echelle_est_decalee(), "écart vu")
	verifier_egal(ui._geste, 0, "geste coupé")
	verifier_egal(ui.reglages.largeur, 379, "largeur faussée abandonnée")
	var relu := Reglages.new()
	relu.charger(ui._chemin_reglages)
	verifier_egal(relu.largeur, 379, "rien d'enregistré pendant l'écart")
	# Un clic sur la poignée pendant l'écart ne démarre aucun geste.
	_cliquer(Bande.cadre_poignee(float(_bande._rect_bande.size.x), true, 0.0).get_center())
	verifier_egal(ui._geste, 0, "poignée inerte pendant l'écart")
	verifier(_bande._suivre_echelle(etat, 192), "deuxième sondage stable : relance")
	verifier_egal(relances.size(), 1, "un seul nouveau processus")
	verifier(not _bande._suivre_echelle(etat, 192), "pas de deuxième relance")
	verifier_egal(relances.size(), 1, "toujours un seul")
	_demonter()


func test_meme_echelle_aucune_relance_et_boucle_coupee() -> void:
	_monter()
	var relances: Array = []
	_bande._lanceur_relance = func(_exe: String, _args: PackedStringArray) -> int:
		relances.append(1)
		return 1
	for i: int in 3:
		verifier(not _bande._suivre_echelle({"dpi_principal": 192}, 192), "même échelle")
	verifier(not _bande.echelle_est_decalee(), "aucun écart")
	# Relance déjà tentée vers 96 ppp mais Windows a gardé 192 : on ne relance pas en boucle.
	OS.set_environment(Bande.ENV_RELANCE_DPI, "96")
	_bande._lire_relance_dpi(192)
	verifier_egal(OS.get_environment(Bande.ENV_RELANCE_DPI), "", "variable consommée")
	for i: int in 3:
		verifier(not _bande._suivre_echelle({"dpi_principal": 96}, 192), "écart persistant sans boucle")
	verifier_egal(relances.size(), 0, "aucune relance")
	_demonter()
