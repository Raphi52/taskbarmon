## L'œuf choisi et payé a son propre cycle. Les œufs automatiques restent dans test_eclosion.gd.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const FICHIER := "user://tests/nurserie.json"


func _partie(graine: int) -> Partie:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	verifier(p.choisir_aventuriers([3]), "les deux futurs parents rentrent au village")
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 10.0
	p.trouver(1).potentiel = {"combat": 96, "mine": 10, "ferme": 22, "atelier": 33, "cuisine": 44}
	p.trouver(2).potentiel = {"combat": 12, "mine": 98, "ferme": 55, "atelier": 66, "cuisine": 77}
	p.hasard.seed = graine
	return p


func test_reservation_exclusive_et_paiement_unique() -> void:
	var p := _partie(1)
	verifier(p.deplacer(1, "ferme"), "choix explicite avant le départ")
	var prix: int = p.prevoir_reproduction(1, 2).cout.plats
	verifier(p.reproduire(1, 2), "deux parents acceptés")
	verifier(not p.reproduire(1, 2), "pas de second paiement")
	verifier_egal(p.ressources.plats, 10.0 - prix, "un seul débit")
	verifier(p.trouver(1).poste == "" and p.trouver(2).poste == "", "parents réservés")
	verifier(not p.deplacer(1, "mine") and not p.choisir_aventuriers([2]), "réservés dans les deux sens")
	verifier(not p.remplacer_aventurier(3, 1) and not p.choisir_priorite(2, "combat"), "pas de contournement de la nurserie")
	verifier(not p.deplacer(4, "reserve"), "le dernier travailleur reste au village")
	p.automatique()
	verifier(p.coup_de_pouce(1).is_empty(), "pas de travail par clic")
	verifier_egal(EquipeFantome.choisir(p.creatures).size(), 2, "aucun parent dans les duels ni dans la publication")
	p.avancer(10, true)
	verifier_egal([p.trouver(1).xp, p.trouver(2).xp], [0.0, 0.0], "ni travail ni aventure")
	verifier(p.trouver(4).xp > 0 and not p.aventuriers.is_empty(), "la progression continue")
	p.avancer(p.reproduction.oeuf.restant, true)
	verifier_egal(p.trouver(1).poste, "ferme", "poste explicite restauré")
	verifier(p.deplacer(2, "aventure"), "le second parent est libre")


func test_un_remplacant_automatique_ne_peut_pas_prendre_la_place_du_parent() -> void:
	var p := _partie(1)
	var autre := p.ajouter_creature("baobo", 1, 0, "capture")
	verifier(p.deplacer(1, "ferme"), "mine libre")
	for uid: int in [2, 4, autre.uid]:
		verifier(p.deplacer(uid, "mine"), "trois affectations explicites")
	verifier(p.deplacer(1, "auto") and p.reproduire(4, autre.uid), "deux mineurs à la nurserie")
	verifier_egal(p.trouver(1).poste, "mine", "remplacement automatique")
	verifier_egal(p.prevoir(1, "mine").refus, "plein", "le remplacement reste provisoire")
	verifier(not p.deplacer(1, "mine"), "aucune quatrième affectation")
	var reprise := Partie.new()
	reprise.depuis_dict(p.vers_dict())
	reprise.simuler_hors_ligne(p.reglages.nurserie.duree_secondes)
	for uid: int in [2, 4, autre.uid]:
		verifier_egal(reprise.trouver(uid).poste, "mine", "retour au poste demandé")


func test_refus_sans_frais_sans_hasard_et_sans_eviction() -> void:
	var p := _partie(2)
	var avant := p.vers_dict()
	var etat := p.hasard.state
	for cas: Array in [[1, 1, "identique"], [1, 99, "absent"], [3, 1, "aventure"]]:
		verifier_egal(p.prevoir_reproduction(cas[0], cas[1]).refus, cas[2], "motif")
		verifier(not p.reproduire(cas[0], cas[1]), "refus au clic")
	p.en_duel = func(uid: int) -> bool: return uid == 2
	verifier_egal(p.prevoir_reproduction(1, 2).refus, "duel", "déjà en duel")
	verifier(not p.reproduire(1, 2), "pas d'interruption d'un duel")
	verifier_egal(p.vers_dict(), avant, "rien de déplacé ni débité")
	p.en_duel = Callable()
	p.ressources.plats = float(p.reglages.nurserie.plats) - 0.01
	verifier_egal(p.prevoir_reproduction(1, 2).refus, "plats", "prix réel")
	verifier(not p.reproduire(1, 2), "pas de découvert")
	p.deplacer(4, "reserve")
	verifier_egal(p.prevoir_reproduction(1, 2).refus, "travail", "pas de village déserté")
	verifier_egal(p.hasard.state, etat, "aucun tirage avant paiement")


func test_deux_graines_deux_resultats_et_aucun_tirage_steam() -> void:
	for graine: int in [2, 1]:
		var p := _partie(graine)
		var a := p.trouver(1)
		a.niveau = 17
		a.xp = 13.0
		a.stade = 2
		a.variante = 3
		a.boss = true
		a.objet_steam = "42"
		a.vendable = true
		p.atelier.pieces[1] = "brassard"
		p.atelier.pieces[2] = "panier"
		p.atelier.pieces[3] = "casque"
		verifier(p.equiper(1, 1) and p.equiper(1, 2) and p.equiper(1, 3), "parent entièrement équipé")
		var offre := p.prevoir_reproduction(1, 2)
		verifier_egal(offre.objectifs, {"a": "combat", "b": "mine", "chance": 25}, "deux hauts sur les bases")
		var bebes: Array[Dictionary] = []
		p.creature_ajoutee.connect(func(c: Dictionary, origine: String) -> void:
			if origine == "reproduction":
				bebes.append(c.duplicate(true)))
		verifier(p.reproduire(1, 2), "croisement")
		p.avancer(offre.duree, true)
		verifier_egal(bebes.size(), 1, "un seul bébé")
		var bebe: Dictionary = bebes[0]
		var attendu := [100, 100, 27, 38, 82] if graine == 2 else [17, 15, 60, 38, 82]
		verifier_egal(bebe.potentiel.values(), attendu, "une source par aptitude, gain plafonné")
		print("Nurserie · graine %d · %s" % [graine, bebe.potentiel])
		verifier_egal([bebe.espece, bebe.niveau, bebe.stade, bebe.xp, bebe.variante, bebe.equipements, bebe.boss],
			[a.espece, 1, 1, 0.0, 0, {"main": 0, "corps": 0, "tete": 0, "cou": 0, "dos": 0, "pieds": 0}, false], "bébé commun sans progression héritée")
		verifier(not JSON.stringify(bebe).contains("objet_steam") and not JSON.stringify(bebe).contains("vendable"),
			"aucun objet ni droit de vente, même dans la filiation")
		verifier(not p.steam.liee(bebe.uid) and p.steam.fiches().is_empty(), "aucune instance héritée ou créée")
		verifier_egal(p.porteurs(), {1: 1, 2: 1, 3: 1}, "le parent garde sa tenue")


func test_chance_reelle_si_les_valeurs_se_recouvrent_et_plafond_gratuit() -> void:
	var p := _partie(2)
	p.trouver(2).potentiel.combat = 92
	verifier_egal(p.prevoir_reproduction(1, 2).objectifs.chance, 50, "les deux sources suffisent en combat")
	p.trouver(1).potentiel.mine = 93
	verifier_egal(p.prevoir_reproduction(1, 2).objectifs.chance, 100, "les deux seuils sont déjà assurés")
	p = _partie(2)
	var autre := p.ajouter_creature("bouloche", 1, 0, "capture")
	autre.potentiel = p.trouver(2).potentiel
	verifier(p.reproduire(1, autre.uid), "deux individus communs de même espèce")
	p.avancer(p.reproduction.oeuf.duree, true)
	var bebe: Dictionary = p.creatures.filter(func(c: Dictionary) -> bool: return c.has("ascendance"))[0]
	verifier_egal([bebe.potentiel.combat, bebe.potentiel.mine], [100, 100], "deux plafonds sans achat")


func test_oeuf_paye_preserve_apres_depart_steam_et_deux_redemarrages() -> void:
	var p := _partie(2)
	var rare := p.ajouter_rare("poelpe", 1)
	rare.objet_steam = "37"
	rare.potentiel = p.trouver(1).potentiel.duplicate()
	verifier(p.reproduire(rare.uid, 2), "parent disponible")
	var prix: int = p.reproduction.oeuf.cout.plats
	p.avancer(17, true)
	var restant: float = p.reproduction.oeuf.restant
	rare.potentiel.combat = 0
	p.creatures.erase(rare)
	p.affecter()
	verifier(p.sauvegarder(FICHIER, 1000), "sauvegarde en cours")
	var relue := Partie.new()
	relue.charger(FICHIER, 1000)
	verifier_egal(relue.vers_dict(), p.vers_dict(), "paiement et tirage au chargement")
	verifier_egal(relue.reproduction.oeuf.restant, restant, "chronomètre conservé")
	verifier(not relue.deplacer(2, "mine"), "parent présent toujours réservé")
	relue.hasard.seed = 1
	relue.reglages.nurserie.gain_potentiel = 0
	relue.reglages.nurserie.plats = 99
	relue.avancer(restant, true)
	verifier(relue.reproduction.oeuf.is_empty() and relue.deplacer(2, "mine"), "libération à terme")
	verifier(relue.sauvegarder(FICHIER, 2000), "sauvegarde après naissance")
	var suite := Partie.new()
	suite.charger(FICHIER, 2000)
	verifier_egal(suite.vers_dict(), relue.vers_dict(), "même bébé après relance")
	suite.avancer(2, true)
	var bebes := suite.creatures.filter(func(c: Dictionary) -> bool: return c.has("ascendance"))
	verifier_egal(bebes.size(), 1, "aucune duplication")
	verifier(suite.trouver(rare.uid).is_empty(), "pas de retour du parent Steam")
	verifier_egal([bebes[0].espece, bebes[0].variante, bebes[0].potentiel.combat, bebes[0].potentiel.mine],
		["poelpe", 0, 100, 100], "potentiels d'origine et bébé commun")
	verifier_egal(bebes[0].ascendance.cout.plats, prix, "tarif d'origine")


func test_deux_oeufs_en_parallele() -> void:
	var p := _partie(2)
	p.oeuf = {"espece": "capioche", "avancement": 99.0, "duree": 100.0}
	verifier(p.reproduire(1, 2), "œuf manuel à côté de l'automatique")
	var avant := p.reproduction.oeuf.duplicate(true)
	p.rechauffer_oeuf()
	verifier_egal(p.reproduction.oeuf, avant, "le coup de pouce ne vise que l'œuf automatique")
	var origines: Array[String] = []
	p.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: origines.append(origine))
	p.avancer(avant.duree, true)
	verifier_egal([origines.count("eclosion"), origines.count("reproduction")], [1, 1], "les deux naissances distinctes")


func test_recharger_une_equipe_en_conflit_ne_bloque_pas_l_aventure() -> void:
	var p := _partie(1)
	var rare := p.ajouter_rare("poelpe", 2)
	verifier(p.deplacer(4, "reserve"), "un remplaçant au repos")
	verifier(p.reproduire(1, 2), "le dernier travailleur disponible est la rare")
	p.creatures.erase(rare)
	var sauvegarde := p.vers_dict()
	sauvegarde.aventuriers = [1, 3]
	var relue := Partie.new()
	relue.depuis_dict(sauvegarde)
	verifier_egal(relue.aventuriers, [3], "le parent ne reprend pas l'aventure")
	verifier_egal(relue.trouver(1).poste, "", "le parent reste hors du village")
	verifier_egal([relue.trouver(4).consigne, relue.trouver(4).poste], ["reserve", ""], "aucune consigne effacée")
	relue.avancer(15.0, true)
	verifier(relue.ressources.minerai > 0 and relue.trouver(3).xp > 0, "le solo progresse même sans résident")
	# Plus aucun remplaçant lors de la reprise : une naissance doit suffire.
	p.creatures.erase(p.trouver(4))
	relue.depuis_dict(p.vers_dict())
	relue.simuler_hors_ligne(p.reglages.nurserie.duree_secondes)
	verifier(not relue.aventuriers.is_empty() and relue.force_equipe() > 0, "la naissance relance les deux activités")


func test_premier_duo_sans_dotation_ni_achat() -> void:
	var p := Partie.new()
	p.hasard.seed = 13
	DepartTrio.nouvelle(p)
	verifier(p.choisir_aventuriers([3]), "parents libérés par le joueur")
	for i: int in 1200:
		if p.prevoir_reproduction(1, 2).refus == "":
			break
		p.avancer(1, true)
	var avant: float = p.ressources.plats
	var prix: int = p.reglages.nurserie.plats
	verifier(p.reproduire(1, 2), "duo accessible par le jeu seul")
	verifier(is_equal_approx(p.ressources.plats, avant - prix), "le stock de la partie paie l'œuf")
	p.avancer(p.reglages.nurserie.duree_secondes, true)
	verifier_egal(p.creatures.filter(func(c: Dictionary) -> bool: return c.has("ascendance")).size(), 1, "premier bébé commun")


func test_double_plafond_par_elevage_depuis_une_partie_neuve() -> void:
	var p := Partie.new()
	p.hasard.seed = 13
	DepartTrio.nouvelle(p)
	# Les ressources et les potentiels viennent uniquement du jeu. Garder les
	# deux meilleurs candidats sur la plus faible de leurs deux aptitudes.
	p.avancer(1200, true)
	verifier(p.choisir_aventuriers([3]), "deux parents rentrent de l'aventure")
	var candidats: Array[Dictionary] = [p.trouver(1), p.trouver(2)]
	var bebe: Dictionary = {}
	for generation: int in 50:
		var accepte := p.reproduire(candidats[0].uid, candidats[1].uid)
		verifier(accepte, "paire disponible à la génération %d" % generation)
		if not accepte:
			return
		p.simuler_hors_ligne(p.reglages.nurserie.duree_secondes)
		bebe = p.creatures.back()
		verifier(bebe.has("ascendance") and bebe.variante == 0, "naissance commune")
		if bebe.potentiel.combat == 100 and bebe.potentiel.mine == 100:
			print("Nurserie · 100 combat et 100 mine en %d naissances sans achat" % (generation + 1))
			break
		candidats.append(bebe)
		candidats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return mini(a.potentiel.combat, a.potentiel.mine) > mini(b.potentiel.combat, b.potentiel.mine))
		candidats.pop_back()
	verifier_egal([bebe.potentiel.combat, bebe.potentiel.mine], [100, 100], "double plafond par le jeu seul")
