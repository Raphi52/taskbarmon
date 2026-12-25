## Mesures indépendantes du calcul des talents. Le témoin paie le même panier sans
## recevoir les rangs, pour garder les mêmes conditions de travail et d'incubation.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const POSTES := {"mine": "minerai", "atelier": "outils", "ferme": "recolte", "cuisine": "plats"}
const BRANCHES := {
	"production": ["mine_atelier", "ferme_cuisine"],
	"apprentissage": ["xp_travail", "xp_aventure"],
	"couveuse": ["jeu_ouvert", "hors_ligne"],
}
const PREMIER_PRIX := {"minerai": 6, "recolte": 5, "outils": 4}


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 2989
	p.hasard_butin.seed = 2989
	p.atelier.hasard.seed = 2989
	DepartTrio.nouvelle(p)
	return p


func test_premiere_seconde_payable_sans_apport() -> void:
	var p := _neuve()
	var temoin := _neuve()
	for seconde: int in range(61):
		var payable := temoin.peut_payer(PREMIER_PRIX)
		var achete := p.acheter_talent_village("production")
		verifier_egal(achete, payable, "premier achat à %d s" % seconde)
		if achete:
			verifier(seconde > 0, "il faut les premières récoltes")
			var cout := {}
			for nom: String in temoin.ressources:
				var debit: float = temoin.ressources[nom] - p.ressources[nom]
				verifier_egal(debit, float(PREMIER_PRIX.get(nom, 0)), "débit réel de " + nom)
				if debit != 0.0:
					cout[nom] = debit
			print("Premier achat à ", seconde, " s, stock ", temoin.ressources, ", débit ", cout)
			return
		verifier_egal(p.ressources, temoin.ressources, "stock intact avant la première occasion")
		p.avancer(1.0, true)
		temoin.avancer(1.0, true)
	verifier(false, "le premier rang doit être acheté dans la première minute")


func _acheter_rang(p: Partie, id: String, fiche: Dictionary, rang: int) -> void:
	var offre := p.consulter_talent_village(id)
	var prix: Dictionary = offre.prix
	var contexte := "%s rang %d" % [id, rang + 1]
	var base: bool = fiche.parent == ""
	verifier_egal(prix, fiche.prix[rang], "prix présenté " + contexte)
	if rang == 0:
		var premier := PREMIER_PRIX if base else {"minerai": 18, "recolte": 10, "outils": 10}
		verifier_egal(prix, premier, "premier panier " + contexte)
	else:
		var avant: Dictionary = fiche.prix[rang - 1]
		for nom: String in avant:
			verifier(prix.get(nom, 0) > avant[nom], "hausse de " + nom + " pour " + contexte)
	for nom: String in prix:
		verifier(nom in POSTES.values() and prix[nom] > 0 and prix[nom] <= p.ressources.get(nom, 0),
			"ingrédient en stock " + nom + " pour " + contexte)
	var annonce: int = [2, 4, 6][rang] if base else [4, 8, 12][rang]
	verifier_egal(offre.bonus_suivant, annonce, "bonus proposé " + contexte)
	verifier(p.acheter_talent_village(id), "achat sous le seuil du trop-plein " + contexte)
	verifier_egal(p.consulter_talent_village(id).bonus_actuel, annonce, "bonus affiché " + contexte)


func _verifier_acces(p: Partie, ouverte: String) -> void:
	for racine: String in BRANCHES:
		verifier_egal(p.consulter_talent_village(racine).parent, "", "entrée indépendante " + racine)
		for enfant: String in BRANCHES[racine]:
			var offre := p.consulter_talent_village(enfant)
			var refus := "" if racine == ouverte else "parent"
			verifier_egal([offre.parent, offre.refus], [racine, refus], "accès à " + enfant + " via " + ouverte)


func test_trois_entrees_independantes_et_prix_avec_trop_plein() -> void:
	for branche: String in BRANCHES:
		var p := _neuve()
		p.activer_maitrise_auto(true)
		for nom: String in POSTES.values():
			p.crediter(nom, p.plafond_ressource(nom))
			verifier(p.ressources[nom] < p.plafond_ressource(nom), "trop-plein réellement prélevé " + nom)
		var catalogue := p.catalogue_talents_village()
		_verifier_acces(p, "")
		# Acheter les deux enfants avant le deuxième rang du parent, sans aucune autre branche.
		for rang: int in 3:
			_acheter_rang(p, branche, catalogue[branche], rang)
			if rang == 0:
				_verifier_acces(p, branche)
			for enfant: String in BRANCHES[branche]:
				_acheter_rang(p, enfant, catalogue[enfant], rang)


## Les pourcentages attendus viennent des effets annoncés, jamais de bonus_talent_village.
## Dernier cas asymétrique pour distinguer aussi les rangs 2 et 3 quand tout se cumule.
func _cas(tronc: String) -> Array[Dictionary]:
	var a: String = BRANCHES[tronc][0]
	var b: String = BRANCHES[tronc][1]
	return [
		{"achats": [tronc], "a": 2, "b": 2},
		{"achats": [tronc, a], "a": 6, "b": 2},
		{"achats": [tronc, b], "a": 2, "b": 6},
		{"achats": [tronc, a, b, tronc, a, b, tronc, b], "a": 14, "b": 18},
	]


func _avec_stock() -> Partie:
	var p := _neuve()
	for nom: String in POSTES.values():
		p.crediter(nom, 5000.0)
	return p


func _jumelles(achats: Array) -> Array[Partie]:
	var temoin := _avec_stock()
	var p := _avec_stock()
	for id: String in achats:
		verifier(temoin.payer(p.consulter_talent_village(id).prix), "même dépense témoin " + id)
		verifier(p.acheter_talent_village(id), "achat " + id)
	verifier_egal(p.ressources, temoin.ressources, "même caisse avant mesure")
	return [temoin, p]


func _effet(temoin: float, mesure: float, bonus: int, cible: String) -> void:
	verifier(temoin > 0.0 and is_equal_approx(mesure, temoin * (1.0 + bonus / 100.0)),
		"%s avec +%d %% attendu, témoin %.9f, mesuré %.9f" % [cible, bonus, temoin, mesure])


func _mesurer_postes(p: Partie) -> Dictionary:
	# Les quatre résidents arrivent après l'achat. Garder le trio en aventure.
	for poste: String in POSTES:
		var mon := p.ajouter_creature("bouloche", 1, 0, "capture")
		verifier(p.deplacer(mon.uid, poste), "affectation à " + poste)
		verifier_egal(mon.poste, poste, "nouveau Mon au poste " + poste)
	p.avancer(1.0, true) # La ponte est déjà payée, le premier combat n'est pas terminé.
	var avant := p.ressources.duplicate()
	var apercu := p.prevoir_aventure()
	var village := p.revenus_nets(p.revenus())
	p.avancer(1.0, true)
	verifier(p.aventure.dernier_gain.is_empty(), "seuls les postes alimentent la caisse")
	var gains := {}
	for poste: String in POSTES:
		var nom: String = POSTES[poste]
		var recu: float = p.ressources[nom] - avant[nom]
		gains[nom] = recu
		verifier(is_equal_approx(recu, village[poste] / 3600.0), "revenu du Village " + poste)
		verifier(is_equal_approx(recu, apercu.revenus[poste] / 3600.0), "aperçu d'équipe " + poste)
	# Pendant l'absence le trio rentre au village. Le témoin rentre lui aussi.
	avant = p.ressources.duplicate()
	var bilan := p.simuler_hors_ligne(30.0)
	var absence := {}
	for nom: String in POSTES.values():
		absence[nom] = p.ressources[nom] - avant[nom]
		verifier_egal(absence[nom], bilan.gains[nom], "bilan du retour " + nom)
	return {"ouvert": gains, "absence": absence}


func test_quatre_postes_et_nouveaux_mons() -> void:
	for cas: Dictionary in _cas("production"):
		var paire := _jumelles(cas.achats)
		var temoin := _mesurer_postes(paire[0])
		var mesure := _mesurer_postes(paire[1])
		for mode: String in temoin:
			for poste: String in POSTES:
				var nom: String = POSTES[poste]
				var bonus: int = cas.a if poste in ["mine", "atelier"] else cas.b
				_effet(temoin[mode][nom], mesure[mode][nom], bonus, poste + " " + mode)
		print("Postes +", cas.a, "/+", cas.b, " % en 1 s ", mesure.ouvert, ", en 30 s hors ligne ", mesure.absence)


func _mesurer_xp(p: Partie) -> Dictionary:
	var ouvrier := p.ajouter_creature("bouloche", 9, 0, "capture")
	var aventurier := p.trouver(p.aventuriers[0])
	verifier_egal(ouvrier.poste, "mine", "nouveau mineur niveau 9")
	p.activer_festin(true)
	var plats: float = p.ressources.plats
	var combat: int = p.prevoir_aventure().gains[0].seconde
	p.avancer(combat - 1, true)
	verifier_egal(aventurier.xp, 0.0, "avant la première récompense prévue")
	p.avancer(1.0, true)
	verifier(p.festin_actif() and p.ressources.plats < plats, "Festin payé pendant la rencontre")
	var travail: float = ouvrier.xp
	var aventure: float = aventurier.xp
	verifier(aventure > 0.0, "première récompense à la seconde annoncée")
	var taux_travail := p.facteur_xp()
	var taux_aventure := p.facteur_xp(true, true)
	p.simuler_hors_ligne(30.0)
	verifier_egal([ouvrier.niveau, aventurier.niveau], [9, 1], "aucun niveau franchi pendant la mesure")
	return {"travail": travail, "aventure": aventure, "taux_travail": taux_travail,
		"taux_aventure": taux_aventure, "absence": ouvrier.xp - travail, "retour_du_trio": aventurier.xp - aventure}


func test_xp_avec_festin_et_retour_au_travail() -> void:
	for cas: Dictionary in _cas("apprentissage"):
		var paire := _jumelles(cas.achats)
		var temoin := _mesurer_xp(paire[0])
		var mesure := _mesurer_xp(paire[1])
		for cle: String in temoin:
			var bonus: int = cas.b if cle in ["aventure", "taux_aventure"] else cas.a
			_effet(temoin[cle], mesure[cle], bonus, "XP " + cle)
		print("XP +", cas.a, "/+", cas.b, " % ", mesure)


func _mesurer_eclosions(p: Partie, ouvert: bool) -> Dictionary:
	verifier(p.debloquer_couveuse_2(), "deuxième place payée")
	verifier(p.choisir_surchauffe(3), "Surchauffe ×3")
	var naissances: Array[String] = []
	p.creature_ajoutee.connect(func(mon: Dictionary, origine: String) -> void:
		if origine == "eclosion":
			naissances.append(mon.espece))
	p.avancer(10.0, ouvert)
	verifier_egal(p.oeufs.size(), 2, "deux places en service")
	var oeufs: Array[String] = []
	var avance: Array[float] = []
	for oeuf: Dictionary in p.oeufs:
		oeufs.append(oeuf.get("espece", ""))
		avance.append(oeuf.get("avancement", 0.0))
	var delai := p.secondes_avant_eclosion(ouvert)
	verifier(delai > 1 and delai <= 8 * 3600, "deux œufs en route, délai dans la limite simulable")
	if delai > 1 and delai <= 8 * 3600:
		p.avancer(delai - 1, ouvert)
		verifier_egal(naissances, [], "aucune éclosion une seconde avant le délai annoncé")
		verifier_egal(p.secondes_avant_eclosion(ouvert), 1, "dernière seconde affichée")
		p.avancer(1.0, ouvert)
		verifier_egal(naissances, oeufs, "les deux œufs éclosent à la seconde annoncée")
	return {"avance": avance, "secondes": delai + 10}


func test_deux_places_en_surchauffe_jusqu_aux_eclosions() -> void:
	for cas: Dictionary in _cas("couveuse"):
		for ouvert: bool in [true, false]:
			var mode := "ouvert" if ouvert else "hors ligne"
			var paire := _jumelles(cas.achats)
			var temoin := _mesurer_eclosions(paire[0], ouvert)
			var mesure := _mesurer_eclosions(paire[1], ouvert)
			var bonus: int = cas.a if ouvert else cas.b
			for place: int in 2:
				_effet(temoin.avance[place], mesure.avance[place], bonus, "%s place %d" % [mode, place + 1])
			verifier_egal(mesure.secondes, ceili(temoin.secondes / (1.0 + bonus / 100.0)),
				"délai réduit par le gain de vitesse " + mode)
			print("Couveuse +", bonus, " % ", mode, " deux œufs ", temoin.secondes, " → ", mesure.secondes, " s")


func test_huit_heures_de_gains_et_de_naissances_meme_apres_une_journee() -> void:
	var huit := _avec_stock()
	var jour := _avec_stock()
	for p: Partie in [huit, jour]:
		verifier(p.debloquer_couveuse_2(), "deux places avant l'absence")
		for id: String in ["production", "mine_atelier", "apprentissage", "xp_travail", "couveuse", "hors_ligne"]:
			verifier(p.acheter_talent_village(id), "achat avant l'absence " + id)
	var bilan := huit.simuler_hors_ligne(8 * 3600)
	var retour := jour.simuler_hors_ligne(24 * 3600)
	verifier_egal(bilan.secondes, 28800.0, "huit heures entières")
	verifier(bilan.naissances > 0 and huit.trouver(1).niveau > 1, "éclosions et niveaux réellement acquis")
	verifier_egal(retour, bilan, "mêmes gains et mêmes naissances après 24 h")
	verifier_egal(jour.vers_dict(), huit.vers_dict(), "mêmes stocks, XP, niveaux et deux œufs au retour")
	print("Absence 24 h → ", retour.secondes, " s, ", retour.naissances, " naissances")
