## Le direct se lit dans la partie du joueur dès le premier clic sur la patte.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Souris := preload("res://tests/interface/test_village.gd")


func _init() -> void:
	Panneau.Langues.charger_traductions()


func test_ouverture_sur_le_verger() -> void:
	var p := Panneau.Partie.new()
	DepartTrio.nouvelle(p)
	var c := Panneau.Collection.new()
	c.suivre(p)
	var panneau := Panneau.new()
	panneau.preparer(p, c, Panneau.Reglages.new(), null)
	(Engine.get_main_loop() as SceneTree).root.add_child(panneau)
	var direct := panneau.find_child("Aventure", true, false) as Control
	verifier(direct != null and direct.is_visible_in_tree(), "la patte montre le combat en cours")
	verifier(not panneau.expedition.is_visible_in_tree(), "préparation accessible à part")
	panneau.free()


func test_credit_fractionnaire_et_stock_plein() -> void:
	var langue := TranslationServer.get_locale()
	Panneau.Langues.choisir("fr")
	var p := Panneau.Partie.new()
	DepartTrio.nouvelle(p)
	var v := Panneau.Aventure.new(p)
	p.ressources.minerai = p.reglages.plafond_stock - 1.25
	p.avancer(12.0, true)
	v.actualiser(true)
	verifier_egal(p.aventure.dernier_gain.credite, 0.25, "stock presque plein")
	verifier_egal(v.gain, "+%s Minerai · %s" % [Panneau.Langues.nombre(0.25), Panneau.Langues.texte("AVENTURE_XP",
		[p.aventure.dernier_gain.xp])], "quantité réellement créditée")
	verifier(p.aventure.rejouer(1), "autre passage")
	p.avancer(12.0, true)
	v.actualiser(true)
	verifier_egal(v.gain, "Minerai · Stock plein · " + Panneau.Langues.texte("AVENTURE_XP", [p.aventure.dernier_gain.xp]),
		"aucun faux gain de stock")
	v.free()
	TranslationServer.set_locale(langue)


func test_capture_et_quantites_en_anglais() -> void:
	var langue := TranslationServer.get_locale()
	Panneau.Langues.choisir("en")
	var p := Panneau.Partie.new()
	p.hasard.seed = 35
	DepartTrio.nouvelle(p)
	var v := Panneau.Aventure.new(p)
	v.actualiser(true)
	verifier_egal(v.titre, "Enemy · Pandarine", "première cible")
	verifier_egal(v._nom_equipe, "Team 3/3", "effectif et non avancement de la carte")
	# Secondes jouées une à une jusqu'aux événements réels, sans lire de prévision ni de texte.
	var a := p.aventure
	var secondes := _jusqu_a(p, v, "boss")
	verifier(secondes > 0 and secondes < 60, "première capture avant une minute, %d s" % secondes)
	verifier_egal([a.dernier_gain.espece, a.dernier_gain.capture], ["tricopaga", true], "capture jouée")
	verifier_egal(v.titre, "Caught Knitpaca!", "capture du premier boss à la seconde de la prise")
	_jusqu_a(p, v, "ennemi")
	verifier_egal(v.gain, "Got +1 Tool · +0.2 XP", "gain des deux coups du combat suivant la capture")
	var unites := {"atelier": ["Tool", "Tools"], "cuisine": ["Dish", "Dishes"],
		"ferme": ["Crop", "Crops"], "mine": ["Ore", "Ore"]}
	for poste: String in unites:
		var id := p.ressource_du_poste(poste)
		for q: float in [1.0, 0.25, 2.0]:
			var recu := {"poste": poste, "credite": q, "xp": 3, "defaite": false}
			var attendu := "Got +%s %s" % [str(q).trim_suffix(".0"), unites[poste][0 if q == 1 else 1]]
			verifier_egal(v._butin(recu), attendu + " · +3 XP", "Aventure " + id)
			verifier_egal(Panneau.Langues.recu(id, recu), attendu, "bande et Expédition " + id)
	v.free()
	TranslationServer.set_locale(langue)


## Avance seconde par seconde jusqu'au prochain événement du type demandé. Le texte
## affiché juste avant l'événement doit rester celui de l'ancien état.
func _jusqu_a(p: Panneau.Partie, v: Panneau.Aventure, type: String) -> int:
	var a := p.aventure
	var secondes := 0
	while secondes < 600:
		var id: int = a.dernier_gain.get("id_rencontre", 0)
		var titre := v.titre
		var gain := v.gain
		p.avancer(1.0, true)
		secondes += 1
		v.actualiser(true)
		if id != a.dernier_gain.get("id_rencontre", 0) and a.dernier_gain.get("type") == type:
			verifier(titre != v.titre or gain != v.gain, "l'affichage change à l'événement %s" % type)
			return secondes
	verifier(false, "aucun événement %s en 600 s" % type)
	return secondes


func test_nom_du_parent_evolue_et_espece_du_bebe() -> void:
	var langue := TranslationServer.get_locale()
	Panneau.Langues.choisir("en")
	var cas := Souris.new()
	cas._monter()
	var parent := cas.p.ajouter_creature("tricopaga", cas.p.reglages.niveaux.niveau_evolution, 0, "oeuf")
	var nurserie := cas.panneau.nurserie
	cas.panneau.montrer_collection(Panneau.Vue.NURSERIE)
	nurserie.basculer(parent.uid)
	verifier(nurserie.places[0].tooltip_text.contains("Llamacrame"), "le nom du parent correspond à son stade")
	verifier(nurserie.regle.text.contains("Knitpaca"), "le bébé garde le nom du premier stade")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_vue_en_direct_sans_rejouer_la_partie() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	var a := p.aventure
	var vue := cas.panneau
	var direct := vue.aventure
	cas._cliquer(vue._direct)
	verifier(direct.is_visible_in_tree() and vue._direct.button_pressed, "l'onglet Aventure répond")
	verifier_egal(direct.get_global_rect(), Rect2(Vector2.ZERO, Panneau.TAILLE), "le paysage couvre le panneau")
	verifier_egal(vue.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "filtre des textures du panneau")
	verifier(direct.partie == p and vue.expedition.partie == p, "même partie dans les deux vues")
	var avant := p.vers_dict()
	for i: int in 60:
		direct._process(0.1)
	verifier_egal(p.vers_dict(), avant, "l'animation ne distribue rien et n'avance pas l'horloge")
	verifier_egal(direct.degats, 0, "pas de coup au retour du menu")
	for groupe: Array in [[1], [1, 3], [3, 2, 1]]:
		verifier(p.choisir_aventuriers(groupe), "changer les places en jeu")
		direct._process(0.1)
		for i: int in direct.equipe.size():
			verifier_egal(direct.equipe[i].visible, i < groupe.size(), "effectif affiché")
			if i < groupe.size():
				verifier_egal(direct.equipe[i].uid, groupe[i], "ordre des vrais équipiers")
				verifier(direct.equipe[i].scale.x > 0, "partenaires tournés vers la droite")
	verifier(direct.adversaire.scale.x < 0, "adversaire retourné")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier(vue.expedition.is_visible_in_tree() and not direct.visible, "préparation distincte")
	cas._cliquer(vue.expedition._boutons.place1)
	cas._cliquer(vue.expedition._boutons.modifier)
	cas._cliquer(vue.mon_equipe._boutons.candidat0)
	cas._cliquer(vue.mon_equipe._boutons.composer)
	var projet := vue.expedition.equipe.duplicate()
	verifier(projet != p.aventuriers, "échange en attente")
	cas._cliquer(vue._direct)
	verifier_egal(direct.equipe[1].uid, p.aventuriers[1], "aucune projection dans le combat")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier_egal(vue.expedition.equipe, projet, "échange toujours en attente")
	cas._cliquer(vue.expedition._boutons.modifier)
	cas._cliquer(vue.mon_equipe._boutons.appliquer)
	cas._cliquer(vue._direct)
	verifier_egal(direct.equipe[1].uid, projet[1], "échange validé dans le verger")
	p.aventuriers.clear()
	direct._process(0.1)
	verifier(not direct.adversaire.visible and not direct.gisement.visible, "pas de combat sans équipe")
	verifier_egal(direct.titre, Panneau.Langues.texte("AVENTURE_VIDE"), "indication pour former l'équipe")
	verifier_egal(direct.niveau, a.niveau, "repère conservé")
	cas._demonter()


func test_coups_reels_gisement_capture_et_revers() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	var a := p.aventure
	var v := cas.panneau.aventure
	var langue := TranslationServer.get_locale()
	Panneau.Langues.choisir("fr")
	a.depuis_dict({"niveau_debloque": 6, "niveau": 6, "etape": 3, "id_rencontre": 100})
	var trio: Array[int] = []
	for id: String in ["patatou", "tricopaga", "ornisoc"]:
		trio.append(p.ajouter_creature(id, 5, 0, "capture").uid)
	verifier(p.choisir_aventuriers(trio), "trio du verger")
	cas._cliquer(cas.panneau._direct)
	verifier(v.gisement.visible and not v.adversaire.visible and v.gisement.texture == load(
		"res://assets/caravane/%s.png" % a.cible.poste), "bon poste")
	verifier_egal(v.gain, Panneau.Langues.texte("AVENTURE_SANS_GAIN"), "première étape sans butin")
	var x := v.equipe.map(func(m: Node2D) -> float: return m.position.x)
	p.avancer(a.secondes_par_coup - 0.05, true)
	v._process(0.1)
	for i: int in v.equipe.size():
		if v.equipe[i].uid == v.combat.suite[0].porteur:
			verifier(v.equipe[i].position.x > x[i] + 20, "charge avant le coup")
		else:
			verifier(absf(v.equipe[i].position.x - x[i]) < 1, "les autres attendent leur tour")
	verifier_egal(v.degats, 0, "aucun chiffre avant le coup")
	var tous := {}
	for i: int in 120:
		var restant := a.restant
		var id := a.id_rencontre
		p.avancer(1, true)
		v._process(0.1)
		var cible: Dictionary = a.dernier_gain if a.id_rencontre != id else {}
		var inflige := restant - int(cible.get("restant", a.restant))
		verifier_egal(v.degats, inflige, "seule la différence de résistance compte, coup final compris")
		if inflige > 0:
			tous[id] = true
		if a.repos > 0:
			break
		verifier_egal([v.niveau, v.etape, v.vie, v.restant, v.total], [a.niveau, a.etape, a.vie, a.restant, a.cible.total], "deux jauges et niveau")
		if a.etape == 4:
			verifier_egal(v.titre, "Boss · Pandarine", "boss du niveau 6")
			verifier_egal(v.gain, "+%d Récolte · %s" % [a.dernier_gain.credite, Panneau.Langues.texte("AVENTURE_XP",
				[a.dernier_gain.xp])], "crédit du gisement et XP")
		v._process(v.Combat.DUREE_CHIFFRE + 0.01)
		verifier_egal(v.degats, 0, "éclat éteint entre deux coups")
	verifier(tous.size() == 2 and a.repos > 0 and a.dernier_gain.get("capture", false), "capture après le filon et le boss")
	verifier_egal(v.titre, "Pandarine capturé !", "capture pendant le repos")
	verifier_egal([v.vie, v.restant], [a.dernier_gain.vie, 0], "bilan du combat terminé")
	p.avancer(a.repos, true)
	v._process(1)
	verifier_egal(v.niveau, a.niveau, "départ sur la carte suivante sans nouveau clic")
	verifier_egal(v.gain, "+%d Récolte · %s" % [a.dernier_gain.credite, Panneau.Langues.texte("AVENTURE_XP",
		[a.dernier_gain.xp])], "reçu du boss conservé")
	verifier(p.choisir_aventuriers([1]), "équipe seule")
	a.depuis_dict({"niveau": 10, "niveau_debloque": 10, "etape": 4, "id_rencontre": 200})
	v._process(1)
	for i: int in 100:
		p.avancer(1, true)
		v._process(1)
		if a.repos > 0:
			break
	verifier(a.repos > 0 and a.dernier_gain.get("defaite", false), "revers réel")
	verifier_egal([v.vie, v.restant, v.total], [0, a.dernier_gain.restant, int(a.niveaux[9].pv)], "vie épuisée et reliquat du boss")
	verifier_egal(v.titre, "Repli · Niv. %d" % a.niveau, "repli")
	verifier(not v.gain.contains("+"), "aucun crédit de défaite")
	cas._demonter()
	TranslationServer.set_locale(langue)


func _verifier_stats_collection(cas: Souris, c: Dictionary) -> void:
	var vue := cas.panneau
	cas._disposer(vue)
	var stats := vue.find_child("StatsCollection", true, false) as Control
	verifier(stats != null and stats.is_visible_in_tree(), "statistiques visibles sous le portrait #%d" % c.uid)
	if stats == null:
		return
	var zone := stats.get_global_rect()
	verifier(zone.position.y >= vue._variantes.get_global_rect().end.y and zone.end.y <= vue._ouvrir.get_global_rect().position.y
		and (vue._portrait.get_parent() as Control).get_global_rect().encloses(vue._ouvrir.get_global_rect()),
		"les statistiques tiennent entre les détails du portrait et l'accès à la fiche")
	var valeurs := cas.p.stats(c)
	for cle: String in Panneau.Partie.Caracteristiques.APTITUDES:
		var nom := stats.get_node_or_null("Nom_" + cle) as Label
		var valeur := stats.get_node_or_null(cle) as Label
		verifier(nom != null and valeur != null, "nom et valeur de " + cle)
		if nom != null and valeur != null:
			verifier_egal(nom.text, Panneau.FicheMon.Village.nom(cle), "aptitude traduite")
			verifier_egal(valeur.text, Panneau.Langues.nombre(valeurs[cle], 1), "%s du Mon #%d" % [cle, c.uid])
			verifier(nom.is_visible_in_tree() and valeur.is_visible_in_tree()
				and zone.encloses(nom.get_global_rect()) and zone.encloses(valeur.get_global_rect())
				and nom.get_global_rect().end.x <= valeur.get_global_rect().position.x
				and nom.get_minimum_size().x <= nom.size.x and valeur.get_minimum_size().x <= valeur.size.x, cle + " lisible : %s puis %s dans %s, il faut %s et %s" % [nom.get_global_rect(),
					valeur.get_global_rect(), zone, nom.get_minimum_size().x, valeur.get_minimum_size().x])


func test_collection_stats_en_vitrine_puis_espece_sans_exemplaire() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var mon := cas.p.ajouter_creature("tricopaga", 2, 1, "rare")
	cas._disposer(vue)
	var carte := vue._grille.get_node("Carte_tricopaga") as Control
	cas._bouger(carte.get_global_rect().get_center())
	_verifier_stats_collection(cas, mon)
	cas.p.gagner_xp(mon, cas.p.xp_pour_niveau(mon.niveau))
	_verifier_stats_collection(cas, mon)
	var stats := vue.find_child("StatsCollection", true, false) as Control
	if stats != null:
		cas._cliquer(stats)
		verifier(vue.fiche_mon.is_visible_in_tree() and vue.fiche_mon.uid == mon.uid, "les stats ouvrent la bonne fiche")
		cas._cliquer(vue._boutons_onglets[Panneau.Onglet.COLLECTION])
	cas._bouger(vue._grille.get_node("Carte_ornisoc").get_global_rect().get_center())
	verifier_egal(vue._active.uid, 0, "espèce sans exemplaire")
	verifier(stats != null and not stats.is_visible_in_tree(), "aucun chiffre hérité du Mon précédent")
	cas._demonter()


## Raphaël, 2026-12-16 : cliquer un Mon de la collection montre ses stats, sans partir au village.
func test_collection_clic_montre_les_stats_et_garde_le_choix() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var mon := cas.p.ajouter_creature("ratelou", 4, 0, "capture")
	cas._disposer(vue)
	cas._cliquer(vue._grille.get_node("Carte_ratelou"))
	verifier_egal(vue.onglet, Panneau.Onglet.COLLECTION, "le clic reste dans la collection")
	_verifier_stats_collection(cas, mon)
	verifier(vue._niveau_fiche.text == Panneau.Langues.texte("FICHE_NIVEAU", [mon.niveau]), "niveau du Mon choisi")
	cas.p.gagner_xp(mon, cas.p.xp_pour_niveau(mon.niveau))
	verifier(vue._niveau_fiche.text == Panneau.Langues.texte("FICHE_NIVEAU", [5]), "niveau gagné sous les yeux du joueur")
	var voisine := vue._grille.get_node("Carte_bouloche") as Control
	cas._bouger(voisine.get_global_rect().get_center())
	verifier_egal(vue._active.fiche.id, "bouloche", "le survol montre un autre Mon")
	# Le chemin vers la fiche traverse d'autres cartes. Le Mon choisi doit revenir.
	cas._bouger(vue._portrait.get_global_rect().get_center())
	_verifier_stats_collection(cas, mon)
	cas._cliquer(vue._ouvrir)
	verifier(vue.fiche_mon.is_visible_in_tree() and vue.fiche_mon.uid == mon.uid, "la fiche du Mon choisi")
	cas._demonter()


func test_collection_ouvrir_une_pile_choisir_un_mon_et_revenir() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var p := cas.p
	var premier: int = p.aventure.boss_vaincus.tricopaga
	var rare := p.ajouter_creature("tricopaga", p.reglages.niveaux.niveau_evolution, 2, "rare")
	# Un doublon ordinaire ne crée ni étoile ni nouvelle découverte.
	var autre := p.ajouter_creature("tricopaga", 3, 0, "capture")
	cas._disposer(vue)
	var pile := vue._grille.get_node("Carte_tricopaga") as Control
	var compteur := pile.find_child("Quantite", true, false) as Label
	verifier(compteur != null and compteur.text == "×3", "le compteur suit aussi une deuxième commune")
	cas._cliquer(pile)
	verifier_egal(vue.onglet, Panneau.Onglet.COLLECTION, "le clic sur la pile reste dans la collection")
	verifier_egal(vue._grille.get_child_count(), 3, "la pile remplace toute la grille")
	if vue._grille.get_child_count() == 3:
		for uid: int in [premier, rare.uid, autre.uid]:
			var carte := vue._grille.get_node("Carte_%d" % uid) as Control
			cas._bouger(carte.get_global_rect().get_center())
			var mon := vue._portrait._creature
			var c := p.fiche(uid)
			verifier_egal([mon.espece_id, mon.uid, mon.stade, mon.variante],
				["tricopaga", uid, c.stade, c.variante], "chaque portrait correspond à son exemplaire")
			_verifier_stats_collection(cas, c)
		# La progression d'un autre Mon de la pile ne doit pas remplacer les stats du portrait.
		p.gagner_xp(rare, p.xp_pour_niveau(rare.niveau))
		_verifier_stats_collection(cas, autre)
		p.gagner_xp(autre, p.xp_pour_niveau(autre.niveau))
		verifier_egal(vue._niveau_fiche.text, Panneau.Langues.texte("FICHE_NIVEAU", [4]), "niveau actualisé dans la pile")
		_verifier_stats_collection(cas, autre)
		cas._cliquer(vue._grille.get_node("Carte_%d" % autre.uid))
		verifier_egal([vue.onglet, vue._pile], [Panneau.Onglet.COLLECTION, "tricopaga"], "choisir un Mon garde la pile ouverte")
		_verifier_stats_collection(cas, autre)
		cas._cliquer(vue._ouvrir)
		verifier(vue.fiche_mon.visible and vue.fiche_mon.uid == autre.uid, "la fiche du doublon choisi")
		cas._cliquer(vue._boutons_onglets[Panneau.Onglet.COLLECTION])
		var suivant := p.ajouter_creature("tricopaga", 2, 0, "capture")
		p.ajouter_creature("bouloche", 1, 0, "capture")
		cas._disposer(vue)
		verifier(vue._grille.get_child_count() == 4 and vue._grille.has_node("Carte_%d" % suivant.uid),
			"la pile reste ouverte et ne reçoit que la bonne espèce")
		var retour := vue.find_child("ToutesEspeces", true, false) as Button
		verifier(retour != null and retour.is_visible_in_tree(), "retour accessible dans la pile")
		if retour != null:
			cas._cliquer(retour)
			verifier(not retour.visible, "retour masqué dans la vitrine")
			verifier_egal(vue._grille.get_child_count(), p.especes.size(), "toutes les espèces sont revenues")
			for id: String in p.especes:
				verifier(vue._grille.has_node("Carte_" + id), "carte retrouvée " + id)
	cas._demonter()


func test_les_quatre_series_defilent_jusqua_la_derniere_fiche() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var cadre := vue._grille.get_parent() as ScrollContainer
	var dernier := cas.p.ajouter_creature("moussel", 10, 0, "capture")
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		vue.rafraichir()
		cadre.get_combined_minimum_size()
		cas._disposer(vue)
		var barre := cadre.get_v_scroll_bar()
		verifier(barre.visible, "défilement " + code)
		for carte: Control in vue._grille.get_children():
			cadre.ensure_control_visible(carte)
			cas._disposer(vue)
			verifier(cadre.get_global_rect().encloses(carte.get_global_rect()), code + " " + carte.name)
		var fin := vue._grille.get_child(-1) as Control
		verifier_egal(fin.name, &"Carte_moussel", "dernière carte " + code)
		cas._bouger(fin.get_global_rect().get_center())
		verifier_egal(vue._portrait._creature.uid, dernier.uid, "dernier portrait " + code)
		cas._cliquer(vue._portrait)
		verifier(vue.fiche_mon.visible and vue.fiche_mon.uid == dernier.uid, "dernière fiche " + code)
		cas._cliquer(vue._boutons_onglets[Panneau.Onglet.COLLECTION])
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_collection_grande_pile_defilable_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var dernier: Dictionary
	for i: int in 12:
		dernier = cas.p.ajouter_creature("tricopaga", 12, 1, "rare")
	cas._disposer(vue)
	cas._cliquer(vue._grille.get_node("Carte_tricopaga"))
	var defilement := vue._grille.get_parent() as ScrollContainer
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		vue.rafraichir()
		# Le banc synchrone doit mesurer le nouveau contenu avant de ranger la grille,
		# y compris si la langue initiale est déjà celle du test.
		defilement.get_combined_minimum_size()
		cas._disposer(vue)
		var barre := defilement.get_v_scroll_bar()
		# La barre est positionnée au dessin. Sa largeur est connue dès le rangement des cartes.
		verifier(barre.visible and barre.size.x > 0, "barre visible " + code)
		verifier_egal(vue._grille.size.x + barre.size.x, defilement.size.x, "largeur réservée au défilement " + code)
		verifier_egal(vue._retour_collection.text, Panneau.Langues.texte("COLLECTION_RETOUR"), "retour traduit " + code)
		defilement.scroll_vertical = int(barre.max_value)
		cas._disposer(vue)
		var fin := vue._grille.get_child(-1) as Control
		verifier(defilement.get_global_rect().encloses(fin.get_global_rect()), "dernier Mon visible " + code)
		cas._bouger(fin.get_global_rect().get_center())
		verifier_egal(vue._portrait._creature.uid, dernier.uid, "dernier exemplaire accessible " + code)
		_verifier_stats_collection(cas, dernier)
	cas._cliquer(vue._retour_collection)
	verifier_egal(defilement.scroll_vertical, 0, "la vitrine revient en haut")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_collection_et_commandes_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var p := cas.p
	var rare := p.ajouter_creature("tricopaga", p.reglages.niveaux.niveau_evolution, 2, "rare")
	cas._disposer(vue)
	var carte := vue._grille.get_node("Carte_tricopaga") as Control
	cas._bouger(carte.get_global_rect().get_center())
	verifier_egal(vue._selection, "tricopaga", "survol agrandi")
	var mon := vue._portrait._creature
	verifier_egal([mon.uid, mon.stade, mon.variante], [rare.uid, rare.stade, rare.variante], "exemplaire sélectionné en grand")
	verifier_egal(vue._grille.columns, 4, "quatre colonnes")
	var cadre := vue._grille.get_parent() as ScrollContainer
	verifier_egal(vue._grille.get_child_count(), 40, "quatre séries")
	for vignette: Control in vue._grille.get_children().slice(0, 8):
		verifier(cadre.get_global_rect().encloses(vignette.get_global_rect()), "les huit premières cartes visibles")
	cas._cliquer(vue._portrait)
	verifier_egal(vue.fiche_mon.uid, rare.uid, "le grand portrait ouvre la fiche correspondante")
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		cas._cliquer(vue._direct)
		verifier(vue.aventure.visible and vue._direct.nom == Panneau.Langues.texte("BANDE_AVENTURE"), "direct traduit " + code)
		cas._cliquer(vue._boutons_onglets[Panneau.Onglet.RESSOURCES])
		p.crediter("minerai", 2)
		vue._process(1)
		for poste: Dictionary in p.postes():
			var ligne: Dictionary = vue._lignes_ressources[poste.ressource]
			verifier_egal(ligne.quantite.text, Panneau.FicheMon.Village.stock(p.ressources[poste.ressource]), "stock réel")
			verifier_egal(ligne.rythme.text, Panneau.Langues.texte("RESSOURCES_PAR_HEURE", [Panneau.Langues.taux(p.revenus()[poste.id])]),
				"revenu réel")
		cas._cliquer(vue._boutons_onglets[Panneau.Onglet.REGLAGES])
		verifier_egal(vue.onglet, Panneau.Onglet.REGLAGES, "accès aux réglages en " + code)
		for i: int in vue._vues.size():
			cas._cliquer(vue._vues[i])
			verifier_egal(vue.reglages.vue, Panneau.Reglages.VUES[i], "changer la bande")
		for c: Control in [vue._case_son, vue._case_masquer, vue._case_dessus, vue._case_demarrage, vue._case_flashs, vue._boutons_langues[code], vue._fermer]:
			verifier(c.is_visible_in_tree() and vue.get_global_rect().encloses(c.get_global_rect()), "option visible en %s · %s %s" % [code, c.name, c.get_global_rect()])
		var son := vue.reglages.son
		cas._cliquer(vue._case_son)
		verifier_egal(vue.reglages.son, not son, "interrupteur cliquable")
	cas._demonter()
	TranslationServer.set_locale(langue)


## Quarante cartes à deux dessins de 512 px pèsent plus de 100 Mo : seules celles de l'écran et ses voisines en gardent.
func test_collection_ne_garde_que_les_images_proches_de_l_ecran() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var defilement := vue._grille.get_parent() as ScrollContainer
	var chargees := func() -> Array: return vue._grille.get_children().map(func(c: Panneau.Carte) -> bool: return c.vignette.chargee())
	for position: int in [0, 900, 0]:
		defilement.scroll_vertical = position
		cas._disposer(vue)
		var visible := Rect2(0, defilement.scroll_vertical, 711, defilement.size.y)
		for i: int in 20:
			vue._process(0.1)
		var etats: Array = chargees.call()
		for i: int in etats.size():
			var carte := vue._grille.get_child(i) as Control
			if visible.intersects(Rect2(carte.position, carte.size)):
				verifier(etats[i], "%s à l'écran au défilement %d" % [carte.name, position])
		verifier(etats.count(true) <= 35, "cartes chargées : %d" % etats.count(true))
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.VILLAGE])
	verifier_egal(chargees.call().count(true), 0, "page fermée : aucune image gardée")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.COLLECTION])
	verifier(chargees.call()[0], "page rouverte : images de retour")
	cas._demonter()
