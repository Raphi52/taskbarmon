## Raphaël, 2026-12-16 : « un combinator où on met 3 Mons dedans et ça sort le même avec des stats random ».
extends "res://tests/cas_de_test.gd"

const Panneau := preload("res://scripts/interface/panneau.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Onglet := Panneau.Onglet


func _ouvert() -> Souris:
	var cas := Souris.new()
	cas._monter()
	for niveau: int in [4, 14, 9, 2]:
		cas.p.ajouter_creature("ratelou", niveau, 0, "capture")
	cas._cliquer(cas.panneau._boutons_onglets[Onglet.COLLECTION])
	cas._disposer(cas.panneau)
	verifier(cas.panneau._cadre_portrait.visible and not cas.panneau._cadre_combinateur.visible, "la Collection s'ouvre sur les stats")
	cas._cliquer(cas.panneau._vues_collection[1])
	cas._disposer(cas.panneau)
	return cas


func _carte(cas: Souris, id: Variant) -> Panneau.Carte:
	return cas.panneau._grille.get_node("Carte_" + str(id)) as Panneau.Carte


func _uids(cas: Souris, espece: String) -> Array:
	return cas.p.creatures.filter(func(c: Dictionary) -> bool: return c.espece == espece).map(
		func(c: Dictionary) -> int: return c.uid)


func _notes(ligne: Array) -> Array:
	return ligne.slice(1).map(func(l: Label) -> String: return l.text)


func _textes(potentiel: Dictionary) -> Array:
	return potentiel.values().map(func(v: int) -> String: return str(v))


func test_trois_clics_puis_combiner_montrent_le_mon_sorti() -> void:
	var cas := _ouvert()
	var vue := cas.panneau
	var machine := vue.combinateur
	verifier(machine.is_visible_in_tree() and not vue._cadre_portrait.visible, "les trois places à droite de la grille")
	verifier_egal([vue.onglet, vue._boutons_onglets.size()], [Onglet.COLLECTION, 8], "dans la Collection, sans onglet à part")
	cas._cliquer(_carte(cas, "ratelou"))
	cas._disposer(vue)
	var uids := _uids(cas, "ratelou")
	cas._bouger(_carte(cas, uids[0]).get_global_rect().get_center())
	verifier_egal(_notes(machine._lignes[0]), _textes(cas.p.trouver(uids[0]).potentiel), "le survol essaie les notes")
	for i: int in 3:
		verifier(machine.lancer.disabled, "pas assez de Mons : %d" % i)
		cas._cliquer(_carte(cas, uids[i]))
		verifier(_carte(cas, uids[i]).choisie, "carte marquée")
	verifier_egal(machine.choix, uids.slice(0, 3), "les trois Mons sont dedans")
	cas._cliquer(_carte(cas, uids[3]))
	verifier_egal(machine.choix.size(), 3, "pas de quatrième place")
	cas._cliquer(machine.places[1])
	verifier_egal(machine.choix, [uids[0], uids[2]], "un clic sur la place en sort le Mon")
	verifier(not _carte(cas, uids[1]).choisie, "sa carte redevient libre")
	cas._cliquer(_carte(cas, uids[1]))
	var entres := [uids[0], uids[2], uids[1]].map(func(uid: int) -> Array: return _textes(cas.p.trouver(uid).potentiel))
	var enregistrements := [0]
	machine.modification.connect(func() -> void: enregistrements[0] += 1)
	cas._cliquer(machine.lancer)
	var sorti := cas.p.trouver(machine.sorti.uid)
	verifier_egal([sorti.espece, sorti.niveau, enregistrements[0]], ["ratelou", 14, 1], "un Râtelou au meilleur niveau, enregistré")
	verifier_egal(_uids(cas, "ratelou"), [uids[3], sorti.uid], "les trois autres sont partis")
	verifier(machine.nom.visible and machine.nom.text.ends_with("#%d" % sorti.uid), "son nom à la place des trois cases")
	machine._rouler(1.0)
	verifier_egal(_notes(machine.resultat), _textes(sorti.potentiel), "les stats tirées")
	verifier_egal(machine._lignes.map(_notes), entres, "celles des trois Mons restent à côté")
	cas._cliquer(machine.lancer)
	verifier(machine.sorti.is_empty() and machine.places[0].visible and machine.lancer.disabled, "prêt à recommencer")
	cas._demonter()


func test_un_mon_occupe_est_grise_et_une_espece_trop_rare_ne_s_ouvre_pas() -> void:
	var cas := _ouvert()
	var vue := cas.panneau
	var machine := vue.combinateur
	verifier(not _carte(cas, "tricopaga").motif.is_empty(), "une seule Tricopaga")
	cas._cliquer(_carte(cas, "tricopaga"))
	verifier_egal(vue._pile, "", "rien à ouvrir")
	var uids := _uids(cas, "ratelou")
	verifier(cas.p.choisir_aventuriers([uids[0]]), "un Râtelou dans l'équipe")
	vue.rafraichir()
	cas._disposer(vue)
	verifier_egal(_carte(cas, "ratelou").nombre, 3, "trois Râtelous libres sur quatre")
	cas._cliquer(_carte(cas, "ratelou"))
	cas._disposer(vue)
	verifier_egal(_carte(cas, uids[0]).niveau.text, Panneau.Langues.texte("ONGLET_EQUIPE"), "la raison sur sa carte")
	cas._cliquer(_carte(cas, uids[0]))
	verifier(machine.choix.is_empty(), "l'équipe n'est jamais combinée par erreur")
	cas._cliquer(_carte(cas, uids[1]))
	cas.p.en_duel = func(uid: int) -> bool: return uid == uids[1]
	vue._process(1.1)
	verifier_egal([machine.choix.size(), _carte(cas, uids[1]).refus], [0, "duel"], "un duel reprend le Mon déjà placé")
	cas.p.en_duel = Callable()
	vue._process(1.1)
	verifier_egal(_carte(cas, uids[1]).refus, "", "libre après le duel")
	cas._cliquer(vue._vues_collection[0])
	verifier(vue._cadre_portrait.visible and not machine.is_visible_in_tree(), "les stats du Mon reviennent à droite")
	verifier(_carte(cas, uids[0]).motif.is_empty() and vue._pile == "ratelou", "et les cartes normales de la même espèce")
	cas._demonter()


func test_duel_en_vitrine_passe_sous_le_minimum_puis_rouvre_la_pile() -> void:
	var cas := _ouvert()
	var vue := cas.panneau
	var uids := _uids(cas, "ratelou")
	var avant := cas.p.creatures.size()
	verifier(cas.p.choisir_aventuriers([uids[0]]), "trois libres au départ")
	vue.rafraichir()
	cas._disposer(vue)
	cas._cliquer(_carte(cas, "ratelou"))
	cas._cliquer(_carte(cas, uids[1]))
	cas._cliquer(vue._retour_collection)
	var carte := _carte(cas, "ratelou")
	verifier(carte.choisie and carte.nombre == 3, "la pile est marquée")
	carte.grab_focus()
	cas.p.en_duel = func(uid: int) -> bool: return uid == uids[1]
	vue._process(1.1)
	cas._disposer(vue)
	carte = _carte(cas, "ratelou")
	verifier_egal(carte.nombre, 2, "le duel retire un exemplaire libre dans la grille générale")
	verifier_egal(carte.tooltip_text.get_slice("\n", 0), (carte.boite.get_node("Nom") as Label).text,
		"l'infobulle porte le nom de la pile, même quand son portrait a évolué")
	verifier(not carte.choisie and vue.combinateur.choix.is_empty(), "la dernière marque disparaît")
	verifier(vue._vues_collection[Panneau.Vue.COMBINATEUR].has_focus(), "si la pile devient interdite, le clavier revient au mode")
	verifier(carte.focus_mode == Control.FOCUS_NONE and not carte.motif.is_empty()
		and carte.tooltip_text.contains(Panneau.Langues.texte("COMBI_DUEL"))
		and carte.tooltip_text.contains(vue.combinateur.etiquette(2)), "pile bloquée, raison et compte à jour")
	var id := carte.get_instance_id()
	vue._process(1.1)
	verifier_egal(_carte(cas, "ratelou").get_instance_id(), id, "la grille stable n'est pas reconstruite")
	cas._cliquer(carte)
	verifier(vue._pile.is_empty(), "aucune entrée avec deux libres")
	if not vue._pile.is_empty():
		cas._demonter()
		return
	cas.p.en_duel = Callable()
	vue._process(1.1)
	cas._disposer(vue)
	carte = _carte(cas, "ratelou")
	verifier(carte.nombre == 3 and carte.motif.is_empty() and not carte.choisie
		and carte.focus_mode == Control.FOCUS_ALL and carte.tooltip_text.ends_with(vue.combinateur.etiquette(3)),
		"pile disponible sans replacer le Mon")
	cas._cliquer(carte)
	verifier_egal(vue._pile, "ratelou", "la pile s'ouvre de nouveau")
	verifier_egal(cas.p.creatures.size(), avant, "aucune combinaison")
	cas._demonter()


func test_un_clic_place_les_trois_plus_faibles_sans_toucher_a_l_equipe() -> void:
	var cas := _ouvert()
	var vue := cas.panneau
	var machine := vue.combinateur
	verifier(machine.faibles.disabled, "aucune espèce choisie")
	var uids := _uids(cas, "ratelou")
	cas.p.ajouter_creature("ratelou", 20, 0, "capture")
	verifier(cas.p.choisir_aventuriers([uids[3]]), "le plus faible des Râtelous, niveau 2, part dans l'équipe")
	vue.rafraichir()
	cas._disposer(vue)
	cas._cliquer(_carte(cas, "ratelou"))
	cas._disposer(vue)
	cas._cliquer(_carte(cas, _uids(cas, "ratelou")[4]))
	var avant := cas.p.creatures.size()
	cas._cliquer(machine.faibles)
	verifier_egal(machine.choix, [uids[0], uids[2], uids[1]], "niveaux 4, 9 et 14, à la place du choix fait à la main")
	verifier(uids.slice(0, 3).all(func(uid: int) -> bool: return _carte(cas, uid).choisie), "leurs cartes sont marquées")
	verifier(not machine.lancer.disabled and cas.p.creatures.size() == avant, "prêts, rien n'est encore combiné")
	cas._cliquer(machine.lancer)
	verifier_egal(machine.sorti.niveau, 14, "le Mon sorti")
	verifier(machine.faibles.disabled, "il ne reste que deux Râtelous libres")
	cas._demonter()


## L'alerte de sauvegarde allonge aussi l'onglet Réglages.
func _verifier_places(cas: Souris) -> void:
	var vue := cas.panneau
	var machine := vue.combinateur
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		vue.rafraichir()
		for echec: bool in [true, false]:
			vue.etat_sauvegarde(echec)
			verifier(vue.get_combined_minimum_size().x <= Panneau.TAILLE.x, "%s : la croix reste dans le cadre (%d)" % [
				code, vue.get_combined_minimum_size().x])
		for label: Label in [machine.nom, machine.niveau] + machine._entetes + machine.resultat:
			var taille := label.get_theme_font_size("font_size")
			var largeur := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			verifier(largeur <= label.size.x, "%s : « %s » tient dans sa colonne" % [code, label.text])
		for bouton: Button in [machine.faibles, machine.lancer] + vue._vues_collection:
			verifier(bouton.get_minimum_size().x <= bouton.size.x and bouton.get_combined_minimum_size().y <= bouton.size.y,
				"%s : « %s » tient dans son bouton" % [code, bouton.text])
		verifier(vue._guide_collection.get_minimum_size().x <= vue._guide_collection.size.x, "%s : la consigne tient à côté" % code)
		verifier(machine.regle.get_line_count() * machine.regle.get_line_height() <= machine.regle.size.y,
			"%s : « %s » en entier" % [code, machine.regle.text])


func test_les_onglets_et_les_textes_tiennent_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	var cas := _ouvert()
	_verifier_places(cas)
	cas._disposer(cas.panneau)
	cas._cliquer(_carte(cas, "ratelou"))
	cas._disposer(cas.panneau)
	for uid: int in _uids(cas, "ratelou").slice(0, 3):
		cas._cliquer(_carte(cas, uid))
	verifier_egal(cas.panneau.combinateur.choix.size(), 3, "trois Mons placés")
	_verifier_places(cas)
	cas._cliquer(cas.panneau.combinateur.lancer)
	verifier(not cas.panneau.combinateur.sorti.is_empty(), "un Mon sorti")
	_verifier_places(cas)
	cas._demonter()
	TranslationServer.set_locale(langue)
