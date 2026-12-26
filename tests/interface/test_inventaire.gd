## L'inventaire par la souris : piles, comparaison, équipement, échange, fusion, recyclage et glisser-déposer.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Place := preload("res://tests/interface/test_fabrication.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const CaseObjet := Panneau.Inventaire.CaseObjet
const Langues := Panneau.Langues
const Style := preload("res://scripts/interface/style.gd")

var cas := Souris.new()
var p := cas.p
var sac: Panneau.Inventaire
var journal := [0]
var langue := TranslationServer.get_locale()


## `lot` : [recette, rang, nombre]. Les numéros suivent l'ordre.
func _ouvrir(lot: Array) -> void:
	Langues.choisir("fr")
	p.butin_actif = false # Le premier boss de _monter ne doit pas ajouter de pièce au lot.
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
	verifier_egal(sac.valeurs.mine.valeur.text, "%s → %s" % [Langues.nombre(avant.mine, 1), Langues.nombre(apres.mine, 1)],
		"prévision exacte avant de porter")
	verifier_egal(sac.valeurs.combat.valeur.text, Langues.nombre(avant.combat, 1), "rien d'autre ne bouge")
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


## Pendant le glisser, seules les places qui acceptent la pièce s'allument ; tout s'éteint au relâchement.
func test_les_bonnes_places_s_allument_pendant_le_glisser() -> void:
	_ouvrir([["brassard", 0, 1]])
	var allumees := func() -> Array:
		return sac.places.keys().filter(func(place: String) -> bool: return sac.places[place].cible)
	cas._bouger(_case("brassard").get_global_rect().get_center())
	verifier_egal(allumees.call(), [], "rien avant de tenir la pièce")
	cas._appuyer(true)
	cas._bouger(cas.souris + Vector2(0, 18), true)
	verifier(cas.vue.gui_is_dragging(), "pièce tenue")
	verifier_egal(allumees.call(), ["corps"], "sa place seule")
	verifier(sac.places.tete.modulate.a < 1.0 and sac.places.corps.modulate.a == 1.0, "les autres places s'effacent")
	verifier(sac.mons.values().all(func(m: Control) -> bool: return m.cible), "chaque Mon peut la recevoir")
	cas._bouger(Vector2(4, 4), true)
	cas._appuyer(false)
	cas._disposer(cas.panneau)
	verifier_egal([allumees.call(), sac.places.tete.modulate.a, p.porteur(1)], [[], 1.0, 0], "relâchée dehors : tout s'éteint")
	verifier(sac.mons.values().all(func(m: Control) -> bool: return not m.cible), "vignettes éteintes")
	_fin()


## La fiche montre la pièce portée à côté de celle qu'on regarde, dans les trois langues.
func test_la_fiche_compare_avant_et_apres() -> void:
	_ouvrir([["plastron", 0, 1], ["plastron", 2, 1]])
	verifier(p.equiper(sac.uid, 1), "la commune est portée")
	sac.actualiser()
	cas._cliquer(_case("plastron", 2))
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		var textes := sac.comparaison.find_children("*", "Label", true, false) \
			.filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)
		var modele: Dictionary = p.atelier.recettes.plastron
		for id: int in [1, 2]:
			var bonus := Panneau.Inventaire.Objets.bonus(modele, p.atelier.bonus_piece(id), true)
			verifier(textes.has(bonus), "%s : %s dans %s" % [code, bonus, textes])
	cas._cliquer(sac.equiper)
	verifier(sac.equiper.text == Langues.texte("ATELIER_RETIRER"), "portée : plus rien à remplacer")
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
	p.trouver(autre).espece = "patatou" # Un des noms les plus longs sur le bouton.
	for recette: String in p.atelier.recettes:
		p.atelier.pieces[2] = recette
		if p.atelier.recettes[recette].emplacement != "corps":
			continue
		for code: String in Langues.CODES:
			Langues.choisir(code)
			cas.panneau.rafraichir()
			verifier_egal(Place.debordements(sac) + Place.petits(sac), [] as Array[String], "fiche d'une pièce portée %s %s" % [recette, code])
			verifier_egal(sac.equiper.size, Vector2(186, 48), "le bouton d'échange garde sa place " + code)
			var lignes := [sac.nom_piece, sac.qualite, sac._porte, sac.effet, sac.detail, sac.comparaison]
			for i: int in range(1, lignes.size()):
				verifier(lignes[i].visible and lignes[i - 1].get_rect().end.y <= lignes[i].position.y + 1.0,
					"lignes séparées %s %s %d : %s %s" % [recette, code, i, lignes[i - 1].get_rect(), lignes[i].get_rect()])
	p.atelier.pieces[2] = "brassard"
	Langues.choisir("fr")
	cas.panneau.rafraichir()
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


func test_trois_brassards_exigent_aussi_le_prix_annonce() -> void:
	_ouvrir([["brassard", 0, 3]])
	for cle: String in p.ressources:
		p.ressources[cle] = 0.0
	cas._cliquer(_case("brassard"))
	var prix := "2 Minerai + 2 Récolte"
	verifier(sac.fusionner.text.contains("3/3") and sac.fusionner.disabled and sac.tout_fusionner.disabled,
		"3/3 sans stock ne permet aucune fusion")
	verifier(sac.fusionner.text.contains(prix), "prix absent de Fusionner")
	var lot := sac.get("prix_lot") as Label
	verifier(lot != null and lot.text.contains(prix) and lot.text.contains("Manque"), "prix et manque du lot")
	var avant := p.ressources.duplicate()
	cas._cliquer(sac.fusionner)
	cas._cliquer(sac.tout_fusionner)
	verifier_egal([p.ressources, journal[0], p.atelier.pieces.size()], [avant, 0, 3], "refus sans débit")
	p.ressources.minerai = 2.0
	p.ressources.recolte = 2.0
	cas.panneau._process(1)
	verifier(not sac.fusionner.disabled and not sac.tout_fusionner.disabled, "stock exact détecté sans recliquer")
	verifier(lot != null and lot.text.contains(prix) and sac.fusionner.text.contains(prix), "deux prix avant paiement")
	cas._cliquer(sac.fusionner)
	verifier_egal([p.ressources, journal[0], p.atelier.pieces.size(), p.atelier.rang(1)], [avant, 1, 1, 1], "un seul débit")
	_fin()


## Prix de fusion et d'affûtage entiers, manques au centième comme à l'Atelier et à l'Expédition, jusqu'au seuil.
func test_manques_de_fusion_et_d_affutage_au_centieme() -> void:
	_ouvrir([["brassard", 0, 3], ["plastron", 0, 1]])
	var lot := sac.get("prix_lot") as Label
	for code: String in Langues.CODES:
		Langues.choisir(code)
		var minerai := Langues.ressource("minerai")
		var recolte := Langues.ressource("recolte")
		var prix := "2 %s + 2 %s" % [minerai, recolte]
		for etape: Array in [[1.15, 0.5, "%s %s + %s %s" % [Langues.nombre(0.85), minerai, Langues.nombre(1.5), recolte]],
				[1.4, 2.0, Langues.nombre(0.6) + " " + minerai],
				[2.0 - 1.0 / Panneau.Partie.PRECISION, 2.0, Langues.nombre(0.01) + " " + minerai],
				[0.0, 1.0, "2 %s + 1 %s" % [minerai, recolte]]]:
			p.ressources.minerai = etape[0]
			p.ressources.recolte = etape[1]
			cas.panneau.rafraichir()
			cas._cliquer(_case("brassard"))
			var manque := Langues.texte("ATELIER_MANQUE", [etape[2]])
			var contexte := "%s %s" % [code, etape]
			verifier(sac.fusionner.disabled and sac.fusionner.text.contains(prix) and sac.fusionner.tooltip_text == manque,
				"fusion : prix entier et manque exact %s · %s" % [contexte, sac.fusionner.tooltip_text])
			verifier(lot.text.contains(prix) and lot.text.ends_with(manque) and sac.tout_fusionner.disabled,
				"lot : prix entier et manque exact %s · %s" % [contexte, lot.text])
			verifier(not lot.text.contains(" 0 ") and not sac.fusionner.tooltip_text.contains(" 0 "), "jamais 0 manquant " + contexte)
		p.ressources.minerai = 2.0
		p.ressources.recolte = 2.0
		cas.panneau.rafraichir()
		cas._cliquer(_case("brassard"))
		verifier(not sac.fusionner.disabled and not sac.tout_fusionner.disabled, "fusion payable au seuil exact " + code)
		for nom: String in p.ressources:
			p.ressources[nom] = 100.0
		p.ressources.essence_rivages = 0.75
		cas.panneau.rafraichir()
		cas._cliquer(_case("plastron"))
		var essence := Langues.texte("ATELIER_MANQUE", [Langues.nombre(0.25) + " " + Langues.ressource("essence_rivages")])
		verifier(sac.affuter.disabled and sac.affuter.tooltip_text == essence, "affûtage au centième %s · %s" % [code, sac.affuter.tooltip_text])
		p.ressources.essence_rivages = 1.0
		sac.actualiser()
		verifier(not sac.affuter.disabled, "affûtage payable au seuil exact " + code)
	_fin()


func test_chaque_clic_affute_jusqu_au_maximum_du_catalogue() -> void:
	_ouvrir([["casque", 0, 2]])
	for cle: String in p.ressources:
		p.ressources[cle] = 500.0
	cas._cliquer(_case("casque"))
	var bouton := sac.get("affuter") as Button
	verifier(bouton != null and bouton.is_visible_in_tree(), "Affûter doit être accessible dans Inventaire")
	if bouton == null:
		_fin()
		return
	verifier_egal(p.atelier.affutage_max, 15, "plafond du catalogue")
	var stock := p.ressources.duplicate()
	for rang: int in p.atelier.affutage_max:
		var cout := p.cout_affutage(1)
		verifier(not bouton.disabled and bouton.text.contains("+%d → +%d" % [rang, rang + 1]), "rang proposé")
		for id: String in cout:
			verifier(bouton.text.contains("%d %s" % [cout[id], Langues.ressource(id)]), "prix avant clic " + id)
			stock[id] -= cout[id]
		if rang == 0:
			bouton.grab_focus()
			cas._touche(KEY_ENTER)
		else:
			cas._cliquer(bouton)
		verifier_egal([p.ressources, p.atelier.affutages, journal[0], sac.piece],
			[stock, {1: rang + 1}, rang + 1, 1], "un clic, un débit et un seul casque")
		verifier(sac.effet.text.contains(Panneau.Inventaire.Objets.pourcent(p.atelier.bonus_piece(1))), "bonus réel")
	verifier(bouton.disabled and bouton.text == "Affûtage maximal +15" and not sac.effet.text.contains("→"), "maximum explicite")
	cas._cliquer(bouton)
	verifier_egal([p.ressources, journal[0], p.atelier.affutage(1)], [stock, 15, 15], "pas de +16 ni de débit au maximum")
	_fin()


func _preparer_affutage() -> Button:
	for nom: String in p.ressources:
		p.ressources[nom] = 100.0
	sac.actualiser()
	verifier(not sac.affuter.visible, "commande cachée sans sélection")
	return sac.affuter


func test_affuter_un_exemplaire_precis_et_le_retrouver_apres_recharge() -> void:
	_ouvrir([["casque", 0, 3]])
	var bouton := _preparer_affutage()
	cas._cliquer(_case("casque"))
	var stock := p.ressources.duplicate()
	for nom: String in p.cout_affutage(1):
		stock[nom] -= p.cout_affutage(1)[nom]
	verifier(bouton.text.begins_with("Affûter +0 → +1 · +15 % → +16 %"), "bonus réel du casque commun")
	cas._cliquer(bouton)
	verifier_egal([p.ressources, journal[0], p.atelier.affutages], [stock, 1, {1: 1}], "un casque et un débit")
	verifier(bouton.text.contains("+1 → +2 · +16 % → +17 %") and bouton.text.contains("2 Essence des Souterrains"),
		"prix, rang et gain actualisés")
	verifier_egal(sac.groupes().map(func(g: Dictionary) -> Array: return g.ids), [[1], [2, 3]], "la pile se sépare")
	var marque := sac.cases[0].get_node("Affutage") as Label
	verifier(sac.cases[0].button_pressed and marque.is_visible_in_tree() and marque.text == "+1", "rang visible sur la bonne case")
	cas._cliquer(sac.cases[1])
	cas._cliquer(bouton)
	verifier_egal([sac.piece, sac.cases[0].contenu.ids, sac.cases[0].button_pressed], [2, [1, 2], true], "pile réunie")
	cas._cliquer(sac.cases[0])
	cas._cliquer(bouton)
	verifier_egal([p.atelier.affutages, sac.piece, journal[0]], [{1: 1, 2: 2}, 2, 3], "le +2 revient au second exemplaire")
	var chemin := "user://tests/inventaire-affutage.json"
	verifier(p.sauvegarder(chemin, 1000.0), "sauvegarde de la partie jouée")
	var relue := Panneau.Partie.new()
	relue.charger(chemin, 1000.0)
	verifier_egal([relue.atelier.affutages, relue.ressources], [p.atelier.affutages, p.ressources], "rangs et débits relus")
	_fin()


func test_affutage_porte_verrouille_manque_et_maximum() -> void:
	_ouvrir([["plastron", 0, 1]])
	var bouton := _preparer_affutage()
	cas._cliquer(_case("plastron"))
	cas._cliquer(sac.cadenas)
	cas._cliquer(sac.equiper)
	cas._cliquer(sac.places.corps)
	var avant: String = sac.valeurs.mine.valeur.text
	p.ressources.essence_rivages = 0.0
	sac.actualiser()
	var stock := p.ressources.duplicate()
	verifier(bouton.disabled and bouton.accessibility_name.contains("Manque 1 Essence des Rivages"), "manque indiqué")
	cas._cliquer(bouton)
	verifier_egal([p.ressources, p.atelier.affutage(1), journal[0]], [stock, 0, 2], "aucun débit, aucune sauvegarde")
	p.ressources.essence_rivages = 1.0
	sac.actualiser()
	p.ressources.minerai = 7.99
	stock = p.ressources.duplicate()
	cas._cliquer(bouton)
	verifier_egal([p.ressources, bouton.disabled, journal[0]], [stock, true, 2], "stock en baisse juste avant le clic")
	p.ressources.minerai = 100.0
	sac.actualiser()
	cas._cliquer(bouton)
	verifier_egal([p.porteur(1), p.atelier.affutage(1), p.ressources.essence_rivages, p.ressources.minerai, p.ressources.recolte],
		[sac.uid, 1, 0.0, 92.0, 95.0], "paiement du palier 2")
	verifier(sac.places.corps.etat.verrou and sac.recycler.disabled and sac.places.corps.button_pressed, "toujours porté et protégé")
	verifier(sac.valeurs.mine.valeur.text != avant
		and sac.valeurs.mine.valeur.text == Langues.nombre(p.forces_aventure(p.trouver(sac.uid)).mine, 1),
		"statistique du porteur actualisée au clic")
	p.atelier.affutages[1] = 14
	for nom: String in p.ressources:
		p.ressources[nom] = 500.0
	sac.actualiser()
	cas._cliquer(bouton)
	verifier(bouton.disabled and bouton.text == "Affûtage maximal +15" and sac.nom_piece.text.ends_with("+15")
		and not bouton.text.contains("Essence") and not sac.effet.text.contains("→"), "maximum sans prix ni promesse de +16")
	stock = p.ressources.duplicate()
	cas._cliquer(bouton)
	verifier_egal([p.ressources, p.atelier.affutage(1), journal[0]], [stock, 15, 4], "pas de +16 ni de débit au maximum")
	_fin()


func test_affutage_sur_une_pile_dans_les_trois_langues() -> void:
	_ouvrir([["gants", 1, 3]])
	p.atelier.affutages = {1: 14, 2: 14, 3: 14}
	for cle: String in p.ressources:
		p.ressources[cle] = 1000.0
	sac.actualiser()
	cas._cliquer(_case("gants", 1))
	var bouton := sac.affuter
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		cas._disposer(cas.panneau)
		verifier_egal(Place.debordements(sac), [] as Array[String], "pile +14 " + code)
		verifier(bouton.text.begins_with(Langues.texte("INV_AFFUTER") + " +14 → +15") and not bouton.disabled
			and bouton.text.contains(Langues.ressource("essence_hauteurs")), "prix et rang " + code)
		verifier(bouton.get_minimum_size().x <= bouton.size.x and bouton.get_minimum_size().y <= bouton.size.y,
			"texte entier " + code)
		var zones := [bouton, sac.equiper, sac.fusionner, sac.recycler, sac.recycler_pile, sac.cadenas, sac.apercu,
			sac.nom_piece, sac.qualite, sac.effet, sac.detail, sac.prix_lot, sac._defilement, sac.tout_fusionner]
		for i: int in zones.size():
			for j: int in i:
				verifier(not zones[i].get_global_rect().intersects(zones[j].get_global_rect()),
					"%s : zones distinctes %d et %d, %s %s" % [code, i, j, zones[i].get_rect(), zones[j].get_rect()])
	verifier_egal(journal[0], 0, "changer de langue ne paie rien")
	cas._cliquer(bouton)
	verifier_egal([p.atelier.affutages, journal[0]], [{1: 15, 2: 14, 3: 14}, 1], "un exemplaire seulement")
	_fin()


func test_affutage_fusion_et_recyclage_de_la_seule_pile_choisie() -> void:
	_ouvrir([["casque", 0, 5]])
	var bouton := _preparer_affutage()
	p.atelier.affutages = {1: 2, 2: 2, 3: 1}
	sac.actualiser()
	cas._cliquer(sac.cases[0])
	verifier_egal([sac.piece, sac.recycler_pile.text], [1, "×2"], "les +1 et +0 ne seront pas recyclés")
	verifier(sac.rendus[2].part.visible and sac.rendus[2].texte.text == "+1", "Essence rendue visible")
	var plafond := p.plafond_ressource("essence_souterrains")
	p.ressources.essence_souterrains = plafond - 1
	sac.actualiser()
	verifier(not sac.recycler.disabled and sac.recycler_pile.disabled, "il reste la place pour une seule Essence")
	p.ressources.essence_souterrains = 100.0
	sac.actualiser()
	cas._cliquer(sac.recycler_pile)
	verifier_egal([p.atelier.pieces.keys(), p.ressources.essence_souterrains], [[3, 4, 5], 102.0], "seule la pile +2 a été rendue")
	cas._cliquer(sac.cases[1])
	var bonus := Panneau.Inventaire.Objets.pourcent(p.atelier.bonus("casque", 1, 1))
	verifier(sac.fusionner.text.begins_with("Fusionner 3/3 · Peu commun +" + bonus), "fusion avec le +1 annoncé")
	cas._cliquer(sac.fusionner)
	verifier_egal([sac.piece, sac.nom_piece.text, p.atelier.rang(4)], [4, "Casque +1", 1], "meilleur affûtage conservé sur la cible")
	verifier(p.affuter(4), "changement de rang après affichage")
	var stock := p.ressources.duplicate()
	cas._cliquer(bouton)
	verifier_egal([sac.piece, p.ressources, journal[0], sac.nom_piece.text], [4, stock, 2, "Casque +2"], "prix périmé, relu sans payer")
	_fin()


func test_affuter_la_derniere_piece_d_une_pile_sans_toucher_aux_autres() -> void:
	_ouvrir([["arrosoir", 0, 3]])
	var prix := p.cout_affutage(3)
	for r: String in prix:
		p.ressources[r] = float(prix[r])
	p.ressources.essence_rivages -= 1
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	cas._cliquer(cas.panneau.atelier.dernieres[0])
	verifier_egal(sac.piece, 3, "la dernière pièce et non la première de la pile")
	var bouton := sac.affuter
	verifier(bouton.is_visible_in_tree(), "affûtage visible sur la fiche")
	var avant := p.ressources.duplicate()
	verifier(bouton.disabled and bouton.text.contains("+0 → +1"), "rang proposé même sans Essence")
	cas._cliquer(bouton)
	verifier_egal([p.ressources, journal[0]], [avant, 0], "ni paiement partiel ni sauvegarde")
	p.ressources.essence_rivages += 1
	cas.panneau._process(1)
	verifier(not bouton.disabled, "réactivé dès que le stock suffit")
	for r: String in prix:
		verifier(bouton.text.contains("%d %s" % [prix[r], Langues.ressource(r)]), "prix avant clic " + r)
	var gain := p.atelier.bonus("arrosoir", 0, 1)
	verifier(bouton.text.contains("+" + Panneau.Inventaire.Objets.pourcent(gain)), "bonus annoncé")
	cas._cliquer(bouton)
	verifier_egal([p.atelier.affutages, sac.piece, journal[0]], [{3: 1}, 3, 1], "seule la pièce visée monte")
	for r: String in prix:
		verifier_egal(p.ressources[r], 0.0, "paiement exact " + r)
	verifier(bouton.disabled and bouton.text.contains("+1 → +2") and sac.effet.text.contains(
		Panneau.Inventaire.Objets.pourcent(gain)), "nouveau prix et bonus immédiats")
	verifier_egal(sac.groupes().size(), 2, "l'exemplaire affûté reste sélectionnable séparément")
	var prix_suivant := p.cout_affutage(3)
	for r: String in prix_suivant:
		verifier(bouton.text.contains("%d %s" % [prix_suivant[r], Langues.ressource(r)]), "tarif suivant " + r)
	cas._cliquer(_case("arrosoir"))
	verifier_egal(p.atelier.affutage(sac.piece), 0, "la pile initiale est intacte")
	cas._cliquer(sac.cases[1])
	verifier_egal(sac.piece, 3, "la case marquée +1 sélectionne le bon exemplaire")
	p.atelier.affutages[3] = p.atelier.affutage_max
	for r: String in p.ressources:
		p.ressources[r] = 1000.0
	sac.actualiser()
	avant = p.ressources.duplicate()
	verifier(bouton.disabled and bouton.text.contains("+15") and not bouton.text.contains("+16"), "plafond")
	cas._cliquer(bouton)
	verifier_egal([p.ressources, journal[0]], [avant, 1], "aucune dépense au plafond")
	_fin()


func test_fusion_refusee_sans_essence_meme_avec_trois_pieces() -> void:
	_ouvrir([["arrosoir", 0, 3]])
	var prix := p.cout_fusion(1)
	for r: String in prix:
		p.ressources[r] = float(prix[r])
	p.ressources.essence_rivages -= 1
	cas._cliquer(_case("arrosoir"))
	verifier(sac.fusionner.disabled and sac.tout_fusionner.disabled, "les deux fusions sont bloquées")
	var avant := p.ressources.duplicate()
	cas._cliquer(sac.fusionner)
	verifier_egal([p.ressources, p.atelier.pieces.size()], [avant, 3], "rien de consommé")
	p.ressources.essence_rivages += 1
	sac.actualiser()
	for r: String in prix:
		verifier(sac.fusionner.text.contains("%d %s" % [prix[r], Langues.ressource(r)]), "fusion chiffrée " + r)
	cas._cliquer(sac.fusionner)
	for r: String in prix:
		verifier_egal(p.ressources[r], 0.0, "fusion payée " + r)
	verifier_egal([p.atelier.rang(1), journal[0]], [1, 1], "fusion unique")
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
	var bonus := Panneau.Inventaire.Objets.pourcent(p.atelier.bonus("brassard", 1))
	verifier_egal(sac.fusionner.text, "Fusionner 3/3 · Peu commun +%s\n2 Minerai + 2 Récolte" % bonus, "gain et prix")
	cas._cliquer(sac.fusionner)
	verifier_egal([p.atelier.rang(1), p.porteur(1), p.atelier.pieces.size()], [1, moi, 14], "améliorée sur le Mon")
	verifier(sac.fusionner.disabled and sac.fusionner.text.begins_with("Fusionner 1/3"), "il manque des exemplaires")
	cas._cliquer(_case("casque", 4))
	verifier(sac.fusionner.disabled and sac.fusionner.text == "Qualité maximale", "rien après légendaire")
	verifier(sac.tout_fusionner.text.ends_with("4"), "trois puis une fusions annoncées : " + sac.tout_fusionner.text)
	var avant := p.ressources.duplicate()
	var total := p.atelier.cout_fusion_modele("toque", 1)
	for r: String in total:
		total[r] += 3 * p.atelier.cout_fusion_modele("toque", 0)[r]
		verifier(sac.prix_lot.text.contains("%d %s" % [total[r], Langues.ressource(r)]), "prix cumulé " + r)
	cas._cliquer(sac.tout_fusionner)
	for r: String in total:
		verifier_egal(p.ressources[r], avant[r] - total[r], "débit des quatre fusions " + r)
	verifier(_case("toque", 2).etat.nombre == 1 and sac.tout_fusionner.disabled, "neuf toques en une rare")
	_fin()


func test_le_prix_du_lot_change_avant_le_clic() -> void:
	_ouvrir([["arrosoir", 0, 6]])
	var prix := p.cout_fusion(1)
	for id: String in prix:
		p.ressources[id] = 2.0 * prix[id]
	sac.actualiser()
	verifier(sac.tout_fusionner.text.ends_with("2"), "deux fusions au prix affiché")
	p.ressources.essence_rivages -= prix.essence_rivages
	var avant := p.ressources.duplicate()
	cas._cliquer(sac.tout_fusionner)
	verifier_egal([p.ressources, journal[0], p.atelier.pieces.size()], [avant, 0, 6], "refus du devis périmé")
	verifier(sac.tout_fusionner.text.ends_with("1"), "lot recalculé")
	cas._cliquer(sac.tout_fusionner)
	verifier_egal([p.ressources.essence_rivages, journal[0], p.atelier.pieces.size()], [0.0, 1, 4], "seul le lot annoncé est payé")
	_fin()


func test_affutage_equipe_et_verrouille_puis_recyclage() -> void:
	_ouvrir([["arrosoir", 1, 1]])
	for id: String in p.ressources:
		p.ressources[id] = 500.0
	cas._cliquer(_case("arrosoir", 1))
	cas._cliquer(sac.equiper)
	cas._cliquer(sac.cadenas)
	cas._cliquer(sac.affuter)
	verifier(p.atelier.affutage(1) == 1 and p.porteur(1) == sac.uid and p.atelier.verrous.has(1)
		and sac.recycler.disabled, "la pièce reste portée et protégée")
	cas._cliquer(sac.equiper)
	cas._cliquer(sac.cadenas)
	var avant := p.ressources.duplicate()
	var rendus := {}
	for vue: Dictionary in sac.rendus:
		if vue.part.visible:
			rendus[rendus.size()] = int(vue.texte.text)
	verifier_egal(rendus.size(), 3, "les trois retours sont affichés")
	cas._cliquer(sac.recycler)
	for i: int in rendus.size():
		var id: String = p.atelier.recettes.arrosoir.cout.keys()[i]
		verifier_egal(p.ressources[id] - avant[id], float(rendus[i]), "remboursement annoncé " + id)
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
		# Une pile montre la même page pour chacun de ses exemplaires.
		for pile: Dictionary in sac.groupes():
			sac._viser(pile.ids[0])
			verifier_egal(Place.debordements(sac), [] as Array[String], "%s pièce %d" % [code, pile.ids[0]])
	for c: Dictionary in p.creatures:
		sac.choisir(c.uid)
		verifier_egal(Place.debordements(sac), [] as Array[String], "Mon " + c.espece)
	var bas: CaseObjet = sac.cases.filter(func(c: CaseObjet) -> bool: return not c.contenu.is_empty()).back()
	bas.grab_focus()
	cas._disposer(cas.panneau)
	verifier(sac._defilement.get_v_scroll_bar().visible, "le sac défile")
	_fin()


## En aventure, les valeurs sont celles du parcours, plus basses qu'au village : le titre dit de combien et pourquoi.
func test_la_reduction_du_role_se_lit_dans_le_titre() -> void:
	_ouvrir([])
	var mon := p.trouver(sac.uid)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for role: String in ["recolte", "combat"]:
			mon.priorite = role
			sac.actualiser()
			for cle: String in sac.valeurs:
				var titre: Label = sac.valeurs[cle].titre
				var attendu := "" if (cle == "combat") == (role == "combat") else (" (−60%)" if cle == "combat" else " (−75%)")
				verifier_egal(titre.text, Panneau.Expedition.Village.nom(cle) + attendu, "%s, %s, %s" % [code, role, cle])
				verifier(titre.position.x + titre.get_minimum_size().x + sac.valeurs[cle].valeur.get_minimum_size().x
					< sac.valeurs[cle].valeur.get_rect().end.x, "le titre ne touche pas la valeur : " + titre.text)
	Langues.choisir("fr")
	p.choisir_aventuriers(p.aventuriers.filter(func(id: int) -> bool: return id != mon.uid) as Array[int])
	sac.actualiser()
	verifier(not p.aventuriers.has(mon.uid) and sac.valeurs.combat.titre.text == "Combat", "au village, valeur entière sans mention")
	_fin()


## Les symboles de statistique d'une page, dans l'ordre où elle les pose.
func _symboles(page: Node) -> Array[String]:
	var trouves: Array[String] = []
	for noeud: Node in page.find_children("*", "Control", true, false):
		if noeud is Style.Puce:
			trouves.append((noeud as Style.Puce).metier)
	return trouves


## Combat était une épée dans Mon équipe et un bouclier dans l'Inventaire ; Mine, une pioche puis le cristal du Minerai.
func test_une_statistique_garde_son_symbole_d_une_page_a_l_autre() -> void:
	_ouvrir([])
	var aptitudes: Array[String] = []
	aptitudes.assign(p.Caracteristiques.APTITUDES)
	verifier_egal(_symboles(sac), aptitudes, "une puce par statistique")
	var recettes: Dictionary = cas.panneau.atelier.boutons
	verifier(not recettes.is_empty(), "des recettes à lire")
	for id: String in recettes:
		verifier_egal(_symboles(recettes[id]), [str(p.atelier.recettes[id].effet)] as Array[String], "la recette montre ce qu'elle améliore : " + id)
	var equipe: Panneau.MonEquipe = cas.panneau.mon_equipe
	verifier_egal(equipe._forces_detail.combat.icone.get("metier"), "combat", "Mon équipe, Mon choisi")
	verifier_egal(equipe._puces.candidat0_combat.get("metier"), "combat", "Mon équipe, autres Mons")
	var vus: Array[Texture2D] = []
	for cle: String in aptitudes + (["recolte"] as Array[String]):
		var puce := Style.Puce.new(cle)
		verifier(puce._icone != null and not vus.has(puce._icone), "un dessin à elle : " + cle)
		vus.append(puce._icone)
		puce.free()
	_fin()
