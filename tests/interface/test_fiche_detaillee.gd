## La fiche ouverte depuis Mon équipe : potentiels, expérience, évolution, variantes, tenue et compétences.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Panneau.Langues


func _ouvrir(cas: Souris, uid: int) -> Panneau.FicheMon.FicheDetaillee:
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	cas.panneau.mon_equipe._selectionner(uid)
	cas.panneau.mon_equipe.actualiser()
	cas._cliquer(cas.panneau.mon_equipe._boutons.fiche)
	return cas.panneau.fiche_mon.detaillee


func test_la_fiche_montre_le_mon_et_mene_a_sa_tenue_et_a_ses_competences() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	var c := p.trouver(p.aventuriers[0])
	c.vigoureuse = true
	c.xp = 0.5 * p.xp_pour_niveau(c.niveau)
	var avant := p.vers_dict()
	var f := _ouvrir(cas, c.uid)
	verifier(f.is_visible_in_tree(), "la fiche s'ouvre d'un clic depuis Mon équipe")
	verifier_egal([f.nom.text, f.niveau.text], ["Bouloche #%d" % c.uid, Langues.texte("FICHE_NIVEAU", [c.niveau])], "identité")
	verifier(absf(f.xp.value - 50.0) < 1.0, "expérience à moitié : %s" % f.xp.value)
	var stats := p.stats(c)
	for cle: String in f.barres:
		verifier_egal(f.barres[cle].barre.value, float(c.potentiel[cle]), "barre de potentiel " + cle)
		verifier_egal([f.barres[cle].potentiel.text, f.barres[cle].valeur.text],
			["%d/100" % c.potentiel[cle], Langues.nombre(float(stats[cle]), 1)], "chiffres " + cle)
	verifier_egal(f.stades.map(func(l: Label) -> String: return l.text), ["Bouloche", "Boulodozer"], "les deux stades reliés")
	verifier_egal(f._etoiles.obtenues, [false, false, false] as Array[bool], "aucune variante trouvée")
	verifier(f.marques[0].visible and f.marques[0].label.text == Langues.texte("SAUVAGE_VIGOUREUSE")
		and f.marques[0].tooltip_text != "", "trait vigoureux et son explication")
	verifier(f._vignettes[0].chargee(), "dessins chargés")
	cas._cliquer(f.tenue.emplacements.tete)
	verifier(cas.panneau.inventaire.is_visible_in_tree() and cas.panneau.inventaire.uid == c.uid, "la tenue mène à l'inventaire")
	verifier(not f._vignettes.any(func(v: Control) -> bool: return v.chargee()), "les cinq dessins repartent avec la fiche")
	f = _ouvrir(cas, c.uid)
	verifier(f._vignettes[4].chargee(), "et reviennent avec elle")
	cas._cliquer(f.competences)
	verifier(cas.panneau.fiche_mon.arbre.is_visible_in_tree() and cas.panneau.fiche_mon.uid == c.uid, "branche du même Mon")
	verifier_egal(p.vers_dict(), avant, "consulter ne change rien")
	cas._demonter()
	TranslationServer.set_locale(langue)


## Les noms les plus longs, les deux stades, une rare et un enfant de la nurserie, dans les trois langues.
func test_aucun_texte_coupe_pour_les_40_especes() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	var uids: Array[int] = []
	for espece: String in p.especes:
		uids.append(p.ajouter_creature(espece, 1 if uids.size() % 2 == 0 else p.reglages.niveaux.niveau_max,
			uids.size() % 4, "capture").uid)
	var enfant := p.trouver(uids[0])
	var parents: Array[Dictionary] = []
	for numero: int in [12345, 67890]:
		var parent := enfant.duplicate(true)
		parent.uid = numero
		parents.append(parent)
	enfant.ascendance = {"a": parents[0], "b": parents[1], "gain": 5,
		"sources": {"combat": "a", "mine": "b", "ferme": "a", "atelier": "b", "cuisine": "a"}}
	var f := _ouvrir(cas, uids[0])
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for uid: int in uids:
			cas.panneau.fiche_mon.choisir(uid)
			cas.panneau.fiche_mon._details = true
			cas.panneau.fiche_mon.rafraichir()
			for l: Label in f.find_children("*", "Label", true, false):
				if not l.is_visible_in_tree() or l.text.strip_edges() == "":
					continue
				verifier(l.get_theme_font_size("font_size") >= 11, "%s au moins 11 px : %s" % [code, l.text])
				if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
					verifier(l.get_minimum_size().x <= l.size.x + 0.5 or l.get_parent() is Container, "%s texte entier : %s" % [code, l.text])
			for marque: Control in f.marques:
				verifier(not marque.visible or not marque.get_global_rect().intersects(f.competences.get_global_rect()), code + " étiquette dégagée")
	cas._demonter()
	TranslationServer.set_locale(langue)
