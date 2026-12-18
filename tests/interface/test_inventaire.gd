## L'inventaire par la souris : piles, comparaison, équipement, échange, fusion, recyclage et glisser-déposer.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Place := preload("res://tests/interface/test_fabrication.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const CaseObjet := Panneau.Inventaire.CaseObjet
const Langues := Panneau.Langues

var cas := Souris.new()
var p := cas.p
var sac: Panneau.Inventaire
var journal := [0]
var langue := TranslationServer.get_locale()


## `lot` : [recette, rang, nombre]. Les numéros suivent l'ordre.
func _ouvrir(lot: Array) -> void:
	Langues.choisir("fr")
	cas._monter()
	for ligne: Array in lot:
		for i: int in ligne[2]:
			p.atelier._livrer(p.atelier.pieces.size() + 1, ligne[0], ligne[1])
	p.atelier._prochain_id = p.atelier.pieces.size() + 1
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.INVENTAIRE])
	sac = cas.panneau.inventaire
	sac.modification.connect(func() -> void: journal[0] += 1)
	verifier(sac.is_visible_in_tree() and sac.uid == p.aventuriers[0], "le premier de l'équipe est présenté")


func _fin() -> void:
	cas._demonter()
	TranslationServer.set_locale(langue)


func _case(recette: String, rang := 0, porteur := 0) -> CaseObjet:
	for c: CaseObjet in sac.cases:
		if not c.contenu.is_empty() and c.contenu.recette == recette and c.contenu.rang == rang and c.contenu.porteur == porteur:
			return c
	verifier(false, "case introuvable : %s rang %d sur %d" % [recette, rang, porteur])
	return sac.cases[0]


func _clic_rapide(c: Control, bouton: MouseButton, double := false) -> void:
	cas._bouger(c.get_global_rect().get_center())
	for appui: bool in [true, false]:
		var evt := InputEventMouseButton.new()
		evt.button_index = bouton
		evt.pressed = appui
		evt.double_click = double and appui
		evt.position = cas.souris
		evt.global_position = cas.souris
		cas.vue.push_input(evt, true)
	cas._disposer(cas.panneau)


func _glisser(de: Control, vers: Control) -> bool:
	cas._bouger(de.get_global_rect().get_center())
	cas._appuyer(true)
	cas._bouger(cas.souris + Vector2(0, 18), true)
	cas._bouger(vers.get_global_rect().get_center(), true)
	var tenu := cas.vue.gui_is_dragging()
	cas._appuyer(false)
	cas._bouger(Vector2(4, 4))
	cas._disposer(cas.panneau)
	return tenu


func test_les_pieces_identiques_s_empilent_et_les_plus_belles_passent_devant() -> void:
	_ouvrir([["brassard", 0, 4], ["casque", 2, 1], ["brassard", 1, 2], ["toque", 0, 1]])
	var vues := sac.cases.filter(func(c: CaseObjet) -> bool: return not c.contenu.is_empty()) \
		.map(func(c: CaseObjet) -> Array: return [c.contenu.recette, c.etat.rang, c.etat.nombre, c.etat.complet])
	verifier_egal(vues, [["casque", 2, 1, false], ["brassard", 1, 2, false], ["brassard", 0, 4, true], ["toque", 0, 1, false]], "piles")
	verifier(not sac.equiper.visible and sac._aide.visible and sac.fabriquer.visible, "mode d'emploi sans sélection")
	cas._cliquer(sac.onglets.corps)
	verifier_egal(sac.cases.filter(func(c: CaseObjet) -> bool: return not c.contenu.is_empty()).size(), 2, "poche des armures")
	cas._cliquer(sac.onglets.main)
	verifier(sac.cases[0].contenu.is_empty() and sac.cases[0].focus_mode == Control.FOCUS_NONE, "poche vide sans fausse cible")
	cas._cliquer(sac.onglets[""])
	cas._cliquer(sac.fabriquer)
	verifier(cas.panneau.atelier.is_visible_in_tree(), "accès à la fabrication")
	_fin()


func test_comparer_equiper_remplacer_et_retirer() -> void:
	_ouvrir([["plastron", 0, 1], ["plastron", 2, 1], ["casque", 0, 1]])
	var mon := p.trouver(sac.uid)
	cas._cliquer(_case("plastron", 2))
	var avant := p.forces_aventure(mon)
	var apres := p.forces_aventure(p.avec_piece(mon, "corps", 2))
	verifier_egal(sac.valeurs.mine.valeur.text, "%.1f → %.1f" % [avant.mine, apres.mine], "prévision exacte avant de porter")
	verifier_egal(sac.valeurs.combat.valeur.text, "%.1f" % avant.combat, "rien d'autre ne bouge")
	verifier_egal([sac.nom_piece.text, sac.qualite.text, sac.equiper.text], ["Plastron noisette", "Rare · Armure", "Équiper"], "fiche de la pièce")
	verifier_egal([journal[0], mon.equipements.corps], [0, 0], "regarder ne change rien")
	cas._cliquer(sac.equiper)
	verifier(mon.equipements.corps == 2 and sac.places.corps.button_pressed and sac.equiper.text == "Retirer", "portée et toujours sous les yeux")
	verifier(is_equal_approx(p.forces_aventure(mon).mine, apres.mine), "la prévision était la vraie valeur")
	cas._cliquer(_case("plastron", 0))
	verifier(sac.equiper.text == "Remplacer" and sac.valeurs.mine.valeur.get_theme_color("font_color") == sac.BAISSE, "perte annoncée en rouge")
	cas._cliquer(sac.equiper)
	verifier_egal([mon.equipements.corps, p.pieces_libres("corps")], [1, [2] as Array[int]], "l'autre retourne au sac")
	cas._cliquer(sac.equiper)
	verifier_egal(mon.equipements.corps, 0, "retirée")
	cas._cliquer(sac.places.tete)
	verifier_egal(sac.filtre, "tete", "une place vide ouvre sa poche")
	cas._cliquer(_case("casque"))
	cas._cliquer(sac.equiper)
	cas._cliquer(sac.tout_retirer)
	verifier(mon.equipements == Panneau.Partie.Atelier.TENUE_VIDE and sac.tout_retirer.disabled, "tout retirer")
	verifier_egal(journal[0], 5, "une sauvegarde par changement")
	_fin()


func test_double_clic_clic_droit_et_glisser_deposer() -> void:
	_ouvrir([["maillet", 0, 1], ["casque", 0, 1], ["brassard", 0, 1]])
	var moi: int = sac.uid
	var autre: int = p.aventuriers[1]
	_clic_rapide(_case("maillet"), MOUSE_BUTTON_LEFT, true)
	_clic_rapide(_case("casque"), MOUSE_BUTTON_RIGHT)
	verifier_egal(p.equipements(moi), {"main": 1, "corps": 0, "tete": 2, "cou": 0, "dos": 0, "pieds": 0}, "deux gestes rapides")
	_clic_rapide(sac.places.tete, MOUSE_BUTTON_RIGHT)
	verifier_egal(p.equipements(moi).tete, 0, "clic droit sur le Mon : la pièce revient")
	verifier(_glisser(_case("brassard"), sac.places.tete), "glissé vers la mauvaise place")
	verifier_egal(p.porteur(3), 0, "un brassard ne va pas sur la tête")
	verifier(_glisser(_case("brassard"), sac.places.corps) and p.porteur(3) == moi, "glissé sur la bonne place")
	verifier(_glisser(_case("casque"), sac.mons[autre]), "glissé sur un autre Mon")
	verifier_egal([p.porteur(2), sac.uid, sac.piece], [autre, autre, 2], "il le porte et passe au centre")
	verifier(_glisser(sac.places.tete, sac.cases[12]) and p.porteur(2) == 0, "glissé vers le sac : retirée")
	verifier(not _glisser(sac.cases[20], sac.places.tete), "une case vide ne se glisse pas")
	_fin()


## Une pièce par emplacement, portée à la souris par un seul Mon, de six façons mêlées.
func test_six_places_ensemble_a_la_souris() -> void:
	var lot := [["casque", 0, 1], ["plastron", 1, 1], ["maillet", 2, 1], ["grelot", 3, 1], ["cape", 4, 1], ["bottes", 0, 1]]
	_ouvrir(lot)
	var moi: int = sac.uid
	var attendue := {"tete": 1, "corps": 2, "main": 3, "cou": 4, "dos": 5, "pieds": 6}
	verifier_egal(sac.places.keys(), attendue.keys(), "six cases sur le Mon")
	verifier_egal(sac.onglets.keys(), [""] + attendue.keys(), "Tout et six poches")
	var cadres: Array = sac.places.values() + sac.onglets.values() + [sac.tout_fusionner, sac.au_mieux, sac.tout_retirer]
	for i: int in cadres.size():
		for j: int in i:
			verifier(not cadres[i].get_global_rect().intersects(cadres[j].get_global_rect()), "cibles séparées %d et %d" % [j, i])
	for place: String in attendue:
		var recette: String = lot[attendue[place] - 1][0]
		var rang: int = lot[attendue[place] - 1][1]
		cas._cliquer(sac.onglets[place])
		verifier_egal(sac.cases.filter(func(c: CaseObjet) -> bool: return not c.contenu.is_empty()).map(
			func(c: CaseObjet) -> String: return c.contenu.recette), [recette], "poche " + place)
		match attendue[place] % 3:
			0: _clic_rapide(_case(recette, rang), MOUSE_BUTTON_LEFT, true)
			1: _clic_rapide(_case(recette, rang), MOUSE_BUTTON_RIGHT)
			2: verifier(_glisser(_case(recette, rang), sac.places[place]), "glissé sur " + place)
	verifier_egal(p.equipements(moi), attendue, "six pièces sur le même Mon")
	verifier_egal(sac.mons[moi].tenue, [0, 1, 2, 3, 4, 0] as Array[int], "six pastilles sur sa vignette")
	for c: Dictionary in p.creatures:
		sac.choisir(c.uid)
		var dessin := sac._portrait.texture.get_size()
		var demi := sac.Portrait.HAUTEUR_IMAGE * dessin.x / dessin.y * sac._portrait.scale.x / 2
		for place: String in attendue:
			var ecart: float = absf(sac.places[place].get_rect().get_center().x - sac._portrait.position.x)
			verifier(ecart >= demi + sac.COTE_TENUE / 2.0, "%s dégagé de %s" % [c.espece, place])
	sac.choisir(moi)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		cas._disposer(cas.panneau)
		verifier_egal(Place.debordements(sac), [] as Array[String], "six portées " + code)
	_clic_rapide(sac.places.dos, MOUSE_BUTTON_RIGHT)
	verifier_egal(p.equipements(moi).dos, 0, "seul le dos est retiré")
	cas._cliquer(sac.tout_retirer)
	verifier(p.equipements(moi) == Panneau.Partie.Atelier.TENUE_VIDE and sac.tout_retirer.disabled, "les six retirées")
	cas._cliquer(sac.au_mieux)
	verifier_egal(p.equipements(moi), attendue, "Équiper au mieux remplit les six")
	_fin()


func test_echanger_avec_le_porteur() -> void:
	_ouvrir([["brassard", 0, 1], ["brassard", 1, 1]])
	var moi: int = sac.uid
	var autre: int = p.aventuriers[1]
	verifier(p.equiper(moi, 1) and p.equiper(autre, 2), "chacun le sien")
	sac.actualiser()
	var c := _case("brassard", 1, autre)
	verifier(c._porteur != null and c._porteur.visible and c._porteur.uid == autre, "le porteur se voit sur la case")
	cas._cliquer(c)
	verifier(sac.equiper.text.begins_with("Échanger avec") and not sac.equiper.disabled, "échange proposé")
	verifier(sac.recycler.disabled and not sac.recycler_pile.visible, "une pièce portée ne se recycle pas")
	cas._cliquer(sac.equiper)
	verifier_egal([p.porteur(2), p.porteur(1)], [moi, autre], "les deux Mons ont échangé")
	_fin()


func test_equiper_au_mieux_et_fleche_verte() -> void:
	_ouvrir([["maillet", 0, 1], ["maillet", 2, 2], ["brassard", 0, 1], ["gants", 3, 1], ["casque", 0, 1]])
	var combattant: int = p.aventuriers[1]
	verifier_egal(p.trouver(combattant).priorite, "combat", "deuxième aventurier au combat")
	cas._cliquer(sac.mons[combattant])
	var fleches := sac.cases.filter(func(c: CaseObjet) -> bool: return c.etat.get("mieux", false)) \
		.map(func(c: CaseObjet) -> Array: return [c.contenu.recette, c.contenu.rang])
	fleches.sort()
	verifier_egal(fleches, [["brassard", 0], ["casque", 0], ["maillet", 2]], "une flèche par place, sur la meilleure")
	cas._cliquer(sac.au_mieux)
	verifier_egal(p.equipements(combattant), {"main": 2, "corps": 4, "tete": 6, "cou": 0, "dos": 0, "pieds": 0}, "le bouton fait ce que montrent les flèches")
	verifier(sac.au_mieux.disabled and sac.cases.all(func(c: CaseObjet) -> bool: return not c.etat.get("mieux", false)), "plus rien à gagner")
	_fin()


func test_fusionner_une_piece_portee_puis_tout_le_sac() -> void:
	_ouvrir([["brassard", 0, 4], ["toque", 0, 9], ["casque", 4, 3]])
	# La fusion 3→1 se paie (atelier.cout_fusion) : de quoi payer les cinq fusions du test.
	for nom: String in p.ressources:
		p.ressources[nom] = 100.0
	var moi: int = sac.uid
	verifier(p.equiper(moi, 1), "brassard porté")
	sac.actualiser()
	cas._cliquer(sac.places.corps)
	verifier_egal(sac.fusionner.text, "Fusionner 3/3\nPeu commun +65 %", "ce qu'on obtient")
	cas._cliquer(sac.fusionner)
	verifier_egal([p.atelier.rang(1), p.porteur(1), p.atelier.pieces.size()], [1, moi, 14], "améliorée sur le Mon")
	verifier(sac.fusionner.disabled and sac.fusionner.text.begins_with("Fusionner 1/3"), "il manque des exemplaires")
	cas._cliquer(_case("casque", 4))
	verifier(sac.fusionner.disabled and sac.fusionner.text == "Qualité maximale", "rien après légendaire")
	verifier(sac.tout_fusionner.text.ends_with("4"), "trois puis une fusions annoncées : " + sac.tout_fusionner.text)
	cas._cliquer(sac.tout_fusionner)
	verifier(_case("toque", 2).etat.nombre == 1 and sac.tout_fusionner.disabled, "neuf toques en une rare")
	_fin()


func test_recycler_une_rare_puis_la_pile_demande_de_confirmer_la_pile() -> void:
	_ouvrir([["brassard", 2, 4]])
	cas._cliquer(_case("brassard", 2))
	var avant := p.ressources.duplicate()
	cas._cliquer(sac.recycler)
	verifier_egal(sac.recycler_pile.text, "×4", "la pile est une action distincte")
	cas._cliquer(sac.recycler_pile)
	verifier_egal([p.atelier.pieces.keys(), p.ressources, journal[0]], [[1, 2, 3, 4], avant, 0],
		"Recycler puis ×4 ne consomme rien")
	sac.actualiser()
	verifier_egal([sac.recycler.text, sac.recycler_pile.text], [Langues.texte("INV_RECYCLER"), "×4 ?"],
		"seule la pile attend confirmation")
	cas._cliquer(sac.recycler_pile)
	verifier(p.atelier.pieces.is_empty() and journal[0] == 1, "la pile confirmée est recyclée une seule fois")
	_fin()


func test_recycler_la_pile_puis_une_rare_demande_de_confirmer_la_piece() -> void:
	_ouvrir([["brassard", 2, 4]])
	cas._cliquer(_case("brassard", 2))
	cas._cliquer(sac.recycler_pile)
	cas._cliquer(sac.recycler)
	verifier_egal(p.atelier.pieces.keys(), [1, 2, 3, 4], "×4 puis Recycler ne consomme rien")
	verifier_egal([sac.recycler.text, sac.recycler_pile.text], [Langues.texte("INV_CONFIRMER"), "×4"],
		"seule la pièce attend confirmation")
	cas._cliquer(sac.recycler)
	verifier_egal(p.atelier.pieces.keys(), [2, 3, 4], "seule la pièce confirmée est recyclée")
	_fin()


func test_recycler_une_pile_rare_dont_un_exemplaire_a_change() -> void:
	_ouvrir([["brassard", 2, 4]])
	cas._cliquer(_case("brassard", 2))
	cas._cliquer(sac.recycler_pile)
	p.verrouiller([4], true)
	p.atelier._livrer(5, "brassard", 2)
	cas._cliquer(sac.recycler_pile)
	verifier_egal(p.atelier.pieces.size(), 5, "même quantité mais autre exemplaire, il faut reconfirmer")
	cas._cliquer(sac.recycler_pile)
	verifier_egal(p.atelier.pieces.keys(), [4], "la nouvelle pile seule est recyclée")
	_fin()


func test_place_pour_une_piece_ou_pour_la_pile() -> void:
	_ouvrir([["brassard", 0, 2]])
	cas._cliquer(_case("brassard"))
	p.ressources.minerai = p.reglages.plafond_stock - 1
	sac.actualiser()
	verifier(sac.recycler.disabled and sac.recycler_pile.disabled, "aucun remboursement complet")
	verifier_egal([sac.rendus[0].texte.text, sac.rendus[1].texte.text], ["+0", "+0"], "aucun faux gain")
	verifier(sac.recycler.tooltip_text.contains("1 " + Langues.ressource("minerai")), "place à libérer pour une pièce")
	var aide := sac.recycler._make_custom_tooltip(sac.recycler.tooltip_text) as Label
	p.ressources.minerai -= 1
	sac.actualiser()
	verifier(aide.text.contains("+2") and aide.text.contains("+1"), "infobulle déjà ouverte à jour")
	aide.free()
	verifier(not sac.recycler.disabled and sac.recycler_pile.disabled, "une seule pièce possible")
	verifier_egal([sac.rendus[0].texte.text, sac.rendus[1].texte.text], ["+2", "+1"], "gain accessible")
	p.ressources.minerai -= 2
	sac.actualiser()
	verifier(not sac.recycler_pile.disabled and sac.recycler_pile.tooltip_text.contains("+4"), "gain de toute la pile")
	_fin()


func test_recycler_cadenas_et_confirmation() -> void:
	_ouvrir([["brassard", 0, 4], ["brassard", 2, 1]])
	p.ressources.minerai = 0.0
	cas._cliquer(_case("brassard"))
	verifier_egal([sac.rendus[0].texte.text, sac.rendus[1].texte.text, sac.recycler_pile.text], ["+2", "+1", "×4"], "ce qui est rendu")
	cas._cliquer(sac.recycler)
	verifier_egal([p.ressources.minerai, p.atelier.pieces.size()], [2.0, 4], "un seul exemplaire")
	verifier(sac.piece != 0 and _case("brassard").etat.nombre == 3, "la pile reste choisie")
	cas._cliquer(sac.cadenas)
	verifier(_case("brassard").etat.verrou and sac.recycler.disabled and sac.fusionner.disabled and sac.tout_fusionner.disabled, "pile protégée")
	verifier(not sac.equiper.disabled and sac.cadenas.text == "Déverrouiller", "mais toujours équipable")
	cas._cliquer(sac.cadenas)
	cas._cliquer(sac.recycler_pile)
	verifier_egal([p.ressources.minerai, p.atelier.pieces.keys(), sac.piece], [8.0, [5], 0], "toute la pile")
	cas._cliquer(_case("brassard", 2))
	cas._cliquer(sac.recycler)
	verifier(p.atelier.pieces.has(5) and sac.recycler.text == Langues.texte("INV_CONFIRMER"), "une belle pièce demande confirmation")
	sac.actualiser()
	verifier_egal(sac.recycler.text, Langues.texte("INV_CONFIRMER"), "la demande survit à la relecture")
	cas._cliquer(sac.recycler)
	verifier(p.atelier.pieces.is_empty() and sac._aide.text == Langues.texte("INV_VIDE"), "sac vide expliqué")
	_fin()


func test_geste_perime_et_mon_parti() -> void:
	_ouvrir([["casque", 0, 2], ["toque", 0, 1]])
	var moi: int = sac.uid
	cas._cliquer(_case("casque"))
	var choisie: int = sac.piece
	verifier(p.equiper(p.aventuriers[1], choisie) and p.equiper(moi, 2 if choisie == 1 else 1), "la bande a changé la tenue")
	p.recycler([3] as Array[int])
	cas._cliquer(sac.equiper)
	verifier_egal([p.porteur(choisie), p.atelier.pieces.size()], [moi, 2], "le clic échange la pièce montrée, sans rien créer")
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	p.creatures.erase(p.trouver(moi))
	p.aventuriers.erase(moi)
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.INVENTAIRE])
	verifier(sac.uid == p.aventuriers[0] and not sac.mons.has(moi), "le Mon suivant prend la place")
	_fin()


func test_textes_et_cibles_en_place_avec_une_grande_collection() -> void:
	_ouvrir([])
	for espece: String in p.especes:
		for niveau: int in [1, 30]:
			p.ajouter_creature(espece, niveau, 0, "capture")
	var numero := 1
	for recette: String in p.atelier.recettes:
		for rang: int in 5:
			for i: int in 1 + rang % 3:
				p.atelier._livrer(numero, recette, rang)
				numero += 1
	p.atelier._prochain_id = numero
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		cas._disposer(cas.panneau)
		verifier_egal(Place.debordements(sac), [] as Array[String], "sans sélection " + code)
		for id: int in p.atelier.pieces:
			sac._viser(id)
			verifier_egal(Place.debordements(sac), [] as Array[String], "%s pièce %d" % [code, id])
	for c: Dictionary in p.creatures:
		sac.choisir(c.uid)
		verifier_egal(Place.debordements(sac), [] as Array[String], "Mon " + c.espece)
	var bas: CaseObjet = sac.cases.filter(func(c: CaseObjet) -> bool: return not c.contenu.is_empty()).back()
	bas.grab_focus()
	cas._disposer(cas.panneau)
	verifier(sac._defilement.get_v_scroll_bar().visible, "le sac défile")
	_fin()
