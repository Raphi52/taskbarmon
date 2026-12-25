## Les images sont aussi les commandes du jeu. On passe par la souris du panneau.
extends "res://tests/cas_de_test.gd"

const Panneau := preload("res://scripts/interface/panneau.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Onglet := Panneau.Onglet
const Langues := Panneau.Langues


func _init() -> void:
	Langues.charger_traductions()


func test_verger_et_illustrations_des_pages_metier() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var attendu := {Onglet.VILLAGE: ["mine", "ferme", "atelier", "cuisine"], Onglet.COLLECTION: ["oeuf"]}
	cas._cliquer(vue._boutons_onglets[Onglet.ATELIER])
	for id: String in ["brassard", "casque"]:
		cas._cliquer(vue.atelier.boutons[id])
		var apercu := vue.atelier.illustration
		verifier(apercu.is_visible_in_tree() and apercu.size.y >= 90 and
			apercu.texture.resource_path == "res://assets/caravane/%s.png" % id, "peinture de départ " + id)
	for onglet: int in attendu:
		cas._cliquer(vue._boutons_onglets[onglet])
		if onglet == Onglet.COLLECTION:
			cas._cliquer(vue._vues_collection[Panneau.Vue.NURSERIE])
		verifier(not vue._feuille.visible, "verger dégagé " + str(onglet))
		var images: Array[String] = []
		for enfant: Control in vue._pages[onglet].find_children("*", "Control", true, false):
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
	verifier(not vue._feuille.visible and vue.expedition.is_visible_in_tree(), "la préparation occupe le panneau entier")
	cas._demonter()


func test_ouvriers_casque_stock_et_deux_parents_reels() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	var vue := cas.panneau
	var f := vue.fiche_mon
	var v := f.village
	var a := vue.atelier
	var sac := vue.inventaire
	var n := vue.nurserie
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
		verifier_egal(v.lignes[poste.id].taux.text, Langues.texte("VILLAGE_TAUX", [Langues.taux(p.revenus()[poste.id])]), "revenu réel")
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
	verifier(is_equal_approx(a.commandes[0].jauge.value, 50.0), "demi-fabrication")
	p.avancer(duree / 2, true)
	vue._process(1)
	cas._disposer(vue)
	cas._cliquer(a.dernieres[0])
	cas._cliquer(sac.mons[rare.uid])
	cas._cliquer(sac.equiper)
	verifier_egal(p.atelier.pieces.get(rare.equipements.tete), "casque", "casque équipé sur le bon individu")
	cas._cliquer(sac.equiper)
	cas._cliquer(vue._boutons_onglets[Onglet.ATELIER])
	cas._cliquer(a.boutons.panier)
	cas._cliquer(a.fabriquer)
	verifier(not p.atelier.file.is_empty() and p.atelier.file[0].recette == "panier", "panier commandé après le casque")
	cas._cliquer(vue._boutons_onglets[Onglet.COLLECTION])
	cas._cliquer(vue._vues_collection[Panneau.Vue.NURSERIE])
	for nom: String in ["tricopaga", str(rare.uid)]:
		cas._cliquer(vue._grille.get_node("Carte_" + nom))
		cas._disposer(vue)
	cas._cliquer(vue._retour_collection)
	cas._disposer(vue)
	cas._cliquer(vue._grille.get_node("Carte_" + str(p.trouver(2).espece)))
	var parents := n._portraits
	verifier_egal([parents[0].uid, parents[0].stade, parents[0].variante, parents[1].uid],
		[rare.uid, rare.stade, rare.variante, 2], "parents choisis")
	cas._cliquer(n.lancer)
	cas._cliquer(vue._grille.get_node("Carte_" + str(p.trouver(3).espece)))
	p.avancer(p.reglages.nurserie.duree_secondes / 2.0, true)
	vue._process(1)
	verifier(n.progression.visible and is_equal_approx(n.progression.value, 50.0), "mi-incubation")
	verifier_egal([parents[0].uid, parents[1].uid, parents[0].variante], [rare.uid, 2, 2], "parents conservés après un autre clic")
	cas._demonter()


func test_le_village_tient_sur_le_verger_dans_les_trois_langues() -> void:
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
	for id: int in 5:
		cas.p.atelier._livrer(id + 1, "panier", 0)
		verifier(cas.p.equiper(porteurs.pop_front(), id + 1), "porter le panier")
	f.temoin = 3
	f.village.objectif = "mine"
	for langue: String in Langues.CODES:
		Langues.choisir(langue)
		vue.montrer_onglet(Onglet.VILLAGE)
		cas._disposer(vue)
		_dans_le_cadre(f, langue)
		for i: int in 7:
			var ligne: Button = f._liste.get_child(i)
			verifier(f._defilement.get_global_rect().encloses(ligne.get_global_rect()), "ligne entière " + langue)
			verifier(ligne.get_combined_minimum_size().x <= ligne.size.x and not ligne.clip_text, "nom entier " + langue)
		cas._bouger(f.village.cibles.mine.get_global_rect().get_center())
		cas._disposer(vue)
		_dans_le_cadre(f, langue + " prévision")
		cas._bouger(Vector2.ZERO)
	cas._demonter()
	TranslationServer.set_locale(locale)


func _dans_le_cadre(f: Panneau.FicheMon, contexte: String) -> void:
	var disponible := (f.get_parent() as Control).size
	var minimum := f.get_combined_minimum_size()
	verifier(minimum.x <= disponible.x and minimum.y <= disponible.y, "%s · %s requis pour %s" % [contexte, minimum, disponible])
