## Parcours du joueur. Le panneau reçoit les événements de la souris du Village,
## y compris sur les offres refusées. Aucun achat ne passe par une commande de Partie.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Souris.Langues
const Talents := preload("res://scripts/interface/talents_village.gd")
const CADRE := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
const STOCK := {"minerai": 32.5, "recolte": 23.0, "outils": 19.0, "plats": 12.0}

var modifications := 0


func _village(chemin := "") -> Souris:
	var cas := Souris.new()
	cas.p.hasard_butin.seed = 2989
	cas._monter()
	echecs.append_array(cas.echecs)
	if chemin.is_empty():
		cas.p.ressources.merge(STOCK, true)
		cas.p.carburant.verser(cas.p.carburant.cout_rang(0) + 37.0)
	else:
		verifier(not cas.p.charger(chemin, 1000.0).is_empty(), "relecture sans temps écoulé")
	_clic(cas, cas.panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	verifier_egal(cas.panneau.onglet, Panneau.Onglet.VILLAGE, "arrivée depuis l’onglet Village")
	cas.panneau.fiche_mon.modification.connect(func() -> void: modifications += 1)
	return cas


func _clic(cas: Souris, bouton: Button) -> void:
	var rect := bouton.get_global_rect()
	var nom := "%s %s" % [bouton.name, bouton.text]
	verifier(bouton.is_visible_in_tree() and CADRE.encloses(rect) and rect.has_area(), "dans le panneau " + nom)
	cas._bouger(rect.get_center())
	verifier(cas.vue.gui_get_hovered_control() == bouton, "cible de la souris " + nom)
	cas._cliquer(bouton)


func _ouvrir(cas: Souris) -> Talents:
	var vue := cas.panneau
	_clic(cas, vue._boutons_onglets[Panneau.Onglet.TALENTS])
	verifier(vue.talents.is_visible_in_tree() and not vue.fiche_mon.visible, "les talents ont leur page")
	return vue.talents


func _au_village(cas: Souris) -> void:
	_clic(cas, cas.panneau._boutons_onglets[Panneau.Onglet.VILLAGE])


func _inspecter(cas: Souris, id: String) -> void:
	var arbre := cas.panneau.talents
	var avant := cas.p.vers_dict()
	var nombre := modifications
	_clic(cas, arbre.boutons[id])
	verifier_egal(arbre.selection, id, "inspection " + id)
	verifier_egal(arbre._titre.text, arbre.boutons[id].nom.text, "détail " + id)
	verifier(cas.p.vers_dict() == avant and modifications == nombre, "inspection gratuite " + id)


func _refus(cas: Souris, motif: String) -> void:
	var arbre := cas.panneau.talents
	var avant := cas.p.vers_dict()
	var nombre := modifications
	verifier_egal(arbre._etat.text, motif, "motif affiché " + arbre.selection)
	verifier(arbre.acheter.disabled, "achat désactivé " + motif)
	_clic(cas, arbre.acheter)
	verifier(cas.p.vers_dict() == avant and modifications == nombre, "aucun débit, rang ou signal " + motif)


## Le montant à soustraire vient du tableau vu par le joueur, jamais de l'offre du moteur.
func _prix_affiche(arbre: Talents) -> Dictionary:
	var prix := {}
	verifier(arbre._prix.is_visible_in_tree(), "prix visible")
	verifier_egal(arbre._lignes[""][2].text, Langues.texte("TALENT_PRIX"), "colonne du prix")
	for id: String in arbre._lignes:
		var ligne: Array[Label] = arbre._lignes[id]
		if id.is_empty() or not ligne[0].is_visible_in_tree():
			continue
		verifier_egal(ligne[0].text, Langues.ressource(id), "ressource du prix")
		# « 1 200 » se lit 1200 : seul le séparateur de milliers part, une décimale reste refusée.
		var montant := Langues.serrer(ligne[2].text)
		verifier(ligne[2].is_visible_in_tree() and montant.is_valid_int() and montant.to_int() > 0,
			"prix entier visible " + id)
		prix[id] = montant.to_int()
	return prix


func _acheter(cas: Souris) -> void:
	var arbre := cas.panneau.talents
	var id := arbre.selection
	var rangs: Dictionary = cas.p.vers_dict().talents_village
	var rang := int(rangs.get(id, 0)) + 1
	var prix := _prix_affiche(arbre)
	var attendu := cas.p.ressources.duplicate()
	for ressource: String in prix:
		attendu[ressource] -= prix[ressource]
	var nombre := modifications
	verifier(not arbre.acheter.disabled and not prix.is_empty(), "offre payable " + id)
	verifier_egal(arbre.acheter.text, Langues.texte("TALENT_ACHETER", [rang]), "prochain rang")
	_clic(cas, arbre.acheter)
	rangs[id] = rang
	verifier_egal(cas.p.ressources, attendu, "débit du seul prix affiché " + id)
	verifier_egal(cas.p.vers_dict().talents_village, rangs, "un seul rang " + id)
	verifier_egal(modifications, nombre + 1, "une seule demande de sauvegarde")
	var maximum: int = cas.p.consulter_talent_village(id).maximum
	verifier_egal(arbre._rang.text, Langues.texte("TALENT_RANG", [rang, maximum]), "rang affiché " + id)


func _actualiser(cas: Souris) -> void:
	# La prochaine actualisation normale du panneau, sans changer de sélection.
	cas.panneau._process(Panneau.PERIODE_RESSOURCES)
	cas._disposer(cas.panneau)


func _remplir(cas: Souris) -> void:
	for id: String in STOCK:
		cas.p.ressources[id] = cas.p.plafond_ressource(id)
	_actualiser(cas)


func test_inspecter_debloquer_attendre_le_stock_et_atteindre_le_maximum() -> void:
	# Le manque s'écrit « 0.01 » en anglais, « 0,01 » en français : sans choix, la langue de Windows décidait.
	var langue := TranslationServer.get_locale()
	Langues.choisir("en")
	var cas := _village()
	var p := cas.p
	var fiche := cas.panneau.fiche_mon
	_clic(cas, fiche._boutons[p.aventure.boss_vaincus.tricopaga])
	cas._cliquer(fiche.village.cibles.mine.get_node("Enseigne"))
	var nombre := modifications
	var initial := p.vers_dict()
	var arbre := _ouvrir(cas)
	_inspecter(cas, "mine_atelier")
	_refus(cas, Langues.texte("TALENT_PARENT", [Langues.texte("TALENT_PRODUCTION")]))
	_inspecter(cas, "production")
	verifier(p.vers_dict() == initial and modifications == nombre, "ouvrir et parcourir ne coûte rien")
	verifier_egal(_prix_affiche(arbre), {"minerai": 6, "recolte": 5, "outils": 4}, "premier prix")
	verifier_egal(arbre._effet.text, Langues.texte("TALENT_EFFET_PRODUCTION"), "quatre bâtiments")
	verifier_egal(arbre._valeur.text, "+0%   →   +2%", "gain annoncé avant achat")
	var avant := p.revenus()
	_acheter(cas)
	print("Mine par heure ", avant.mine, " → ", p.revenus().mine, " · stocks ", p.ressources)
	verifier_egal(arbre._valeur.text, "+2%   →   +4%", "gain actif dès le clic")
	verifier(avant.mine > 0.0 and is_equal_approx(p.revenus().mine, avant.mine * 1.02), "production réelle +2 %")
	for id: String in ["ferme_cuisine", "mine_atelier"]:
		_inspecter(cas, id)
		verifier(not arbre.acheter.disabled and arbre.boutons[id].etat.text == Langues.texte("TALENT_DISPO"),
			"spécialisation disponible dès le premier rang " + id)
	verifier_egal(_prix_affiche(arbre), {"minerai": 18, "recolte": 10, "outils": 10}, "spécialité")
	p.ressources.outils = 9.999
	_actualiser(cas)
	verifier_egal(arbre._lignes.outils[3].text, "0.01", "manque visible même sous le centième")
	_refus(cas, Langues.texte("TALENT_REFUS"))
	p.crediter("outils", 0.001)
	_actualiser(cas)
	verifier_egal([arbre.selection, arbre._lignes.outils[1].text, arbre._lignes.outils[3].text],
		["mine_atelier", "10", "0"], "seuil exact atteint sans nouveau clic")
	_acheter(cas)
	verifier(is_equal_approx(p.revenus().mine, avant.mine * 1.06), "les deux effets se cumulent")
	for i: int in 2:
		_remplir(cas)
		_acheter(cas)
	_remplir(cas)
	verifier(not arbre._prix.visible and arbre._totaux.text.contains("+14%"), "cumul au maximum sans prix")
	verifier(is_equal_approx(p.revenus().mine, avant.mine * 1.14), "production au maximum")
	verifier_egal(arbre.acheter.text, Langues.texte("TALENT_MAX"), "maximum explicite")
	_refus(cas, Langues.texte("TALENT_PORTEE"))
	cas._demonter()
	TranslationServer.set_locale(langue)


func _competences(p: Souris.Partie) -> Dictionary:
	var par_mon := {}
	for mon: Dictionary in p.creatures:
		par_mon[mon.uid] = [mon.auto_competences, mon.rangs.duplicate(), p.competences.disponibles(mon)]
	return par_mon


func _maitrise(cas: Souris) -> Array:
	var v := cas.panneau.fiche_mon.village
	verifier(v.maitrise.is_visible_in_tree(), "Maîtrise visible au Village")
	return [cas.p.carburant.vers_dict(), v.maitrise_titre.text, v.maitrise_barre.value, v.maitrise_auto.button_pressed]


func test_retour_competences_maitrise_rang_partage_et_rechargement() -> void:
	var cas := _village()
	var f := cas.panneau.fiche_mon
	var p := cas.p
	p.gagner_xp(p.trouver(2), p.xp_pour_niveau(1))
	_actualiser(cas)
	var competences := _competences(p)
	verifier(not p.trouver(2).rangs.is_empty(), "des compétences déjà distribuées")
	var maitrise := _maitrise(cas)
	verifier(p.carburant.rang > 0 and p.carburant.jauge > 0, "une Maîtrise déjà entamée")
	_clic(cas, f._boutons[1])
	var chemin := "user://tests/parcours_talents_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	f.modification.connect(func() -> void: verifier(p.sauvegarder(chemin, 1000.0), "sauvegarde au clic"))
	_ouvrir(cas)
	_inspecter(cas, "production")
	verifier(not FileAccess.file_exists(chemin), "aucune écriture à l’inspection")
	_acheter(cas)
	var stock := p.ressources.duplicate()
	var revenus := p.revenus()
	_au_village(cas)
	verifier(f.village.is_visible_in_tree() and f.uid == 1, "retour au même Mon")
	verifier_egal(_maitrise(cas), maitrise, "Maîtrise intacte")
	_clic(cas, f._boutons[2])
	verifier_egal(f.uid, 2, "autre Mon depuis le Village")
	_clic(cas, f.competences)
	verifier(f.arbre != null and f.uid == 2 and not cas.panneau.talents.is_visible_in_tree(), "arbre individuel distinct")
	verifier_egal(f._page.text, Langues.texte("COMP_TITRE", [competences[2][2]]), "mêmes points individuels")
	for bouton: Button in f.arbre.boutons:
		var rang := int(competences[2][1].get(bouton.id, 0))
		verifier(bouton.rang.text.begins_with("%d/" % rang), "rang individuel affiché " + bouton.id)
	_clic(cas, f.competences)
	verifier_egal(_competences(p), competences, "points, rangs et mode de chaque Mon intacts")
	var arbre := _ouvrir(cas)
	_inspecter(cas, "production")
	verifier_egal(arbre._rang.text, Langues.texte("TALENT_RANG", [1, 3]), "même rang sur le deuxième Mon")
	# Une sélection différente de celle d'ouverture doit survivre au changement de Mon.
	_inspecter(cas, "mine_atelier")
	var nouveau := p.ajouter_creature("bouloche", 1, 0, "capture")
	_actualiser(cas)
	_au_village(cas)
	_clic(cas, f._boutons[nouveau.uid])
	_ouvrir(cas)
	verifier_egal([f.uid, arbre.selection, arbre.boutons.production.rang, arbre.acheter.disabled],
		[nouveau.uid, "mine_atelier", 1, false], "rang et spécialité communs à toute l'équipe, nouvel arrivant compris")
	verifier_egal([p.ressources, modifications], [stock, 1], "aucune nouvelle dépense ni écriture")
	cas._demonter()

	var reprise := _village(chemin)
	verifier_egal(reprise.p.ressources, stock, "stock après rechargement")
	verifier_egal(reprise.p.revenus(), revenus, "production bonifiée conservée")
	verifier_egal(_maitrise(reprise), maitrise, "Maîtrise relue")
	verifier_egal(_competences(reprise.p), competences, "compétences relues")
	var relu := _ouvrir(reprise)
	_inspecter(reprise, "production")
	verifier_egal(relu._rang.text, Langues.texte("TALENT_RANG", [1, 3]), "rang relu à l'écran")
	verifier_egal(relu._valeur.text, "+2 %   →   +4 %", "bonus relu à l'écran")
	verifier_egal(reprise.p.ressources, stock, "pas de second débit à la réouverture")
	reprise._demonter()
	verifier_egal(DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin)), OK, "retrait du fichier isolé")


func _libelle(b: Button, contexte: String) -> void:
	var police := b.get_theme_font("font")
	var largeur := police.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var marges := b.get_theme_stylebox("disabled" if b.disabled else "normal").get_minimum_size().x
	verifier(not b.text.is_empty() and not b.text.contains("TALENT_") and largeur + marges <= b.size.x,
		"%s · %s requiert %d px dans %d" % [contexte, b.text, largeur + marges, b.size.x])


func _lisibilite(cas: Souris, code: String) -> void:
	var arbre := cas.panneau.talents
	var contexte := "%s %s %s" % [code, arbre.selection, arbre._rang.text]
	verifier_egal(cas.panneau.size, CADRE.size, contexte + " taille réelle")
	verifier(CADRE.encloses(arbre.get_global_rect()), "%s arbre entier %s" % [contexte, arbre.get_global_rect()])
	var zones: Array[Rect2] = []
	for b: Button in arbre.boutons.values() + [arbre.acheter]:
		var rect := b.get_global_rect()
		verifier(b.is_visible_in_tree() and CADRE.encloses(rect) and rect.has_area(), contexte + " " + b.name)
		for autre: Rect2 in zones:
			verifier(not autre.intersects(rect), contexte + " cibles distinctes " + b.name)
		zones.append(rect)
	var textes := arbre.find_children("*", "Label", true, false)
	textes.append_array([cas.panneau._titres[Panneau.Onglet.TALENTS], cas.panneau._portee_talents])
	for texte: Label in textes:
		if not texte.is_visible_in_tree():
			continue
		var cadre := (texte.get_parent() as Control).get_global_rect()
		var rect := texte.get_global_rect()
		var minimum := texte.get_combined_minimum_size()
		verifier(CADRE.encloses(rect) and cadre.encloses(rect) and not texte.clip_text
			and texte.size.x >= minimum.x and texte.size.y >= minimum.y
			and not texte.text.is_empty() and not texte.text.contains("TALENT_"), contexte + " texte entier " + texte.text)
	_libelle(arbre.acheter, contexte)


func test_tous_les_rangs_cliquables_et_lisibles_dans_les_trois_langues() -> void:
	var locale := TranslationServer.get_locale()
	var titres := {"fr": "Talents du village", "en": "Village talents", "zh_CN": "村庄天赋"}
	for code: String in titres:
		Langues.choisir(code)
		var cas := _village()
		var f := cas.panneau.fiche_mon
		verifier_egal(cas.panneau._boutons_onglets[Panneau.Onglet.TALENTS].nom, Langues.texte("ONGLET_TALENTS"), "nom de l'onglet " + code)
		var arbre := _ouvrir(cas)
		verifier_egal(cas.panneau._titres[Panneau.Onglet.TALENTS].text, titres[code], "langue du titre " + code)
		verifier_egal(cas.panneau._portee_talents.text, Langues.texte("TALENT_PORTEE"), "portée commune " + code)
		verifier_egal(arbre.boutons.size(), 10, "trois branches, six spécialités et Renfort " + code)
		var catalogue := cas.p.catalogue_talents_village()
		for id: String in catalogue:
			_inspecter(cas, id)
			_lisibilite(cas, code)
		# Parents avant spécialistes, indépendamment de l'ordre du catalogue.
		for base: bool in [true, false]:
			for id: String in catalogue:
				if catalogue[id].parent.is_empty() != base:
					continue
				_inspecter(cas, id)
				# Le décor possède déjà Renfort au maximum : seul son état final se lit ici.
				var offre := cas.p.consulter_talent_village(id)
				for rang: int in range(offre.rang, offre.maximum):
					_remplir(cas)
					verifier_egal(arbre._rang.text, Langues.texte("TALENT_RANG", [rang, offre.maximum]), code + " " + id)
					_lisibilite(cas, code)
					_acheter(cas)
				_lisibilite(cas, code)
				_refus(cas, Langues.texte("TALENT_PORTEE"))
		_au_village(cas)
		verifier(f.village.is_visible_in_tree() and f.competences.is_visible_in_tree(), "retour " + code)
		cas._demonter()
	TranslationServer.set_locale(locale)


## Vrai départ : un seul Mon. Renfort s'achète au clic dans l'arbre, et Mon équipe ouvre puis remplit la place.
func test_renfort_ouvre_une_place_de_mon_equipe_au_clic() -> void:
	var locale := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter(true)
	echecs.append_array(cas.echecs)
	var p := cas.p
	# De quoi remplir les trois places, captures du premier boss comprises.
	for espece: String in ["patatou", "bricolin"]:
		if p.creatures.size() < 3:
			p.ajouter_creature(espece, 1, 0, "capture")
	verifier_egal([p.places_equipe(), p.aventuriers.size()], [1, 1], "une seule place au départ")
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	var equipe := cas.panneau.mon_equipe
	verifier(equipe._textes.titre.text.begins_with("1/1"), "titre 1/1")
	for i: int in [1, 2]:
		verifier(equipe._boutons["place%d" % i].disabled, "place %d fermée" % (i + 1))
		verifier_egal(equipe._textes["nom%d" % i].text, "%s\n%s" % [Langues.texte("EQUIPE_PLACE_FERMEE"),
			Langues.texte("TALENT_TITRE")], "la place fermée dit où l'ouvrir")
	verifier_egal(equipe._textes.etat.text, Langues.texte("EQUIPE_ACTUELLE"), "aucun message rouge pour le Mon seul")
	_clic(cas, cas.panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	cas.panneau.fiche_mon.modification.connect(func() -> void: modifications += 1)
	var arbre := _ouvrir(cas)
	_inspecter(cas, "renfort")
	verifier_egal(arbre.boutons.renfort.etat.text, Langues.texte("TALENT_STOCK_BAS"), "stock trop bas au départ")
	verifier_egal(arbre._valeur.text, "1   →   2", "places annoncées")
	_refus(cas, Langues.texte("TALENT_REFUS"))
	_remplir(cas)
	_acheter(cas)
	verifier_egal(arbre._valeur.text, "2   →   3", "la 3e place vient ensuite")
	verifier_egal([p.places_equipe(), p.aventuriers.size()], [2, 2], "place ouverte et remplie sans autre clic")
	_remplir(cas)
	_acheter(cas)
	verifier_egal(arbre._totaux.text, Langues.texte("TALENT_PLACES_TOTAL", [3]), "équipe complète annoncée")
	_clic(cas, cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	verifier_egal(p.aventuriers.size(), 3, "troisième place remplie")
	verifier(equipe._textes.titre.text.begins_with("3/3"), "titre 3/3")
	verifier(not equipe._boutons.place2.disabled, "troisième place ouverte")
	cas._demonter()
	TranslationServer.set_locale(locale)
