## Les paliers après les trente tampons : règles, choix du joueur, sauvegarde, Steam et mesure de 24 h sans clic.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Aventure := preload("res://scripts/jeu/aventure.gd")
const Affichage := preload("res://scripts/jeu/affichage_aventure.gd")
const Marche := preload("res://tests/steam/test_marche_en_jeu.gd")
const HEURE := 3600
const CARNET_COMPLET := 5376

## Une seule vraie partie menée aux trente tampons, relue par chaque test.
static var _au_sommet := ""


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	DepartTrio.nouvelle(p)
	p.sauvage_apparue.connect(p.tenter_capture)
	return p


func _sommet() -> Partie:
	if _au_sommet.is_empty():
		var modele := _neuve()
		modele.avancer(CARNET_COMPLET, true)
		verifier_egal(modele.aventure.carnet.total(), 30, "trente tampons à la référence")
		_au_sommet = JSON.stringify(modele.vers_dict(), "", true, true)
	return _relue(JSON.parse_string(_au_sommet))


func _relue(donnees: Dictionary) -> Partie:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	p.depuis_dict(donnees)
	return p


func _au_niveau(p: Partie, niveau: int) -> void:
	for uid: int in p.aventuriers:
		var mon := p.trouver(uid)
		mon.xp = 0.0
		p.relire_progression(mon, {"niveau": niveau, "auto_competences": true})


## Joue `duree` secondes et rend les bilans : [palier, carte, défaite], dans l'ordre.
func _jouer(p: Partie, duree: int) -> Array:
	var bilans := []
	var vu: int = p.aventure.dernier_gain.get("id_rencontre", 0)
	for s: int in duree:
		p.avancer(1.0, true)
		var g := p.aventure.dernier_gain
		if g.get("id_rencontre", 0) != vu:
			vu = g.id_rencontre
			if g.defaite or g.type == "boss":
				bilans.append([g.ascension, g.niveau, g.defaite])
	return bilans


## Le chrono d'une carte déjà entamée ne sert qu'au carnet du palier 1 : ailleurs il n'est pas repris.
func _sans_chrono(etat: Dictionary) -> void:
	for bloc: Dictionary in [etat, etat.dernier_gain] + etat.suspensions.values():
		bloc.erase("temps_parcours")
		bloc.erase("recolte_parcours")


func _ouvrir_paliers(p: Partie, palier: int, carte := 1) -> void:
	p.aventure.ascension_max = palier
	p.aventure.carte_ascension = carte
	p.aventure.id_rencontre = maxi(p.aventure.id_rencontre, 50 * palier)


func test_palier_un_relit_les_cartes_et_les_autres_montent_sans_limite() -> void:
	var a := Partie.new().aventure
	verifier(is_same(a.paliers.cartes(1), a.niveaux), "le palier 1 rend les cartes d'origine")
	for nom: String in ["vie", "riposte", "recolte", "xp"]:
		verifier_egal(a.paliers.facteur(nom, 1), 1.0, "aucun changement au palier 1 : " + nom)
		var avant := 1.0
		for palier: int in [2, 3, 5, 10, 50, 100, 1000, 1_000_000_000]:
			var valeur := a.paliers.facteur(nom, palier)
			verifier(is_finite(valeur) and valeur > avant and valeur < 100_000, "%s ×%f au palier %d" % [nom, valeur, palier])
			avant = valeur
	for palier: int in [2, 3, 10, 100, 1_000_000_000]:
		var cartes := a.paliers.cartes(palier)
		for i: int in a.niveaux.size():
			var base: Dictionary = a.niveaux[i]
			for cle: String in ["pv", "pv_boss", "riposte"]:
				if base.has(cle):
					verifier(cartes[i][cle] is int and cartes[i][cle] > base[cle], "%s plus haut, palier %d" % [cle, palier])
			for poste: String in base.postes:
				verifier(cartes[i].richesse[poste] > base.richesse[poste], "récolte plus riche")
			var ligne: Array = a.regles_butin.qualites_par_carte[i]
			var parts := a.paliers.chances(ligne, palier)
			var total: int = parts.reduce(func(s: int, v: int) -> int: return s + v, 0)
			verifier(absi(total - 10000) <= 2 and parts.min() > 0, "chances complètes et positives %s" % [parts])
			verifier(parts[4] > 100 * ligne[4] and parts[4] <= 600 and parts[0] < 100 * ligne[0], "meilleures qualités, plafonnées")
	verifier_egal(a.niveaux[9].pv, 478.0, "les cartes d'origine n'ont pas été touchées")


func test_palier_cent_se_joue_sans_valeur_absurde() -> void:
	var p := _sommet()
	_au_niveau(p, 30)
	_ouvrir_paliers(p, 100, 10)
	for carte: Dictionary in p.prevoir_cartes(p.aventuriers, {}, 100).cartes.values():
		verifier(carte.accessible and carte.cycle > 0 and carte.vie_min >= 0 and carte.vie_min <= 100, "prévision bornée")
		for nom: String in carte.brut:
			verifier(is_finite(carte.par_minute[nom]) and carte.par_minute[nom] >= 0 and carte.brut[nom] >= 0, "gain sain : " + nom)
	verifier(p.aventure.choisir_carte(10, 100), "palier 100 ouvert")
	_jouer(p, 2 * HEURE)
	verifier(p.aventure.ascension < 100 and p.aventure.ascension_ciblee == 100, "trop dur : l'équipe s'entraîne plus bas")
	for nom: String in p.ressources:
		verifier(is_finite(p.ressources[nom]) and p.ressources[nom] >= 0, "stock sain : " + nom)
	var etats := [p.aventure.vers_dict(), _relue(p.vers_dict()).aventure.vers_dict()]
	for etat: Dictionary in etats:
		_sans_chrono(etat)
	verifier_egal(etats[1], etats[0], "relu à l'identique")


func test_chaque_dixieme_boss_ouvre_le_palier_suivant_sans_tampon_de_plus() -> void:
	var p := _sommet()
	_au_niveau(p, 30)
	var a := p.aventure
	verifier_egal([a.ascension_max, a.ascension], [2, 1], "palier 2 ouvert, équipe encore au sommet")
	while a.ascension == 1:
		p.avancer(1.0, true)
	var records := a.carnet.vers_dict()
	var ouverts := []
	for s: int in 3 * HEURE:
		p.avancer(1.0, true)
		if a.repos == 9 and a.dernier_gain.has("palier_debloque"):
			ouverts.append([a.dernier_gain.ascension, a.dernier_gain.niveau, a.dernier_gain.palier_debloque])
			verifier_egal(Affichage.palier_du_repos(a), a.ascension_max, "annonce pendant le repos")
			verifier(Affichage.details_tampons(a).is_empty(), "aucun tampon au-delà du palier 1")
		if ouverts.size() == 2:
			break
	verifier_egal(ouverts, [[2, 10, 3], [3, 10, 4]], "un palier par dixième boss")
	verifier_egal([a.carnet.total(), a.carnet.vers_dict()], [30, records], "carnet inchangé hors du palier 1")
	p.avancer(9.0, true)
	verifier_egal(Affichage.palier_du_repos(a), 0, "annonce finie avec le repos")


func test_le_choix_du_joueur_est_respecte() -> void:
	var p := _sommet()
	_au_niveau(p, 25)
	var a := p.aventure
	verifier(not a.choisir_carte(1, 3) and not a.choisir_carte(2, 2) and not a.choisir_carte(1, 0), "paliers et cartes fermés")
	_ouvrir_paliers(p, 4, 3)
	verifier(a.choisir_carte(5, 2), "palier 2, carte 5")
	var bilans := _jouer(p, 900)
	verifier(bilans.size() >= 3 and bilans.all(func(b: Array) -> bool: return b == [2, 5, false]), "boucle tenue %s" % [bilans])
	verifier(a.choisir_carte(10), "sans palier : la carte du palier 1, comme avant")
	bilans = _jouer(p, 400)
	verifier(bilans.size() >= 3 and bilans.all(func(b: Array) -> bool: return b == [1, 10, false]), "sommet tenu %s" % [bilans])
	a.reprendre_progression()
	verifier_egal(a.carte_ciblee, 0, "progression reprise")
	bilans = _jouer(p, 1200)
	verifier(a.ascension >= 4 and bilans.size() > 2, "retour au front %s" % [bilans])


func test_une_equipe_affaiblie_redescend_sans_boucle_de_defaites() -> void:
	for choisie: bool in [false, true]:
		var p := _sommet()
		_au_niveau(p, 28)
		_ouvrir_paliers(p, 8, 10)
		var a := p.aventure
		verifier(a.choisir_carte(10, 7), "départ au palier 7")
		if not choisie:
			a.carte_ciblee = 0
		_au_niveau(p, 10)
		var bilans := _jouer(p, HEURE)
		var defaites := bilans.filter(func(b: Array) -> bool: return b[2]).size()
		print("REPLI choisie=%s : %d défaites sur %d bilans en 1 h, équipe au palier %d carte %d" % [
			choisie, defaites, bilans.size(), a.ascension, a.niveau])
		verifier(a.ascension < 7 and defaites >= 2 and defaites <= 4, "descente rapide, sans insister")
		verifier(not bilans.slice(-10).any(func(b: Array) -> bool: return b[2]), "dernière dizaine sans défaite")
		if choisie:
			verifier_egal([a.ascension_ciblee, a.carte_ciblee, a.en_entrainement()], [7, 10, true], "le choix reste enregistré")
			_au_niveau(p, 30)
			for uid: int in p.aventuriers:
				verifier(p.equiper(uid, p.atelier.ajouter_piece("brassard", 4)), "équipe renforcée")
			bilans = _jouer(p, HEURE)
			verifier_egal([a.ascension, a.niveau], [7, 10], "retour à la carte choisie une fois gagnable")


func test_anciennes_sauvegardes_et_valeurs_refusees() -> void:
	var p := _sommet()
	var champs := ["ascension", "ascension_max", "carte_ascension", "ascension_ciblee", "ascension_progression",
		"revers", "perdue", "attente"]
	var ancienne := p.vers_dict()
	for cle: String in champs:
		ancienne.aventure.erase(cle)
	ancienne.aventure.dernier_gain.erase("ascension")
	ancienne.aventure.dernier_gain.erase("palier_debloque")
	var relue := _relue(ancienne)
	verifier_egal([relue.aventure.ascension, relue.aventure.ascension_max, relue.aventure.niveau, relue.aventure.carnet.total()],
		[1, 2, 10, 30], "dixième boss déjà vaincu : palier 2 ouvert, équipe au palier 1")
	var debut := _neuve()
	debut.avancer(600, true)
	ancienne = debut.vers_dict()
	for cle: String in champs:
		ancienne.aventure.erase(cle)
	relue = _relue(ancienne)
	verifier_egal([relue.aventure.ascension, relue.aventure.ascension_max], [1, 1], "début de campagne : palier 1 seul")
	# Un palier qu'aucune partie n'a pu atteindre, une valeur qui n'en est pas une.
	for valeur: Variant in [0, -3, 2.5, 99, 1.0e300, INF, NAN, "7", [], {}, null, true]:
		for cle: String in ["ascension", "ascension_max", "ascension_ciblee", "ascension_progression"]:
			var faussee := p.vers_dict()
			faussee.aventure[cle] = valeur
			var a := _relue(faussee).aventure
			verifier_egal([a.ascension, a.ascension_max, a.niveau], [1, 2, 10], "%s = %s refusé" % [cle, valeur])
			verifier_egal(a.carnet.total(), 30, "le reste de la partie est gardé")
	var sans_boss := debut.vers_dict()
	sans_boss.aventure.ascension_max = 2
	sans_boss.aventure.ascension = 2
	verifier_egal(_relue(sans_boss).aventure.ascension_max, 1, "pas de palier 2 sans le dixième boss")


func test_sauvegarde_en_plein_palier_puis_meme_suite() -> void:
	var p := _sommet()
	_au_niveau(p, 25)
	_ouvrir_paliers(p, 4, 3)
	var a := p.aventure
	verifier(a.choisir_carte(2, 3), "palier 3")
	p.avancer(30.0, true)
	verifier(a.choisir_carte(4, 2), "une rencontre laissée en pause au palier 3")
	p.avancer(65.0, true)
	var chemin := "user://tests/ascension.json"
	verifier(p.sauvegarder(chemin, 1_800_000_000.0), "écrite")
	var relue := Partie.new()
	relue.charger(chemin, 1_800_000_000.0)
	verifier_egal([relue.aventure.ascension, relue.aventure.niveau, relue.aventure.ascension_max, relue.aventure.carte_ascension],
		[2, 4, 4, 3], "palier courant et palier maximum")
	verifier(relue.aventure._suspensions.has("3:2"), "pause du palier 3 relue : %s, écrite %s" % [relue.aventure._suspensions.keys(), a._suspensions.keys()])
	for partie: Partie in [p, relue]:
		partie.avancer(1800.0, true)
	var suites := [p.vers_dict(), relue.vers_dict()]
	for suite: Dictionary in suites:
		_sans_chrono(suite.aventure)
	verifier_egal(suites[1], suites[0], "même suite après rechargement, butin et stocks compris")
	var avant := relue.aventure.vers_dict()
	relue.avancer(4.0 * HEURE, false)
	verifier_egal(relue.aventure.vers_dict(), avant, "hors ligne : la rencontre attend, aucun palier gagné")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin + ".bak"))


func test_steam_ne_recoit_aucun_tirage_de_plus() -> void:
	var m := Marche.new()
	m._ouvrir()
	var jeu := m.jeu
	jeu.facteur_temps = 0.0
	var p := jeu.partie
	p.depuis_dict(_sommet().vers_dict())
	p.steam.synchroniser(p, m.service)
	jeu._derniere_victoire = p.aventure.id_rencontre - 1
	_au_niveau(p, 30)
	_ouvrir_paliers(p, 3)
	var a := p.aventure
	var tour: int = a.carnet.carte(10).record_secondes + 9
	verifier(a.choisir_carte(1, 2), "carte courte du palier 2")
	var demandes: Array[int] = []
	var victoires := 0
	var vu := a.id_rencontre
	for s: int in HEURE:
		var avant := m.service.demandes.size()
		p.avancer(1.0, true)
		m.faux.run_callbacks()
		if a.repos == 9 and a.dernier_gain.type == "boss" and a.dernier_gain.id_rencontre >= vu:
			victoires += 1
			vu = a.dernier_gain.id_rencontre + 1
		if m.service.demandes.size() > avant:
			demandes.append(s)
	print("STEAM 1 h au palier 2, carte 1 : %d victoires, %d demandes, sommet du palier 1 toutes les %d s" % [
		victoires, demandes.size(), tour])
	verifier(victoires > demandes.size() and demandes.size() > 0, "les victoires rapides ne demandent pas toutes un tirage")
	verifier(demandes.size() <= ceili(float(HEURE) / tour), "jamais plus que le sommet répété")
	for i: int in range(1, demandes.size()):
		verifier(demandes[i] - demandes[i - 1] >= tour, "au moins un tour du sommet entre deux demandes")
	verifier(a.choisir_carte(1), "retour au palier 1")
	var debut := m.service.demandes.size()
	var gagnees := _jouer(p, 600).size()
	verifier_egal(m.service.demandes.size() - debut, gagnees, "palier 1 : une demande par victoire, comme avant")
	m._fermer()


func _releve(p: Partie, heure: int, defaites: int, boss: int) -> Dictionary:
	var qualites := [0, 0, 0, 0, 0]
	for id: int in p.atelier.pieces:
		qualites[p.atelier.rang(id)] += 1
	print("ASCENSION %d h : palier ouvert %d, joué %d carte %d, niveaux %s, pièces %d %s, défaites depuis le carnet %d, boss %d" % [
		heure, p.aventure.ascension_max, p.aventure.ascension, p.aventure.niveau,
		p.aventuriers.map(func(uid: int) -> int: return p.trouver(uid).niveau), p.atelier.pieces.size(), qualites, defaites, boss])
	return {"pieces": p.atelier.pieces.size(), "legendaires": qualites[4]}


## La mesure demandée. Imprimer d'abord, juger ensuite.
func test_vingt_quatre_heures_sans_clic() -> void:
	var p := _neuve()
	var a := p.aventure
	var ouvertures: Array[int] = []
	var dix := 0
	var carnet := 0
	var defaites := 0
	var suite := 0
	var pire := 0
	var boss := 0
	var vu := 0
	var records := {}
	var releves := {}
	for s: int in range(1, 24 * HEURE + 1):
		p.avancer(1.0, true)
		if a.ascension_max - 1 > ouvertures.size():
			ouvertures.append(s)
		if dix == 0 and a.boss_vaincus.size() == 10:
			dix = s
		if carnet == 0 and a.carnet.total() == 30:
			carnet = s
			records = a.carnet.vers_dict()
		var g := a.dernier_gain
		if g.get("id_rencontre", 0) != vu:
			vu = g.get("id_rencontre", 0)
			if g.get("type") == "boss" and not g.defaite:
				boss += 1
				suite = 0
			elif carnet > 0 and g.get("defaite", false):
				defaites += 1
				suite += 1
				pire = maxi(pire, suite)
		if s in [8 * HEURE, 24 * HEURE]:
			@warning_ignore("integer_division")
			releves[s / HEURE] = _releve(p, s / HEURE, defaites, boss)
	print("ASCENSION ouverture des paliers 2 et suivants (s) : %s" % [ouvertures])
	verifier_egal([dix, carnet, ouvertures[0]], [4167, CARNET_COMPLET, 4167], "références du palier 1 intactes")
	verifier(ouvertures.size() >= 4, "au moins trois paliers montés après le premier")
	for i: int in range(1, ouvertures.size()):
		verifier(ouvertures[i] - ouvertures[i - 1] <= 6 * HEURE, "un nouveau palier au moins toutes les six heures")
	verifier(pire <= 2 and defaites <= 12, "aucune boucle de défaites (%d, pire suite %d)" % [defaites, pire])
	verifier(releves[8].pieces <= 40 and releves[24].pieces <= 80, "loin des 425 pièces")
	verifier(releves[8].legendaires <= 2 and releves[24].legendaires <= 4, "le légendaire reste rare")
	# Le sommet ne se rejoue plus sans clic : son record d'avant l'Ascension est encore là.
	verifier_egal(a.carnet.vers_dict().keys(), records.keys(), "dix records")
	verifier(_relue(p.vers_dict()).aventure.carnet.total() == 30, "tampons toujours crédibles après 24 h")
