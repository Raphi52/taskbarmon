## Même souris et même panneau que le parcours du village.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Panneau.Langues


func _init() -> void:
	Langues.charger_traductions()


func test_acces_depuis_la_fiche_et_retour_au_meme_mon() -> void:
	var cas := Souris.new()
	cas._monter()
	var fiche := cas.panneau.fiche_mon
	# fix-ok: avant l’ajout au bandeau commun, le bouton Compétences manquait dans les deux vues.
	for page: int in [Panneau.Onglet.VILLAGE, Panneau.Onglet.ATELIER]:
		cas.panneau.ouvrir_fiche(2, page)
		cas._disposer(cas.panneau)
		var acces := fiche.find_child("Competences", true, false) as Button
		verifier(acces != null and acces.is_visible_in_tree(), "bouton Compétences dans la fiche")
		if acces == null:
			continue
		cas._cliquer(acces)
		verifier(not fiche.village.visible and not fiche.atelier.visible, "l’arbre occupe le centre de la fiche")
		cas._cliquer(acces)
		verifier_egal([fiche.uid, fiche.village.visible, fiche.atelier.visible],
			[2, page == Panneau.Onglet.VILLAGE, page == Panneau.Onglet.ATELIER], "retour à la même fiche")
	cas._demonter()


func _ouvrir(cas: Souris, niveau: int) -> Dictionary:
	cas._monter()
	var mon := cas.p.ajouter_creature("bouloche", niveau, 0, "capture")
	cas.panneau.ouvrir_fiche(mon.uid)
	cas._disposer(cas.panneau)
	cas._cliquer(cas.panneau.fiche_mon.competences)
	return mon


func test_points_auto_placement_manuel_et_reinitialisation_gratuite() -> void:
	var cas := Souris.new()
	var mon := _ouvrir(cas, 12)
	var fiche := cas.panneau.fiche_mon
	var arbre := fiche.arbre
	var c := cas.p.competences
	var initial: Dictionary = mon.rangs.duplicate()
	var stock := cas.p.ressources.duplicate()
	var autre := cas.p.trouver(1)
	var rangs_autre: Dictionary = autre.rangs.duplicate()
	var changements: Array[int] = []
	fiche.modification.connect(func() -> void: changements.append(c.disponibles(mon)))
	var a1 := arbre.boutons[0]
	verifier_egal([mon.auto_competences, c.disponibles(mon), a1.disabled], [true, 0, true], "départ en Auto")
	cas._cliquer(a1)
	verifier(mon.auto_competences and mon.rangs == initial, "sans point, aucun passage en manuel")
	cas._cliquer(arbre.reinitialiser)
	verifier_egal([mon.auto_competences, mon.rangs, c.disponibles(mon)], [false, {}, 11], "points rendus")
	cas._cliquer(a1)
	verifier_egal([mon.rangs, c.disponibles(mon), mon.auto_competences], [{"bouloche_a1": 1}, 10, false], "un seul rang")
	verifier_egal(fiche._page.text, Langues.texte("COMP_TITRE", [10]), "solde actualisé au clic")
	verifier(a1.rang.text.begins_with("1/10"), "rang actualisé au clic")
	cas._cliquer(arbre.reinitialiser)
	verifier_egal([cas.p.ressources, mon.rangs], [stock, {}], "aucun coût")
	cas._cliquer(arbre.automatique)
	verifier_egal([mon.auto_competences, mon.rangs], [true, initial], "répartition initiale rétablie")
	verifier_egal(changements, [11, 10, 11, 0], "une demande de sauvegarde par action acceptée")
	verifier_egal(autre.rangs, rangs_autre, "l’autre Mon conserve ses rangs")
	cas._demonter()


func test_competences_au_clavier_et_conseil_quand_le_dernier_point_est_depense() -> void:
	var cas := Souris.new()
	var mon := _ouvrir(cas, 2)
	var fiche := cas.panneau.fiche_mon
	var arbre := fiche.arbre
	cas._cliquer(arbre.reinitialiser)
	fiche.competences.grab_focus()
	cas._touche(KEY_TAB)
	verifier(arbre.boutons[0].has_focus(), "le premier rang est accessible au clavier")
	cas._touche(KEY_ENTER)
	verifier_egal(mon.rangs, {"bouloche_a1": 1}, "un point placé par Entrée")
	cas._cliquer(arbre.boutons[0])
	verifier_egal(arbre._aide.text, Langues.texte("COMP_EPUISE"), "ne pas proposer d'ajouter un rang sans point")
	cas.p.gagner_xp(mon, cas.p.xp_pour_niveau(2))
	cas.panneau._process(1)
	verifier_egal(arbre._aide.text, Langues.texte("COMP_AIDE_MANUEL"), "niveau gagné en mode manuel")
	cas._demonter()


## Lecteur d'écran : Godot ne relit pas l'infobulle seule. Mesuré sur l'export du lot 5 (conv-2550) : après un
## changement de Mon ou un point placé seul, le bouton verrouillé de la 2e attaque se lisait encore « Scoop of
## Seconds … Fuzzdozer » sur la fiche de Spudbud. Le nom lu reste l'infobulle, tenue à jour.
func test_le_lecteur_d_ecran_suit_le_mon_et_le_rang_montres() -> void:
	var cas := Souris.new()
	_ouvrir(cas, 7)
	var fiche := cas.panneau.fiche_mon
	var c := cas.p.competences
	for i: int in 5:
		var b: Button = fiche.arbre.boutons[i]
		verifier(not b.tooltip_text.is_empty() and b.accessibility_name == b.tooltip_text, "bouloche, compétence %d" % i)
	var autre := cas.p.ajouter_creature("patatou", 7, 0, "capture")
	cas.panneau.ouvrir_fiche(autre.uid)
	cas._disposer(cas.panneau)
	if fiche.arbre == null or not fiche.arbre.is_visible_in_tree():
		cas._cliquer(fiche.competences)
	var a2: Button = fiche.arbre.boutons[1]
	var nom_a2: String = c.arbre("patatou")[1].noms[Langues.cle_des_noms()]
	verifier(a2.accessibility_name.begins_with(nom_a2 + " · ") and a2.accessibility_name == a2.tooltip_text,
		"2e attaque verrouillée du Mon suivant : " + a2.accessibility_name)
	var a1: Button = fiche.arbre.boutons[0]
	cas.p.gagner_xp(autre, cas.p.xp_pour_niveau(7))
	verifier(a1.accessibility_name == a1.tooltip_text and a1.tooltip_text.contains(Langues.texte("COMP_RANG", [c.rang(autre, "patatou_a1")])),
		"point placé seul : rang relu " + a1.accessibility_name)
	cas._demonter()


func test_rang_zero_et_effet_du_prochain_rang_lus_et_affiches() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	var mon := _ouvrir(cas, 2)
	var arbre := cas.panneau.fiche_mon.arbre
	var fiches := cas.p.competences.arbre(mon.espece)
	var prochain := {"en": "Next rank", "fr": "Au prochain rang", "zh_CN": "下一级效果"}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas._disposer(cas.panneau)
		cas._cliquer(arbre.reinitialiser)
		verifier(arbre.boutons[1].verrou and not arbre.boutons[2].disabled, "attaque verrouillée, passif disponible")
		for i: int in [1, 2]:
			var b := arbre.boutons[i]
			var f: Dictionary = fiches[i]
			var effet: String = f.descriptions[Langues.cle_des_noms()].format({
				"valeur": int(f.valeurs[0]), "periode": int(f.get("periode", 0))})
			var lu := b.accessibility_name
			verifier(lu == b.get_tooltip() and lu.contains(Langues.texte("COMP_RANG", [0]))
				and not lu.contains(Langues.texte("COMP_RANG", [1]))
				and lu.contains(prochain[code]) and lu.ends_with(effet), "%s %s à zéro : %s" % [code, b.id, lu])
		var passif := arbre.boutons[2]
		cas._cliquer(passif)
		verifier(passif.accessibility_name == passif.get_tooltip() and passif.accessibility_name.contains(
			Langues.texte("COMP_RANG", [1])) and not passif.accessibility_name.contains(prochain[code]),
			code + " effet actif dès le premier point")
	cas._demonter()
	TranslationServer.set_locale(locale)


## Nœud que le lecteur d'écran ne lit pas : décor visible, sans enfant ni nom.
func _muet(c: Control) -> bool:
	return c.is_visible_in_tree() and c.get_child_count(true) == 0 and c.accessibility_name.is_empty() \
		and c.get_class() in ["Control", "TextureRect", "ColorRect"]


## Lecteur d'écran : une langue changée panneau ouvert faisait disparaître tout le contenu des pages, fiche et arbre
## compris, jusqu'à la réouverture du panneau (relu par AccessKit sur l'export du lot 5, conv-2550). Mesuré au lot 7
## (conv-2552, Godot 4.7.2, bureau caché) : le déclencheur est le fond « verger », un nœud vide et visible posé en
## premier enfant du conteneur des pages. Retiré, masqué ou placé en dernier, le contenu reste lu ; un rectangle de
## couleur à sa place le fait disparaître aussi. Aucun conteneur entre l'arbre et le panneau ne commence donc par un
## décor muet, et chaque compétence garde son nom lu dans la nouvelle langue.
func test_le_lecteur_d_ecran_garde_la_fiche_apres_un_changement_de_langue() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	_ouvrir(cas, 12)
	var fiche := cas.panneau.fiche_mon
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas._disposer(cas.panneau)
		var noeud: Node = fiche.arbre
		while noeud != cas.panneau and noeud.get_parent() != null:
			var parent := noeud.get_parent()
			var tete := parent.get_child(0, true) as Control
			verifier(tete == null or not _muet(tete), "%s : décor muet %s en tête de %s" % [code, tete, parent])
			noeud = parent
		for b: Panneau.FicheMon.Arbre.Competence in fiche.arbre.boutons:
			verifier(b.accessibility_name == b.tooltip_text and b.tooltip_text.begins_with(b.nom.text + " · "),
				"%s : nom lu de %s : %s" % [code, b.id, b.accessibility_name])
	cas._demonter()
	TranslationServer.set_locale(locale)


func test_deuxieme_attaque_du_stade_1_au_stade_2_et_plafond_du_passif() -> void:
	var cas := Souris.new()
	var mon := _ouvrir(cas, 9)
	var arbre := cas.panneau.fiche_mon.arbre
	var attaque := arbre.boutons[1]
	cas._cliquer(arbre.reinitialiser)
	verifier(attaque.disabled and attaque.verrou and attaque.rang.text.contains(Langues.texte("COMP_STADE")), "verrou avec huit points libres")
	cas._cliquer(attaque)
	verifier(mon.rangs.is_empty(), "pas de deuxième attaque avant l’évolution")
	cas.p.gagner_xp(mon, cas.p.xp_pour_niveau(9))
	cas.panneau._process(1.0)
	verifier(not attaque.disabled and not attaque.verrou, "déverrouillage sur la fiche restée ouverte")
	cas._cliquer(attaque)
	verifier_egal(mon.rangs, {"bouloche_a2": 1}, "deuxième attaque disponible au stade 2")
	var passif := arbre.boutons[2]
	for i: int in 4:
		cas._cliquer(passif)
	verifier_egal([passif.rang.text, passif.disabled, cas.p.competences.disponibles(mon)], ["3/3", true, 5], "le quatrième clic ne consomme rien")
	cas._demonter()


func test_repli_icone_et_liberation_a_la_fermeture() -> void:
	var cas := Souris.new()
	var mon := _ouvrir(cas, 1)
	var fiche := cas.panneau.fiche_mon
	var bouton := fiche.arbre.boutons[0]
	var absente: Dictionary = cas.p.competences.arbre(mon.espece)[0].duplicate(true)
	absente.id = "sans_image_pour_ce_test"
	bouton.actualiser(absente, 0, false, false)
	verifier(bouton.icone == null and bouton.initiale == bouton.nom.text.left(1).to_upper(), "pastille avec initiale même si le jeu a ses 50 images")
	fiche.rafraichir()
	var images: Array[WeakRef] = []
	for b: Panneau.FicheMon.Arbre.Competence in fiche.arbre.boutons:
		var chemin := "res://assets/competences/%s.png" % b.id
		if ResourceLoader.exists(chemin):
			verifier(b.icone != null and b.icone.resource_path == chemin, "image du Mon " + b.id)
			images.append(weakref(b.icone))
		else:
			verifier(b.icone == null and b.initiale != "", "initiale de " + b.id)
	cas._cliquer(fiche._boutons[2])
	verifier_egal(fiche.arbre.boutons[0].id, cas.p.trouver(2).espece + "_a1", "arbre du nouveau Mon")
	for image: WeakRef in images:
		verifier(image.get_ref() == null, "ancienne espèce libérée")
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.COLLECTION])
	verifier(fiche.arbre == null and not is_instance_valid(bouton), "aucun bouton ni texture conservé dans les autres onglets")
	cas._demonter()


func _texte_entier(b: Button, contexte: String) -> void:
	var fonte := b.get_theme_font("font")
	var largeur := fonte.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var marges := b.get_theme_stylebox("disabled" if b.disabled else "normal").get_minimum_size().x
	# fix-ok: les marges du survol réservaient 77 px pour « ← Back » (97 requis) et 94 pour « ← Retour » (114 requis).
	verifier(largeur + marges <= b.size.x, "%s · %s requiert %d px dans %d" % [contexte, b.text, largeur + marges, b.size.x])


func test_les_cinq_places_et_les_infobulles_des_dix_especes_en_trois_langues() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	var mon := _ouvrir(cas, 12)
	var fiche := cas.panneau.fiche_mon
	var arbre := fiche.arbre
	var cadre := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas._disposer(cas.panneau)
		_texte_entier(fiche.competences, code)
		for espece: String in cas.p.especes:
			var cible := mon if espece == mon.espece else cas.p.ajouter_creature(espece, 30, 0, "capture")
			fiche.choisir(cible.uid)
			cas._disposer(cas.panneau)
			var contexte := code + " " + espece
			verifier_egal(arbre.boutons.size(), 5, contexte)
			var lignes: Array[Rect2] = []
			for i: int in arbre.boutons.size():
				var b := arbre.boutons[i]
				var f: Dictionary = cas.p.competences.arbre(espece)[i]
				var r := cas.p.competences.rang(cible, f.id)
				var rect := b.get_global_rect()
				verifier(cadre.encloses(rect) and arbre.get_global_rect().encloses(rect), contexte + " dans le cadre")
				for autre: Rect2 in lignes:
					verifier(not rect.intersects(autre), contexte + " sans chevauchement")
				lignes.append(rect)
				verifier_egal(b.nom.text, f.noms[Langues.cle_des_noms()], contexte + " nom")
				verifier_egal(b.rang.text, "%d/%d" % [r, int(f.rangs)], contexte + " rang")
				for label: Label in [b.nom, b.rang]:
					verifier(rect.encloses(label.get_global_rect()) and label.get_combined_minimum_size().x <= label.size.x, contexte + " " + label.text)
				var description: String = f.descriptions[Langues.cle_des_noms()].format({
					"valeur": int(f.valeurs[maxi(1, r) - 1]), "periode": int(f.get("periode", 0))})
				cas._bouger(rect.get_center())
				verifier(cas.vue.gui_get_hovered_control() == b and b.get_tooltip().contains(description), contexte + " survol chiffré " + b.id)
			verifier(lignes[0].position.y == lignes[1].position.y and lignes[1].end.y < lignes[2].position.y
				and lignes[2].position.y == lignes[3].position.y and lignes[3].position.y == lignes[4].position.y, contexte + " deux attaques au-dessus de trois passifs")
			for bouton: Button in [arbre.automatique, arbre.reinitialiser]:
				_texte_entier(bouton, contexte)
				verifier(cadre.encloses(bouton.get_global_rect()), contexte + " bouton visible")
	cas._demonter()
	TranslationServer.set_locale(locale)
