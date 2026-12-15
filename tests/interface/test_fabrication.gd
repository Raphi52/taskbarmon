extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := Panneau.Langues


func _init() -> void:
	Langues.charger_traductions()


func test_catalogue_illustre_sans_defilement() -> void:
	var cas := Souris.new()
	cas._monter()
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	var a := cas.panneau.fiche_mon.atelier
	var dessins := {}
	for id: String in cas.p.atelier.recettes:
		var b: Button = a.boutons[id]
		verifier(b.is_visible_in_tree() and a.get_global_rect().encloses(b.get_global_rect()), id + " visible")
		verifier(b.icon != null and not dessins.has(b.icon), id + " a sa propre illustration")
		dessins[b.icon] = true
	verifier(dessins.size() >= 12, "douze illustrations distinctes")
	cas._demonter()


func test_retrait_et_remplacement_verifient_la_piece_affichee() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	p.atelier.pieces = {1: "brassard", 2: "plastron", 3: "tablier"}
	verifier(p.equiper(1, 1), "brassard porté")
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	var a := cas.panneau.fiche_mon.atelier
	cas._cliquer(a.boutons.brassard)
	verifier(not a.retirer.disabled, "retrait proposé pour le brassard")
	verifier(p.equiper(1, 2, true), "le plastron a remplacé le brassard entre deux gestes")
	cas._cliquer(a.retirer)
	verifier_egal(p.equipements(1).corps, 2, "le retrait ne touche pas le plastron")
	verifier(a.retirer.disabled, "le bouton périmé est désactivé")
	verifier(cas.panneau.fiche_mon._detail.text.contains("#2"), "le résumé montre aussitôt le plastron")
	verifier(p.equiper(1, 1, true), "le brassard revient entre deux gestes")
	cas._cliquer(a.boutons.plastron)
	verifier(not a.equiper.disabled, "remplacement possible")
	verifier(p.equiper(1, 3, true), "le tablier remplace le brassard")
	cas._cliquer(a.equiper)
	verifier_egal(p.equipements(1).corps, 3, "le remplacement ne déloge pas le tablier")
	verifier(cas.panneau.fiche_mon._detail.text.contains("#3"), "le résumé montre aussitôt le tablier")
	cas._cliquer(a.equiper)
	verifier_egal(p.equipements(1).corps, 2, "le nouveau remplacement confirmé fonctionne")
	cas._demonter()


func test_chaque_achat_par_la_grille_dans_les_trois_langues() -> void:
	var locale := TranslationServer.get_locale()
	for langue: String in Langues.CODES:
		Langues.choisir(langue)
		var cas := Souris.new()
		cas._monter()
		var p := cas.p
		for r: String in p.ressources:
			p.ressources[r] = p.reglages.plafond_stock
		cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
		var a := cas.panneau.fiche_mon.atelier
		var place_action := a.fabriquer.get_global_rect()
		var cible: Rect2 = a.boutons.champignon.get_global_rect()
		var numero := 0
		for id: String in p.atelier.recettes:
			var fiche: Dictionary = p.atelier.recettes[id]
			var contexte := langue + " " + id
			var bouton: Button = a.boutons[id]
			cas._cliquer(bouton)
			verifier_egal(a.recette, id, "accessible à la souris " + contexte)
			verifier_egal(a._illustration.texture, bouton.icon, "agrandissement " + contexte)
			verifier_egal(a._nom.text, Langues.texte("OBJET_" + id.to_upper()), "nom " + contexte)
			verifier_egal(a._detail.text, Langues.texte("DETAIL_" + id.to_upper()), "description " + contexte)
			verifier(a.effet.text.contains(str(roundi(100 * fiche.bonus))) and
				a.effet.text.contains(str(int(fiche.secondes))), "effet et durée " + contexte)
			verifier_egal(a.boutons.champignon.get_global_rect(), cible, "grille stable " + contexte)
			verifier_egal(a.fabriquer.get_global_rect(), place_action, "action stable " + contexte)
			verifier(not a.fabriquer.disabled and a.equiper.disabled, "à fabriquer " + contexte)
			_dans_le_panneau(cas, contexte)
			cas._cliquer(a.fabriquer)
			numero += 1
			verifier_egal(p.atelier.file.size(), 1, contexte + " en attente")
			verifier(a.attente.text.contains(a._nom.text) and a.equiper.disabled, contexte + " commande visible")
			p.atelier.avancer(fiche.secondes)
			cas.panneau._process(1)
			cas._disposer(cas.panneau)
			verifier_egal(p.atelier.pieces.get(numero), id, "livraison " + contexte)
			verifier_egal(a.objets.text, Langues.texte("ATELIER_STOCK", [1, 0]), "libre " + contexte)
			var occupe: bool = p.equipements(a.uid)[fiche.emplacement] != 0
			var action := Langues.texte("ATELIER_REMPLACER" if occupe else "ATELIER_EQUIPER")
			verifier_egal(a.equiper.text, action, "remplacement annoncé " + contexte)
			cas._cliquer(a.equiper)
			verifier_egal(p.equipements(a.uid)[fiche.emplacement], numero, "porteur " + contexte)
			verifier(a.objets.text.begins_with(Langues.texte("ATELIER_STOCK", [0, 1])), "porté " + contexte)
			verifier_egal(a.fabriquer.get_global_rect(), place_action, "même cible après équipement " + contexte)
			_dans_le_panneau(cas, contexte + " porté")
		verifier_egal(p.pieces_libres().size(), numero - 3, "les remplacements rendent les autres pièces")
		cas._cliquer(a.retirer)
		verifier_egal(p.pieces_libres().size(), numero - 2, "retrait ciblé")
		cas._demonter()
	TranslationServer.set_locale(locale)


func test_manque_et_porteurs_avec_file_longue() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	for r: String in p.ressources:
		p.ressources[r] = 100.0
	verifier(p.fabriquer("panier"), "premier panier")
	p.atelier.avancer(15)
	verifier(p.equiper(2, 1), "panier déjà porté")
	for id: String in ["bourgeon", "cuirasse", "champignon", "plastron", "arrosoir"]:
		verifier(p.fabriquer(id), "commande de " + id)
	p.ressources.recolte = 5.75
	p.ressources.outils = 0.0
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	var a := cas.panneau.fiche_mon.atelier
	for langue: String in Langues.CODES:
		Langues.choisir(langue)
		cas.panneau.rafraichir()
		cas._disposer(cas.panneau)
		cas._cliquer(a.boutons.panier)
		verifier(a._manque.is_visible_in_tree() and a._manque.text.contains("0.25")
			and a._manque.text.contains(Langues.ressource("outils")), "manque exact " + langue)
		verifier_egal(a.fabriquer.text, Langues.texte("ATELIER_PLEIN"), "file pleine")
		var ordre: Array[String] = []
		for commande: Dictionary in p.atelier.file:
			ordre.append(Langues.texte("OBJET_" + commande.recette.to_upper()))
		verifier(a.attente.text.ends_with(" → ".join(ordre)), "ordre visible " + langue)
		_dans_le_panneau(cas, "manque, porteur et cinq commandes " + langue)
	p.atelier.avancer(19)
	cas.panneau._process(1)
	cas._disposer(cas.panneau)
	var avant := p.vers_dict()
	cas._cliquer(a.fabriquer)
	verifier(a.fabriquer.disabled, "reste bloqué par le prix après libération d'une place")
	verifier_egal(p.vers_dict(), avant, "aucun achat partiel")
	cas._demonter()
	TranslationServer.set_locale(locale)


func _dans_le_panneau(cas: Souris, contexte: String) -> void:
	var a := cas.panneau.fiche_mon.atelier
	var cadre := Rect2(Vector2.ZERO, Panneau.TAILLE)
	var minimum := cas.panneau.get_combined_minimum_size()
	verifier(minimum.x <= cadre.size.x and minimum.y <= cadre.size.y, "%s requis pour %s" % [minimum, contexte])
	var fiche := cas.panneau.fiche_mon
	var taille := fiche.get_combined_minimum_size()
	var place: Vector2 = fiche.get_parent().size
	verifier(taille.x <= place.x and taille.y <= place.y, "%s requis pour %s dans %s" % [taille, contexte, place])
	for c: Control in [a, a._illustration, a._nom, a.effet, a._detail, a.cout, a._manque,
			a.objets, a.fabriquer, a.equiper, a.retirer, a.attente]:
		if c.is_visible_in_tree():
			verifier(cadre.encloses(c.get_global_rect()), str(c.name) + " dans le panneau " + contexte)
			verifier(c.get_combined_minimum_size().x <= c.size.x, str(c.name) + " lisible " + contexte)


func test_tenue_complete_et_comparaison_sur_une_partie_avancee() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	p.atelier.depuis_dict({"prochain_id": 1000})
	for r: String in p.ressources:
		p.ressources[r] = 100.0
	for id: String in ["arrosoir", "plastron", "bourgeon"]:
		verifier(p.fabriquer(id), "modèle long " + id)
	p.atelier.avancer(60)
	for piece: int in p.pieces_libres():
		verifier(p.equiper(1, piece), "pièce " + str(piece))
	p.ressources.minerai = 0.0
	p.ressources.recolte = 0.0
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	var f := cas.panneau.fiche_mon
	f.choisir(1)
	f.temoin = 2
	cas._cliquer(f.atelier.boutons.arrosoir)
	for langue: String in Langues.CODES:
		Langues.choisir(langue)
		cas.panneau.rafraichir()
		cas._disposer(cas.panneau)
		_dans_le_panneau(cas, "comparaison " + langue)
		for id: int in p.atelier.pieces:
			verifier(f._detail.text.contains("#%d" % id), "identifiant visible " + langue)
	cas._demonter()
	TranslationServer.set_locale(locale)


func test_tenue_complete_et_comparaison_au_niveau_maximum() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	p.prochain_uid = 10000
	p.demonstration = true
	p.atelier.pieces = {10000: "arrosoir", 10001: "plastron", 10002: "bourgeon"}
	var f := cas.panneau.fiche_mon
	f.temoin = 1
	for espece: String in p.especes:
		var mon := p.ajouter_creature(espece, 30, 2, "boss")
		for cle: String in mon.potentiel:
			mon.potentiel[cle] = 100
		for piece: int in p.pieces_libres():
			verifier(p.equiper(mon.uid, piece), "pièce " + str(piece))
		cas.panneau.ouvrir_fiche(mon.uid, Panneau.Onglet.ATELIER)
		for langue: String in Langues.CODES:
			var contexte := langue + " " + espece
			Langues.choisir(langue)
			cas._disposer(cas.panneau)
			_dans_le_panneau(cas, "tenue au niveau 30 " + contexte)
			var largeur := f._defilement.size.x
			if f._defilement.get_v_scroll_bar().visible:
				largeur -= f._defilement.get_v_scroll_bar().get_combined_minimum_size().x
			verifier(f._liste.get_combined_minimum_size().x <= largeur, "numéro entier " + contexte)
			var duree := Langues.texte("FICHE_PARCOURS", [f.village.temps(p.duree_parcours())])
			verifier((f._titre.text + f._detail.text).contains(duree), "temps de parcours conservé " + contexte)
			for id: int in p.atelier.pieces:
				verifier(f._detail.text.contains("#%d" % id), "pièce visible " + contexte)
			for score: Label in f._stats.values():
				verifier(Rect2(Vector2.ZERO, Panneau.TAILLE).encloses(score.get_global_rect()), "valeur et écart " + contexte)
		for place: String in p.equipements(mon.uid):
			p.retirer(mon.uid, place)
	cas._demonter()
	TranslationServer.set_locale(locale)
