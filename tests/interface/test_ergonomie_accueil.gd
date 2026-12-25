## Confort de jeu, fluidité et audio (lot 2). Les premiers pas sont dans test_onglets_progressifs.gd :
## - FPS adaptatif : 60 FPS panneau ouvert, 15 FPS panneau fermé (y compris au démontage) ;
## - Détection auto de la langue EN/FR/zh_CN au premier lancement (Steam puis OS, sans écraser un réglage existant) ;
## - Sons enrichis (caresse, récolte, attaque spéciale, craft, fusion, fanfare rare, clic) + curseur de volume 0..100 %.
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Sons := preload("res://scripts/interface/sons.gd")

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


## Expédition, Ressources et Réglages, dans chaque langue : rien ne sort de la page, aucun texte plus large que sa place,
## un seul bouton jaune au plus.
func test_trois_pages_tiennent_dans_chaque_langue() -> void:
	var ui := _monter()
	_jeu().partie.onglets.tout_ouvrir()
	ui.ouvrir_panneau()
	var zone := Panneau.ZONE_PAGE.grow(1)
	for langue: String in Langues.CODES:
		ui.panneau()._sur_langue(langue)
		for onglet: int in [Panneau.Onglet.EXPEDITION, Panneau.Onglet.RESSOURCES, Panneau.Onglet.REGLAGES]:
			ui.panneau().montrer_onglet(onglet)
			var page: Control = ui.panneau()._pages[onglet]
			verifier(page.is_visible_in_tree(), "page %d affichée" % onglet)
			# Un test se joue sans image : chaque conteneur se range ici, le plus grand d'abord.
			for passe: int in 2:
				for c: Node in page.find_children("*", "Container", true, false):
					c.notification(Container.NOTIFICATION_SORT_CHILDREN)
			var jaunes := 0
			for n: Node in page.find_children("*", "Control", true, false):
				var c := n as Control
				if not c.is_visible_in_tree() or not (c is Label or c is Button) or c.text == "":
					continue
				var ou := "%s · page %d · « %s »" % [langue, onglet, c.text]
				var place := Rect2(ui.panneau().get_global_transform().affine_inverse() * c.global_position, c.size)
				verifier(zone.encloses(place), "%s dans la page (%s)" % [ou, place])
				if c is Label:
					var texte := c as Label
					var police := texte.get_theme_font("font")
					var taille := texte.get_theme_font_size("font_size")
					if texte.autowrap_mode == TextServer.AUTOWRAP_OFF:
						for ligne: String in texte.text.split("\n"):
							verifier(police.get_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x <= texte.size.x + 1, ou + " entier")
				elif not (c as Button).disabled and c.has_theme_stylebox_override("normal"):
					var fond := c.get_theme_stylebox("normal") as StyleBoxFlat
					if fond != null and fond.bg_color == Panneau.Style.JAUNE:
						jaunes += 1
			verifier(jaunes <= 1, "%s · page %d : %d bouton(s) principal(aux)" % [langue, onglet, jaunes])
	_demonter()


func test_apercus_de_bande_suivent_le_reglage() -> void:
	var ui := _monter()
	ui.ouvrir_panneau()
	var apercus: Array = ui.panneau()._page_des_reglages.apercus
	verifier_egal(apercus.map(func(a: Control) -> String: return a.vue), Array(Reglages.VUES), "un aperçu par disposition, dans l'ordre")
	for actif: bool in [true, false]:
		ui.panneau()._case_dessus.button_pressed = actif
		for apercu: Control in apercus:
			verifier_egal(apercu.au_dessus, actif, "l'aperçu %s suit l'interrupteur" % apercu.vue)
	_demonter()
