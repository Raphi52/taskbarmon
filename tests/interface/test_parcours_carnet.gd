## Le vrai panneau ouvert par la patte, avec les événements de la souris du
## banc : en mode sans écran, la fenêtre Windows n'a pas de curseur.
extends "res://tests/cas_de_test.gd"

const Essai := preload("res://tests/interface/test_bande_compacte.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Onglet := Panneau.Onglet
const Langues := Panneau.Langues

var essai := Essai.new()
var souris: SubViewport
var vue: Panneau
var langue := TranslationServer.get_locale()


func _ouvrir(equipe := false) -> void:
	_ouvrir_panneau(equipe)
	# La première éclosion peut avoir découvert une espèce pendant le voyage.
	# Lire son annonce à la souris puis rouvrir le panneau qu'elle vient de fermer.
	if vue.revelation != null:
		_clic(vue.revelation.continuer)
		verifier(not essai.ui.panneau_ouvert(), "annonce de naissance lue")
		_ouvrir_panneau(equipe)
	if equipe:
		verifier(vue.mon_equipe.is_visible_in_tree(), "le libellé Équipe ouvre Mon équipe")
	else:
		verifier(vue.aventure.is_visible_in_tree(), "la patte ouvre Adventure")


func _ouvrir_panneau(equipe: bool) -> void:
	essai._clic(essai.ui._cadre_equipe().get_center() if equipe else essai.ui.centre_du_bouton())
	vue = essai.ui.panneau()
	souris = SubViewport.new()
	souris.size = Panneau.TAILLE
	essai.ui.fenetre_panneau().add_child(souris)
	vue.reparent(souris)
	souris.notify_mouse_entered()
	_disposer(vue)


func _fin() -> void:
	essai._demonter()
	echecs.append_array(essai.echecs)
	TranslationServer.set_locale(langue)


func _disposer(c: Control) -> void:
	if c is Container:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for enfant: Node in c.get_children():
		if enfant is Control and enfant.visible:
			_disposer(enfant)


func _clic(b: BaseButton) -> void:
	verifier(b.is_visible_in_tree() and not b.disabled, "bouton disponible " + b.name)
	var point := b.get_global_rect().get_center()
	verifier(souris.get_visible_rect().has_point(point), "clic dans la fenêtre " + b.name)
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	souris.push_input(mouvement, true)
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.position = point
		clic.pressed = appui
		souris.push_input(clic, true)
	if essai.ui.panneau_ouvert():
		_disposer(vue)


## Les rôles se règlent dans Mon équipe. Le brouillon revient avec le joueur dans Expédition.
func _role(role: String, i: int) -> void:
	_clic(vue.expedition._boutons.modifier)
	_clic(vue.mon_equipe._boutons["place%d" % i])
	_clic(vue.mon_equipe._boutons[role])
	_clic(vue.mon_equipe._boutons.expedition)


func _appliquer() -> void:
	_clic(vue.expedition._boutons.modifier)
	_clic(vue.mon_equipe._boutons.appliquer)
	_clic(vue.mon_equipe._boutons.expedition)


func test_equipe_sur_la_patte_application_sans_depart_et_relance() -> void:
	essai._monter()
	essai._vue("aventure", 320)
	_ouvrir(true)
	var p := essai.jeu.partie
	sans_chance(p)
	_avancer(p.aventure.repos + 2)
	var a := p.aventure
	var avant := p.vers_dict()
	_clic(vue._boutons_onglets[Onglet.EXPEDITION])
	var e := vue.expedition
	_clic(e._boutons.carnet)
	_clic(e.carnet._cartes[0])
	_clic(e.carnet._preparer)
	verifier_egal(e._destination, 1, "carte préparée depuis le carnet")
	_clic(e._boutons.modifier)
	var t := vue.mon_equipe
	_clic(t._boutons.place1)
	_clic(t._boutons.candidat0)
	_clic(t._boutons.composer)
	_clic(t._boutons.recolte)
	verifier_egal(p.vers_dict(), avant, "ni réaffectation ni départ avant Appliquer")
	var actif := a.vers_dict().duplicate(true)
	_clic(t._boutons.appliquer)
	var entrant: int = a.boss_vaincus.tricopaga
	var trio := [1, entrant, 3]
	verifier_egal([p.aventuriers, p.trouver(entrant).priorite], [trio, "recolte"], "trio et priorité confirmés")
	verifier_egal(a.vers_dict(), actif, "rencontre, temps restant, carte et progression intacts")
	var relue := Panneau.Partie.new()
	sans_chance(relue)
	relue.depuis_dict(Panneau.Partie.lire_json(essai.jeu.chemin_sauvegarde))
	verifier_egal([relue.aventuriers, relue.trouver(entrant).priorite], [trio, "recolte"], "sauvé avant toute fermeture")
	_clic(t._boutons.expedition)
	verifier_egal([e._destination, e.numero, e.equipe], [1, 1, trio], "destination en attente et groupe appliqué")
	verifier(e._textes.equipe.text == e.groupe.resume() and not e._boutons.lancer.disabled, "priorité et départ visibles")
	_role("combat", 1)
	_clic(vue._fermer)
	_ouvrir(true)
	_clic(vue.mon_equipe._boutons.expedition)
	e = vue.expedition
	verifier_egal([e._destination, e.numero, e.equipe, e.priorites], [1, 1, trio, {}],
		"à la réouverture du panneau seule la carte reste en attente")
	_clic(e._boutons.lancer)
	verifier_egal([a.carte_ciblee, p.aventuriers], [1, trio], "seul le départ change de carte")
	_role("combat", 1)
	_clic(vue._fermer)
	essai.bande.free()
	essai._charger_scene()
	essai._vue("deux", 365)
	_ouvrir(true)
	t = vue.mon_equipe
	verifier_egal([t.equipe, t._portraits.place1.uid], [trio, entrant], "bonne place et bon portrait après relance")
	_clic(t._boutons.place1)
	verifier(t._boutons.recolte.button_pressed, "le rôle confirmé reste")
	_clic(t._boutons.expedition)
	e = vue.expedition
	verifier(e.priorites.is_empty() and e._boutons.lancer.disabled, "l'ancien brouillon ne revient pas")
	verifier_egal(essai.jeu.partie.aventure.carte_ciblee, 1, "la carte lancée persiste")
	print("EQUIPE relue ", e.equipe, " · ", essai.jeu.partie.trouver(entrant).priorite, " · carte ", e.numero)
	_fin()


func test_de_la_patte_au_carnet_puis_retour_et_langues() -> void:
	essai._monter()
	essai._vue("aventure", 320)
	_ouvrir()
	var entree := vue.aventure.carnet
	var p := essai.jeu.partie
	sans_chance(p)
	var avant := p.vers_dict()
	_clic(entree)
	var e := vue.expedition
	var livre := e.carnet
	verifier(livre != null and livre.is_visible_in_tree(), "un clic ouvre le carnet")
	if livre == null:
		_fin()
		return
	verifier_egal(livre.numero, 2, "le boss suivant, même pendant le repos sur la 1")
	_clic(livre._cartes[0])
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._boutons_onglets[Onglet.EXPEDITION])
		verifier(livre.is_visible_in_tree() and livre.numero == 1, "page conservée dans " + code)
		verifier_egal(livre._retour.text, Langues.texte("CARNET_RETOUR"), "retour traduit")
		_clic(livre._retour)
		verifier(e._textes.stock.is_visible_in_tree() and e._textes.gain.is_visible_in_tree(), "village et butin")
		_clic(vue._direct)
		verifier_egal(TranslationServer.get_locale(), code, "langue appliquée")
		verifier(entree.text.contains(Langues.texte("CARNET_TOTAL", [1])), "compteur traduit")
		_carnet_lisible("bouton dans sa place en " + code)
		_clic(entree)
		_clic(livre._cartes[0])
	verifier_egal(p.vers_dict(), avant, "aucun effet sur la partie")
	_fin()


func _touche(touche: Key) -> void:
	for appui: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = touche
		event.pressed = appui
		souris.push_input(event, true)
	_disposer(vue)


func _avancer(secondes: float) -> void:
	if secondes <= 0:
		verifier(false, "durée de jeu strictement positive, reçu %s" % secondes)
		return
	essai.jeu._process(secondes)
	essai.ui._process(secondes)
	if essai.ui.panneau_ouvert():
		vue._process(secondes)
		if vue.aventure.visible:
			vue.aventure._process(secondes)


func test_le_raccourci_ne_remplace_pas_une_preparation_en_attente() -> void:
	essai._monter()
	_ouvrir()
	_avancer(54)
	var p := essai.jeu.partie
	sans_chance(p)
	var avant := p.vers_dict()
	_clic(vue._boutons_onglets[Onglet.EXPEDITION])
	var e := vue.expedition
	_clic(e._boutons.precedente)
	_clic(e._boutons.place1)
	_clic(e._boutons.modifier)
	_clic(vue.mon_equipe._boutons.candidat0)
	_clic(vue.mon_equipe._boutons.composer)
	_clic(vue.mon_equipe._boutons.recolte)
	_clic(vue.mon_equipe._boutons.expedition)
	var choix := [e._destination, e.place, e.equipe.duplicate(), e.priorites.duplicate()]
	verifier(e.equipe != p.aventuriers and e._destination == 2 and not e.priorites.is_empty(), "trois choix en attente")
	_clic(vue._direct)
	_touche(KEY_TAB)
	verifier(vue.aventure.carnet.has_focus(), "le premier Tab atteint le journal")
	_touche(KEY_ENTER)
	var livre := e.carnet
	verifier(livre != null and livre.numero == 3, "la cible affichée sur Adventure prime pour la consultation")
	if livre == null:
		_fin()
		return
	_clic(livre._preparer)
	verifier(livre.visible and livre._confirmer, "remplacement soumis au joueur")
	_clic(vue._boutons_onglets[Onglet.REGLAGES])
	_clic(vue._boutons_langues.fr)
	_clic(vue._boutons_onglets[Onglet.EXPEDITION])
	verifier(not livre._confirmer and livre.numero == 3, "une confirmation ne reste pas armée")
	_touche(KEY_ESCAPE)
	verifier(e._boutons.carnet.has_focus() and not livre.visible, "Échap rend la main à la préparation")
	verifier_egal([e._destination, e.place, e.equipe, e.priorites], choix, "rien d'écrasé")
	verifier_egal(p.vers_dict(), avant, "aucun changement en jeu")
	_fin()


## Le chrono vaut -1 en cas de repli. Le cycle inclut toujours le temps
## réellement joué et le repos suivant, même après une défaite.
func _fin_de_tour() -> int:
	var p := essai.jeu.partie
	var a := p.aventure
	var numero := a.niveau
	var prevu := p.prevoir_aventure()
	var actif: int = prevu.cycle - prevu.repos
	var duree := a.repos + actif
	_avancer(duree - p.fraction_seconde - 1)
	verifier_egal(a.repos, 0, "encore en jeu avant le dernier coup")
	_avancer(1)
	var gain := a.dernier_gain
	verifier_egal([gain.get("niveau"), gain.get("defaite"), a.repos], [numero, prevu.defaite, prevu.repos],
		"issue et repos du tour joué sur la carte %d" % numero)
	if prevu.defaite:
		verifier_egal([gain.etape, a.niveau], [prevu.etape_echec, maxi(numero - 1, 1)], "repli à l'étape prévue")
	else:
		verifier_egal(gain.get("temps_parcours"), actif, "chrono de victoire hors repos")
	return duree


## Mesure indépendante du chrono, comme _tour de tests/jeu/test_carnet.gd : fin du
## repos, puis secondes de jeu comptées une à une jusqu'à la prise réellement jouée.
## Ni la prévision ni le texte affiché n'entrent dans ce compte.
func _secondes_jouees() -> int:
	var p := essai.jeu.partie
	var a := p.aventure
	var numero := a.niveau
	verifier_egal(essai.jeu.facteur_temps, 1.0, "une seconde du banc vaut une seconde de jeu")
	if a.repos > 0:
		_avancer(a.repos - p.fraction_seconde)
	verifier_egal([a.niveau, a.etape, a.secondes, a.repos], [numero, 0, 0, 0], "départ du tour mesuré")
	var secondes := 0
	while a.repos == 0 and secondes < 600:
		_avancer(1)
		secondes += 1
	var gain := a.dernier_gain
	verifier_egal([gain.get("type"), gain.get("defaite"), gain.get("niveau")], ["boss", false, numero],
		"victoire jouée sur la carte %d" % numero)
	return secondes


func _campagne(nombre: int) -> int:
	var a := essai.jeu.partie.aventure
	var temps := 0
	while a.boss_vaincus.size() < nombre and temps < 8 * 3600:
		temps += _fin_de_tour()
	verifier_egal(a.boss_vaincus.size(), nombre, "capture sans intervention du boss %d" % nombre)
	return temps


func test_apres_dix_boss_meme_trio_chrono_reouverture_et_progression() -> void:
	essai._monter()
	var jeu := essai.jeu
	var p := jeu.partie
	sans_chance(p)
	var trio := p.aventuriers.duplicate()
	var a := p.aventure
	var bande := jeu.affichage
	_ouvrir()
	_clic(vue._boutons_onglets[Onglet.REGLAGES])
	_clic(vue._boutons_langues.fr)
	_clic(vue._direct)
	var replis := 0
	var temps := 0
	while a.boss_vaincus.size() < 10 and temps < 8 * 3600:
		var n := a.boss_vaincus.size() + 1
		temps += _fin_de_tour()
		if not a.dernier_gain.capture:
			replis += int(a.dernier_gain.defaite)
			verifier_egal([a.boss_vaincus.size(), a.carnet.total(), a.carte_ciblee], [n - 1, n - 1, 0],
				"ni prise ni tampon lors du repli et de la remontée")
			verifier(vue.aventure._tampons.is_empty(), "pas de reçu de capture en double")
			continue
		verifier_egal([a.dernier_gain.niveau, a.carnet.total(), a.carte_ciblee], [n, n, 0], "campagne automatique")
		verifier_egal(Array(vue.aventure._tampons), ["Boss"], "prise en grand")
		_avancer(3)
		verifier_egal(bande._tampon_visible(), "boss", "tampon après la prise")
	verifier(replis > 0 and a.boss_vaincus.size() == 10, "campagne complète malgré les replis")
	verifier(vue.aventure.carnet.text.contains("10/30") and vue.aventure.carnet.text.contains("Carte 1 · Chrono ≤ 21 s"),
		"le premier retour utile")
	verifier_egal([a.niveau, a.carte_ciblee], [1, 0], "la première carte est déjà en route")
	verifier(a.choisir_carte(10), "fabriquer pendant un rejeu volontaire du Pic")
	for recette: String in ["panier", "brassard", "brassard"]:
		verifier(p.fabriquer(recette), "commande payée")
	var commandes := p.atelier.file.duplicate(true)
	_fin_de_tour()
	verifier(vue.aventure._tampons.is_empty() and bande._tampon_visible() == "", "répétition sans tampon")
	for i: int in range(1, trio.size()):
		verifier(p.equiper(trio[i], commandes[i].id), "brassard fabriqué")
	_clic(vue.aventure.carnet)
	var e := vue.expedition
	var livre := e.carnet
	verifier_egal(livre.numero, 1, "le carnet propose la carte 1")
	var prevision := livre._textes.case13.text
	_clic(livre._preparer)
	verifier_egal([e.numero, a.niveau, a.carte_ciblee], [1, 10, 10], "boucle seulement proposée")
	_clic(e._boutons.lancer)
	verifier_egal([p.aventuriers, a.carte_ciblee], [trio, 1], "rejouer sans remplacer de Mon")
	_clic(vue._direct)
	var chrono := _secondes_jouees()
	verifier(chrono <= a.carnet.carte(1).seuil_secondes, "chrono joué sous le seuil de vitesse de la carte, %d s" % chrono)
	var affiche := "%d s" % chrono
	verifier_egal(prevision, affiche, "chrono atteignable par le trio, annoncé puis joué")
	_avancer(0.35)
	verifier_egal([a.carnet.total(), a.dernier_gain.nouveaux_tampons, bande._tampon_visible()],
		[11, ["vitesse"], "vitesse"], "seul le chrono est nouveau")
	_carnet_lisible("deux chiffres et flèche dans la marge")
	verifier_egal(Array(vue.aventure._tampons), ["Chrono " + affiche], "le reçu donne le vrai temps")
	verifier(vue.aventure.gain.contains("XP") and not bande.objectif.is_empty(), "butin, XP et village")
	var age := bande._age_tampons
	_clic(vue._fermer)
	_ouvrir()
	verifier_egal(Array(vue.aventure._tampons), ["Chrono " + affiche], "même reçu à la réouverture")
	_clic(vue.aventure.carnet)
	e = vue.expedition
	livre = e.carnet
	verifier_egal([livre.numero, livre._textes.case12.text], [1, affiche], "chrono dans le carnet")
	_clic(livre._retour)
	verifier(e._textes.tampons.text.contains("Chrono " + affiche) and e._textes.gain.text.contains("XP"),
		"le reçu de préparation laisse les gains visibles")
	verifier_egal(bande._age_tampons, age, "aucune relance au retour")
	_avancer(3)
	verifier_egal(bande._tampon_visible(), "", "animation terminée pendant le repos")
	_clic(e._boutons.avancer)
	_clic(e._boutons.lancer)
	_avancer(0.1)
	verifier_egal([a.carte_ciblee, a.niveau, p.aventuriers, bande._tampon_visible()], [0, 2, trio, ""], "retour automatique")
	_clic(vue._direct)
	verifier_egal([vue.aventure.niveau, vue.aventure._tampons[0]], [1, "Chrono " + affiche], "le reçu reste celui de la carte 1")
	_avancer(a.repos)
	verifier(vue.aventure.niveau == 2 and vue.aventure._tampons.is_empty(), "fin du reçu à la reprise")
	print("PARCOURS carnet 10/30 → 11/30, ", affiche, " joués, trio ", p.aventuriers, ", retour ", a.niveau)
	_fin()


func test_deux_tampons_sur_un_meme_tour_et_aucun_sur_le_suivant() -> void:
	essai._monter()
	var jeu := essai.jeu
	var p := jeu.partie
	sans_chance(p)
	var a := p.aventure
	_campagne(10)
	verifier(a.choisir_carte(10), "rejeu volontaire pendant la fabrication")
	for id: String in ["panier", "brassard", "brassard"]:
		verifier(p.fabriquer(id), "commande payée")
	var ids := p.atelier.file.map(func(commande: Dictionary): return commande.id)
	_fin_de_tour()
	for i: int in p.aventuriers.size():
		verifier(p.equiper(p.aventuriers[i], ids[i]), "équiper le trio")
	# Revenir en descendant les cartes : le trio a gagné assez de niveaux
	# pour obtenir les deux tampons manquants de la 1 ensemble.
	for n: int in range(10, 1, -1):
		verifier(a.choisir_carte(n), "boucle sur la carte %d" % n)
		_fin_de_tour()
	_ouvrir()
	_clic(vue.aventure.carnet)
	var e := vue.expedition
	_clic(e.carnet._cartes[0])
	_clic(e.carnet._preparer)
	_role("recolte", 1)
	_appliquer()
	_clic(e._boutons.lancer)
	_clic(vue._direct)
	var avant := a.carnet.total()
	_fin_de_tour()
	var g := a.dernier_gain
	verifier_egal([g.nouveaux_tampons, a.carnet.total()], [["vitesse", "recolte"], avant + 2], "deux exploits")
	verifier(g.temps_parcours <= a.carnet.carte(1).seuil_secondes and g.recolte_parcours >= a.carnet.carte(1).seuil_recolte,
		"les deux objectifs sont réellement atteints")
	verifier_egal(Array(vue.aventure._tampons), ["Time %d s" % g.temps_parcours, "Haul %d" % g.recolte_parcours],
		"vraies valeurs du tour")
	# Comme sur Windows, revenir à la bande avant de saisir sa poignée.
	_clic(vue._fermer)
	var bande := jeu.affichage
	var vus: Array[String] = []
	var precedent := ""
	for i: int in 85:
		_avancer(0.1)
		if i == 2:
			essai._vue("aventure", 320)
		if i == 26:
			essai._vue("aventure", 365)
		var id := bande._tampon_visible()
		if id != precedent and id != "":
			vus.append(id)
		precedent = id
	verifier_egal(vus, ["vitesse", "recolte"], "chaque tampon apparaît une seule fois")
	_ouvrir()
	_fin_de_tour()
	_avancer(0.4)
	verifier(vue.aventure._tampons.is_empty() and bande._tampon_visible() == "", "même carte sans nouveau tampon")
	verifier_egal(a.carnet.total(), avant + 2, "aucun doublon")
	_fin()


func test_revelation_masquage_et_rechargement_ne_rejouent_pas_le_tampon() -> void:
	essai._monter()
	var jeu := essai.jeu
	var a := jeu.partie.aventure
	var bande := jeu.affichage
	_fin_de_tour()
	# Réserver uniquement la place de l'annonce, sans créer de Mon ni de tirage.
	bande.revelation.show()
	bande.suivre_coup(2.5)
	verifier_egal(bande._tampon_visible(), "", "aucune superposition avec une rare")
	bande.effacer_revelation()
	_avancer(0.2)
	verifier_egal(bande._tampon_visible(), "boss", "tampon après libération du cartel")
	bande.revelation.show()
	bande.suivre_coup(0.1)
	bande.effacer_revelation()
	_avancer(0.2)
	verifier_egal(bande._tampon_visible(), "", "pas de deuxième annonce après interruption")
	_ouvrir()
	_clic(vue._boutons_onglets[Onglet.REGLAGES])
	_clic(vue._case_masquer)
	verifier(not bande.is_visible_in_tree(), "masquage réel")
	_clic(vue._case_masquer)
	_clic(vue._boutons_langues.fr)
	_clic(vue._fermer)
	essai.bande.free()
	essai._charger_scene()
	essai._vue("aventure", 365)
	_ouvrir()
	_avancer(0.5)
	verifier_egal(TranslationServer.get_locale(), "fr", "langue persistante")
	verifier_egal(essai.jeu.partie.aventure.dernier_gain, a.dernier_gain, "sauvegarde fidèle en plein repos")
	verifier(vue.aventure.carnet.text.contains("2/30 tampons") and vue.aventure._tampons.size() == 1, "bilan retrouvé")
	verifier_egal(essai.jeu.affichage._tampon_visible(), "", "aucune animation à la relecture")
	_fin()


## Mesurer le tour joué indépendamment de la prévision. Le repos précédent
## compte pour le temps total de jeu mais pas pour le tampon du chrono.
func _tour(numero: int, tampons: Array) -> int:
	var a := essai.jeu.partie.aventure
	var repos := a.repos
	if repos > 0:
		_avancer(repos)
	var secondes := 0
	while a.repos == 0 and secondes < 180:
		_avancer(1)
		secondes += 1
	var g := a.dernier_gain
	verifier_egal([g.get("niveau"), g.get("type"), g.get("defaite"), g.get("temps_parcours"),
		g.get("nouveaux_tampons")], [numero, "boss", false, secondes, tampons], "tour %d" % numero)
	print("VOYAGE carte %02d · %d s + %d repos · récolte %s · %s · %d/30" % [
		numero, secondes, repos, g.get("recolte_parcours"), tampons, a.carnet.total()])
	return repos + secondes


func _equiper(uid: int, recette: String) -> void:
	var sac := vue.inventaire
	_clic(sac.mons[uid])
	verifier_egal(sac.uid, uid, "porteur choisi")
	for c: Panneau.Inventaire.CaseObjet in sac.cases:
		if not c.contenu.is_empty() and c.contenu.recette == recette and c.contenu.porteur == 0:
			_clic(c)
			break
	_clic(sac.equiper)
	var p := essai.jeu.partie
	var piece: int = p.equipements(uid)[p.atelier.recettes[recette].emplacement]
	verifier_egal([p.atelier.pieces.get(piece), p.porteur(piece)], [recette, uid], "outil porté")


func _preparer_carte(numero: int) -> void:
	_clic(vue.aventure.carnet)
	var livre := vue.expedition.carnet
	_clic(livre._cartes[numero - 1])
	_clic(livre._preparer)
	verifier_egal(vue.expedition.numero, numero, "destination proposée")


func test_les_actions_du_village_gardent_leur_place_en_trois_langues() -> void:
	essai._monter_neuve()
	_ouvrir()
	_clic(vue._boutons_onglets[Onglet.EXPEDITION])
	var e := vue.expedition
	var cadre: Rect2 = e._boutons.village.get_rect()
	_clic(vue._direct)
	_campagne(10)
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._boutons_onglets[Onglet.EXPEDITION])
		for id: String in essai.jeu.partie.village.niveaux:
			_clic(e._boutons[id])
			var b: Button = e._boutons.village
			verifier_egal(e.poste, id, "bâtiment choisi")
			verifier_egal(b.get_rect(), cadre, "bouton stable · " + b.text)
			verifier(b.get_minimum_size().x <= cadre.size.x, "libellé entier · " + b.text)
			verifier(not cadre.intersects(e._textes.stock.get_rect()), "stock indépendant · " + code)
	_fin()


func test_la_prevision_suit_la_carte_et_les_priorites_avant_de_lancer() -> void:
	essai._monter_neuve()
	var p := essai.jeu.partie
	# Avant l'évolution, le Volcan déjà conquis reste dangereux si les deux
	# combattants passent à la récolte. Après le Pic, le trio gagne aussi ainsi.
	_campagne(9)
	var combat: Dictionary = p.prevoir_cartes().cartes[9]
	var recolte: Dictionary = p.prevoir_cartes(p.aventuriers, {2: "recolte", 3: "recolte"}).cartes[9]
	verifier(not combat.defaite and recolte.defaite, "le changement de priorités inverse l'issue")
	_ouvrir()
	_preparer_carte(9)
	var boutons := vue.expedition._boutons
	var entree: Button = boutons.carnet
	var a := essai.jeu.partie.aventure
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._boutons_onglets[Onglet.EXPEDITION])
		var titre := Langues.texte("CARNET_PREVISION")
		verifier(entree.text.ends_with(titre + " · " + Panneau.Expedition.Village.temps(combat.duree)),
			"temps actif du Volcan hors repos · " + code)
		_role("recolte", 1)
		_role("recolte", 2)
		verifier(entree.text.ends_with(Langues.texte("EXP_ECHEC", [recolte.etape_echec + 1])),
			"étape du repli au lieu d'un chrono · " + code)
		var taille := entree.get_minimum_size()
		verifier(taille.x <= 220 and taille.y <= 120, "marque-page entier · " + code)
		verifier_egal([a.carte_ciblee, a.carnet.total()], [0, 9], "aucune récompense à la préparation")
		if code != Langues.CODES[-1]:
			_role("combat", 1)
			_role("combat", 2)
	_appliquer()
	_clic(boutons.lancer)
	_clic(vue._direct)
	_fin_de_tour()
	verifier_egal([a.dernier_gain.defaite, a.dernier_gain.etape, a.niveau, a.carnet.total()],
		[true, recolte.etape_echec, 8, 9], "trois récolteurs au Volcan, repli réel sans tampon")
	_fin()


func test_abandon_par_rejouer_puis_reprise_du_gisement_apres_fermeture() -> void:
	essai._monter_neuve()
	essai._vue("aventure", 320)
	_avancer(66)
	var a := essai.jeu.partie.aventure
	var avant := a.vers_dict()
	verifier(avant.niveau == 2 and avant.recolte_parcours > 0, "premier gisement déjà payé")
	var continu := Panneau.Partie.new()
	continu.depuis_dict(essai.jeu.partie.vers_dict())
	var restant := jusqu_au_boss(continu, 2)
	var temoin := continu.aventure.dernier_gain
	verifier(temoin.recolte_parcours > avant.recolte_parcours, "second gisement payé en jeu continu")
	var bande := essai.jeu.affichage
	# Le titre et Rejouer ne descendent que sous le pointeur, ou juste après un changement de carte.
	essai._survoler(bande.position + bande._bouton().get_center())
	essai._clic(bande.position + bande._bouton().get_center())
	verifier_egal([a.niveau, a.etape, a.carnet.total()], [1, 0, 1], "Rejouer au clic sans tampon offert")
	_avancer(4)
	_ouvrir()
	_preparer_carte(2)
	var boutons := vue.expedition._boutons
	_clic(boutons.annuler)
	verifier_egal([a.niveau, a.carte_ciblee], [1, 0], "annulation sans changer le voyage")
	_clic(vue._direct)
	_preparer_carte(2)
	_clic(boutons.lancer)
	_clic(vue._fermer)
	essai.bande.free()
	essai._charger_scene()
	a = essai.jeu.partie.aventure
	var apres := a.vers_dict()
	for cle: String in ["niveau", "etape", "restant", "secondes", "temps_parcours", "recolte_parcours", "carnet"]:
		verifier_egal(apres[cle], avant[cle], "reprise exacte · " + cle)
	verifier_egal(jusqu_au_boss(essai.jeu.partie, 2, _avancer), restant, "même temps restant après reprise")
	var g := a.dernier_gain
	verifier_egal([g.get("temps_parcours"), g.get("recolte_parcours"), a.carnet.total()],
		[temoin.temps_parcours, temoin.recolte_parcours, 2], "les deux gisements et le chrono du tour continu")
	_fin()


func test_voyage_complet_sans_steam_du_premier_coup_au_trophee_recharge() -> void:
	essai._monter_neuve()
	var p := essai.jeu.partie
	# Rejouer le même sac que le scénario des huit heures, y compris les
	# pièces déjà dans la pile avant les cinq fabrications.
	p.hasard_butin.seed = 13
	var a := p.aventure
	var trio := p.aventuriers.duplicate()
	verifier(not essai.jeu.demo and essai.jeu._service.mode == "local", "partie locale")
	verifier_egal([p.creatures.size(), a.carnet.total(), p.atelier.pieces.size()], [3, 0, 0], "départ neuf")
	var temps := _campagne(10)
	verifier(p.butin_actif and not p.atelier.pieces.is_empty(), "butin naturel présent avant fabrication")
	verifier_egal([a.carnet.total(), a.boss_vaincus.size(), a.carte_ciblee], [10, 10, 0],
		"campagne sans un clic, vingt objectifs restants")
	_ouvrir()
	_clic(vue._boutons_onglets[Onglet.ATELIER])
	var atelier := vue.atelier
	for id: String in ["panier", "brassard", "brassard", "panier", "panier"]:
		_clic(atelier.boutons[id])
		_clic(atelier.fabriquer)
	verifier_egal(p.atelier.file.size(), 5, "cinq commandes payées avec les gains")
	var commandes := p.atelier.file.duplicate(true)
	verifier(a.choisir_carte(10), "rejouer le Pic pendant les commandes")
	temps += _tour(10, [])
	for commande: Dictionary in commandes:
		verifier_egal(p.atelier.pieces.get(commande.id), commande.recette, "fabrication pendant la boucle")
	_clic(vue._boutons_onglets[Onglet.INVENTAIRE])
	for defi: String in ["vitesse", "recolte"]:
		if defi == "vitesse":
			_equiper(trio[0], "panier")
		for uid: int in trio.slice(1):
			_equiper(uid, "brassard" if defi == "vitesse" else "panier")
		_clic(vue._direct)
		for n: int in range(1, 11):
			_preparer_carte(n)
			var boutons := vue.expedition._boutons
			if defi == "recolte" and n == 1:
				for i: int in trio.size():
					_role("recolte", i)
				_appliquer()
			var annonce: String = boutons.carnet.text
			var taille: Vector2 = boutons.carnet.get_minimum_size()
			verifier(taille.x <= 220 and taille.y <= 120, "marque-page entier au-dessus du reçu")
			_clic(boutons.lancer)
			verifier_egal([a.carte_ciblee, p.aventuriers], [n, trio], "même trio, boucle choisie")
			_clic(vue._direct)
			temps += _tour(n, [defi])
			var g := a.dernier_gain
			var valeur := Panneau.Expedition.Village.temps(g.temps_parcours) if defi == "vitesse" else str(g.recolte_parcours)
			verifier(annonce.ends_with(Langues.texte("CARNET_PREVISION") + " · " + valeur),
				"valeur du tampon avant de lancer la carte %d · %s" % [n, valeur])
		verifier_egal(a.carnet.total(), 20 if defi == "vitesse" else 30, "dix nouveaux tampons")
		if defi == "vitesse":
			_clic(vue._boutons_onglets[Onglet.INVENTAIRE])
	# Une sauvage peut rejoindre le village à partir de la vingtième minute.
	var prises := p.creatures.filter(func(c: Dictionary) -> bool: return c.boss)
	verifier_egal([a.boss_vaincus.size(), prises.size(), essai.jeu._service.tirages_demandes,
		p.steam.fiches().size()], [10, 10, 0, 0], "dix prises uniques sans Steam")
	var records := a.carnet.vers_dict()
	var sac := p.atelier.vers_dict()
	_clic(vue._fermer)
	essai.bande.free()
	essai._charger_scene()
	_ouvrir()
	var relu := essai.jeu.partie.aventure.carnet
	verifier_egal(essai.jeu.partie.atelier.vers_dict(), sac, "butin et commandes relus avec les mêmes identifiants")
	verifier_egal([relu.total(), relu.vers_dict()], [30, records], "les trente tampons et les records relus")
	print("VOYAGE complet · %d s repos compris · %d/30 après rechargement" % [temps, relu.total()])
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._direct)
		var b := vue.aventure.carnet
		verifier(b.text.contains("30/30") and b.text.ends_with(Langues.texte("CARNET_TROPHEE")), "titre final en " + code)
		_carnet_lisible("bouton complet")
		_clic(b)
		verifier(vue.expedition.carnet.is_visible_in_tree() and not vue.expedition.carnet._suite.visible,
			"pas de défi inventé après le dernier")
	_fin()


## Les deux lignes du bouton Carnet : entières, lisibles, entre la tuile et la flèche.
func _carnet_lisible(contexte: String) -> void:
	var direct := vue.aventure
	for ligne: Label in [direct.ligne_carnet, direct.ligne_objectif]:
		verifier(ligne.get_theme_font_size("font_size") >= 12 and ligne.get_minimum_size().x <= ligne.size.x + 1,
			"%s : %s" % [contexte, ligne.text])
		verifier(ligne.position.x >= direct._embleme.get_rect().end.x and ligne.get_rect().end.x <= 350, contexte + " : tuile et flèche dégagées")
