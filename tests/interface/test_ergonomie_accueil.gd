## Confort de jeu, fluidité, audio et premier accueil (lot 2) :
## - FPS adaptatif : 60 FPS panneau ouvert, 15 FPS panneau fermé (y compris au démontage) ;
## - Détection auto de la langue EN/FR/zh_CN au premier lancement (Steam puis OS, sans écraser un réglage existant) ;
## - Sons enrichis (caresse, récolte, attaque spéciale, craft, fusion, fanfare rare, clic) + curseur de volume 0..100 % ;
## - Bandeau d'accueil en 3 étapes visible à la 1re partie et définitivement masqué après acquittement (reglages.cfg).
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Sons := preload("res://scripts/interface/sons.gd")
const Souris := preload("res://tests/interface/test_village.gd")

const LARGEUR := 1920

var _bande: Node2D = null
var _dossier_test := ""
var _sauvegarde_origine := ""


class FauxClientSteam:
	extends RefCounted
	var langue_jeu := ""
	var langue_ui := ""

	func getCurrentGameLanguage() -> String:
		return langue_jeu

	func getSteamUILanguage() -> String:
		return langue_ui


func _monter(conserver_dossier := false) -> Interface:
	if not conserver_dossier:
		_sauvegarde_origine = str(ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE, Jeu.SAUVEGARDE))
		_dossier_test = "user://tests/ergo-%d" % Time.get_ticks_usec()
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, _dossier_test.path_join("sauvegarde.json"))
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	_bande._rect_bande = Rect2i(0, 0, LARGEUR, Bande.HAUTEUR)
	_bande.place_changee.emit(Vector2i(LARGEUR, Bande.HAUTEUR))
	return _bande.get_node("Interface") as Interface


func _demonter(effacer := true) -> void:
	if _bande != null:
		(Engine.get_main_loop() as SceneTree).root.remove_child(_bande)
		_bande.free()
		_bande = null
	if effacer and not _dossier_test.is_empty():
		ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, _sauvegarde_origine)
		for f: String in ["sauvegarde.json", "sauvegarde.json.bak", "reglages.cfg", "collection.json", "collection.json.bak"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_dossier_test.path_join(f)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_dossier_test))
		_dossier_test = ""


func _jeu() -> Jeu:
	return _bande.get_node("Jeu") as Jeu


func test_fps_adaptatif_panneau_ouvert_et_ferme() -> void:
	var fps_avant := Engine.max_fps
	var ui := _monter()
	verifier_egal(Engine.max_fps, Interface.FPS_REPOS, "15 FPS au repos panneau fermé")
	ui.ouvrir_panneau()
	verifier(ui.panneau_ouvert(), "panneau ouvert")
	verifier_egal(Engine.max_fps, Interface.FPS_PANNEAU, "60 FPS dès l'ouverture du panneau")
	ui.fermer_panneau()
	verifier(not ui.panneau_ouvert(), "panneau fermé")
	verifier_egal(Engine.max_fps, Interface.FPS_REPOS, "retour à 15 FPS dès la fermeture")
	# Fermer l'arbre pendant que le panneau est ouvert doit aussi rétablir 15 FPS.
	ui.ouvrir_panneau()
	verifier_egal(Engine.max_fps, Interface.FPS_PANNEAU, "60 FPS à la réouverture")
	_demonter()
	verifier_egal(Engine.max_fps, Interface.FPS_REPOS, "retour à 15 FPS à la sortie de scène")
	Engine.max_fps = fps_avant


func test_detection_langue_premier_lancement() -> void:
	# Reglages.new() reste en anglais pour préserver les tests et constructeurs directs.
	var brut := Reglages.new()
	verifier_egal(brut.langue, "en", "Reglages.new() reste en anglais par défaut")

	# Priorité Steam > OS > en, avec normalisation des formats Steam et BCP-47.
	verifier_egal(Langues.detecter("french", "en_US"), "fr", "Steam french prime sur OS anglais")
	verifier_egal(Langues.detecter("schinese", "fr_FR"), "zh_CN", "Steam schinese prime sur OS français")
	verifier_egal(Langues.detecter("english", "fr_FR"), "en", "Steam english prime sur OS français")
	verifier_egal(Langues.detecter("german", "fr_CA"), "fr", "Steam non pris en charge : repli sur OS fr_CA")
	verifier_egal(Langues.detecter("", "zh-Hans-CN"), "zh_CN", "OS chinois simplifié détecté")
	verifier_egal(Langues.detecter("", "zh_CN"), "zh_CN", "OS zh_CN détecté")
	verifier_egal(Langues.detecter("", "fr_FR"), "fr", "OS fr_FR détecté")
	verifier_egal(Langues.detecter("", "en_GB"), "en", "OS en_GB détecté")
	verifier_egal(Langues.detecter("", "ja_JP"), "en", "OS non traduit : repli anglais")

	# Lecture Steam via faux client (getCurrentGameLanguage puis getSteamUILanguage).
	var faux := FauxClientSteam.new()
	faux.langue_jeu = "french"
	faux.langue_ui = "english"
	verifier_egal(Langues.normaliser(Langues.langue_steam(faux)), "fr", "langue du jeu Steam lue en priorité")
	faux.langue_jeu = "german"
	faux.langue_ui = "schinese"
	verifier_egal(Langues.normaliser(Langues.langue_steam(faux)), "zh_CN", "repli sur la langue UI Steam si jeu non traduit")

	# Premier lancement sans reglages.cfg : détection active vs inactive.
	var dossier := "user://tests/langue-%d" % Time.get_ticks_usec()
	var chemin := dossier.path_join(Reglages.FICHIER)
	var sans_auto := Reglages.new()
	sans_auto.charger(chemin, false, "french", "fr_FR")
	verifier_egal(sans_auto.langue, "en", "sans détection auto, défaut anglais préservé")

	var premier_fr := Reglages.new()
	premier_fr.charger(chemin, true, "french", "en_US")
	verifier_egal(premier_fr.langue, "fr", "premier lancement Steam FR")

	var premier_zh := Reglages.new()
	premier_zh.charger(chemin, true, "", "zh_CN")
	verifier_egal(premier_zh.langue, "zh_CN", "premier lancement OS zh_CN")

	# Une fois reglages.cfg enregistré, la préférence du joueur n'est jamais écrasée.
	var choix := Reglages.new()
	choix.langue = "en"
	verifier(choix.enregistrer(chemin), "reglages.cfg créé")
	var relu := Reglages.new()
	relu.charger(chemin, true, "french", "fr_FR")
	verifier_egal(relu.langue, "en", "langue enregistrée respectée malgré Steam/OS français")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dossier))


func test_sons_enrichis_et_volume_reglages() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	var langue_avant := TranslationServer.get_locale()
	# 1. Vérifier tous les motifs enrichis de Sons (non vides, non silencieux, distincts).
	var lecteur := Sons.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(lecteur)
	lecteur.regler(true, false, 70)
	var attendus := ["activation", "naissance", "capture", "evolution", "caresse", "recolte",
		"speciale", "craft", "fusion", "rare", "clic"]
	var empreintes := {}
	for motif: String in attendus:
		lecteur.stop()
		lecteur.jouer(motif)
		verifier_egal(lecteur.dernier_motif, motif, "motif joué : " + motif)
		var onde := lecteur.stream as AudioStreamWAV
		verifier(onde != null and onde.data.size() > 200 and onde.data.count(0) < onde.data.size(),
			"onde sonore valide pour " + motif)
		if onde != null:
			var h := hash(onde.data)
			verifier(not empreintes.has(h), "motif distinct : " + motif)
			empreintes[h] = motif
	# Protection de la fanfare rare : un clic ne coupe pas la fanfare en cours.
	lecteur.stop()
	lecteur.jouer("rare")
	verifier(lecteur.playing and lecteur.dernier_motif == "rare", "fanfare rare active")
	lecteur.jouer("clic")
	verifier_egal(lecteur.dernier_motif, "rare", "un clic ne coupe pas la fanfare rare")
	# Volume à 0 coupe proprement le lecteur.
	lecteur.regler(true, false, 0)
	verifier(not lecteur.actif and not lecteur.playing, "volume 0 rend le lecteur inactif")
	lecteur.free()

	# 2. Intégration dans Interface + Panneau (volume sauvegardé + déclencheurs réels en jeu).
	var ui := _monter()
	var jeu := _jeu()
	var p := jeu.partie
	var sons := ui.get_node("Sons") as Sons
	verifier(not ui.reglages.son and ui.reglages.volume_son == Reglages.VOLUME_DEFAUT,
		"son coupé par défaut, volume doux à %d %%" % Reglages.VOLUME_DEFAUT)
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	verifier(panneau._curseur_volume.is_visible_in_tree(), "curseur de volume visible dans Réglages")
	panneau._case_son.button_pressed = true
	verifier(not AudioServer.is_bus_mute(bus), "bus Master actif")

	# Changement de volume à 35 % -> bus AudioServer + libellé + persistance reglages.cfg.
	panneau._curseur_volume.value = 35
	verifier_egal(ui.reglages.volume_son, 35, "volume mis à 35 %")
	verifier(panneau._valeur_volume.text.contains("35"), "pourcentage affiché : " + panneau._valeur_volume.text)
	verifier(is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.35)), "gain Master ajusté à 35 %")
	var relu := Reglages.new()
	relu.charger(_dossier_test.path_join(Reglages.FICHIER))
	verifier_egal(relu.volume_son, 35, "volume persisté dans reglages.cfg")

	# Volume à 0 % coupe le bus Master sans perdre l'interrupteur.
	panneau._curseur_volume.value = 0
	verifier(AudioServer.is_bus_mute(bus) and not sons.actif, "volume 0 % coupe le son")
	panneau._curseur_volume.value = 75
	verifier(not AudioServer.is_bus_mute(bus) and sons.actif, "volume rétabli à 75 %")

	# Déclencheurs audio en partie : caresse, récolte, attaque spéciale, craft, fusion, rare, clic.
	var creature := _bande.get_node("Creatures").get_child(0) as CreatureJeu
	creature.coup_de_pouce()
	verifier_egal(sons.dernier_motif, "caresse", "caresse sur la bande -> son caresse")

	jeu._recolter_poste(p.postes()[0])
	ui._process(0.0)
	verifier_egal(sons.dernier_motif, "recolte", "récolte sur la bande -> son récolte")

	p.speciale_declenchee.emit({"uid": 1, "competence": "test"})
	verifier_egal(sons.dernier_motif, "speciale", "attaque spéciale -> son spéciale")

	# Craft terminé.
	p.ressources.minerai = 100.0
	p.ressources.recolte = 100.0
	p.ressources.outils = 100.0
	verifier(p.fabriquer("brassard"), "commande brassard lancée")
	p.atelier.avancer(float(p.atelier.recettes.brassard.secondes) + 1.0)
	ui._process(0.0)
	verifier_egal(sons.dernier_motif, "craft", "fin de fabrication -> son craft")

	# Fusion d'équipement.
	p.atelier._livrer(9001, "brassard", 0)
	p.atelier._livrer(9002, "brassard", 0)
	p.atelier._livrer(9003, "brassard", 0)
	ui._verifier_atelier_sons()
	panneau.montrer_onglet(Panneau.Onglet.INVENTAIRE)
	panneau.inventaire.montrer_piece(9001)
	panneau.inventaire.fusionner.pressed.emit()
	verifier_egal(sons.dernier_motif, "fusion", "fusion d'équipement -> son fusion")

	# Fanfare de rare.
	jeu.affichage.reveler("capioche", 2, true, 0)
	verifier_egal(sons.dernier_motif, "rare", "révélation rare -> fanfare rare")

	# Clic discret dans le panneau (une fois la fanfare terminée).
	sons.stop()
	panneau._boutons_onglets[Panneau.Onglet.COLLECTION].pressed.emit()
	verifier_egal(sons.dernier_motif, "clic", "changement d'onglet -> clic discret")

	# Désactiver le son remet le bus muet.
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	panneau._case_son.button_pressed = false
	verifier(AudioServer.is_bus_mute(bus), "son recoupé proprement")
	_demonter()
	Langues.choisir(langue_avant)


func _etape_faite(panneau: Panneau, index: int) -> bool:
	var cadre := panneau._accueil_etapes[index].get_theme_stylebox("normal") as StyleBoxFlat
	return cadre.border_color == Panneau.Style.VERT


func test_observer_le_premier_boss_avant_et_apres_la_progression_auto() -> void:
	Langues.charger_traductions()
	for auto: bool in [false, true]:
		var cas := Souris.new()
		var p := cas.p
		p.hasard.seed = 35
		p.nouvelle()
		var collection := Panneau.Collection.new()
		collection.suivre(p)
		var vue := cas.panneau
		cas.vue.size = Panneau.TAILLE
		(Engine.get_main_loop() as SceneTree).root.add_child(cas.vue)
		vue.preparer(p, collection, Reglages.new(), null)
		cas.vue.add_child(vue)
		cas.vue.notify_mouse_entered()
		if auto:
			for i: int in 150:
				if p.aventure.niveau_debloque > 1:
					break
				p.avancer(1.0, true)
			verifier_egal(p.aventure.niveau_debloque, 2, "carte 2 débloquée sans action")
		cas._disposer(vue)
		verifier(vue.aventure.is_visible_in_tree() and vue._bandeau_accueil.is_visible_in_tree(), "déjà sur Aventure")
		verifier_egal(_etape_faite(vue, 0), auto, "la victoire sur le boss garde son indicateur")
		verifier(not _etape_faite(vue, 1), "la progression seule ne valide pas Équipe & Expédition")
		var a := p.aventure
		var avant := [a.niveau, a.niveau_progression, a.niveau_debloque, a.carte_ciblee, vue.expedition._destination]
		cas._cliquer(vue._accueil_etapes[0])
		var carnet := vue.expedition.carnet
		verifier(carnet != null and carnet.is_visible_in_tree() and not vue._bandeau_accueil.is_visible_in_tree(),
			"le premier clic ouvre le carnet devant Aventure")
		if carnet != null:
			var boss: String = a.niveaux[0].boss
			verifier(carnet.numero == 1 and carnet._cartes[0].has_focus() and carnet._cartes[0].button_pressed,
				"première carte active au clavier")
			verifier(carnet._boss.is_visible_in_tree() and carnet._boss.espece_id == boss
				and carnet._textes.nom.is_visible_in_tree() and carnet._textes.nom.text.contains(Langues.nom_espece(p.especes[boss])),
				"le portrait et le nom du premier boss sont affichés")
		verifier_egal([a.niveau, a.niveau_progression, a.niveau_debloque, a.carte_ciblee, vue.expedition._destination],
			avant, "observer ne change ni progression ni destination")
		cas._cliquer(vue._direct)
		verifier(not _etape_faite(vue, 1), "le seul carnet du boss ne vaut pas préparation")
		cas._cliquer(vue._accueil_etapes[1])
		verifier(vue.expedition._preparation.is_visible_in_tree(), "l'étape 2 ouvre la préparation même après le carnet")
		cas._cliquer(vue._direct)
		verifier(_etape_faite(vue, 1), "la visite valide l'étape 2, y compris dès la carte 1")
		verifier(not _etape_faite(vue, 2), "l'amélioration reste à faire")
		cas._demonter()


func test_observer_le_boss_preserve_la_cible_et_la_preparation_en_attente() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var a := cas.p.aventure
	verifier(a.choisir_carte(2), "une boucle existe déjà sur la carte 2")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	vue.expedition._choisir_carte(1)
	cas._cliquer(vue._direct)
	verifier(_etape_faite(vue, 1), "la visite directe d'Expédition compte aussi")
	cas._cliquer(vue._accueil_etapes[0])
	verifier_egal([a.niveau, a.carte_ciblee, vue.expedition._destination], [2, 2, 1],
		"le carnet laisse intactes la boucle et la préparation en attente")
	cas._demonter()


func test_visite_equipe_par_onglet_reste_marquee_a_la_reouverture() -> void:
	var ui := _monter()
	ui.ouvrir_panneau()
	ui.panneau()._boutons_onglets[Panneau.Onglet.EQUIPE].pressed.emit()
	verifier(ui.panneau().mon_equipe.is_visible_in_tree(), "visite de Mon équipe")
	ui.fermer_panneau()
	ui.ouvrir_panneau()
	verifier(_etape_faite(ui.panneau(), 1), "visite retenue malgré la fermeture du panneau")
	_demonter()


func test_bandeau_accueil_trois_etapes_et_acquittement() -> void:
	var langue_avant := TranslationServer.get_locale()
	var ui := _monter()
	verifier(not ui.reglages.accueil_vu, "première partie : accueil non encore vu")
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	var bandeau := panneau._bandeau_accueil
	verifier(bandeau.is_visible_in_tree(), "bandeau d'accueil visible à la première ouverture sur Aventure")
	verifier_egal(panneau._accueil_etapes.size(), 3, "trois étapes guidées")
	verifier(not bandeau.get_global_rect().intersects(panneau.aventure.carnet.get_global_rect()),
		"le bandeau ne recouvre pas le carnet de voyage")

	# Vérifier les traductions EN / FR / zh_CN du bandeau et des 3 étapes.
	for code: String in Langues.CODES:
		Langues.choisir(code)
		panneau.rafraichir()
		verifier(panneau._accueil_titre.text != "" and panneau._accueil_fermer.text != "", "titre et bouton traduits en " + code)
		for etape: Button in panneau._accueil_etapes:
			verifier(etape.text != "", "étape traduite en " + code)

	# Cliquer les raccourcis d'étapes ouvre Expédition puis Village sans faire disparaître le bandeau.
	panneau._accueil_etapes[1].pressed.emit()
	verifier(panneau.expedition.is_visible_in_tree() and not bandeau.is_visible_in_tree(), "étape 2 -> Expédition")
	panneau._direct.pressed.emit()
	verifier(bandeau.is_visible_in_tree(), "le bandeau reste visible tant qu'il n'est pas acquitté")
	panneau._accueil_etapes[2].pressed.emit()
	verifier(panneau.fiche_mon.is_visible_in_tree(), "étape 3 -> Village")
	panneau._direct.pressed.emit()
	verifier(bandeau.is_visible_in_tree(), "le bandeau revient sur Aventure avant acquittement")

	# Acquittement définitif : disparaît immédiatement et se persiste dans reglages.cfg.
	panneau._accueil_fermer.pressed.emit()
	verifier(ui.reglages.accueil_vu, "accueil marqué comme vu")
	verifier(not bandeau.is_visible_in_tree(), "bandeau masqué après acquittement")
	var relu := Reglages.new()
	relu.charger(_dossier_test.path_join(Reglages.FICHIER))
	verifier(relu.accueil_vu, "acquittement persisté dans reglages.cfg")

	# Réouverture du panneau et relance complète sur le même dossier : ne réapparaît plus jamais.
	ui.fermer_panneau()
	ui.ouvrir_panneau()
	verifier(not ui.panneau()._bandeau_accueil.is_visible_in_tree(), "absent à la réouverture du panneau")
	_demonter(false)

	var ui2 := _monter(true)
	verifier(ui2.reglages.accueil_vu, "acquittement relu au redémarrage")
	ui2.ouvrir_panneau()
	verifier(not ui2.panneau()._bandeau_accueil.is_visible_in_tree(), "absent après redémarrage du jeu")
	_demonter(true)
	Langues.choisir(langue_avant)
