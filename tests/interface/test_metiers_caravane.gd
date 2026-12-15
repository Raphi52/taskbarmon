## Les images sont aussi les commandes du jeu. On passe par la souris du panneau.
extends "res://tests/cas_de_test.gd"

const Panneau := preload("res://scripts/interface/panneau.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Onglet := Panneau.Onglet
const Langues := Panneau.Langues


func _init() -> void:
	Langues.charger_traductions()


func test_verger_et_illustrations_des_trois_pages() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var mon := vue.fiche_mon
	var attendu := {Onglet.VILLAGE: ["mine", "ferme", "atelier", "cuisine"],
		Onglet.ATELIER: ["brassard", "casque"], Onglet.NURSERIE: ["oeuf"]}
	for onglet: int in attendu:
		cas._cliquer(vue._boutons_onglets[onglet])
		verifier(not vue._feuille.visible, "verger dégagé " + str(onglet))
		if onglet == Onglet.ATELIER:
			for id: String in attendu[onglet]:
				cas._cliquer(mon.atelier.boutons[id])
				var apercu := mon.atelier._illustration
				verifier(apercu.is_visible_in_tree() and apercu.size.y >= 90 and
					apercu.texture.resource_path == "res://assets/caravane/%s.png" % id, "peinture de départ " + id)
			continue
		var images: Array[String] = []
		for enfant: Control in mon.find_children("*", "Control", true, false):
			if not enfant.is_visible_in_tree():
				continue
			var image: Texture2D
			if enfant is TextureRect:
				image = enfant.texture
			elif enfant is Button:
				image = enfant.icon
			if image != null and enfant.size.y >= 90:
				images.append(image.resource_path)
		for id: String in attendu[onglet]:
			verifier(images.has("res://assets/caravane/%s.png" % id), "illustration visible " + id)
	cas._cliquer(vue._boutons_onglets[Onglet.EXPEDITION])
	verifier(vue._feuille.visible and vue.expedition.visible, "la préparation garde son cadre")
	cas._demonter()


func test_ouvriers_casque_stock_et_deux_parents_reels() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	var vue := cas.panneau
	var f := vue.fiche_mon
	var v := f.village
	var a := f.atelier
	var n := f.nurserie
	var rare := p.ajouter_creature("tricopaga", p.reglages.niveaux.niveau_evolution, 2, "rare")
	verifier(p.choisir_aventuriers([3]), "parents libérés")
	for poste: Dictionary in p.postes():
		p.crediter(poste.ressource, 100)
	cas._cliquer(vue._boutons_onglets[Onglet.VILLAGE])
	verifier(f._glisser(Vector2.ZERO, p.prochain_uid) == null, "aucun glissement sans créature jouable")
	cas._cliquer(f._boutons[rare.uid])
	cas._cliquer(v.cibles.mine)
	verifier_egal(rare.poste, "mine", "affectation depuis le dessin")
	for poste: Dictionary in p.postes():
		var equipe: Node2D = v.lignes[poste.id].equipe
		var presents: Array[int] = []
		for dessin: Panneau.CreatureJeu in equipe.get_children():
			var c := p.trouver(dessin.uid)
			verifier_egal([dessin.stade, dessin.variante], [c.stade, c.variante], "portrait de l'ouvrier")
			presents.append(dessin.uid)
		for c: Dictionary in p.creatures:
			verifier_egal(presents.has(c.uid), c.poste == poste.id, "ouvrier au bon poste " + poste.id)
		verifier_egal(v.lignes[poste.id].taux.text, Langues.texte("VILLAGE_TAUX", ["%.2f" % p.revenus()[poste.id]]), "revenu réel")
	cas._cliquer(vue._boutons_onglets[Onglet.ATELIER])
	var minerai: float = p.ressources.minerai
	cas._cliquer(a.boutons.casque)
	verifier_egal(p.ressources.minerai, minerai, "consulter le casque sans le payer")
	cas._cliquer(a.fabriquer)
	verifier_egal([a.recette, p.atelier.file.size()], ["casque", 1], "achat du casque sélectionné")
	verifier_egal(p.ressources.minerai, minerai - p.atelier.recettes.casque.cout.minerai, "prix du casque")
	var duree: float = p.atelier.recettes.casque.secondes
	p.avancer(duree / 2, true)
	vue._process(1)
	verifier(is_equal_approx(a._avancement.value, 50.0), "demi-fabrication")
	p.avancer(duree / 2, true)
	vue._process(1)
	cas._disposer(vue)
	cas._cliquer(a.equiper)
	verifier_egal(p.atelier.pieces.get(rare.equipements.tete), "casque", "casque équipé sur le bon individu")
	cas._cliquer(a.retirer)
	cas._cliquer(a.boutons.panier)
	cas._cliquer(a.fabriquer)
	verifier(not p.atelier.file.is_empty() and p.atelier.file[0].recette == "panier", "panier commandé après le casque")
	cas._cliquer(vue._boutons_onglets[Onglet.NURSERIE])
	cas._cliquer(n.choix_a)
	cas._cliquer(f._boutons[2])
	cas._cliquer(n.choix_b)
	verifier_egal([n._premier.uid, n._premier.stade, n._premier.variante, n._second.uid],
		[rare.uid, rare.stade, rare.variante, 2], "parents choisis")
	cas._cliquer(n.lancer)
	cas._cliquer(f._boutons[3])
	p.avancer(p.reglages.nurserie.duree_secondes / 2.0, true)
	vue._process(1)
	verifier(n.progression.visible and is_equal_approx(n.progression.value, 50.0), "mi-incubation")
	verifier_egal([n._premier.uid, n._second.uid, n._premier.variante], [rare.uid, 2, 2], "parents conservés au changement de sélection")
	cas._demonter()


func test_equiper_trois_pieces_et_retirer_le_panier_par_la_souris() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	for nom: String in p.ressources:
		p.crediter(nom, 100.0)
	for nom: String in ["brassard", "casque", "panier", "gants"]:
		verifier(p.fabriquer(nom), "commande de " + nom)
	p.avancer(63, false)
	var f := cas.panneau.fiche_mon
	var a := f.atelier
	cas._cliquer(cas.panneau._boutons_onglets[Onglet.ATELIER])
	cas._cliquer(f._boutons[3])
	for nom: String in ["brassard", "casque", "panier"]:
		cas._cliquer(a.boutons[nom])
		verifier(not a.equiper.disabled, "place libre pour " + nom)
		cas._cliquer(a.equiper)
	verifier_egal(p.equipements(3), {"main": 3, "corps": 1, "tete": 2}, "trois pièces sur le Mon sélectionné")
	for id: int in [1, 2, 3]:
		verifier(f._detail.text.contains("#%d" % id), "pièce affichée dans la fiche")
	_dans_le_cadre(f, "tenue complète")
	cas._cliquer(a.retirer)
	verifier_egal(p.pieces_libres(), [3, 4], "le panier seul rejoint les gants")
	cas._cliquer(a.boutons.gants)
	cas._cliquer(a.equiper)
	verifier_egal(p.equipements(3), {"main": 4, "corps": 1, "tete": 2}, "brassard et casque intacts")
	cas._demonter()


func test_chaque_page_tient_sur_le_verger_dans_les_trois_langues() -> void:
	var locale := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var f := vue.fiche_mon
	var porteurs: Array[int] = []
	cas.p.prochain_uid = 1000
	for id: String in cas.p.especes:
		porteurs.append(cas.p.ajouter_creature(id, 12, 0, "capture").uid)
	for poste: Dictionary in cas.p.postes():
		cas.p.crediter(poste.ressource, cas.p.reglages.plafond_stock)
	for id: int in cas.p.atelier.capacite:
		verifier(cas.p.fabriquer("panier"), "préparer les paniers")
	cas.p.atelier.avancer(cas.p.atelier.capacite * cas.p.atelier.recettes.panier.secondes)
	for id: int in cas.p.atelier.pieces:
		verifier(cas.p.equiper(porteurs.pop_front(), id), "porter le panier")
	for id: String in ["brassard", "casque", "panier", "tablier", "gants"]:
		verifier(cas.p.fabriquer(id), "remplir la file")
	f.nurserie.a = 1
	f.nurserie.b = 2
	f.temoin = 3
	f.village.objectif = "mine"
	for langue: String in Langues.CODES:
		Langues.choisir(langue)
		for onglet: Panneau.Onglet in [Onglet.VILLAGE, Onglet.ATELIER, Onglet.NURSERIE]:
			vue.montrer_onglet(onglet)
			cas._disposer(vue)
			var contexte := langue + " " + f._page.text
			_dans_le_cadre(f, contexte)
			for i: int in 7:
				var ligne: Button = f._liste.get_child(i)
				verifier(f._defilement.get_global_rect().encloses(ligne.get_global_rect()), "ligne entière " + contexte)
				verifier(ligne.get_combined_minimum_size().x <= ligne.size.x and not ligne.clip_text, "nom entier " + contexte)
			if onglet == Onglet.VILLAGE:
				cas._bouger(f.village.cibles.mine.get_global_rect().get_center())
				cas._disposer(vue)
				_dans_le_cadre(f, contexte + " prévision")
				cas._bouger(Vector2.ZERO)
			elif onglet == Onglet.ATELIER:
				for id: String in cas.p.atelier.recettes:
					cas._cliquer(f.atelier.boutons[id])
					verifier_egal(f.atelier.recette, id, "sélection " + contexte)
					verifier(f.atelier.fabriquer.disabled, "file pleine " + contexte)
					if id == "panier":
						verifier(f.atelier.objets.text.contains("+1"), "quatre porteurs et le suivant " + contexte)
					_dans_le_cadre(f, contexte + " " + id)
	cas._demonter()
	TranslationServer.set_locale(locale)


func _dans_le_cadre(f: Panneau.FicheMon, contexte: String) -> void:
	var disponible := (f.get_parent() as Control).size
	var minimum := f.get_combined_minimum_size()
	verifier(minimum.x <= disponible.x and minimum.y <= disponible.y, "%s · %s requis pour %s" % [contexte, minimum, disponible])
