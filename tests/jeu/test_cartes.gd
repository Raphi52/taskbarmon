## Les chronos comptent les secondes de Partie, du premier ennemi à la fin du repos.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 43
	DepartTrio.nouvelle(p)
	return p


func test_dix_destinations_deux_gisements_et_quatre_specialites() -> void:
	var a := _neuve().aventure
	var noms := {}
	var dominantes := {}
	var abondances := {}
	var boss: Array[String] = []
	for fiche: Dictionary in a.niveaux:
		boss.append(fiche.boss)
		var nom: String = fiche.get("nom", "")
		if nom != "":
			noms[nom] = true
		var richesse: Dictionary = fiche.get("richesse", {})
		if richesse.size() != 2 or not richesse.has_all(fiche.postes):
			verifier(false, "richesse des deux gisements de " + fiche.boss)
			continue
		var premier: float = richesse[fiche.postes[0]]
		var second: float = richesse[fiche.postes[1]]
		verifier(minf(premier, second) > 0 and premier != second, "une dominante et un appoint")
		dominantes[fiche.postes[0 if premier > second else 1]] = true
		abondances[[premier, second]] = true
	verifier_egal(boss, ["tricopaga", "capioche", "ornisoc", "poelpe", "escarwagon",
		"ratelou", "bricolin", "baobo", "patatou", "bouloche"], "mêmes boss, même ordre")
	verifier_egal([noms.size(), abondances.size(), dominantes.size()], [10, 10, 4], "dix identités et les quatre postes")


func test_un_renfort_a_la_derniere_seconde_ne_revalorise_pas_le_gisement() -> void:
	var p := _neuve()
	var normal: int = p.prevoir_aventure().gains[1].obtenu
	p.avancer(11.0, true)
	verifier(p.aventure.etape == 1 and p.aventure.restant < p.aventure.cible.total, "filon déjà travaillé")
	for uid: int in p.aventuriers:
		p.choisir_priorite(uid, "recolte")
	verifier(p.prevoir_aventure().gains[1].obtenu > normal, "le prochain filon rapportera davantage")
	p.avancer(1.0, true)
	verifier_egal([p.aventure.dernier_gain.obtenu, p.ressources.minerai], [normal, 1.0 + normal],
		"aucun bonus rétroactif sur les coups déjà portés")


## Le chrono s'arrête sur le vrai repos. Jamais de durée ni de gain injectés depuis l'aperçu.
func _mesurer(p: Partie, carte: Dictionary) -> Dictionary:
	var a := p.aventure
	verifier_egal([a.niveau, a.etape, a.repos], [carte.numero, 0, 0], "même ligne de départ")
	var secondes := 0
	var sequence: Array[String] = []
	var prises := {}
	var filons := {}
	var vie_min := a.vie_max
	while a.repos == 0 and secondes < 600:
		var id := a.id_rencontre
		p.avancer(1.0, true)
		secondes += 1
		if a.id_rencontre == id:
			continue
		var gain := a.dernier_gain
		var attendu: Dictionary = carte.gains[sequence.size()]
		var nom := p.ressource_du_poste(gain.poste)
		sequence.append(gain.type)
		prises[nom] = float(prises.get(nom, 0.0)) + gain.credite
		if gain.type == "ressource":
			filons[nom] = gain.credite
		vie_min = mini(vie_min, gain.vie)
		verifier_egal([gain.type, nom, gain.obtenu, gain.credite, gain.quantite, secondes, gain.defaite],
			[attendu.type, attendu.ressource, attendu.obtenu, attendu.credite, attendu.quantite, attendu.seconde,
			attendu.defaite], "carte %d étape %d, gain et instant réels" % [carte.numero, sequence.size()])
	verifier_egal([vie_min, a.repos, a.dernier_gain.defaite], [carte.vie_min, carte.repos, carte.defaite], "risque et repos")
	if not a.dernier_gain.defaite:
		verifier_egal(sequence, ["ennemi", "ressource", "ennemi", "ressource", "boss"], "ordre conservé")
		verifier_egal(secondes, carte.duree, "temps actif")
	while a.repos > 0:
		p.avancer(1.0, true)
		secondes += 1
	verifier_egal(secondes, carte.cycle, "temps de boucle, repos compris")
	for nom: String in p.ressources:
		var gain: float = prises.get(nom, 0.0)
		verifier_egal([gain, gain * 60.0 / secondes], [carte.credite[nom], carte.par_minute[nom]], "rendement de " + nom)
	return {"secondes": secondes, "filons": filons, "prises": prises, "vie_min": vie_min}


## Comparaison sans équipement porté, après paiement de Mine 2. Le même trio et les mêmes
## résidents sont restaurés avant chaque essai. Les replis comptent dans le délai.
func _chrono_mine(depart: Dictionary, numero: int, recolteurs: int) -> Dictionary:
	var p := Partie.new()
	p.depuis_dict(depart)
	verifier(p.aventure.choisir_carte(numero), "carte ouverte")
	for i: int in p.aventuriers.size():
		var uid := p.aventuriers[i]
		verifier(p.choisir_priorite(uid, "recolte" if i < recolteurs else "combat"), "priorité")
		verifier_egal(p.trouver(uid).poste, "", "pas de second emploi")
	var offre := p.village.amelioration("mine")
	var cout: int = offre.cout.minerai
	var chrono := Partie.new()
	chrono.depuis_dict(p.vers_dict())
	var attendu := {}
	for nom: String in p.ressources:
		attendu[nom] = roundi(p.ressources[nom] * Partie.PRECISION)
	p.butin_obtenu.connect(func(gain: Dictionary) -> void:
		attendu[gain.essence] += gain.essences * Partie.PRECISION)
	var tour := _mesurer(p, p.prevoir_cartes().cartes[numero])
	# Recompter seconde par seconde le travail des résidents, y compris les
	# changements de niveau et l'arrivée éventuelle d'un boss au village.
	for nom: String in p.ressources:
		attendu[nom] += roundi(tour.prises.get(nom, 0) * Partie.PRECISION)
	var delai := 0
	for seconde: int in range(1, 901):
		if seconde <= tour.secondes:
			for c: Dictionary in chrono.creatures:
				if not chrono.aventuriers.has(c.uid) and c.poste != "":
					var nom := chrono.ressource_du_poste(c.poste)
					attendu[nom] += roundi(chrono.production_par_seconde(c) * Partie.PRECISION)
		chrono.avancer(1, true)
		if delai == 0 and chrono.peut_payer(offre.cout):
			delai = seconde
			# Payer sur une copie pour ne pas modifier la production du tour mesuré.
			var achat := Partie.new()
			achat.depuis_dict(chrono.vers_dict())
			verifier(achat.ameliorer("mine") and achat.village.niveaux.mine == 3, "vrai palier après la collecte")
			verifier_egal(achat.ressources.minerai, Partie._quantite(chrono.ressources.minerai - cout), "prix exact")
		if delai > 0 and seconde >= tour.secondes:
			break
	verifier(delai > 0, "palier accessible y compris après un repli")
	for nom: String in p.ressources:
		verifier_egal(roundi(p.ressources[nom] * Partie.PRECISION), attendu[nom], "trio + résidents une seule fois " + nom)
	print("CYCLE carte %d équipe %d+%d, %d s, %d PV min, Mine 3 à %d s, trio " % [
		numero, 3 - recolteurs, recolteurs, tour.secondes, tour.vie_min, delai], tour.prises, " avec village ", p.ressources)
	tour.delai = delai
	return tour


## Isoler le niveau de la composition. Les vrais replis et le temps pour y arriver sont mesurés dans test_economie.
func _au_pic() -> Partie:
	var p := _neuve()
	jusqu_au_boss(p, 9)
	p.avancer(p.aventure.repos, true)
	verifier_egal([p.aventuriers, p.creatures.size(), p.aventure.niveau], [[1, 2, 3], 12, 10], "mêmes douze Mons")
	for uid: int in p.aventuriers:
		var mon := p.trouver(uid)
		while mon.niveau < 10:
			p.gagner_xp(mon, p.xp_pour_niveau(mon.niveau) - mon.xp)
		verifier_egal([mon.niveau, mon.stade], [10, 2], "même niveau et même stade au départ")
	return p


func test_une_utilite_par_composition_sur_trois_cartes_a_niveau_identique() -> void:
	var p := _au_pic()
	verifier(p.ameliorer("mine"), "premier palier payé sur les gains du parcours")
	for nom: String in p.ressources:
		p.ressources[nom] = 0.0
	p.ressources.minerai = p.village.amelioration("mine").cout.minerai - 26
	var depart := p.vers_dict()
	var essais := {}
	for numero: int in [1, 3, 10]:
		essais[numero] = {}
		for r: int in [1, 2, 3]:
			essais[numero][r] = _chrono_mine(depart, numero, r)
	var mine: Dictionary = essais[1]
	var baie: Dictionary = essais[3]
	var pic: Dictionary = essais[10]
	verifier(mine[2].delai < mini(mine[1].delai, mine[3].delai), "1+2 finance la Mine plus vite à la Mine de miel")
	verifier(baie[3].delai < mini(baie[1].delai, baie[2].delai) and baie[3].vie_min > 0,
		"trois récolteurs atteignent le palier les premiers à la Baie")
	verifier(pic[1].vie_min > pic[2].vie_min and pic[2].vie_min > 0 and pic[1].secondes < pic[2].secondes,
		"au stade 2, deux combattants gagnent le Pic plus vite et gardent plus de vie")
	verifier(pic[3].vie_min > 0 and pic[3].delai > pic[1].delai and pic[3].prises.minerai > pic[2].prises.minerai
		and pic[2].prises.minerai > pic[1].prises.minerai, "plus de récolteurs augmentent les prises, au prix du temps")


func test_seul_le_potentiel_individuel_change_le_credit_du_meme_filon() -> void:
	var prises: Array[float] = []
	for valeur: int in [0, 100]:
		var p := _neuve()
		p.trouver(1).potentiel.mine = valeur
		var mesure := _mesurer(p, p.prevoir_cartes().cartes[1])
		prises.append(mesure.filons.minerai)
		verifier_egal(p.ressources.minerai, 1.0 + prises[-1], "un minerai de combat puis le filon, sans résident mineur")
	verifier(prises[0] < prises[1], "seule l'aptitude à la mine de Bouloche varie")
	print("POTENTIEL mine 0 puis 100, minerai crédité sur le même filon ", prises)


func test_deux_besoins_inversent_le_choix_des_le_premier_boss() -> void:
	var p := _neuve()
	var debut := p.prevoir_cartes()
	verifier_egal([debut.besoins.mine.carte, debut.besoins.atelier.carte], [1, 0], "aucune carte verrouillée conseillée")
	_mesurer(p, debut.cartes[1])
	verifier(p.ameliorer("mine") and p.ameliorer("ferme"), "deux bâtiments accessibles au premier retour")
	var etat := p.vers_dict()
	var hasard := p.hasard.state
	var projet := p.prevoir_cartes()
	var besoins: Dictionary = projet.besoins
	verifier_egal([besoins.mine.carte, besoins.atelier.carte, besoins.cuisine.carte], [1, 2, 0], "minerai, outils, puis plats")
	for poste: String in besoins:
		var offre := p.village.amelioration(poste)
		var besoin: Dictionary = besoins[poste]
		verifier_egal([besoin.cout, besoin.bonus, besoin.places, besoin.stock],
			[offre.cout, offre.bonus, offre.places, p.ressources[besoin.ressource]], "vraie offre " + poste)
		verifier(is_equal_approx(besoin.manque, offre.cout[besoin.ressource] - besoin.stock), "écart au prix " + poste)
	verifier_egal([p.vers_dict(), p.hasard.state], [etat, hasard], "aucun achat ni jet en consultant")
	var mesures := {}
	for numero: int in [1, 2]:
		var essai := Partie.new()
		essai.depuis_dict(etat)
		verifier(essai.aventure.choisir_carte(numero), "les deux cartes sont ouvertes")
		var mesure := _mesurer(essai, projet.cartes[numero])
		verifier_egal(essai.aventure.niveau, numero, "boucle automatique")
		verifier_egal(essai.aventuriers, [1, 2, 3], "même trio")
		# Deux minutes supplémentaires, prises de niveau et travail du village compris.
		var avant: float = essai.ressources.minerai
		essai.avancer(120.0, true)
		mesure.minerai_120s = essai.ressources.minerai - avant
		mesures[numero] = mesure
		print("CARTES %d, prévu %ds, mesuré " % [numero, projet.cartes[numero].cycle], mesure)
	verifier(mesures[1].filons.minerai > mesures[2].filons.minerai, "meilleur filon de minerai")
	verifier(mesures[1].minerai_120s > mesures[2].minerai_120s, "davantage en deux minutes, village inclus")
	verifier(besoins.mine.par_minute > projet.cartes[2].par_minute.minerai and
		besoins.atelier.par_minute > projet.cartes[1].par_minute.outils, "le conseil suit le débit réel")


func test_deux_cartes_avec_les_memes_ressources_inversent_le_meilleur_rendement() -> void:
	var p := _au_pic()
	verifier_egal(p.aventure.niveau_debloque, 10, "toutes les cartes sont en concurrence")
	# Les deux besoins sont placés à la même distance du prochain palier.
	for nom: String in ["minerai", "recolte"]:
		p.ressources[nom] = 0.0
	var projet := p.prevoir_cartes()
	var mine: int = projet.besoins.mine.carte
	var ferme: int = projet.besoins.ferme.carte
	verifier_egal([mine, ferme], [10, 1], "le Pic pour la mine, les tours courts de la Mine de miel pour la ferme")
	var mesures := {}
	for numero: int in [mine, ferme]:
		var essai := Partie.new()
		essai.depuis_dict(p.vers_dict())
		verifier(essai.aventure.choisir_carte(numero), "les deux cartes sont libres")
		mesures[numero] = _mesurer(essai, projet.cartes[numero])
		print("CARTES deux besoins, choix ", numero, " : ", mesures[numero])
	for poste: String in ["mine", "ferme"]:
		var besoin: Dictionary = projet.besoins[poste]
		var nom: String = besoin.ressource
		var choix: Dictionary = mesures[besoin.carte]
		var autre: Dictionary = mesures[ferme if besoin.carte == mine else mine]
		# Le Pic a les deux plus gros gisements de cette paire. Son tour plus
		# long ne se rentabilise pourtant que pour le minerai.
		verifier(mesures[mine].filons[nom] > mesures[ferme].filons[nom] and mesures[ferme].filons[nom] > 0,
			"volume par gisement distinct du débit de " + nom)
		verifier(choix.prises[nom] * autre.secondes > autre.prises[nom] * choix.secondes, "plus par minute de " + nom)
		for carte: Dictionary in projet.cartes.values():
			verifier(besoin.par_minute >= carte.par_minute[nom], "rendement maximal devant " + carte.nom)


func test_prevision_des_dix_tours_avec_niveaux_et_limites() -> void:
	var p := _neuve()
	p.ressources.minerai = p.reglages.plafond_stock - 1.25
	var premier := p.prevoir_cartes()
	verifier_egal([premier.besoins.mine.manque, premier.besoins.mine.carte], [0.0, 0], "déjà finançable")
	verifier_egal([premier.cartes[1].credite.minerai, premier.cartes[1].gains[1].quantite],
		[1.25, 1], "les prises successives partagent la capacité disponible")
	verifier(p.ameliorer("mine") and p.ameliorer("mine"), "les deux premiers paliers payés")
	# Les paliers 4 à 10 demandent aussi des outils : la mine est portée au niveau maximal.
	p.village.niveaux.mine = p.village.niveau_max()
	verifier(not p.prevoir_cartes().besoins.has("mine"), "aucun palier fictif")
	p.ressources.minerai = p.plafond_ressource("minerai") - 1.25
	# La comparaison annonce les revenus à dépenses nulles. Distinguer le débit du trio des achats d'œufs.
	p.reglages.couveuse.duree_heures = 0.0
	var secondes := 0
	var revers := 0
	while p.aventure.boss_vaincus.size() < 10 and secondes < 8 * 3600:
		var numero := p.aventure.niveau
		var nouveau := not p.aventure.boss_vaincus.has(p.aventure.niveaux[numero - 1].boss)
		var avant := p.aventure.boss_vaincus.size()
		var offre := p.prevoir_cartes()
		verifier_egal(p.prevoir_aventure().gains, offre.cartes[numero].gains, "même calcul que le placement")
		secondes += _mesurer(p, offre.cartes[numero]).secondes
		var perdu: bool = offre.cartes[numero].defaite
		revers += int(perdu)
		verifier_egal(p.aventure.boss_vaincus.size(), avant + int(nouveau and not perdu), "seule la première victoire capture")
	verifier(revers > 0 and p.aventure.boss_vaincus.size() == 10, "les prévisions couvrent revers et victoires des dix cartes")
	verifier_egal(p.aventure.niveau, 1, "premier défi dès la dixième capture")
	for numero: int in range(10, 0, -1):
		verifier(p.aventure.choisir_carte(numero) and p.aventure.niveau == numero, "libre choix " + str(numero))
	p.aventure.reprendre_progression()
	verifier_egal([p.aventure.niveau, p.aventure.carte_ciblee], [1, 0], "reprise du premier défi")


func test_prevision_si_le_festin_sepuise_en_plein_tour() -> void:
	var p := _neuve()
	p.activer_festin(true)
	p.ressources.plats = 2.0 * Partie._quantite(p.carburant.plats_par_heure(1) / 3600.0)
	var avant := p.vers_dict()
	var carte: Dictionary = p.prevoir_cartes().cartes[1]
	verifier_egal(p.vers_dict(), avant, "les plats restent en caisse pendant la prévision")
	_mesurer(p, carte)
	verifier(not p.festin_actif(), "la deuxième seconde a épuisé les plats avant le premier coup")


func test_equipe_envisagee_et_defaite_puis_repli_sans_perdre_la_cible() -> void:
	var p := _neuve()
	_mesurer(p, p.prevoir_cartes().cartes[1])
	var a := p.aventure
	var etat := p.vers_dict()
	var hasard := p.hasard.state
	var signaux: Array[int] = []
	p.niveau_gagne.connect(func(c: Dictionary) -> void: signaux.append(c.uid))
	var projet := p.prevoir_cartes([4], {4: "recolte"})
	verifier(projet.cartes[2].defaite and projet.cartes[2].duree == -1, "défaite annoncée")
	verifier_egal(projet.besoins.atelier.carte, 0, "pas de boucle promise sur une défaite")
	verifier_egal([p.prevoir_cartes([1, 1]).refus, p.prevoir_cartes([1], {2: "combat"}).refus],
		["equipe", "priorite"], "les refus de l'équipe s'appliquent")
	for numero: int in [-1, 0, 3, 11]:
		verifier(not a.choisir_carte(numero), "destination refusée")
	verifier_egal([p.vers_dict(), p.hasard.state, signaux], [etat, hasard, []], "aucune mutation même pour les refus")
	verifier(a.choisir_carte(2) and p.choisir_aventuriers([4]) and p.choisir_priorite(4, "recolte"), "départ risqué")
	verifier_egal(p.prevoir_cartes(), projet, "équipe, forces, revenus et parcours conformes à l'aperçu")
	_mesurer(p, projet.cartes[2])
	verifier_egal([a.dernier_gain.etape, a.dernier_gain.niveau, a.niveau, a.carte_ciblee],
		[projet.cartes[2].etape_echec, 2, 1, 2], "origine, repli et destination")
	verifier(a.dernier_gain.restant > 0 and a.dernier_gain.credite == 0, "vie ennemie restante, aucune prise perdante")
	verifier(a.choisir_carte(2) and a.niveau == 1, "confirmer la cible ne saute pas l'entraînement")
	verifier(p.choisir_aventuriers([1, 2, 3]), "renforts")
	_mesurer(p, p.prevoir_cartes().cartes[1])
	verifier_egal([a.niveau, a.carte_ciblee, p.creatures.size()], [2, 2, 4], "retour sans doublon")
	_mesurer(p, p.prevoir_cartes().cartes[2])
	verifier_egal([a.niveau, a.niveau_debloque, a.carte_ciblee], [2, 3, 2], "nouvelle carte ouverte sans quitter la boucle")
	a.reprendre_progression()
	verifier_egal([a.niveau, a.carte_ciblee], [3, 0], "suite exacte")


func test_la_progression_retrouve_aussi_un_repli_interrompu() -> void:
	var p := _neuve()
	_mesurer(p, p.prevoir_cartes().cartes[1])
	verifier(p.choisir_aventuriers([4]) and p.choisir_priorite(4, "recolte"), "départ risqué en progression")
	_mesurer(p, p.prevoir_cartes().cartes[2])
	p.avancer(4.0, true)
	var a := p.aventure
	verifier(a.niveau == 1 and a.vie < a.vie_max and a.secondes == 1, "entraînement en cours")
	var retour := [a.niveau, a.etape, a.vie, a.restant, a.secondes]
	verifier(a.choisir_carte(2), "choix distinct de l'entraînement")
	var relue := Partie.new()
	relue.depuis_dict(p.vers_dict())
	a = relue.aventure
	a.reprendre_progression()
	verifier_egal([a.niveau, a.etape, a.vie, a.restant, a.secondes], retour, "le repli n'est pas sauté")


func test_le_rejeu_ponctuel_recommence_au_premier_ennemi() -> void:
	var p := _neuve()
	_mesurer(p, p.prevoir_cartes().cartes[1])
	var a := p.aventure
	verifier(a.choisir_carte(1), "premier choix")
	p.avancer(11.0, true)
	verifier(a.etape == 1 and a.secondes == 2, "gisement entamé")
	a.reprendre_progression()
	var stock := p.ressources.duplicate()
	verifier(a.rejouer(1), "rejeu du premier niveau")
	verifier_egal([a.niveau, a.etape, a.secondes, a.carte_ciblee, p.ressources],
		[1, 0, 0, 0, stock], "nouveau parcours sans paiement de l'ancien gisement")
	_mesurer(p, p.prevoir_cartes().cartes[1])
	verifier_egal(a.niveau, 2, "la progression continue après le rejeu")
