extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Place := preload("res://tests/interface/test_fabrication.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := Panneau.Langues


func test_onglet_apres_aventure_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	Langues.charger_traductions()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var entete := vue._direct.get_parent()
	var titres := {"en": "My Team", "fr": "Mon équipe", "zh_CN": "我的队伍"}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		var onglet := entete.get_child(1) as Button
		verifier_egal(onglet.nom, titres[code], "deuxième onglet")
		verifier(entete.get_child(2) == vue._boutons_onglets[Panneau.Onglet.INVENTAIRE], "puis Inventaire")
		verifier(entete.get_child(3) == vue._boutons_onglets[Panneau.Onglet.EXPEDITION], "puis Expédition")
		cas._cliquer(onglet)
		verifier(onglet.button_pressed and not vue.expedition.visible and not vue.aventure.visible, "page indépendante")
		verifier_egal(vue.size, Vector2(Panneau.TAILLE), "pas d'élargissement")
		cas._cliquer(vue._direct)
		verifier(vue.aventure.visible, "retour direct")
	cas._demonter()
	TranslationServer.set_locale(langue)


func _clic(cas: Souris, id: String) -> void:
	var b: Button = cas.panneau.mon_equipe._boutons[id]
	verifier(b.is_visible_in_tree() and not b.disabled, "clic accessible sur " + id)
	cas._cliquer(b)


## Les cinq lignes de forces du Mon choisi, telles qu'elles se lisent à droite : nom, valeur, baisse due au rôle.
func _forces_lues(t: Panneau.MonEquipe) -> Array[String]:
	var lignes: Array[String] = []
	for ligne: Dictionary in t._forces_detail.values():
		verifier(ligne.valeur.is_visible_in_tree(), "force visible " + ligne.nom.text)
		verifier(ligne.baisse.is_visible_in_tree() == (ligne.baisse.text != ""), "baisse montrée seulement quand le rôle en a une : " + ligne.nom.text)
		lignes.append("%s %s %s" % [ligne.nom.text, ligne.valeur.text, ligne.baisse.text])
	return lignes


func _touche(cas: Souris, code: Key, ctrl := false) -> void:
	for appui: bool in [true, false]:
		var evt := InputEventKey.new()
		evt.keycode = code
		evt.ctrl_pressed = ctrl
		evt.pressed = appui
		cas.vue.push_input(evt, true)
	cas._disposer(cas.panneau)


func test_revoir_un_duel_sans_gain_ni_changement_d_equipe() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var p := cas.p
	var langue := TranslationServer.get_locale()
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	_clic(cas, "duels")
	var h := vue.duels
	verifier(h.is_visible_in_tree() and h._vide.visible and not h._scene.visible, "première visite sans duel")
	var regles := Panneau.Partie.lire_json("res://donnees/croisement.json")
	var equipe := Panneau.Partie.JournalDuels.Equipe.resumer(p.creatures)
	for exemple: Dictionary in regles.exemples:
		var resultat := Panneau.Partie.JournalDuels.Duel.jouer(equipe, exemple.equipe, regles.duel, p._niveau_evolution())
		p.duels.enregistrer(exemple.nom, equipe, exemple.equipe, p._niveau_evolution(), resultat, {"recolte": 0.25})
	verifier(h._scene.visible and h.lignes[2].visible, "les arrivées sont visibles sans rouvrir")
	var avant := p.vers_dict()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas._cliquer(h.fermer)
		_clic(cas, "duels")
		cas._cliquer(h.lignes[1])
		verifier(h.duel.nom == regles.exemples[1].nom and h._butin.text.contains("+0,25" if code == "fr" else "+0.25"), code + " archives")
		verifier_egal(h._issue.text, Langues.texte(h.ISSUES[h.duel.vainqueur]), "issue traduite")
		for fois: int in 2:
			cas._cliquer(h.lecture)
			verifier(h.is_processing(), "démarrage ou reprise depuis le début")
			for i: int in h.duel.manches.size():
				h._process(h.DUREE)
				var m: Dictionary = h.duel.manches[i]
				verifier_egal(h.manche, i + 1, "défilement des manches")
				verifier(h._frappe.is_valid(), "chaque coup est animé, dernier compris")
				for camp: String in h.camps:
					var v: Dictionary = h.camps[camp]
					var c: Dictionary = h.duel[camp][m[camp]]
					verifier_egal([v.portrait.espece_id, v.portrait.variante, v.vie.value, v.degats.text],
						[c.espece, int(c.variante), float(m["pv_" + camp]), "−%d" % m["degats_au_" + camp]], "coups du " + camp)
			verifier(not h.is_processing() and h.suivant.disabled, "arrêt à la dernière manche")
		cas._cliquer(h.precedent)
		verifier_egal(h.manche, h.duel.manches.size() - 1, "recul d'une manche")
		cas._cliquer(h.suivant)
		verifier_egal(h.manche, h.duel.manches.size(), "avance d'une manche")
		cas._cliquer(h.lecture)
		cas._cliquer(h.lecture)
		verifier(not h.is_processing(), "pause")
		verifier_egal(Place.debordements(h), [] as Array[String], "duels en " + code)
		verifier_egal(p.vers_dict(), avant, code + " aucune modification de la partie")
	_touche(cas, KEY_ESCAPE)
	verifier(vue.mon_equipe.visible and not h.visible, "retour à l'équipe")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_selection_fiche_competences_et_clavier() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var t := vue.mon_equipe
	cas._cliquer(vue._direct)
	_touche(cas, KEY_PAGEDOWN, true)
	verifier(t.is_visible_in_tree(), "depuis Aventure au clavier")
	_touche(cas, KEY_TAB)
	verifier(t._boutons.place0.has_focus(), "Tab atteint le premier Mon")
	_touche(cas, KEY_RIGHT)
	_touche(cas, KEY_ENTER)
	verifier_egal(t.uid, cas.p.aventuriers[1], "flèche droite puis Entrée sur la deuxième place")
	var choisis: Array[int] = []
	t.selection_changee.connect(func(id: int) -> void: choisis.append(id))
	_clic(cas, "candidat0")
	verifier(t._boutons.candidat0.tooltip_text.contains("(−"), "baisse du rôle au survol : " + t._boutons.candidat0.tooltip_text)
	var id: int = cas.p.aventure.boss_vaincus.tricopaga
	verifier_egal([t.uid, t._portraits.detail.uid, choisis], [id, id, [id]], "résident consulté avant l'échange")
	_touche(cas, KEY_TAB)
	verifier(t.tenue.emplacements.tete.has_focus(), "Tab saute la pagination indisponible")
	verifier(t.tenue.visible and not t.tenue.get_rect().intersects(t._boutons.combat.get_rect()), "la tenue laisse ses commandes au Mon")
	_clic(cas, "fiche")
	verifier(vue.fiche_mon.visible and vue.fiche_mon.uid == id, "fiche de l'individu choisi")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	_clic(cas, "competences")
	verifier(vue.fiche_mon.uid == id and vue.fiche_mon.arbre.is_visible_in_tree(), "branche de ce même Mon")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	_clic(cas, "composer")
	_clic(cas, "recolte")
	verifier(t._boutons.recolte.button_pressed and t._etiquettes.duree.label.text.contains("→"), "priorité et conséquences")
	var forces := _forces_lues(t)
	verifier(forces[0].ends_with(" (−60%)"), "la baisse d'attaque du récolteur est écrite : " + str(forces))
	_clic(cas, "combat")
	verifier(t.priorites.is_empty(), "retour à la priorité réelle")
	verifier(_forces_lues(t)[0] != forces[0] and _forces_lues(t)[1].ends_with(" (−75%)"), "les forces du Mon suivent son rôle")
	_clic(cas, "annuler")
	verifier_egal(t.equipe, cas.p.aventuriers, "échange annulé")
	_touche(cas, KEY_PAGEUP, true)
	verifier(vue.aventure.visible, "retour direct au clavier")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_retirer_ajouter_et_respecter_le_dernier_membre() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	DepartTrio.nouvelle(cas.p)
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	var t := cas.panneau.mon_equipe
	verifier(t._textes.vide.visible and not t._boutons.candidat0.visible, "pas de faux renfort")
	verifier_egal(t._portraits.renfort.espece_id, cas.p.aventure.niveaux[0].boss, "le prochain boss est celui du carnet")
	_clic(cas, "place2")
	_clic(cas, "recolte")
	_clic(cas, "composer")
	verifier(t.priorites.is_empty() and not t._portraits.place2.visible, "place libre sans rôle fantôme")
	verifier(not t._portraits.renfort.is_visible_in_tree() and t._boutons.candidat0.visible, "le sortant prend la place du conseil")
	verifier_egal([t.equipe, cas.p.aventuriers], [[1, 2], [1, 2, 3]], "retrait en attente")
	_clic(cas, "place1")
	_clic(cas, "composer")
	_clic(cas, "place0")
	verifier(t._boutons.composer.disabled and t._textes.etat.text == Langues.texte("EQUIPE_MINIMUM"), "dernier Mon protégé")
	cas._cliquer(t._boutons.composer)
	_clic(cas, "appliquer")
	verifier_egal(cas.p.aventuriers, [1], "jamais de groupe vide")
	_clic(cas, "place1")
	_clic(cas, "candidat1")
	_clic(cas, "composer")
	_clic(cas, "appliquer")
	verifier_egal(cas.p.aventuriers, [1, 3], "place complétée par un résident")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_parents_et_dernier_ouvrier_expliques_sans_mutation() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	verifier(p.choisir_aventuriers([3]), "un aventurier")
	p.ressources.plats = 10.0
	verifier(p.reproduire(1, 2), "deux parents et un seul ouvrier")
	var avant := p.vers_dict()
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	var t := cas.panneau.mon_equipe
	_clic(cas, "place1")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for i: int in 3:
			_clic(cas, "candidat%d" % i)
			var motif := "NUR_RESERVE" if i < 2 else "NUR_TRAVAIL"
			verifier_egal(t._textes.etat.text, Langues.texte(motif), code + " refus précis")
			verifier(t._boutons.composer.disabled and t._boutons.appliquer.disabled, "aucun engagement possible")
			cas._cliquer(t._boutons.composer)
			_verifier_cadre(t)
	verifier_egal(p.vers_dict(), avant, "ni déplacement ni paiement")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_modifier_ailleurs_ne_rejoue_pas_les_anciens_choix() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var t := vue.mon_equipe
	var e := vue.expedition
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	cas._cliquer(e._boutons.precedente)
	cas._cliquer(e._boutons.modifier)
	_clic(cas, "place1")
	_clic(cas, "recolte")
	verifier_egal(t.priorites, {2: "recolte"}, "rôle en attente avant le changement au village")
	verifier(cas.p.choisir_aventuriers([3, 1]), "nouveau groupe depuis le village")
	_clic(cas, "appliquer")
	verifier_egal([t.equipe, cas.p.aventuriers, t.priorites], [[3, 1], [3, 1], {}], "refus au dernier instant")
	verifier_egal(t._textes.etat.text, Langues.texte("EQUIPE_CHANGE"), "refus expliqué")
	_clic(cas, "place0")
	_clic(cas, "recolte")
	_clic(cas, "annuler")
	_clic(cas, "expedition")
	verifier_egal([e._destination, e.equipe], [1, [3, 1]], "annuler le groupe conserve la carte préparée")
	cas._cliquer(e._boutons.lancer)
	verifier_egal([cas.p.aventure.carte_ciblee, cas.p.aventuriers], [1, [3, 1]], "le départ ne restaure rien")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_reservation_entre_composition_et_application() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	verifier(p.choisir_aventuriers([3]), "parents au village")
	p.ressources.plats = 10.0
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	var t := cas.panneau.mon_equipe
	_clic(cas, "place1")
	_clic(cas, "candidat0")
	_clic(cas, "composer")
	_clic(cas, "combat")
	verifier(p.reproduire(1, 2), "le parent a été réservé entre deux clics")
	var avant := p.vers_dict()
	_clic(cas, "appliquer")
	verifier_egal([t.equipe, t.priorites], [[3], {}], "ni parent ni rôle en attente")
	verifier_egal(t._textes.etat.text, Langues.texte("NUR_RESERVE"), "raison du refus affichée")
	verifier_egal(p.vers_dict(), avant, "pas de validation partielle")
	cas._demonter()
	TranslationServer.set_locale(langue)


func _verifier_cadre(t: Panneau.MonEquipe) -> void:
	var page := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
	for b: Button in t._boutons.values():
		if b.is_visible_in_tree():
			verifier(page.encloses(b.get_global_rect()), "bouton dans la fenêtre " + b.name)
			if b.name == "composer":
				verifier(b.get_rect().end.x <= 858, "bouton de composition dans la colonne centrale")
			verifier(b.size.x <= 284 or not b.name.begins_with("candidat"), "largeur candidat " + b.text)
	for id: String in ["etat", "carte", "residents"]:
		var l: Label = t._textes[id]
		if l.is_visible_in_tree():
			verifier(l.size.x <= 494 and l.get_minimum_size().x <= 494, "largeur du bilan " + l.text)
			verifier(l.get_minimum_size().y <= l.size.y and l.get_rect().end.y <= t.CARTE_PREVISION.end.y,
				"hauteur du bilan " + l.text)
	for id: String in ["issue", "debit"]:
		var ligne: Control = t.get_node(id)
		verifier(ligne.get_combined_minimum_size().x <= t.CARTE_PREVISION.size.x - 24, "rangée du bilan " + id)
	for controle: Control in t.find_children("*", "Control", true, false):
		if controle.is_visible_in_tree() and (controle is Label or controle is Button) and controle.text != "":
			verifier(controle.get_theme_font_size("font_size") >= 11, "texte d'au moins 11 px : " + controle.text)
		if controle is Label and controle.is_visible_in_tree() and controle.text.strip_edges() != "":
			verifier(controle.get_minimum_size().x <= controle.size.x + 0.5, "texte entier : " + controle.text)


func test_debit_des_residents_dans_les_trois_vues() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var p := cas.p
	verifier(p.deplacer(p.aventure.boss_vaincus.tricopaga, "mine"), "un résident à la mine")
	vue.reglages.objectif = "mine"
	p.ressources.merge({"minerai": 5.0, "recolte": 5.0}, true)
	p.choisir_surchauffe(3)
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 3600.0}
	var brut: float = p.revenus().mine
	var tarif: float = p.carburant.cout_surchauffe_par_heure().minerai
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for actif: bool in [false, true]:
			p.ressources.outils = 5.0 if actif else 0.0
			var stock := p.ressources.duplicate()
			var cout := tarif if actif else 0.0
			var net := brut - cout
			vue.montrer_onglet(Panneau.Onglet.RESSOURCES)
			var rythme: Label = vue._lignes_ressources.minerai.rythme
			var cle := "RESSOURCES_PERTE_HEURE" if net < 0.0 else "RESSOURCES_PAR_HEURE"
			verifier_egal(rythme.text, Langues.texte(cle, [Langues.taux(absf(net))]), "Ressources en " + code)
			var debit := rythme.tooltip_text
			verifier_egal(debit, Langues.texte("RESSOURCES_DEBIT", [Langues.taux(brut), Langues.taux(-cout if actif else 0.0)]),
				"détail brut et carburant")
			verifier(debit.contains("+" + Langues.taux(brut)) and debit.contains(Langues.taux(-cout) if actif else " 0/")
				and not debit.contains("-0/"), "carburant signé seulement si payé en %s : %s" % [code, debit])
			vue.montrer_onglet(Panneau.Onglet.EQUIPE)
			var habitants: String = vue.mon_equipe._textes.residents.text
			var montant := ("+" if net > 0.0 else "") + Langues.taux(net / 60.0) + Langues.texte("EXP_MINUTE")
			verifier(habitants.contains(montant) and not habitants.contains("+-"), "débit signé en %s : %s" % [code, habitants])
			vue.montrer_onglet(Panneau.Onglet.EXPEDITION)
			verifier_egal(vue.expedition._textes.residents.text, habitants, "même débit dans Expédition")
			verifier_egal(p.ressources, stock, "ouvrir les vues ne débite rien")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_prevision_tient_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	var t := cas.panneau.mon_equipe
	_clic(cas, "place1")
	_clic(cas, "candidat0")
	_clic(cas, "composer")
	_clic(cas, "recolte")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		_verifier_cadre(t)
		verifier_egal(t._textes.etat.text, Langues.texte("EQUIPE_BROUILLON"), "pas encore appliqué")
	cas._demonter()
	TranslationServer.set_locale(langue)
