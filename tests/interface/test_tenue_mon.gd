## Les six cases de Mon équipe mènent à l'inventaire, sur le bon Mon et la bonne place.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Panneau.Langues


func test_chaque_case_ouvre_l_inventaire_sur_ce_mon() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	cas.p.atelier.pieces = {1: "maillet", 2: "casque"}
	var vue := cas.panneau
	var m := vue.mon_equipe
	var sac := vue.inventaire
	var uid: int = cas.p.aventuriers[1]
	verifier(cas.p.equiper(uid, 1), "maillet porté")
	var noms := {"fr": ["Tête", "Armure", "Main principale", "Cou", "Dos", "Pieds"],
		"en": ["Head", "Armor", "Main hand", "Neck", "Back", "Feet"], "zh_CN": ["头部", "护甲", "主手", "颈部", "背部", "脚部"]}
	for code: String in noms:
		Langues.choisir(code)
		cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
		cas._cliquer(m._boutons.place1)
		verifier_egal(m.tenue._noms.values().map(func(l: Label) -> String: return l.text), noms[code], "places nommées " + code)
		for place: String in m.tenue.emplacements:
			cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
			var b: Button = m.tenue.emplacements[place]
			verifier(b.is_visible_in_tree() and b.etat.dessin != null, code + " illustration de " + place)
			cas._cliquer(b)
			verifier(sac.is_visible_in_tree() and sac.places[place].has_focus(), code + " inventaire ouvert sur " + place)
			verifier_egal([sac.uid, sac.filtre, sac.piece], [uid, place, 1 if place == "main" else 0], code + " bon Mon, bonne poche")
	cas._cliquer(sac.onglets.tete)
	cas._cliquer(sac.cases[0])
	cas._cliquer(sac.equiper)
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	verifier(m._insignes.place1.visible and m.tenue.emplacements.tete.etat.rang == 0, "la coiffe se voit aussitôt dans l'équipe")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier_egal(vue.expedition._projet, cas.p.prevoir_cartes(), "prévision d'Expédition à jour")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	cas._cliquer(m._boutons.composer)
	cas._cliquer(m._boutons.place2)
	verifier(not m.tenue.visible, "aucune tenue sur une place libre")
	cas._demonter()
	TranslationServer.set_locale(langue)


## Six pièces portées : les insignes restent dans leur carte et laissent lire les textes.
func test_tenue_complete_lisible_dans_l_equipe() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	cas.p.atelier.pieces = {}
	var numero := 1
	for c: Dictionary in cas.p.creatures:
		for recette: String in ["casque", "plastron", "maillet", "grelot", "cape", "bottes"]:
			cas.p.atelier._livrer(numero, recette, 0)
			verifier(cas.p.equiper(c.uid, numero), "%s sur %d" % [recette, c.uid])
			numero += 1
	var m := cas.panneau.mon_equipe
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
		for id: String in m._insignes:
			var insigne: Panel = m._insignes[id]
			if not insigne.is_visible_in_tree():
				continue
			verifier_egal(insigne.get_children().filter(func(t: TextureRect) -> bool: return t.visible).size(), 6, "six images " + id)
			verifier(Rect2(Vector2.ZERO, m._boutons[id].size).encloses(insigne.get_rect()), "insigne dans la carte " + id)
			if id.begins_with("candidat"):
				verifier(insigne.get_rect().end.x <= 77, "textes dégagés " + id)
		var cibles: Array = m.tenue.emplacements.values() + [m._boutons.combat, m._boutons.recolte]
		for i: int in cibles.size():
			for j: int in i:
				verifier(not cibles[i].get_global_rect().intersects(cibles[j].get_global_rect()), "cibles séparées")
		verifier_egal(preload("res://tests/interface/test_fabrication.gd").debordements(m.tenue), [] as Array[String], "places " + code)
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_fenetre_sauvegarde_et_propriete_steam() -> void:
	var langue := TranslationServer.get_locale()
	var marche := preload("res://tests/steam/test_marche_en_jeu.gd").new()
	marche.faux.inventaire = [marche._item(76)]
	marche._ouvrir()
	marche._vaincre()
	marche.faux.run_callbacks()
	var p := marche.jeu.partie
	var uid: int = p.aventure.boss_vaincus[marche.BOSS]
	verifier(p.steam.porter(p, marche._instance(76).uid, uid), "apparence portée")
	verifier(p.choisir_aventuriers([uid, 1, 2]), "le porteur est sélectionné")
	p.atelier.pieces = {1: "casque"}
	marche.ui.ouvrir_panneau()
	var panneau := marche.ui.panneau()
	panneau.montrer_onglet(Panneau.Onglet.INVENTAIRE)
	var sac := panneau.inventaire
	verifier_egal(sac.uid, uid, "le rare est présenté en premier")
	sac.cases[0].pressed.emit()
	sac.equiper.pressed.emit()
	verifier_egal(p.porteur(1), uid, "casque porté par le rare")
	var relue := Panneau.Partie.new()
	verifier(not relue.charger(marche.chemin, 0).is_empty(), "sauvegarde immédiate avant fermeture")
	verifier_egal([relue.porteur(1), relue.steam.portee(uid)], [uid, {}], "tenue locale avant confirmation Steam")
	verifier(not relue.consommable(1) and relue.recycler([1] as Array[int]) == 0, "casque porté, ni fondu ni recyclé")
	verifier(relue.steam.synchroniser(relue, marche.service), "relecture de la propriété au chargement")
	verifier_egal(relue.porteur(1), uid, "porteur conservé après confirmation")
	marche.faux.automatique = false
	marche.service.actualiser_inventaire()
	marche.faux._livrer(marche.faux.derniere_poignee, {"statut": 2})
	verifier(sac.uid == uid and sac.mons.has(uid) and sac._portrait.variante == 0, "seule l'apparence disparaît")
	sac._viser(1)
	verifier(not sac.equiper.disabled and sac.recycler.disabled, "casque retirable et protégé")
	marche.faux.automatique = true
	marche._lecture()
	verifier(sac.mons.has(uid) and p.porteur(1) == uid and sac._portrait.variante == 2, "retour sur le vrai titulaire")
	marche.faux.inventaire.clear()
	marche._lecture()
	marche.service._process(4.0)
	marche.faux.run_callbacks()
	verifier(sac.mons.has(uid) and p.porteur(1) == uid and sac._portrait.variante == 0, "vente sans perte du casque")
	sac._viser(1)
	sac.equiper.pressed.emit()
	verifier_egal(p.porteur(1), 0, "retrait manuel")
	sac._viser(1)
	verifier(not sac.equiper.disabled and not sac.recycler.disabled, "le retrait libère le casque")
	verifier_egal(panneau.expedition.equipe, p.aventuriers, "équipe à jour")
	marche._fermer()
	echecs.append_array(marche.echecs)
	TranslationServer.set_locale(langue)
