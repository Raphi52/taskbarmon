## Partie locale, secondes jouées et prises avant stockage. Aucun résultat injecté depuis l'aperçu.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Marche := preload("res://tests/steam/test_marche_en_jeu.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard_butin.seed = 13
	sans_chance(p)
	p.hasard.seed = 13
	DepartTrio.nouvelle(p)
	return p


func test_la_premiere_victoire_annonce_le_tour_entier() -> void:
	var p := _neuve()
	var prevu := p.prevoir_aventure()
	var temps := _premiere_victoire(p)
	verifier_egal([prevu.duree, prevu.recolte_parcours], [temps, 26], "projection du premier tour")
	verifier_egal(p.aventure.dernier_gain.nouveaux_tampons, ["boss"], "premier tampon seul")


func _reprise(p: Partie, absence: float = 0.0) -> Partie:
	var chemin := "user://tests/carnet-%d.json" % Time.get_ticks_usec()
	var etat := p.aventure.vers_dict()
	verifier(p.sauvegarder(chemin, 1000.0), "sauvegarde JSON du parcours")
	var suite := Partie.new()
	suite.butin_actif = p.butin_actif
	sans_chance(suite)
	var bilan := suite.charger(chemin, 1000.0 + absence)
	verifier_egal(bilan.secondes, minf(absence, 28800.0), "absence réellement simulée")
	# Le village peut tirer un œuf pendant l'absence. Comparer à la même durée sans rechargement.
	p.avancer(absence, false)
	verifier_egal([suite.aventure.vers_dict(), suite.fraction_seconde, suite.hasard.state],
		[etat, p.fraction_seconde, p.hasard.state], "même progression, même prochain coup et même hasard")
	return suite


## Mesure indépendante du carnet. On observe chaque prise, même si le stock n'a pas bougé.
func _tour(p: Partie, numero: int) -> Array:
	var a := p.aventure
	verifier_egal([a.niveau, a.etape, a.secondes], [numero, 0, 0], "départ du tour %d" % numero)
	p.avancer(a.repos, true)
	return _terminer(p, numero, 0, 0)


func _terminer(p: Partie, numero: int, secondes: int, brut: int) -> Array:
	var a := p.aventure
	var prises := int(brut > 0)
	while a.repos == 0 and secondes < 600:
		var id := a.id_rencontre
		p.avancer(1.0, true)
		secondes += 1
		if id != a.id_rencontre and a.dernier_gain.type == "ressource":
			brut += a.dernier_gain.obtenu
			prises += 1
	var gain := a.dernier_gain
	verifier_egal([gain.type, gain.defaite, gain.niveau, prises], ["boss", false, numero, 2], "deux gisements et victoire")
	verifier_egal([gain.get("temps_parcours"), gain.get("recolte_parcours")], [secondes, brut],
		"temps actif et récolte du tour %d" % numero)
	return [secondes, brut]


## Seules les secondes jouées jusqu'à la prise servent de référence aux autres parties.
func _premiere_victoire(p: Partie) -> int:
	var mesure := _tour(p, 1)
	var gain := p.aventure.dernier_gain
	verifier(mesure[0] > 0 and mesure[0] < 60, "première victoire avant une minute")
	verifier_egal([gain.espece, gain.capture, p.creatures.size(), mesure[1]],
		["tricopaga", true, 4, 26], "Tricopaga capturé et deux gisements seuls")
	var fiche := p.aventure.carnet.carte(1)
	verifier_egal([fiche.record_secondes, fiche.record_recolte], mesure, "premier tour inscrit au carnet")
	return mesure[0]


func test_trente_tampons_avec_le_trio_initial_et_les_gains_de_la_campagne() -> void:
	var p := _neuve()
	var a := p.aventure
	var c := a.carnet
	var captures: Array[int] = []
	var victoires: Array[int] = []
	p.victoire_boss.connect(func(_nom: String, id: int, prise: Dictionary) -> void:
		victoires.append(id)
		if not prise.is_empty():
			captures.append(prise.uid))
	var campagne := 0
	var initial: Array[Array] = []
	while captures.size() < 10 and campagne < 8 * 3600:
		var numero := captures.size() + 1
		p.avancer(1.0, true)
		campagne += 1
		if captures.size() == numero:
			var gain := a.dernier_gain
			verifier_egal([gain.niveau, gain.nouveaux_tampons], [numero, ["boss"]], "deux défis restent à relever")
			initial.append([gain.temps_parcours, gain.recolte_parcours])
			if numero < 10:
				verifier_egal([c.prochain().numero, c.prochain().objectif], [numero + 1, "boss"], "priorité aux boss inédits")
	verifier_egal([c.total(), captures.size()], [10, 10], "dix premières captures sans clic")
	var victoires_campagne := victoires.size()
	verifier(campagne > 3600 and victoires_campagne > 10, "les retours automatiques ne dupliquent pas les captures")
	verifier_egal([c.prochain().numero, c.prochain().objectif], [1, "vitesse"], "retour à la première carte")
	var uniques := a.boss_vaincus.duplicate()
	# Les cinq pièces sont payées avec les gains de la campagne.
	for recette: String in ["panier", "brassard", "brassard", "panier", "panier"]:
		verifier(p.fabriquer(recette), "commande payée " + recette)
	var ids := p.atelier.file.map(func(commande: Dictionary): return commande.id)
	verifier_egal(a.niveau, 1, "premier défi dès la dixième capture")
	verifier(a.choisir_carte(10), "boucle manuelle au sommet pendant la fabrication")
	_tour(p, 10)
	verifier_egal([a.dernier_gain.nouveaux_tampons, c.total()], [[], 10], "répétition sans cumul")
	verifier_egal([p.trouver(1).stade, c.total()], [2, 10], "le trio a évolué avant les défis")
	var avant_defis := victoires.size()
	var effectif := p.creatures.size()
	for uid: int in p.aventuriers:
		verifier(p.equiper(uid, ids[uid - 1]), "un panier et deux brassards")
	var rapide: Array[Array] = []
	for numero: int in range(1, 11):
		verifier(a.choisir_carte(numero), "choix de la carte %d" % numero)
		rapide.append(_tour(p, numero))
		verifier_egal(a.dernier_gain.nouveaux_tampons, ["vitesse"], "chrono seul sur la carte %d" % numero)
	verifier_egal([c.total(), c.prochain().objectif], [20, "recolte"], "dix chronos sans les récoltes")
	for uid: int in p.aventuriers:
		verifier(p.choisir_priorite(uid, "recolte"), "priorité récolte")
		if uid != 1:
			verifier(p.retirer(uid) and p.equiper(uid, ids[uid + 1]), "remplacer le brassard par le panier fabriqué")
	for numero: int in range(1, 11):
		verifier_egal(c.prochain().numero, numero, "prochaine récolte")
		verifier(a.choisir_carte(numero), "carte à récolter")
		var riche := _tour(p, numero)
		var fiche := c.carte(numero)
		verifier_egal(a.dernier_gain.nouveaux_tampons, ["recolte"], "seul le nouveau tampon est annoncé")
		verifier_egal([fiche.tampons, fiche.objectif, fiche.record_secondes, fiche.record_recolte],
			[3, "", rapide[numero - 1][0], riche[1]], "les deux meilleures performances coexistent")
		print("CARNET %02d départ %s, seuils [%d, %d], rapide %s, récolte %s" % [
			numero, initial[numero - 1], fiche.seuil_secondes, fiche.seuil_recolte, rapide[numero - 1], riche])
	verifier_egal([c.total(), c.prochain(), captures.size(), victoires.size(), a.boss_vaincus, p.creatures.size()],
		[30, {}, 10, avant_defis + 20, uniques, effectif], "un seul exemplaire par boss après les deux retours")
	verifier_egal(_reprise(p).aventure.carnet.total(), 30, "les trente tampons sont permanents")
	print("CARNET campagne %d s, 10/30 puis 20/30 puis %d/30, %d victoires et %d captures uniques" % [
		campagne, c.total(), victoires.size(), captures.size()])


func test_reprise_json_absence_et_victoire_a_la_derniere_fraction() -> void:
	var temps := _premiere_victoire(_neuve())
	var p := _neuve()
	p.avancer(temps - 0.75, true)
	verifier_egal([p.aventure.etape, p.aventure.secondes, p.fraction_seconde, p.aventure.carnet.total()],
		[4, 2, 0.25, 0], "boss encore debout")
	p = _reprise(p, 86400.0)
	p = _reprise(p)
	var signaux: Array[int] = []
	p.victoire_boss.connect(func(_nom: String, id: int, _prise: Dictionary) -> void: signaux.append(id))
	p.avancer(0.5, true)
	verifier_egal([p.fraction_seconde, signaux.size(), p.aventure.carnet.total()], [0.75, 0, 0], "pas de victoire anticipée")
	p.avancer(0.25, true)
	var fiche := p.aventure.carnet.carte(1)
	verifier_egal([fiche.record_secondes, fiche.record_recolte, signaux.size()], [temps, 26, 1], "aucune heure d'absence")
	p = _reprise(p)
	var avant := p.aventure.carnet.vers_dict()
	p.avancer(p.aventure.repos, true)
	verifier_egal([p.aventure.carnet.vers_dict(), p.aventure.vers_dict().temps_parcours], [avant, 0],
		"ni répétition du dernier paiement ni départ pendant le repos")


func _entamer_forge(p: Partie) -> void:
	_premiere_victoire(p)
	var a := p.aventure
	p.avancer(a.repos + 14, true)
	verifier_egal([a.niveau, a.etape, a.secondes], [2, 2, 2], "premier gisement de la Forge payé")
	verifier_egal(a.dernier_gain.type, "ressource", "prise de la Forge avant le détour")


func test_deux_cartes_suspendues_gardent_leurs_secondes_et_leurs_propres_gisements() -> void:
	var temoin := _neuve()
	_premiere_victoire(temoin)
	var forge := _tour(temoin, 2)
	verifier_egal(forge[1], 30, "récolte de la Forge sans détour")
	var p := _neuve()
	_entamer_forge(p)
	var a := p.aventure
	var premier_forge: int = a.dernier_gain.obtenu
	verifier(a.choisir_carte(1), "détour par la Mine")
	p.avancer(14.0, true)
	verifier_egal([a.niveau, a.etape, a.dernier_gain.type], [1, 2, "ressource"], "prise de la Mine avant la pause")
	var premier_mine: int = a.dernier_gain.obtenu
	var debut := a.vers_dict()
	var pause: Dictionary = debut.suspensions["2"]
	verifier(premier_mine > 0 and premier_forge > 0, "une prise sur chaque carte")
	verifier_egal([debut.temps_parcours, debut.recolte_parcours, pause.temps_parcours, pause.recolte_parcours],
		[14, premier_mine, 14, premier_forge], "chaque carte garde sa première prise")
	p = _reprise(p, 15.0)
	a = p.aventure
	a.reprendre_progression()
	p = _reprise(p)
	a = p.aventure
	verifier_egal(_terminer(p, 2, 14, premier_forge), forge, "seule la Forge, sans le détour")
	verifier(a.dernier_gain.capture, "Capioche capturé à la reprise")
	verifier(a.choisir_carte(1), "retrouver la Mine pendant le repos")
	p = _reprise(p)
	a = p.aventure
	p.avancer(a.repos, true)
	var retour := a.vers_dict()
	verifier_egal([retour.temps_parcours, retour.recolte_parcours], [14, premier_mine],
		"le retour n'efface ni ne double la première prise")
	_terminer(p, 1, 14, premier_mine)


func test_changement_de_priorite_en_cours_de_route_sans_recalcul_du_debut() -> void:
	var combat := _premiere_victoire(_neuve())
	var temoin := _neuve()
	for uid: int in temoin.aventuriers:
		verifier(temoin.choisir_priorite(uid, "recolte"), "récolte dès le départ du tour témoin")
	var recolte := _tour(temoin, 1)
	var p := _neuve()
	var avant := p.prevoir_aventure()
	# Un coup du deuxième combat a déjà été porté. À 12 s les deux compositions
	# atteignent ce combat au même instant, ce qui masquerait un recalcul.
	p.avancer(15.0, true)
	verifier_egal([p.aventure.etape, p.aventure.vers_dict().coups_combat], [2, 1], "un coup du deuxième combat")
	var premier: int = p.aventure.dernier_gain.obtenu
	for uid: int in p.aventuriers:
		verifier(p.choisir_priorite(uid, "recolte"), "passage à la récolte après le premier gisement")
	var apres := p.prevoir_aventure()
	var mesure := _terminer(p, 1, 15, premier)
	verifier_egal([avant.duree, apres.duree, apres.recolte_parcours], [combat, recolte[0], recolte[1]],
		"chaque projection correspond au tour entier joué avec sa priorité")
	verifier(combat < mesure[0] and mesure[0] < recolte[0], "le chrono joué se situe entre les deux tours entiers")
	verifier_egal(premier, avant.gains[1].obtenu, "premier gisement obtenu en combat")
	verifier_egal(mesure[1], avant.gains[1].obtenu + apres.gains[3].obtenu, "une prise à chaque priorité")
	var fiche := p.aventure.carnet.carte(1)
	verifier_egal([fiche.record_secondes, fiche.record_recolte], mesure, "seules les mesures jouées sont retenues")


func test_le_meilleur_temps_et_la_meilleure_recolte_peuvent_venir_de_deux_tours() -> void:
	var p := _neuve()
	var rapide := _tour(p, 1)
	for uid: int in p.aventuriers:
		verifier(p.choisir_priorite(uid, "recolte"), "trio de récolte")
	verifier(p.aventure.choisir_carte(1), "second tour joué à la Mine")
	var riche := _tour(p, 1)
	verifier(riche[0] > rapide[0] and riche[1] > rapide[1], "meilleure récolte sur le tour le plus long")
	var etat := p.vers_dict()
	var record: Dictionary = etat.aventure.carnet.tricopaga
	verifier_egal([record.secondes, record.recolte, record.get("secondes_recolte")],
		[rapide[0], riche[1], riche[0]], "chaque record garde la mesure de son propre tour")
	var suite := Partie.new()
	suite.depuis_dict(etat)
	verifier_egal(suite.aventure.carnet.vers_dict().get("tricopaga"), record, "les deux tours survivent à la reprise")
	var incoherent := etat.duplicate(true)
	incoherent.aventure.carnet.tricopaga.secondes = riche[0]
	incoherent.aventure.carnet.tricopaga.secondes_recolte = rapide[0]
	suite.depuis_dict(incoherent)
	verifier_egal(suite.aventure.carnet.vers_dict(), {}, "récolte plus rapide que le meilleur chrono")
	record.erase("secondes_recolte")
	suite.depuis_dict(etat)
	verifier_egal(suite.aventure.carnet.vers_dict().get("tricopaga"), record, "ancien record relu sans inventer sa durée")


func test_les_seuils_sont_inclusifs_et_independants_meme_a_stock_plein() -> void:
	var temps := _premiere_victoire(_neuve())
	for cas: Array in [[temps, 26, true, true], [temps - 1, 26, false, true],
			[temps, 27, true, false], [temps - 1, 27, false, false]]:
		var p := _neuve()
		var a := p.aventure
		a.niveaux[0].seuil_secondes = cas[0]
		a.niveaux[0].seuil_recolte = cas[1]
		# Saturer aussi le butin de biome. Les outils restent vides pour éviter une commande automatique.
		for nom: String in ["minerai", "recolte", "essence_souterrains"]:
			p.ressources[nom] = p.plafond_ressource(nom)
		var stock := p.ressources.duplicate()
		var prevu: Dictionary = p.prevoir_cartes().cartes[1]
		verifier_egal([prevu.duree, prevu.recolte_parcours, a.carnet.total()], [temps, 26, 0],
			"même projection à stock plein, aucun tampon gagné")
		verifier_egal(_tour(p, 1), [temps, 26], "aucun effet de la saturation sur la performance")
		var f := a.carnet.carte(1)
		verifier_egal([f.boss, f.vitesse, f.recolte, f.record_recolte, p.ressources],
			[true, cas[2], cas[3], 26, stock], "seuils au point près, caisse inchangée")
		f.record_recolte = 9999
		verifier_egal(a.carnet.carte(1).record_recolte, 26, "l'interface reçoit une copie")
		verifier(a.carnet.carte(0).is_empty() and a.carnet.carte(11).is_empty(), "pas de carte fictive")


func test_abandons_defaite_apercus_et_repli_ne_paient_aucun_record() -> void:
	var p := _neuve()
	var a := p.aventure
	_tour(p, 1)
	var acquis := a.carnet.vers_dict()
	for essai: int in 3:
		p.avancer(a.repos + 14, true)
		verifier(a.vers_dict().recolte_parcours > 0, "premier gisement obtenu")
		var avant := p.vers_dict()
		var hasard := p.hasard.state
		p.prevoir_cartes([1, 2, 3], {1: "recolte", 2: "recolte", 3: "recolte"})
		p.prevoir_aventure()
		verifier_egal([p.vers_dict(), p.hasard.state], [avant, hasard], "simulations sans effet")
		verifier(a.rejouer(2), "abandon et nouveau départ")
		verifier_egal([a.vers_dict().temps_parcours, a.vers_dict().recolte_parcours], [0, 0], "abandon sans report")
	for i: int in 90:
		if a.etape == 4:
			break
		p.avancer(1.0, true)
	verifier(a.etape == 4 and a.vers_dict().recolte_parcours > 0, "deux gisements avant le boss")
	verifier(p.choisir_aventuriers([4]) and p.choisir_priorite(4, "recolte"), "Tricopaga seul face à Capioche")
	var risque := p.prevoir_aventure()
	verifier_egal([risque.defaite, risque.recolte_parcours], [true, 0], "aucune performance annoncée en cas d'échec")
	for i: int in 90:
		p.avancer(1.0, true)
		if a.repos > 0:
			break
	verifier_egal([a.dernier_gain.defaite, a.niveau, a.carnet.vers_dict(), a.carnet.total()],
		[true, 1, acquis, 1], "échec après récolte, aucun nouveau record, anciens acquis intacts")
	verifier(p.choisir_aventuriers([1, 2, 3]) and a.rejouer(2), "trio rétabli et nouvel essai autonome")
	var mesure := _tour(p, 2)
	var f := a.carnet.carte(2)
	verifier_egal([f.record_secondes, f.record_recolte], mesure, "seule la tentative gagnée compte")


func test_migration_seules_les_prises_prouvees_puis_attente_d_un_tour_entier() -> void:
	var p := _neuve()
	_entamer_forge(p)
	verifier(p.aventure.choisir_carte(1), "suspendre la Forge avant migration")
	p.avancer(13.0, true)
	var ancienne := p.vers_dict()
	var etat: Dictionary = ancienne.aventure
	etat.erase("carnet")
	for position: Dictionary in [etat, etat.suspensions["2"]]:
		position.erase("temps_parcours")
		position.erase("recolte_parcours")
	# Aucun tampon déduit des cartes ouvertes, de Bouloche au départ ou d'une entrée sans UID valide.
	etat.niveau_debloque = 10
	etat.boss_vaincus.merge({"capioche": 0, "poelpe": -1, "ratelou": 2.5, "inconnu": 7,
		"bouloche": 1, "escarwagon": 4, "baobo": 200})
	var suite := Partie.new()
	sans_chance(suite)
	suite.depuis_dict(JSON.parse_string(JSON.stringify(ancienne, "", true, true)))
	suite = _reprise(suite)
	var a := suite.aventure
	var c := a.carnet
	verifier_egal([c.total(), c.carte(1).boss, c.prochain().numero], [1, true, 2], "seule Tricopaga est prouvée")
	for numero: int in [1, 2]:
		if numero == 2:
			a.reprendre_progression()
			suite.avancer(a.repos, true)
		for i: int in 120:
			suite.avancer(1.0, true)
			if a.repos > 0:
				break
		var gain := a.dernier_gain
		var f := c.carte(numero)
		verifier_egal([gain.niveau, gain.capture, gain.temps_parcours, gain.recolte_parcours, gain.nouveaux_tampons],
			[numero, numero == 2, 0, 0, ["boss"] if numero == 2 else []], "victoire sans extrapoler le début manquant")
		verifier_egal([f.boss, f.record_secondes, f.record_recolte], [true, 0, 0], "ni chrono ni récolte inventés")
	verifier(a.rejouer(2), "nouvelle course entière après migration")
	var mesure := _tour(suite, 2)
	verifier_egal([c.carte(2).record_secondes, c.carte(2).record_recolte], mesure, "premiers records valables")
	verifier_egal(suite.creatures.size(), 5, "les deux captures restent uniques")
	DepartTrio.nouvelle(suite)
	verifier_egal([c.total(), c.carte(2).record_secondes, c.prochain().numero], [0, 0, 1], "nouvelle partie sans résidus")


## Extraits de 7113eda, graine 13, à 84 s (entrée de la Baie) et à 97 s (un coup).
func _ancienne_baie(entamee: bool) -> Dictionary:
	var p := _neuve()
	jusqu_au_boss(p, 2)
	var d := p.vers_dict()
	d.erase("bonus_historiques")
	for i: int in 3:
		var mon: Dictionary = d.creatures[i]
		mon.niveau = 3
		mon.xp = 7
		mon.rangs = {mon.espece + "_a1": 1, mon.espece + "_p1": 1}
	var a: Dictionary = d.aventure
	a.carnet = {"tricopaga": {"secondes": 36, "recolte": 26}, "capioche": {"secondes": 39, "recolte": 32}}
	a.restant = 61
	if entamee:
		a.merge({"restant": 29, "vie": 90, "coups_combat": 1, "secondes": 1, "temps_parcours": 4,
			"repos": 0, "charges": {"1:bouloche_a1": 1, "2:patatou_a1": 1, "3:bricolin_a1": 1}}, true)
	return d


func test_baie_de_7113eda_jusqu_au_carnet_relu() -> void:
	for entamee: bool in [false, true]:
		for suspendue: bool in [false, true]:
			var d := _ancienne_baie(entamee)
			var avant: Dictionary = d.aventure
			if suspendue:
				var autre := _neuve().aventure.vers_dict()
				autre.merge({"carte_ciblee": 1, "niveau_progression": 3, "niveau_debloque": 3,
					"boss_vaincus": avant.boss_vaincus, "carnet": avant.carnet, "suspensions": {"3": avant}}, true)
				d.aventure = autre
			var p := _neuve()
			p.depuis_dict(JSON.parse_string(JSON.stringify(d)))
			p = _reprise(p)
			if suspendue:
				p.aventure.reprendre_progression()
			var a := p.aventure
			var etat := a.vers_dict()
			verifier_egal([a.niveau, a.cible.total, a.restant, a.vie, etat.coups_combat, etat.charges,
				a.secondes, etat.temps_parcours, etat.carnet], [3, 82, 50 if entamee else 82, avant.vie,
				avant.coups_combat, avant.charges, avant.secondes, avant.temps_parcours, avant.carnet],
				"dégâts réels, vie, charges, temps et anciens records après deux lectures")
			p = _reprise(p)
			p.avancer(p.aventure.repos, true)
			var mesure := _terminer(p, 3, avant.temps_parcours, 0)
			var relue := _reprise(p).aventure
			var fiche := relue.carnet.carte(3)
			verifier_egal([fiche.record_secondes, fiche.record_recolte], mesure, "deux gisements et chrono relus")
			verifier_egal(relue.carnet.vers_dict().get("ornisoc"),
				{"secondes": mesure[0], "recolte": mesure[1], "secondes_recolte": mesure[0]}, "tour inscrit")
			print("REPRISE Baie entamée=", entamee, " en attente=", suspendue, " carnet relu=", mesure)


func test_lecture_directe_de_la_carte_sans_entete_de_partie() -> void:
	var a := _neuve().aventure
	var d := a.vers_dict()
	d.merge({"niveau": 3, "niveau_debloque": 3, "niveau_progression": 3}, true)
	for pv: int in [61, 82, 60, 62, 81, 83]:
		d.restant = pv
		a.depuis_dict(JSON.parse_string(JSON.stringify(d)))
		var intact := pv in [61, 82]
		verifier_egal(a.vers_dict().temps_parcours, 0 if intact else -1, "sans coup, départ à %d PV" % pv)
		if intact:
			verifier_egal(a.restant, 82, "les deux résistances connues représentent le départ")
	# Une barre actuelle à 61 PV après un coup n'est pas un ancien départ.
	d.merge({"restant": 61, "coups_combat": 1, "vie": 79, "temps_parcours": 3}, true)
	a.depuis_dict(d)
	verifier_egal([a.restant, a.vers_dict().temps_parcours], [61, 3], "les 21 dégâts restent acquis")


func test_resistances_de_7113eda_et_etats_impossibles() -> void:
	var p := _neuve()
	var d := _ancienne_baie(false)
	# Premiers ennemis des cartes 3 à 10 à 84, 135, 189, 246, 306, 366, 429 et 495 s.
	for pv: int in [61, 70, 79, 89, 97, 103, 113, 142]:
		d.aventure.restant = pv
		p.depuis_dict(d)
		verifier_egal([p.aventure.restant, p.aventure.vers_dict().temps_parcours], [p.aventure.cible.total, 0],
			"ennemi intact carte %d" % d.aventure.niveau)
		d.aventure.niveau += 1
		d.aventure.niveau_debloque += 1
	# Premier gisement à 102 s, deuxième combat à 108 s, deuxième gisement à 117 s et boss à 123 s.
	for ligne: Array in [[1, 21, 0, 9, 0, 12, 36], [2, 40, 1, 15, 12, -1, 65],
			[3, 31, 0, 24, 12, 24, 49], [4, 101, 0, 30, 36, -1, 226]]:
		d = _ancienne_baie(false)
		d.aventure.merge({"etape": ligne[0], "restant": ligne[1], "coups_combat": ligne[2],
			"temps_parcours": ligne[3], "recolte_parcours": ligne[4], "plafond_gisement": ligne[5], "repos": 0}, true)
		p.depuis_dict(d)
		var relue := _reprise(p).aventure.vers_dict()
		verifier_egal([relue.restant, relue.temps_parcours, relue.recolte_parcours, relue.plafond_gisement],
			[ligne[6], ligne[3], ligne[4], ligne[5]], "étape %d de la Baie" % ligne[0])
	for erreur: Dictionary in [{"restant": 60}, {"restant": 62}, {"coups_combat": 1}, {"vie": 99},
			{"restant": 29, "temps_parcours": 3, "coups_combat": 1, "vie": 89},
			{"temps_parcours": 3}, {"recolte_parcours": 1}, {"secondes": 3}, {"restant": 61.5}]:
		d = _ancienne_baie(false)
		d.aventure.merge(erreur, true)
		p.depuis_dict(d)
		p = _reprise(p)
		var a := p.aventure
		p.avancer(a.repos, true)
		jusqu_au_boss(p, 3)
		verifier_egal([a.dernier_gain.defaite, a.dernier_gain.temps_parcours, a.dernier_gain.recolte_parcours,
			a.carnet.vers_dict().has("ornisoc")], [false, 0, 0, false], "aucun record pour " + str(erreur))


func test_record_de_la_mine_borne_par_les_attaques_de_gisement() -> void:
	var p := _neuve()
	var temps := _premiere_victoire(p)
	var d := p.vers_dict()
	# Sans stade 2, aucune attaque de gisement. 45 + 40 suppose une force inaccessible.
	for prise: int in [26, 85, 86, 400]:
		d.aventure.carnet.tricopaga.recolte = prise
		var suite := Partie.new()
		sans_chance(suite)
		suite.depuis_dict(d)
		verifier_egal(suite.aventure.carnet.carte(1).record_recolte, 26 if prise == 26 else 0,
			"carte 1 sans seconde attaque, récolte de %d" % prise)
	# Déclencher Bouloche tous les trois coups oblige à réduire le rendement.
	d.creatures[0].merge({"niveau": 10, "stade": 2}, true)
	for prise: int in [26, 112, 113]:
		d.aventure.carnet.tricopaga.recolte = prise
		var suite := Partie.new()
		sans_chance(suite)
		suite.depuis_dict(d)
		verifier_egal(suite.aventure.carnet.carte(1).record_recolte, 26 if prise == 26 else 0,
			"un seul Bouloche ne peut pas cumuler 85 et 3 × 9")
	var mineurs: Array[int] = []
	for i: int in 3:
		var mineur := p.ajouter_creature("escarwagon", 30, 0, "capture")
		# fix-ok: en priorité combat le trio rapportait 81, sous le plafond de base de 85.
		verifier(p.choisir_priorite(mineur.uid, "recolte"), "priorité aux gisements")
		mineurs.append(mineur.uid)
	verifier(p.choisir_aventuriers(mineurs), "trois secondes attaques au rang 10")
	verifier(p.aventure.choisir_carte(1), "retour à la Mine")
	var mesure := _tour(p, 1)
	verifier(mesure[1] > 85, "record au-delà des prises de base")
	for uid: int in mineurs:
		p.competences.reinitialiser(p.trouver(uid))
	verifier(p.choisir_aventuriers([1, 2, 3]), "le record survit au changement de trio")
	d = p.vers_dict()
	p.depuis_dict(d)
	verifier_egal(p.aventure.carnet.carte(1).record_recolte, mesure[1], "les attaques réellement payées comptent")
	d.aventure.carnet.tricopaga.recolte = 400
	p.depuis_dict(d)
	verifier_egal(p.aventure.carnet.carte(1).record_recolte, 0, "400 impossibles même avec trois mineurs")
	# Un remplaçant ne suffit pas pour ajouter les sept attaques au meilleur butin.
	p.ajouter_creature("escarwagon", 30, 0, "capture")
	d = p.vers_dict()
	for prise: int in [mesure[1], 109, 115, 155, 156]:
		d.aventure.carnet.tricopaga = {"secondes": temps, "recolte": prise}
		p.depuis_dict(d)
		verifier_egal(p.aventure.carnet.carte(1).record_recolte, prise if prise == mesure[1] else 0,
			"quatre mineurs disponibles, trois places, récolte de %d" % prise)


## Témoin pour le stock vide puis le premier panier seul, donné au plus fort.
func _meilleur_trio(p: Partie, numero: int) -> int:
	var a := p.aventure
	var fiche: Dictionary = a.niveaux[numero - 1]
	var total := 0
	for i: int in a.etapes.size():
		if a.etapes[i].type != "ressource":
			continue
		var poste: String = fiche.postes[mini(i >> 1, 1)]
		var forces: Array[float] = []
		for mon: Dictionary in p.creatures:
			forces.append(float(p._forces_max_recolte(mon)[poste]))
		forces.sort()
		forces.reverse()
		var trio: float = forces[0] + forces[1] + forces[2]
		if p.atelier.pieces.values().has("panier"):
			trio += forces[0] * p.atelier.bonus_piece(1)
		total += a._prise(fiche, i, trio)
	return total


## Plus grande récolte que la relecture accepte pour ce record, à temps identique.
func _plus_grand_record_relu(p: Partie, numero: int) -> int:
	var d := p.vers_dict()
	var boss: String = p.aventure.niveaux[numero - 1].boss
	var bas: int = d.aventure.carnet[boss].recolte
	var haut := 1000
	while haut - bas > 1:
		var milieu := (bas + haut) / 2
		d.aventure.carnet[boss].recolte = milieu
		var suite := Partie.new()
		sans_chance(suite)
		suite.depuis_dict(d)
		if suite.aventure.carnet.carte(numero).record_recolte == milieu:
			bas = milieu
		else:
			haut = milieu
	return bas


func test_record_borne_par_le_meilleur_trio_et_les_seules_pieces_fabriquees() -> void:
	var p := _neuve()
	_premiere_victoire(p)
	verifier(p._attaques_gisement().attaques.is_empty(), "aucune attaque de gisement au départ")
	var sans_piece := _meilleur_trio(p, 1)
	verifier(sans_piece < int(p.aventure.niveaux[0].seuil_recolte), "pas de tampon de récolte sans renfort")
	verifier_egal(_plus_grand_record_relu(p, 1), sans_piece, "aucun panier fabriqué, trois Mons distincts")
	# Un seul panier sert à un seul Mon : les deux autres gardent leur force nue.
	p.atelier.ajouter_piece("panier", 2)
	var un_panier := _meilleur_trio(p, 1)
	verifier(un_panier > sans_piece, "le panier fabriqué compte")
	verifier_egal(_plus_grand_record_relu(p, 1), un_panier, "un panier pour le meilleur des trois")


## Relire d'abord la sauvegarde de la victoire telle quelle. Seule la deuxième
## lecture ajoute une unité, à temps, collection et équipement identiques.
func _verifier_limite(p: Partie, numero: int, maximum: int) -> void:
	var d := p.vers_dict()
	var boss: String = p.aventure.niveaux[numero - 1].boss
	var joue: int = p.aventure.dernier_gain.recolte_parcours
	verifier_egal([joue, d.aventure.carnet[boss].recolte], [maximum, maximum],
		"récolte versée et enregistrée carte %d" % numero)
	for prise: int in [maximum, maximum + 1]:
		if prise > maximum:
			d.aventure.carnet[boss].recolte = prise
		var suite := Partie.new()
		sans_chance(suite)
		suite.depuis_dict(d)
		var relu: int = suite.aventure.carnet.carte(numero).record_recolte
		verifier_egal(relu, maximum if prise == maximum else 0, "carte %d, récolte de %d" % [numero, prise])
		print("CARNET carte %d, joué %d, sauvegarde %d, relu %d" % [numero, joue, d.aventure.carnet[boss].recolte, relu])


func test_record_joue_en_tenue_complete_sans_cumuler_gants_et_panier() -> void:
	var p := _neuve()
	var etat := p.vers_dict()
	for c: Dictionary in etat.creatures:
		c.espece = "bricolin"
		c.niveau = 4
		c.priorite = "recolte"
		c.potentiel.mine = 0
		c.potentiel.ferme = 0
	p.depuis_dict(etat)
	for id: String in p.ressources:
		p.ressources[id] = 1000.0
	var carte := p.aventure.niveau_debloque
	for nom: String in ["panier", "brassard", "casque"]:
		for uid: int in p.aventuriers:
			verifier(p.fabriquer(nom), "commande de " + nom)
		p.avancer(3 * p.atelier.recettes[nom].secondes, false)
	for uid: int in p.aventuriers:
		verifier(p.equiper(uid, uid) and p.equiper(uid, uid + 3) and p.equiper(uid, uid + 6), "tenue complète")
	# Trois forces de 13. Le casque renforce la mine, le panier toutes les récoltes.
	var limites := p._attaques_gisement()
	var panier: float = p.atelier.recettes.panier.bonus
	var mine := 39.0 * (1.0 + panier) * (1.0 + float(p.atelier.recettes.casque.bonus))
	var ferme := 39.0 * (1.0 + panier)
	verifier(is_equal_approx(limites.trio_max.mine, mine), "trois casques et trois paniers")
	verifier(is_equal_approx(limites.trio_max.ferme, ferme), "panier seul à la ferme")
	var maximum := p.aventure.butin(1, mine) + p.aventure.butin(3, ferme)
	var mesure := _tour(p, 1)
	verifier_egal(mesure[1], maximum, "deux gisements avec un bonus par effet")
	_verifier_limite(p, 1, maximum)
	# Les gants T3 se fabriquent sur une copie : à la ferme, la meilleure pièce de main
	# l'emporte sur le panier sans s'y multiplier, et le record déjà joué reste valide.
	var gantee := Partie.new()
	sans_chance(gantee)
	gantee.depuis_dict(p.vers_dict())
	gantee.aventure.niveau_debloque = 10
	for uid: int in gantee.aventuriers:
		verifier(gantee.fabriquer("gants"), "commande de gants")
	gantee.avancer(3 * gantee.atelier.recettes.gants.secondes, false)
	gantee.aventure.niveau_debloque = carte
	verifier(is_equal_approx(gantee._attaques_gisement().trio_max.ferme, 39 * (1.0 + gantee.atelier.recettes.gants.bonus)), "pas de gants par-dessus un panier")
	var relue := Partie.new()
	sans_chance(relue)
	relue.depuis_dict(gantee.vers_dict())
	verifier_egal(relue.aventure.carnet.carte(1).record_recolte, maximum, "record gardé avec des gants T3 en plus")
	# Ancien calcul de cette même tenue : 39 × 1,6 × 1,5 à la mine et 39 × 1,6 à la ferme, soit 30 + 23.
	var historique := p.vers_dict()
	historique.erase("bonus_historiques")
	historique.aventure.carnet.tricopaga.recolte = 53
	relue.depuis_dict(historique)
	verifier_egal(_reprise(relue).aventure.carnet.carte(1).record_recolte, 53, "ancien record relu deux fois")
	historique.aventure.carnet.tricopaga.recolte = 54
	relue.depuis_dict(historique)
	verifier_egal(relue.aventure.carnet.carte(1).record_recolte, 0, "une unité de trop même à l'ancien tarif")
	var incomplet := historique
	incomplet.aventure.carnet.tricopaga.recolte = 53
	var casque: Dictionary = incomplet.atelier.pieces.pop_at(8)
	casque.reste = p.atelier.UNITES_PAR_SECONDE
	incomplet.atelier.file.append(casque)
	p.depuis_dict(incomplet)
	verifier_egal(p.aventure.carnet.carte(1).record_recolte, 0, "un casque en fabrication ne peut justifier le record")


func test_un_seul_panier_et_un_seul_casque_meme_avec_trois_attaques() -> void:
	var p := _neuve()
	for nom: String in p.ressources:
		p.ressources[nom] = 100.0
	for nom: String in ["panier", "casque", "brassard"]:
		verifier(p.fabriquer(nom), "une seule pièce " + nom)
	p.avancer(45, false)
	var trio: Array[int] = []
	for i: int in 3:
		# Les trois artisans plus forts ne peuvent pas déclencher ces attaques.
		var artisan := p.ajouter_creature("bricolin", 30, 0, "capture")
		artisan.potentiel.mine = 100
		artisan.potentiel.ferme = 100
		var mineur := p.ajouter_creature("escarwagon", 19, 0, "capture")
		mineur.potentiel.mine = 0
		mineur.potentiel.ferme = 0
		p.competences.reinitialiser(mineur)
		for rang: int in 10:
			verifier(p.competences.placer(mineur, "escarwagon_a2"), "attaque de gisement")
		for rang: int in 3:
			verifier(p.competences.placer(mineur, "escarwagon_p2"), "récolte")
		verifier(p.choisir_priorite(mineur.uid, "recolte"), "priorité")
		trio.append(mineur.uid)
	for id: int in [1, 2, 3]:
		verifier(p.equiper(trio[0], id), "un seul mineur équipé")
	verifier(p.choisir_aventuriers(trio), "trio de mineurs")
	var mesure := _tour(p, 1)
	var a := p.aventure
	verifier_egal(mesure[1], _prises_du_trio(p, 1) + 30, "deux gisements et trois attaques de 10")
	verifier_egal(a._deux_coups(a.niveaux[0], [1, 3], p._attaques_gisement(), 30), mesure[1],
		"un coup par filon, une seule tenue pour les trois attaquants")
	# Le carnet conserve le meilleur de tous les tours, même avec davantage
	# de coups. Au niveau maximal, le trio atteint aussi cette borne générale.
	var plafond := p._niveau_max()
	for uid: int in trio:
		var mon := p.trouver(uid)
		for niveau: int in range(mon.niveau, plafond):
			p.gagner_xp(mon, p.xp_pour_niveau(mon.niveau))
		verifier_egal(mon.niveau, plafond, "niveau du second tour")
	verifier(a.choisir_carte(1), "retour à la Mine")
	_tour(p, 1)
	_verifier_limite(p, 1, _prises_du_trio(p, 1) + 30)


func test_borne_avec_deux_bonus_par_effet_et_une_seule_tenue() -> void:
	var p := _neuve()
	for nom: String in ["panier", "sacoche", "casque", "bottes"]:
		p.atelier.ajouter_piece(nom, 0)
	var recolte := 1.0 + p.atelier.bonus_piece(1) + p.atelier.bonus_piece(2)
	var mine := 1.0 + p.atelier.bonus_piece(3) + p.atelier.bonus_piece(4)
	var facteurs: Dictionary = p._attaques_gisement().facteurs
	verifier(is_equal_approx(facteurs.mine[0], recolte * mine), "deux effets, quatre pièces")
	verifier(is_equal_approx(facteurs.ferme[0], recolte), "pas de bonus minier à la ferme")
	verifier_egal(facteurs.mine.slice(1), [1.0, 1.0], "aucune pièce dupliquée")


func _prises_du_trio(p: Partie, numero: int, filons: Array = [1, 3]) -> int:
	var fiche: Dictionary = p.aventure.niveaux[numero - 1]
	var brut := 0
	for index: int in filons:
		var poste: String = fiche.postes[index >> 1]
		var force := 0.0
		for uid: int in p.aventuriers:
			force += p.forces_aventure(p.trouver(uid))[poste]
		brut += p.aventure._prise(fiche, index, force)
	return brut


## Les tests de borne isolent la tenue une fois les dix cartes ouvertes.
func _cartes_ouvertes() -> Partie:
	var p := _neuve()
	# Les deux records historiques identifient les paniers par les numéros 1 à 4.
	p.butin_actif = false
	for mon: Dictionary in p.creatures:
		for niveau: int in range(1, 10):
			p.gagner_xp(mon, p.xp_pour_niveau(niveau))
	for numero: int in range(1, 11):
		_tour(p, numero)
	return p


func test_records_atteints_avec_trois_paniers_et_refus_de_l_unite_suivante() -> void:
	var p := _cartes_ouvertes()
	# Rejouer les caractéristiques du record historique avec quatre Mons locaux.
	# La vente d'une apparence ne doit plus modifier la borne du carnet.
	var cas := Marche.new()
	for id: int in range(1, 5):
		cas.faux.inventaire.append(cas._item(id, "escarwagon" if id <= 2 else "poelpe", 3))
		verifier(p.fabriquer("panier"), "panier payé avec les gains de la campagne")
	p.avancer(60, false)
	verifier(cas.service.brancher_steam(cas.faux, Marche.Faux.APP_DU_JEU), "inventaire simulé")
	cas.faux.run_callbacks()
	verifier(p.steam.synchroniser(p, cas.service), "quatre rares après la victoire sur leur boss")
	var equipe: Array[int] = [0, 0, 0, 0]
	verifier_egal(p.steam.fiches().size(), 4, "quatre instances distinctes")
	for aspect: Dictionary in p.steam.fiches():
		var mon := p.ajouter_creature(aspect.espece, 1, 0, "boss")
		mon.potentiel = p.Caracteristiques.shiny(mon.espece, 3, p.metier(mon), p.reglages.rares.garanties)
		p.gagner_xp(mon, 1000000)
		var avant := p.stats(mon)
		verifier(p.steam.porter(p, aspect.uid, mon.uid), "apparence sur un porteur local")
		verifier_egal(p.stats(mon), avant, "aucun apport du marché")
		var id := int(aspect.objet_steam)
		verifier(p.choisir_priorite(mon.uid, "recolte") and p.equiper(mon.uid, id), "panier équipé")
		equipe[id - 1] = mon.uid
	var records := {}
	for numero: int in [1, 3]:
		verifier(p.choisir_aventuriers(equipe.slice(0, 3) if numero == 1 else equipe.slice(1)), "trio de récolte")
		var maximum := _prises_du_trio(p, numero) + 30
		records[numero] = maximum
		verifier(p.aventure.choisir_carte(numero), "retour à la carte %d" % numero)
		var a := p.aventure
		p.avancer(a.repos + 6, true)
		var premier: int = a.dernier_gain.obtenu
		verifier_egal([a.etape, premier], [2, _prises_du_trio(p, numero, [1])], "premier filon en un coup")
		var mesure := _terminer(p, numero, 6, premier)
		verifier_egal(mesure[1] - premier, _prises_du_trio(p, numero, [3]) + 30, "second filon et trois attaques")
		_verifier_limite(p, numero, maximum)
	# Une sauvegarde antérieure ne contenait que les quatre fiches Steam pour ces auteurs.
	var historique := p.vers_dict()
	historique.erase("bonus_historiques")
	historique.aventure.carnet.tricopaga.recolte = 108
	historique.aventure.carnet.ornisoc.recolte = 126
	for i: int in equipe.size():
		var ancien: Dictionary = historique.creatures.pop_back()
		historique.steam.suivi[3 - i].erase("porteur")
		historique.steam.suivi[3 - i].merge(ancien)
	historique.steam.victoires[str(cas.faux.mon_id)] = p.aventure.boss_vaincus.keys()
	var migree := Partie.new()
	migree.depuis_dict(historique)
	verifier_egal(migree.creatures.size(), p.creatures.size() - 4, "aucun porteur Steam à la migration")
	verifier_egal([migree.aventure.carnet.carte(1).record_recolte, migree.aventure.carnet.carte(3).record_recolte],
		[108, 126], "les records historiques survivent aussi sans les anciens porteurs")
	# La seconde lecture vide confirme les ventes.
	cas.faux.inventaire.clear()
	cas._lecture()
	p.steam.synchroniser(p, cas.service)
	cas.service._process(4.0)
	cas.faux.run_callbacks()
	p.steam.synchroniser(p, cas.service)
	cas.service.free()
	echecs.append_array(cas.echecs)
	verifier(p.steam.fiches().is_empty(), "vente confirmée")
	var apres := _reprise(p).aventure.carnet
	verifier_egal([apres.carte(1).record_recolte, apres.carte(3).record_recolte], [records[1], records[3]],
		"les records restent après la vente des quatre rares")
	var faux := p.vers_dict()
	faux.aventure.carnet.tricopaga.recolte = records[1] + 1
	faux.aventure.carnet.ornisoc.recolte = records[3] + 1
	p.depuis_dict(faux)
	verifier_egal([p.aventure.carnet.carte(1).record_recolte, p.aventure.carnet.carte(3).record_recolte],
		[0, 0], "une vente ne relève pas les deux bornes")


func test_record_de_la_forge_avec_releve_au_dernier_coup() -> void:
	var p := _cartes_ouvertes()
	# Bricolin peut battre le rendement des mineurs à l'atelier mais ne charge aucune attaque.
	p.gagner_xp(p.trouver(p.aventure.boss_vaincus.bricolin), 1000000)
	var titulaires: Array[int] = []
	var releve: Array[int] = []
	for i: int in 3:
		verifier(p.fabriquer("panier"), "fabrication du panier")
	p.avancer(45, false)
	for i: int in 3:
		var fort := p.ajouter_creature("escarwagon", 30, 0, "capture")
		fort.potentiel.atelier = 100
		titulaires.append(fort.uid)
		verifier(p.choisir_priorite(fort.uid, "recolte") and p.equiper(fort.uid, i + 1), "spécialiste équipé")
		var faible := p.ajouter_creature("escarwagon", 10, 0, "capture")
		faible.potentiel.mine = 0
		releve.append(faible.uid)
		verifier(p.choisir_priorite(faible.uid, "combat"), "priorité combat")
		p.competences.reinitialiser(faible)
		for rang: int in 9:
			verifier(p.competences.placer(faible, "escarwagon_a2"), "rang de la relève")
	var a := p.aventure
	verifier(p.choisir_aventuriers(titulaires) and a.choisir_carte(2), "départ à la Forge")
	p.avancer(a.repos + 9, true)
	var premier := _prises_du_trio(p, 2, [1])
	verifier_egal([a.etape, a.vers_dict().recolte_parcours], [3, premier], "premier filon en un coup")
	verifier(p.choisir_aventuriers(releve), "changement de trio")
	p.avancer(3, true)
	for uid: int in releve:
		var mon := p.trouver(uid)
		p.gagner_xp(mon, p.xp_pour_niveau(10))
		verifier(p.competences.placer(mon, "escarwagon_a2"), "dixième rang au niveau 11")
	p.avancer(3, true)
	verifier_egal([a.restant, a.vers_dict().bonus_gisement], [1, 30], "21 puis 23 dégâts sur 45 PV")
	verifier(p.choisir_aventuriers(titulaires), "retour des trois attaques chargées au premier filon")
	p.avancer(6, true)
	_verifier_limite(p, 2, premier + 7 + 60) # Second filon bridé et six attaques de 10.


func test_refus_des_chronos_tronques_des_gisements_impossibles_et_des_faux_bilans() -> void:
	var temps := _premiere_victoire(_neuve())
	var avant := temps - 1
	var p := _neuve()
	p.avancer(avant, true)
	var etat := p.vers_dict()
	verifier_egal([etat.aventure.etape, etat.aventure.temps_parcours, etat.aventure.recolte_parcours],
		[4, avant, 26], "deux gisements avant la dernière seconde")
	# 17 s laisseraient un seul coup de boss, alors que le trio a déjà subi plusieurs ripostes.
	for valeur: Array in [[2, 26], [17, 26], [avant, 0], [avant, 9999], [avant + 0.5, 26],
			[null, 26], [avant, "26"]]:
		var suspect := etat.duplicate(true)
		suspect.aventure.temps_parcours = valeur[0]
		suspect.aventure.recolte_parcours = valeur[1]
		var suite := Partie.new()
		sans_chance(suite)
		suite.depuis_dict(suspect)
		suite.avancer(1.0, true)
		var fiche := suite.aventure.carnet.carte(1)
		verifier_egal([suite.aventure.dernier_gain.capture, fiche.boss], [true, true], "capture conservée malgré le rejet")
		verifier_egal([fiche.tampons, fiche.record_secondes, fiche.record_recolte], [1, 0, 0],
			"prise valable, parcours rejeté " + str(valeur))
	p.avancer(1.0, true)
	var sauvegarde := p.vers_dict()
	var record: Dictionary = sauvegarde.aventure.carnet.tricopaga
	verifier_egal([record.secondes, record.recolte], [temps, 26], "victoire intacte à la seconde attendue")
	sauvegarde.aventure.carnet.capioche = {"secondes": 21, "recolte": 65}
	sauvegarde.aventure.dernier_gain.nouveaux_tampons.append("vitesse")
	verifier_egal(p.aventure.dernier_gain.nouveaux_tampons, ["boss"], "le bilan sauvegardé ne partage pas sa liste")
	for valeur: Array in [[3, 26], [16, 26], [450, 26], [temps, 9999], [-1, 26], [temps, 0], ["15", 26],
			[temps - 1, 26]]:
		sauvegarde.aventure.carnet.tricopaga = {"secondes": valeur[0], "recolte": valeur[1]}
		p.depuis_dict(sauvegarde)
		verifier_egal([p.aventure.carnet.total(), p.aventure.carnet.vers_dict()], [1, {}],
			"ni entrée sans boss ni bilan rejoué ni record impossible " + str(valeur))


func test_trois_tampons_un_seul_tirage_par_victoire_et_aucun_par_apercu() -> void:
	var temps := _premiere_victoire(_neuve())
	var cas := Marche.new()
	cas._ouvrir()
	var p := cas.jeu.partie
	sans_chance(p)
	var a := p.aventure
	# Même course, seuils au point près pour isoler l'effet des trois tampons simultanés.
	a.niveaux[0].seuil_secondes = temps
	a.niveaux[0].seuil_recolte = 26
	p.prevoir_cartes()
	verifier_egal(cas.faux.nombre_appels("triggerItemDrop"), 0, "aucun tirage de prévision")
	verifier(a.choisir_carte(1), "deux victoires sur la même carte")
	for tour: int in 2:
		var mesure := _tour(p, 1)
		cas.faux.run_callbacks()
		var gain := a.dernier_gain
		verifier_egal([a.boss_vaincus.has("tricopaga"), gain.capture], [true, tour == 0], "une seule capture")
		if tour == 0:
			verifier_egal(mesure, [temps, 26], "les deux seuils atteints exactement au premier tour")
		verifier_egal(gain.nouveaux_tampons, ["boss", "vitesse", "recolte"] if tour == 0 else [],
			"trois tampons à la première victoire seulement")
		p.victoire_boss.emit(gain.espece, gain.id_rencontre, {})
		p.prevoir_aventure()
		verifier_egal([cas.faux.nombre_appels("triggerItemDrop"), a.carnet.total(), p.creatures.size()],
			[tour + 1, 3, 4], "une demande par victoire jouée, indépendamment des tampons")
		var copie := Partie.new()
		sans_chance(copie)
		copie.aventure.niveaux[0] = a.niveaux[0].duplicate(true)
		copie.depuis_dict(Partie.lire_json(cas.chemin))
		verifier_egal(copie.aventure.carnet.carte(1), a.carnet.carte(1), "sauvegarde immédiate au signal de victoire")
	cas._fermer()
	echecs.append_array(cas.echecs)
