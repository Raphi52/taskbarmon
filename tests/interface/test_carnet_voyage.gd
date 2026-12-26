## Cliquer dans le vrai panneau, y compris le marque-page en marge de la préparation.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := Panneau.Langues

var cas := Souris.new()
var p := cas.p
var vue := cas.panneau
var e: Panneau.Expedition
var langue := TranslationServer.get_locale()


func _debut() -> void:
	Langues.choisir("fr")
	cas._monter()
	DepartTrio.nouvelle(p)
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	e = vue.expedition


func _fin() -> void:
	cas._demonter()
	TranslationServer.set_locale(langue)


func _clic(b: Button) -> void:
	verifier(b.is_visible_in_tree() and not b.disabled, "action accessible " + b.text)
	cas._cliquer(b)


func _touche(touche: Key) -> void:
	for appui: bool in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = touche
		evenement.pressed = appui
		cas.vue.push_input(evenement, true)
	cas._disposer(vue)


## Les rôles se règlent dans Mon équipe. Le brouillon revient avec le joueur dans Expédition.
func _role(role: String, i: int) -> void:
	_clic(vue.expedition._boutons.modifier)
	_clic(vue.mon_equipe._boutons["place%d" % i])
	_clic(vue.mon_equipe._boutons[role])
	_clic(vue.mon_equipe._boutons.expedition)


func _appliquer() -> void:
	_clic(vue.expedition._boutons.modifier)
	_clic(vue.mon_equipe._boutons.appliquer)
	_clic(vue.mon_equipe._boutons.expedition)


func test_acces_des_la_premiere_seconde() -> void:
	_debut()
	var avant := p.vers_dict()
	var entree: Button = e._boutons.carnet
	var cadre := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
	for controle: Control in e._preparation.get_children():
		if controle.visible:
			verifier(cadre.encloses(controle.get_global_rect()), "préparation dans le panneau " + controle.name)
	verifier(entree.text.contains("0/30 tampons") and entree.text.contains("Capture Knitpaca"), "résumé accessible immédiatement")
	_clic(entree)
	var livre := e.carnet
	verifier(livre.is_visible_in_tree() and not e._boutons.lancer.is_visible_in_tree(), "aucune commande cachée active")
	verifier_egal(livre._cartes.size(), 10, "tous les voyages")
	var prevision := livre._textes.case13.text
	verifier_egal(livre._textes.case23.text, "26", "gisements sans le butin de combat")
	_clic(livre._cartes[9])
	verifier(livre._preparer.disabled and livre._textes.consigne.text.contains("9"), "pic verrouillé et prérequis")
	verifier(livre._textes.astuce.text.contains("Aperçu"), "distinguer une carte verrouillée d'une tentative possible")
	cas._cliquer(livre._preparer)
	verifier(livre.visible and livre.numero == 10, "un verrou ne choisit pas de carte")
	_clic(livre._suite)
	verifier_egal(livre.numero, 1, "retour au prochain objectif")
	_clic(livre._retour)
	verifier(entree.has_focus(), "le retour rend la main au marque-page")
	verifier_egal(p.vers_dict(), avant, "aucun achat ni effet de bord")
	var secondes := _secondes_jouees()
	verifier(secondes < 60, "première capture avant une minute, %d s" % secondes)
	verifier_egal([p.aventure.dernier_gain.espece, p.aventure.dernier_gain.capture], ["tricopaga", true], "Tricopaga capturé")
	verifier_egal(prevision, "%d s" % secondes, "prévision hors repos égale au premier tour joué")
	_fin()


## Mesure indépendante du chrono, comme _tour de tests/jeu/test_carnet.gd : fin du
## repos, puis secondes de jeu comptées une à une jusqu'à la prise réellement jouée.
func _secondes_jouees() -> int:
	var a := p.aventure
	var numero := a.niveau
	if a.repos > 0:
		p.avancer(a.repos - p.fraction_seconde, true)
	verifier_egal([a.niveau, a.etape, a.secondes, a.repos], [numero, 0, 0, 0], "départ du tour mesuré")
	var secondes := 0
	while a.repos == 0 and secondes < 600:
		p.avancer(1.0, true)
		secondes += 1
	verifier_egal([a.dernier_gain.get("type"), a.dernier_gain.get("defaite"), a.dernier_gain.get("niveau")],
		["boss", false, numero], "victoire jouée sur la carte %d" % numero)
	return secondes


func test_clavier_onglets_et_changement_de_langue_en_pleine_consultation() -> void:
	_debut()
	_touche(KEY_TAB)
	verifier(e._boutons.carnet.has_focus(), "le premier Tab atteint le carnet")
	_touche(KEY_ENTER)
	var livre := e.carnet
	verifier(livre != null and livre.is_visible_in_tree(), "Entrée ouvre le carnet")
	if livre == null:
		_fin()
		return
	_touche(KEY_DOWN)
	_touche(KEY_RIGHT)
	verifier_egal(livre.numero, 4, "flèches en grille")
	_touche(KEY_LEFT)
	_touche(KEY_UP)
	verifier_egal(livre.numero, 1, "retour à la première case")
	_touche(KEY_TAB)
	verifier(livre._preparer.has_focus(), "Tab passe de la carte à sa préparation")
	_touche(KEY_ENTER)
	verifier(not livre.visible and e._boutons.place0.has_focus(), "le vrai sélecteur au clavier")
	verifier_egal(p.aventure.carte_ciblee, 0, "Entrée n'applique rien")
	_clic(e._boutons.carnet)
	_clic(livre._cartes[6])
	vue.reglage_change.connect(func(cle: String) -> void:
		if cle == "langue":
			Langues.choisir(vue.reglages.langue))
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Panneau.Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
		verifier_egal(TranslationServer.get_locale(), code, "langue du panneau")
		verifier(livre.is_visible_in_tree() and livre.numero == 7, "feuillet retrouvé")
		verifier_egal(livre._textes.lieu.text, "7 · " + Langues.texte("CARTE_MARMITE_NUAGES"), "destination traduite")
		verifier_egal(livre._preparer.text, Langues.texte("EXP_VERROU"), "bouton traduit")
		_touche(KEY_RIGHT)
		verifier_egal(livre.numero, 8, "reprendre au clavier après les réglages")
		_touche(KEY_LEFT)
	_touche(KEY_ESCAPE)
	verifier(e._boutons.carnet.has_focus() and not livre.visible, "Échap revient à la préparation")
	_touche(KEY_ENTER)
	_touche(KEY_BACKSPACE)
	verifier(e._boutons.carnet.has_focus() and not livre.visible, "Retour arrière retrouve aussi la préparation")
	verifier_egal(e._destination, 1, "boucle en attente conservée")
	e._boutons.carnet.grab_focus()
	_touche(KEY_TAB)
	verifier(e._boutons.suivante.has_focus(), "Tab saute la flèche indisponible de la première carte")
	_fin()


func test_composer_et_revenir_sans_ecraser_le_brouillon() -> void:
	_debut()
	p.avancer(90, true)
	vue._process(1)
	var avant := p.vers_dict()
	_clic(e._boutons.place1)
	_clic(e._boutons.modifier)
	_clic(vue.mon_equipe._boutons.candidat0)
	_clic(vue.mon_equipe._boutons.composer)
	_clic(vue.mon_equipe._boutons.recolte)
	_clic(vue.mon_equipe._boutons.expedition)
	_clic(e._boutons.precedente)
	var choix := [e.equipe.duplicate(), e.priorites.duplicate(), e.place, e._destination]
	verifier(e.equipe != p.aventuriers and not e.priorites.is_empty(), "équipier et priorité proposés")
	verifier(e._boutons.carnet.text.contains("Carte 2"), "le résumé suit le choix en attente")
	_clic(e._boutons.carnet)
	var livre := e.carnet
	verifier_egal(livre.numero, 2, "le marque-page retrouve le brouillon")
	_clic(livre._cartes[0])
	var prevision: Dictionary = p.prevoir_cartes(e.equipe, e.priorites).cartes[1]
	verifier_egal(livre._textes.case23.text, str(prevision.recolte_parcours), "prévision du brouillon")
	_clic(livre._preparer)
	verifier(livre.visible and livre._textes.consigne.text.contains("Remplacer"), "protéger la destination en attente")
	_clic(livre._retour)
	verifier_egal([e.equipe, e.priorites, e.place, e._destination], choix, "retour sans toucher au brouillon")
	e.ouvrir_carnet(1)
	_clic(livre._preparer)
	_clic(livre._preparer)
	verifier_egal([e.equipe, e.priorites, e.place, e._destination], [choix[0], choix[1], choix[2], 1], "seule la destination change")
	verifier_egal(p.vers_dict(), avant, "toujours aucune application ni dépense")
	_appliquer()
	_clic(e._boutons.lancer)
	verifier_egal([p.aventuriers, p.aventure.carte_ciblee], [choix[0], 1], "boucle et équipe appliquées")
	verifier_egal(p.trouver(p.aventuriers[1]).priorite, "recolte", "priorité du remplaçant")
	_fin()


func test_carte_choisie_record_obtenu_et_reouverture_depuis_la_sauvegarde() -> void:
	_debut()
	p.avancer(90, true)
	vue._process(1)
	var avant := p.vers_dict()
	_clic(e._boutons.carnet)
	var livre := e.carnet
	_clic(livre._cartes[0])
	_clic(livre._preparer)
	verifier(e._boutons.rester.button_pressed and not e._boutons.lancer.disabled, "répétition proposée")
	_role("recolte", 1)
	_role("recolte", 2)
	var prevu: Dictionary = p.prevoir_cartes(e.equipe, e.priorites).cartes[1]
	verifier_egal(p.vers_dict(), avant, "aucun achat ni choix appliqué")
	_appliquer()
	_clic(e._boutons.lancer)
	verifier_egal(p.aventure.carte_ciblee, 1, "répétition de la bonne carte")
	_clic(e._boutons.carnet)
	_clic(livre._cartes[0])
	var ancien: int = p.aventure.carnet.carte(1).record_recolte
	p.avancer(p.aventure.repos + prevu.duree, true)
	vue._process(1)
	var gain := p.aventure.dernier_gain
	verifier_egal([gain.niveau, gain.type, gain.recolte_parcours], [1, "boss", prevu.recolte_parcours], "vrai tour terminé")
	verifier(gain.recolte_parcours > ancien, "record de récolte amélioré")
	verifier_egal(livre._textes.case22.text, str(gain.recolte_parcours), "record actualisé carnet ouvert")
	_clic(livre._retour)
	var fichier := "user://tests/voyage-%d.json" % Time.get_ticks_usec()
	verifier(p.sauvegarder(fichier, 1000), "sauvegarde locale de test")
	DepartTrio.nouvelle(p)
	verifier(not p.charger(fichier, 1000).is_empty(), "rechargement de la partie")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	_clic(e._boutons.carnet)
	_clic(livre._cartes[0])
	verifier_egal(livre._textes.case22.text, str(gain.recolte_parcours), "record relu après fermeture")
	verifier_egal(livre._textes.case12.text, Panneau.Expedition.Village.temps(p.aventure.carnet.carte(1).record_secondes), "chrono conservé séparément")
	print("CARNET UI · carte 1 · récolte ", ancien, " → ", livre._textes.case22.text, " relue")
	_clic(livre._retour)
	_clic(e._boutons.avancer)
	_clic(e._boutons.lancer)
	verifier_egal(p.aventure.carte_ciblee, 0, "retour à la campagne")
	_fin()


## Mesurer les glyphes rendus par la police du contrôle. Godot peut agrandir un
## bouton trop étroit au-delà de sa place, même quand son texte reste lisible.
func _mesurer(b: Control, largeur: float, hauteur: float) -> void:
	var contexte := "%s %s · %s" % [TranslationServer.get_locale(), b.name, b.get("text")]
	var police := b.get_theme_font("font")
	var taille := b.get_theme_font_size("font_size")
	var marges := b.get_theme_stylebox("normal").get_minimum_size() if b is Button else Vector2.ZERO
	for ligne: String in b.get("text").split("\n"):
		var pixels := police.get_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + marges.x
		verifier(pixels <= largeur, "%s · ligne de %d px pour %d" % [contexte, pixels, largeur])
	var mini := b.get_minimum_size()
	verifier(mini.y <= hauteur, "%s · hauteur de %d px pour %d" % [contexte, mini.y, hauteur])


func _relire() -> void:
	var livre := e.carnet
	for b: Button in livre._cartes:
		_mesurer(b, 216, 88)
		verifier(b.get_theme_font_size("font_size") >= 12, "nom de lieu lisible " + b.text)
	if livre._suite.visible:
		_mesurer(livre._suite, 442, 44)
	_mesurer(livre._retour, 220, 40)
	_mesurer(livre._preparer, 348, 40)
	for id: String in livre._textes:
		var l := livre._textes[id]
		_mesurer(l, l.size.x, l.size.y)
		verifier(livre.get_global_rect().encloses(l.get_global_rect()), "texte dans le carnet " + l.text)
		if id.begins_with("case"):
			var colonne := int(id.right(1))
			var limite: int = [780, 926, 1046, 1170][colonne]
			verifier(l.get_rect().end.x <= limite, "colonne " + l.text)
		elif id in ["lieu", "nom"]:
			verifier(l.get_rect().end.x <= 820, "légende " + l.text)


func test_dix_destinations_en_trois_langues_et_ouverture_depuis_le_direct() -> void:
	_debut()
	var avant := p.vers_dict()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		for n: int in range(1, 11):
			e.ouvrir_carnet(n)
			var livre := e.carnet
			verifier_egal(livre.numero, n, "ouvrir la destination demandée")
			verifier_egal(livre._boss.espece_id, p.aventure.niveaux[n - 1].boss, "portrait de la carte")
			verifier_egal(livre._preparer.disabled, n > 1, "verrou réel")
			_relire()
		_clic(e.carnet._retour)
	verifier_egal(p.vers_dict(), avant, "les aperçus n'offrent rien")
	for n: int in range(1, 11):
		for code: String in Langues.CODES:
			Langues.choisir(code)
			e.actualiser()
			_mesurer(e._boutons.carnet, 220, 120)
			verifier(e._boutons.carnet.text.contains(Langues.texte("CARNET_CARTE", [n])), "prochain boss")
		jusqu_au_boss(p, n)
	verifier_egal(p.aventure.carnet.total(), 10, "le carnet n'interrompt pas la campagne")
	_fin()


func test_priorites_reelles_repli_et_trophee_apres_le_dernier_tour() -> void:
	_debut()
	# À la première arrivée au Pic, le trio n'a pas encore évolué.
	jusqu_au_boss(p, 9)
	verifier_egal(p.aventure.niveau, 10, "Pic ouvert, dixième victoire encore à gagner")
	e.actualiser()
	_role("recolte", 1)
	_role("recolte", 2)
	_clic(e._boutons.carnet)
	var livre := e.carnet
	_clic(livre._cartes[9])
	verifier_egal(livre._textes.case03.text, "Repli", "défaite annoncée")
	verifier_egal([livre._textes.case13.text, livre._textes.case23.text], ["—", "—"], "aucun record projeté en cas de repli")
	verifier(livre._textes.astuce.text.contains("Combat"), "conseil pour éviter le repli")
	_clic(livre._retour)
	_clic(e._boutons.annuler)
	jusqu_au_boss(p, 10)
	verifier_egal([p.aventure.boss_vaincus.size(), p.aventure.niveau], [10, 1], "reprise libre au premier défi")
	sans_chance(p) # Les cinq commandes ont la qualité commune, indépendamment du butin déjà reçu.
	# Même parcours gratuit que le lot 2, financé par le seul premier voyage.
	for recette: String in ["panier", "brassard", "brassard", "panier", "panier"]:
		verifier(p.fabriquer(recette), "fabrication " + recette)
	var ids := p.atelier.file.map(func(commande: Dictionary): return commande.id)
	verifier(p.aventure.choisir_carte(10), "fabrication pendant un rejeu volontaire du Pic")
	p.avancer(p.aventure.repos + p.prevoir_aventure().duree, true)
	for i: int in p.aventuriers.size():
		verifier(p.equiper(p.aventuriers[i], ids[i]), "panier et deux brassards dès les chronos")
	for etape: int in 2:
		if etape == 1:
			for uid: int in [2, 3]:
				verifier(p.retirer(uid) and p.equiper(uid, ids[uid + 1]), "paniers")
			_role("recolte", 1)
			_role("recolte", 2)
			_appliquer()
		for n: int in range(1, 11):
			e.actualiser()
			_clic(e._boutons.carnet)
			verifier_egal(livre.numero, p.aventure.carnet.prochain().numero, "la première carte incomplète reste proposée")
			_clic(livre._cartes[n - 1])
			_clic(livre._preparer)
			_clic(e._boutons.lancer)
			verifier_egal(p.aventure.carte_ciblee, n, "la bonne carte est en boucle")
			p.avancer(p.aventure.repos + p.prevoir_aventure().duree, true)
			e.actualiser()
			verifier_egal(p.aventure.carnet.total(), 10 + etape * 10 + n, "un tampon de plus")
			if etape == 0 and n == 2:
				e.ouvrir_carnet(n)
				var essai: Dictionary = p.prevoir_cartes().cartes[n]
				var autre: Dictionary = p.prevoir_cartes(p.aventuriers, {3: "recolte"}).cartes[n]
				var nom := Langues.nom_espece(p.especes.bricolin, 2)
				verifier_egal([essai.recolte_parcours, autre.recolte_parcours], [53, 62], "gain de la priorité récolte")
				verifier(livre._textes.astuce.text.contains(nom) and livre._textes.astuce.text.contains("53 → 62"),
					"priorité et gain du stade 2 vérifiés · " + livre._textes.astuce.text)
				_clic(livre._retour)
	var sauvegarde := p.vers_dict()
	DepartTrio.nouvelle(p)
	p.depuis_dict(sauvegarde)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		e.actualiser()
		_mesurer(e._boutons.carnet, 220, 120)
		verifier(e._boutons.carnet.text.contains(Langues.texte("CARNET_TROPHEE")), "titre permanent")
		_clic(e._boutons.carnet)
		verifier(livre._textes.total.text.contains("30/30") and not livre._suite.visible, "collection terminée")
		_relire()
		_clic(livre._retour)
	_fin()
