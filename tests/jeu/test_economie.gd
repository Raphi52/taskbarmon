## Huit heures de jeu ouvert, sans achat, clic ni matériel ajouté ou retiré par le test.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const HEURE := 3600

var temps := 0
var eclosion := 0


func _arrivee(_creature: Dictionary, origine: String) -> void:
	if origine == "eclosion" and eclosion == 0:
		eclosion = temps


func _equipee() -> int:
	# La même partie, avec trois brassards communs payés sur le premier retour.
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	DepartTrio.nouvelle(p)
	p.sauvage_apparue.connect(p.tenter_capture)
	sans_chance(p)
	var debut := p.duree_parcours()
	p.avancer(debut, true)
	for uid: int in p.aventuriers:
		verifier(p.fabriquer("brassard"), "brassard financé par le premier boss")
	var fabrication := int(p.atelier.recettes.brassard.secondes) * p.aventuriers.size()
	p.avancer(fabrication, true)
	var disponibles := p.atelier.pieces.keys().filter(func(id: int) -> bool: return p.atelier.pieces[id] == "brassard")
	for uid: int in p.aventuriers:
		verifier(p.equiper(uid, disponibles.pop_front()), "brassard équipé")
	for seconde: int in range(debut + fabrication + 1, 8 * HEURE + 1):
		p.avancer(1.0, true)
		if p.aventure.boss_vaincus.size() == 10:
			return seconde
	return 0


func _experience(p: Partie, mon: Dictionary) -> float:
	var total: float = mon.xp
	for niveau: int in range(1, mon.niveau):
		total += p.xp_pour_niveau(niveau)
	return total


func test_xp_par_heure_a_bonus_egaux() -> void:
	for niveau: int in [1, 25]:
		var p := Partie.new()
		p.hasard.seed = 13
		p.hasard_butin.seed = 13
		DepartTrio.nouvelle(p)
		for mon: Dictionary in p.creatures:
			for n: int in range(1, niveau):
				p.gagner_xp(mon, p.xp_pour_niveau(n))
		var heros := p.trouver(1)
		var mineur := p.ajouter_creature(heros.espece, niveau, 0, "capture")
		verifier_egal(mineur.poste, "mine", "même espèce au travail")
		verifier_egal(p.competences.bonus(heros).xp, 0, "sans passif d'XP d'aventure")
		var avant := _experience(p, heros)
		p.avancer(HEURE, true)
		var aventure := _experience(p, heros) - avant
		var travail := _experience(p, mineur) - avant
		var rapport := aventure / travail
		print("XP niveau %d sur une heure : aventure %.2f travail %.2f rapport %.2f" % [niveau, aventure, travail, rapport])
		verifier(absf(travail - p.reglages.travail.xp_par_heure) < 0.001, "une heure au poste")
		verifier(rapport >= 2.0 and rapport <= 5.0, "avantage mesuré sans emballement à haut niveau")


func test_cadence_limite_et_qualites_sur_les_dix_cartes() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var a := p.aventure
	var regles := a.regles_butin
	# Borne du meilleur trio possible, un seul coup par étape puis le repos réel.
	var tour := p.prevoir_aventure()
	var cycle_min: int = a.etapes.size() * a.secondes_par_coup + tour.repos
	var pieces_par_tour := 0.0
	for etape: Dictionary in a.etapes:
		if etape.type in ["ennemi", "boss"]:
			pieces_par_tour += float(regles["chance_piece_" + etape.type])
	var debit := HEURE * pieces_par_tour / cycle_min
	verifier(debit > 0 and debit <= 8.0, "huit pièces/h au plus en espérance, même à cadence maximale")
	verifier(regles.chance_piece_boss > regles.chance_piece_ennemi and regles.chance_piece_ennemi > 0, "deux sources, avantage au boss")
	verifier_egal(regles.qualites_par_carte.size(), a.niveaux.size(), "une distribution par carte")
	for numero: int in range(1, a.niveaux.size() + 1):
		var poids: Array = regles.qualites_par_carte[numero - 1]
		verifier_egal(poids.size(), p.atelier.qualites.size(), "une probabilité par qualité")
		verifier_egal(poids.reduce(func(s: float, v: float) -> float: return s + v, 0.0), 100.0, "distribution complète")
		verifier(poids[0] >= 50 and poids[-1] <= 1, "fabrication et fusion utiles même carte %d" % numero)
		if numero >= 8:
			print("CADENCE carte %d : %d s minimum, %.2f pièces/h, %.2f légendaire(s) attendue(s) en 8 h" % [
				numero, cycle_min, debit, 8 * debit * poids[-1] / 100.0])


func test_huit_heures_en_jeu_ouvert() -> void:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	verifier(p.butin_actif, "le butin est actif sur une partie neuve")
	DepartTrio.nouvelle(p)
	p.sauvage_apparue.connect(p.tenter_capture)
	p.creature_ajoutee.connect(_arrivee)
	var bouloche := p.trouver(p.aventuriers[0])
	var dix_boss := 0
	var carnet := 0
	var niveau_dix := 0
	var boss_une_heure := 0
	var captures: Array[int] = []
	for seconde: int in range(1, 8 * HEURE + 1):
		temps = seconde
		p.avancer(1.0, true)
		if p.aventure.boss_vaincus.size() > captures.size():
			captures.append(temps)
		if dix_boss == 0 and p.aventure.boss_vaincus.size() == 10:
			dix_boss = temps
		if carnet == 0 and p.aventure.carnet.total() == 30:
			carnet = temps
		if niveau_dix == 0 and bouloche.niveau >= 10:
			niveau_dix = temps
			verifier_egal(bouloche.stade, 2, "Bouloche évolue au niveau 10")
		if temps == HEURE:
			boss_une_heure = p.aventure.boss_vaincus.size()
	var pieces := p.atelier.pieces.size()
	print("BOSS secondes des dix premières victoires ", captures)
	if captures.size() == 10:
		var attente := captures[9] - captures[8]
		print("PIC sans clic : %d s entre les deux dernières victoires" % attente)
		for i: int in range(1, captures.size()):
			var delai := captures[i] - captures[i - 1]
			verifier(delai > 0 and delai <= 600, "boss %d → %d en %d s, dix minutes au plus" % [i, i + 1, delai])
	var legendaires := 0
	for id: int in p.atelier.pieces:
		if p.atelier.rang(id) == p.atelier.qualites.size() - 1:
			legendaires += 1
	print("ECONOMIE 8 h (secondes, 0 si non atteint) : éclosion=%d, boss à 1 h=%d, boss à 8 h=%d, dix boss=%d, carnet=%d, niveau 10=%d, pièces=%d, légendaires=%d" % [
		eclosion, boss_une_heure, p.aventure.boss_vaincus.size(), dix_boss, carnet, niveau_dix, pieces, legendaires])
	verifier(eclosion > 0 and boss_une_heure > 0, "la couveuse et l'aventure progressent sans clic")
	verifier(dix_boss == 0 or dix_boss > eclosion, "la première éclosion précède la fin de la campagne")
	verifier(carnet == 0 or (dix_boss > 0 and carnet > dix_boss), "le carnet prolonge la campagne")
	verifier(niveau_dix > HEURE and niveau_dix < dix_boss, "évolution après la première heure et avant la fin des boss")
	verifier(pieces > 0 and pieces <= 8 * 8, "le butin complète l'atelier sans dépasser huit pièces par heure en moyenne")
	verifier(legendaires <= 2, "le légendaire reste exceptionnel en huit heures")
	verifier(dix_boss > 0 and carnet > dix_boss and niveau_dix > 0, "campagne et carnet terminés sans clic en huit heures")
	verifier(not captures.is_empty() and captures[0] < 60, "premier boss dès la première minute")
	for nom: String in p.aventure.essences():
		verifier(p.ressources[nom] > 0, "Essences gagnées dans chaque biome")
	var equipee := _equipee()
	print("AVANTAGE dix boss : %d s sans équipement, %d s avec trois brassards" % [dix_boss, equipee])
	verifier(equipee > 0 and equipee <= 0.8 * dix_boss, "trois brassards font gagner au moins 20 % du temps")


func test_festin_sans_avance_gratuite_et_derniere_seconde_payee() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.activer_festin(true)
	var cout := Partie._quantite(p.carburant.plats_par_heure(1) / 3600.0)
	p.ressources.plats = cout - 1.0 / Partie.PRECISION
	var avant: float = p.ressources.plats
	verifier(not p.festin_actif() and p.consommation_par_heure().is_empty(), "pas de Festin à crédit")
	p.avancer(5.0, true)
	verifier_egal(p.ressources.plats, avant, "le solde insuffisant reste disponible")
	p.ressources.plats = cout
	verifier(p.festin_actif(), "reprise au coût exact")
	var facteur := p.facteur_xp()
	p.avancer(1.0, true)
	verifier_egal(p.trouver(1).xp, Partie._quantite(0.2 * facteur), "le coup décisif utilise la dernière seconde payée")
	verifier_egal([p.ressources.plats, p.festin_actif()], [0.0, false], "pause après paiement")


func test_surchauffe_suspendue_et_reprise_sur_toutes_les_places() -> void:
	for places: int in [1, 2]:
		var p := Partie.new()
		DepartTrio.nouvelle(p)
		if places == 2:
			for nom: String in p.cout_couveuse_2():
				p.ressources[nom] = p.cout_couveuse_2()[nom]
			verifier(p.debloquer_couveuse_2(), "deuxième place payée")
		for i: int in places:
			p.oeufs[i] = {"espece": "bouloche", "duree": 10800.0, "avancement": 0.0}
		verifier(p.choisir_surchauffe(3), "surchauffe maximale")
		var cout := p.carburant.cout_surchauffe_par_heure()
		var normal := p._vitesse_couveuse(true)
		for actif: bool in [true, false, true]:
			for nom: String in cout:
				p.ressources[nom] = Partie._quantite(cout[nom] * places / 3600.0)
			if not actif:
				p.ressources.outils -= 1.0 / Partie.PRECISION
			var avant := p.ressources.duplicate()
			var progression: float = p.oeuf.avancement
			var conso := p.consommation_par_heure()
			var nets: Dictionary = p.prevoir_aventure().revenus
			var vitesse := normal * (p.carburant.vitesse_surchauffe() if actif else 1.0)
			verifier_egal(p._vitesse_annoncee(true), vitesse, "vitesse payable")
			p.avancer(1.0, true)
			for o: Dictionary in p.oeufs:
				verifier_egal(o.avancement - progression, vitesse, "vitesse jouée sur chaque place")
			for nom: String in cout:
				var taux: float = cout[nom] * places if actif else 0.0
				verifier_egal(conso.get(nom, 0), taux, "coût affiché " + nom)
				verifier_egal(p.ressources[nom], 0.0 if actif else avant[nom], "paiement indivisible " + nom)
				for poste: Dictionary in p.postes():
					if poste.ressource == nom:
						verifier_egal(nets[poste.id], -taux, "débit net sans travailleur " + poste.id)
