## Temps injecté, aucune fenêtre et aucun appel au service en ligne.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 43
	DepartTrio.nouvelle(p)
	return p


func test_le_trio_part_sans_clic_et_ne_produit_qu_une_fois() -> void:
	var p := _neuve()
	p.hasard_butin.seed = 43 # Premier ennemi sans Essence, avec les règles normales.
	var travailleurs: Array = p.creatures.filter(func(c: Dictionary) -> bool: return c.poste != "")
	verifier_egal(travailleurs.size(), 0, "personne n'est resté au village")
	verifier_egal(p.aventuriers, [1, 2, 3], "les trois vrais UID de départ")
	verifier_egal(p.creatures.map(func(c: Dictionary) -> String: return c.espece),
		["bouloche", "patatou", "bricolin"], "pas de doublure")
	verifier_egal(p.creatures.map(func(c: Dictionary) -> String: return c.priorite),
		["recolte", "combat", "combat"], "les deux meilleures attaques et le mineur")
	verifier(p.has_signal("victoire_boss"), "victoire observable par le jeu")
	p.avancer(6.0, true)
	verifier_egal(p.ressources, {"minerai": 1.0, "recolte": 0.0, "outils": 0.0, "plats": 0.0, "essence_souterrains": 0.0,
		"essence_rivages": 0.0, "essence_hauteurs": 0.0}, "premier combat seul")
	for c: Dictionary in p.creatures:
		verifier_egal([c.xp, p.production_par_seconde(c)], [0.2, 0.0], "deux coups payés, aucun poste")
		verifier(p.forces_aventure(c).combat > 0 and p.forces_aventure(c).mine > 0, "les deux activités")
	verifier_egal(p.coup_de_pouce(3).quantite, 0.0, "pas de récolte par caresse non plus")
	verifier_egal(p.force_equipe(), 3.0, "une sauvage rencontre les trois aventuriers")
	p.reglages.capture.chance_min = 1.0
	verifier(p.tenter_capture({"espece": "capioche", "niveau": 1}), "première sauvage")
	verifier_egal([p.trouver(4).poste, p.aventuriers], ["mine", [1, 2, 3]], "capture au village")


func test_une_seule_equipe_bornee_meme_sans_resident() -> void:
	var p := _neuve()
	verifier(p.choisir_aventuriers([1, 2, 3]), "le trio est accepté dès le départ")
	for mauvais: Array in [[], [3, 3], [42], [1.5], ["1"]]:
		verifier(not p.choisir_aventuriers(mauvais), "équipe refusée %s" % [mauvais])
		verifier_egal(p.aventuriers, [1, 2, 3], "aucun changement partiel")
	for i: int in 2:
		p.ajouter_creature("baobo", 2, 0, "capture")
	verifier(not p.choisir_aventuriers([1, 2, 3, 4]), "quatre refusés")
	verifier(p.choisir_aventuriers([1, 3, 5]), "trois partent")
	for c: Dictionary in p.creatures:
		verifier_egal(c.poste == "", p.aventuriers.has(c.uid), "un seul rôle par UID")


func test_dix_boss_sans_clic_et_gain_reel_de_chaque_specialite() -> void:
	var p := _neuve()
	var a := p.aventure
	var victoires: Array[String] = []
	var ids: Array[int] = []
	var captures: Array[Dictionary] = []
	p.victoire_boss.connect(func(espece: String, id: int, capture: Dictionary) -> void:
		victoires.append(espece)
		ids.append(id)
		captures.append(capture))
	verifier_egal(a.niveaux.size(), 10, "dix niveaux")
	verifier(not a.rejouer(2), "pas de saut de niveau")
	var secondes := 0
	var sequence: Array[String] = []
	var rencontre := 0
	var gains := 0
	while a.boss_vaincus.size() < 10 and secondes < 8 * 3600:
		if a.id_rencontre != rencontre:
			sequence.append(a.cible.type)
			rencontre = a.id_rencontre
		var avant: int = victoires.size()
		p.avancer(1.0, true)
		secondes += 1
		if victoires.size() == avant:
			continue
		verifier_egal(victoires.size(), avant + 1, "une seule victoire à la fois")
		verifier_egal(ids[-1], rencontre, "identifiant de la rencontre terminée")
		if ids.size() > 1:
			verifier(ids[-1] > ids[-2], "ordre strict, aucun événement en double")
		if avant == 0:
			verifier_egal(sequence, ["ennemi", "ressource", "ennemi", "ressource", "boss"], "première traversée")
			verifier_egal(a.niveau, 2, "le niveau suivant démarre")
			verifier_egal(p.trouver(3).xp, 1.2, "douze coups payés à Bricolin")
			verifier(p.ressources.minerai >= 4 and p.ressources.recolte >= 9, "deux récoltes et trois combats payés")
		if captures[-1].is_empty():
			continue
		var boss: Dictionary = captures[-1]
		verifier_egal(boss.espece, victoires[-1], "espèce de la capture")
		verifier_egal(boss.uid, a.boss_vaincus[boss.espece], "la collection référence le bon individu")
		verifier_egal(boss.poste, p.metier(boss), "poste immédiatement utile pour %s" % boss.espece)
		var temoin := boss.duplicate(true)
		temoin.boss = false
		var rendement: float = p.production_par_seconde(boss)
		verifier(rendement > p.production_par_seconde(temoin), "bonus de métier de %s" % boss.espece)
		var ressource: String = p.ressource_du_poste(boss.poste)
		var stock: float = p.ressources[ressource]
		var production: float = 0.0
		for c: Dictionary in p.creatures:
			if c.poste == boss.poste:
				production += p.production_par_seconde(c)
		p.avancer(1.0, true)
		secondes += 1
		verifier(is_equal_approx(p.ressources[ressource] - stock, production), "stock crédité, boss compris")
		gains += 1
	verifier_egal(gains, 10, "dix premières captures au travail")
	verifier(secondes > 3600 and p.trouver(3).niveau > 1, "campagne après la première heure avec montée de niveau")
	verifier_egal(a.niveau_debloque, 10, "dix niveaux accessibles sans clic")
	verifier_egal(a.boss_vaincus.size(), 10, "aucune autre espèce ne devient boss")
	for niveau: Dictionary in a.niveaux:
		verifier(p.especes.has(niveau.boss) and a.boss_vaincus.has(niveau.boss), "boss vaincu " + niveau.boss)
	print("Aventure : %d boss différents après %d s, %d victoires." % [gains, secondes, ids.size()])
	var nombre: int = p.creatures.size()
	var avant: int = ids.size()
	verifier(a.rejouer(1), "premier niveau rejouable")
	for i: int in 150:
		p.avancer(1.0, true)
		if ids.size() > avant:
			break
	verifier_egal(ids.size(), avant + 1, "une nouvelle victoire en rejeu")
	verifier(not captures.is_empty() and captures[-1].is_empty(), "pas de deuxième capture")
	verifier_egal(p.creatures.size(), nombre, "collection stable")
	verifier_egal(a.niveau_debloque, 10, "aucun déblocage perdu")


func test_defaite_repli_puis_retour_automatique() -> void:
	var p := _neuve()
	var a := p.aventure
	for i: int in 150:
		p.avancer(1.0, true)
		if a.niveau == 2 and a.repos == 0:
			break
	verifier_egal(a.niveau, 2, "départ du niveau 2")
	var captures: int = p.creatures.size()
	var victoires: Array[int] = []
	p.victoire_boss.connect(func(_s: String, id: int, _c: Dictionary) -> void: victoires.append(id))
	a.vie = 1
	p.avancer(a.secondes_par_coup, true)
	verifier(a.dernier_gain.defaite and a.dernier_gain.quantite == 0, "aucun butin en défaite")
	verifier_egal([a.niveau, a.etape, a.vie, a.niveau_debloque], [1, 0, a.vie_max, 2], "repli soigné")
	verifier(victoires.is_empty(), "aucun événement pour une défaite")
	for s: int in 120:
		p.avancer(1.0, true)
		if not victoires.is_empty():
			break
	verifier(a.niveau >= 2 and not victoires.is_empty(), "retour automatique")
	verifier_egal(p.creatures.size(), captures, "aucune duplication pour le boss déjà possédé")


func test_horloge_identique_a_15_images_par_seconde_et_par_blocs() -> void:
	var continu := _neuve()
	var par_image := _neuve()
	par_image.hasard_butin.state = continu.hasard_butin.state
	continu.avancer(145.0, true)
	for image: int in 145 * 15:
		par_image.avancer(1.0 / 15.0, true)
	verifier_egal(par_image.vers_dict(), continu.vers_dict(), "mêmes gains et mêmes attaques quel que soit le découpage")


func _mesurer(p: Partie) -> Array:
	var avant := p.vers_dict()
	var hasard := p.hasard.state
	var projet := p.prevoir_aventure()
	verifier_egal([p.vers_dict(), p.hasard.state], [avant, hasard], "prévision sans tirage, paiement ni déplacement")
	var secondes := 0
	var combat := 0
	var stock := 0.0
	var mine := 0
	var quantite := 0
	while secondes < 150 and p.aventure.niveau == 1:
		var etape := p.aventure.etape
		p.avancer(1.0, true)
		secondes += 1
		if p.aventure.etape == etape:
			continue
		var gain := p.aventure.dernier_gain
		verifier_egal(gain.obtenu, projet.gains[etape].obtenu, "gain prévu pour l'étape %d" % etape)
		if etape == 0:
			combat = secondes
			stock = p.ressources.minerai
		if etape == 1:
			mine = secondes - combat
			quantite = gain.quantite
			verifier_egal([gain.poste, gain.credite, p.ressources.minerai - stock],
				["mine", float(quantite), float(quantite)], "le compteur et la caisse reçoivent exactement le gisement")
			for c: Dictionary in p.creatures:
				verifier_egal(c.xp, secondes / 30.0, "chaque coup du combat et du gisement rapporte 0,1 XP")
	verifier_egal(secondes, projet.duree, "durée réelle et prévue du niveau 1 hors repos")
	verifier_egal(p.aventure.niveau, 2, "premier boss vaincu")
	return [quantite, combat, mine, secondes]


func test_meme_gisement_potentiel_et_arbitrage_du_trio() -> void:
	for potentiel: int in [0, 100]:
		var p := _neuve()
		p.trouver(1).potentiel.mine = potentiel
		var mesure := _mesurer(p)
		verifier_egal(mesure[0], 13 if potentiel == 0 else 15, "la mine modifie le crédit")
		print("Mesure Mine %d : %s [minerai, combat s, mine s, niveau s]" % [potentiel, mesure])
	var precedent: Array = []
	for nombre: int in [1, 2, 3]:
		var p := _neuve()
		var options := {}
		for uid: int in range(1, nombre + 1):
			options[uid] = "recolte"
		var avant := p.vers_dict()
		var projet := p.prevoir_aventure(p.aventuriers, options)
		verifier_egal(p.vers_dict(), avant, "priorités seulement simulées")
		for uid: int in options:
			verifier(p.choisir_priorite(uid, options[uid]), "choix par individu")
		verifier_egal(p.prevoir_aventure(), projet, "forces, temps, butin et revenus identiques après choix")
		var mesure := _mesurer(p)
		print("Mesure %d+%d : %s [minerai, combat s, mine s, niveau s]" % [3 - nombre, nombre, mesure])
		if not precedent.is_empty():
			verifier(mesure[0] >= precedent[0] + 2 and mesure[1] > precedent[1] and mesure[3] > precedent[3],
				"au moins deux minerais de plus, premier combat et traversée plus longs")
			var repos := p.aventure.repos
			verifier(mesure[0] * (precedent[3] + repos) > precedent[0] * (mesure[3] + repos),
				"au niveau de départ, chaque récolteur augmente aussi le minerai par minute, repos compris")
		precedent = mesure


func test_rythme_des_trois_profils_jusqu_aux_trente_tampons() -> void:
	for recolteurs: int in [1, 2, 3]:
		_mesurer_profil(recolteurs)


func _mesurer_profil(recolteurs: int) -> void:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	DepartTrio.nouvelle(p)
	p.sauvage_apparue.connect(p.tenter_capture)
	var a := p.aventure
	for i: int in range(1, recolteurs):
		verifier(p.choisir_priorite(p.aventuriers[i], "recolte"), "priorité de départ")
	var roles := p.aventuriers.map(func(uid: int): return p.trouver(uid).priorite)
	verifier_egal(roles.count("recolte"), recolteurs, "profil joué")
	var premier_prevu: int = p.prevoir_aventure().duree
	var defaites := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var prises: Array[int] = []
	var vies: Array[int] = []
	var horloge := {"temps": 0, "oeuf": 0}
	p.creature_ajoutee.connect(func(_mon: Dictionary, origine: String) -> void:
		if origine == "eclosion" and horloge.oeuf == 0:
			horloge.oeuf = horloge.temps)
	var evolution := 0
	var tampons := 0
	var dernier := 0
	var maxima := [0, 0]
	var paliers := [0, 0]
	while horloge.temps < 8 * 3600 and tampons < 30:
		var id := a.id_rencontre
		horloge.temps += 1
		p.avancer(1.0, true)
		if a.id_rencontre == id:
			continue
		var t: int = horloge.temps
		if evolution == 0:
			for uid: int in p.aventuriers:
				if p.trouver(uid).stade == 2:
					evolution = t
					break
		var gain := a.dernier_gain
		if gain.defaite:
			defaites[gain.niveau - 1] += 1
			continue
		if gain.type != "boss":
			continue
		var phase := int(prises.size() == 10)
		verifier_egal(gain.capture, gain.niveau > prises.size(), "aucune nouvelle capture en revenant après un repli")
		if gain.capture:
			verifier_egal(gain.niveau, prises.size() + 1, "les cartes sont conquises dans l'ordre")
			var precedent := 0 if prises.is_empty() else prises[-1]
			verifier(t > precedent and t - precedent <= 600,
				"%d récolteur(s), carte %d en %d s" % [recolteurs, gain.niveau, t - precedent])
			prises.append(t)
			vies.append(gain.vie)
		var total := a.carnet.total()
		verifier_egal(total, tampons + gain.nouveaux_tampons.size(), "seuls les nouveaux tampons font avancer le carnet")
		# Une prise peut aussi valider un défi sur le même coup.
		verifier_egal(gain.nouveaux_tampons.has("boss"), gain.capture, "un tampon de boss par première victoire")
		if total > tampons:
			if t - dernier > maxima[phase]:
				maxima[phase] = t - dernier
				paliers[phase] = tampons
			dernier = t
			tampons = total
	print("PROFIL %d récolteur(s) boss %s, défaites %s, vie %s, œuf %d s, stade 2 %d s, avant %d s à %d/30, après %d s à %d/30, fin %d s (%d/30)" % [
		recolteurs, prises, defaites, vies, horloge.oeuf, evolution, maxima[0], paliers[0], maxima[1], paliers[1], dernier, tampons])
	verifier_egal([prises.size(), tampons, a.niveau], [10, 30, 10], "dix prises puis trente tampons au sommet")
	verifier_egal([p.aventuriers, p.aventuriers.map(func(uid: int): return p.trouver(uid).priorite), p.porteurs()],
		[[1, 2, 3], roles, {}], "mêmes Mons et mêmes rôles sans équiper le butin")
	verifier(defaites.max() <= 3, "au plus trois défaites par carte, tous les replis compris")
	verifier_egal(defaites, [0, 0, 2, 3, 2, 2, 2, 2, 2, 1 if recolteurs == 3 else 2],
		"répartition des replis avec %d récolteur(s)" % recolteurs)
	verifier(maxima[0] > 0 and maxima[0] <= 600 and paliers[0] < 10, "paliers des dix captures")
	verifier(maxima[1] > 0 and maxima[1] <= 180 and paliers[1] >= 10, "chaque défi en trois minutes au plus")
	if prises.size() == 10:
		verifier(prises[0] < 60, "premier boss dans la première minute")
		verifier_egal(prises[0], premier_prevu, "première victoire au coup prévu pour ce trio, hors repos")
		verifier(horloge.oeuf > 0 and horloge.oeuf < prises[9], "éclosion avant le dernier boss")
		verifier(evolution > 3600 and evolution < prises[9], "stade 2 après une heure et avant le dernier boss")
		verifier(dernier > prises[9] and dernier - prises[9] <= 20 * 180, "le carnet prolonge la campagne")


func test_une_prise_bornee_meme_avec_richesse_et_stock_fractionnaire() -> void:
	var p := _neuve()
	var a := p.aventure
	var normal: int = p.prevoir_aventure().gains[1].obtenu
	a.niveaux[0].richesse = {"mine": 1.5}
	var gains: Array = p.prevoir_aventure().gains
	verifier(gains[1].obtenu > normal and gains[0].obtenu == 1, "richesse réservée au gisement")
	verifier(a.butin(1, 1.0e8) <= roundi(a.etapes[1].butin * 1.5 * (1.0 + a.recolte.bonus_max)), "bonus borné")
	p.ressources.minerai = p.reglages.plafond_stock - 1.25
	p.avancer(12.0, true)
	var gain := a.dernier_gain
	verifier_egal([gain.obtenu, gain.credite, gain.quantite], [gains[1].obtenu, 0.25, 1], "brut, crédit exact, compteur")
	verifier_egal(p.ressources.minerai, p.reglages.plafond_stock, "plafond atteint sans le dépasser")
	verifier(a.rejouer(1), "autre passage")
	p.avancer(12.0, true)
	verifier_egal([a.dernier_gain.obtenu, a.dernier_gain.credite, a.dernier_gain.quantite],
		[gains[1].obtenu, 0.0, 0], "stock plein, rien annoncé ni crédité")
