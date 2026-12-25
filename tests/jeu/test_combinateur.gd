## Raphaël, 2026-12-16 : trois Mons d'une espèce entrent, un seul de la même espèce sort, ses stats tirées au hasard.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const APTITUDES := Partie.Caracteristiques.APTITUDES


## L'équipe de départ (1, 2, 3) est en route. Les trois Bouloches suivantes sont libres.
func _partie(graine := 7) -> Partie:
	var p := Partie.new()
	sans_chance(p)
	DepartTrio.nouvelle(p)
	for niveau: int in [4, 14, 9]:
		p.ajouter_creature("bouloche", niveau, 0, "capture")
	p.hasard.seed = graine
	return p


func test_trois_mons_en_donnent_un_de_la_meme_espece_au_meilleur_niveau() -> void:
	var p := _partie()
	p.trouver(5).xp = 12.0
	p.atelier.pieces[1] = "brassard"
	verifier(p.equiper(4, 1), "un des trois porte une pièce")
	var arrivees: Array = []
	p.creature_ajoutee.connect(func(c: Dictionary, origine: String) -> void: arrivees.append([c.uid, origine]))
	var ressources := p.ressources.duplicate()
	var sorti := p.combiner([4, 5, 6])
	verifier_egal([sorti.espece, sorti.niveau, sorti.xp, sorti.stade, sorti.variante, sorti.boss],
		["bouloche", 14, 12.0, 2, 0, false], "même espèce, meilleur niveau gardé, jamais rare")
	verifier_egal(p.creatures.map(func(c: Dictionary) -> int: return c.uid), [1, 2, 3, 7], "trois entrent, un sort")
	verifier_egal(arrivees, [[7, "combinaison"]], "une seule arrivée annoncée")
	verifier_egal([p.pieces_libres(), p.ressources], [[1] as Array[int], ressources], "pièce rendue au sac, rien à payer")
	verifier_egal(p.competences.disponibles(sorti) + sorti.rangs.values().reduce(func(a: int, b: int) -> int: return a + b, 0),
		13, "tous les points du niveau 14")
	var copie := Partie.new()
	copie.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict(), "", true, true)))
	verifier_egal([copie.trouver(7).potentiel, copie.trouver(7).niveau], [sorti.potentiel, 14], "le même Mon après relance")


func test_les_stats_sont_tirees_de_0_a_100_et_changent_a_chaque_fois() -> void:
	var tirages := {}
	var bornes := [100, 0]
	for graine: int in 120:
		var p := _partie(graine)
		var potentiel: Dictionary = p.combiner([4, 5, 6]).potentiel
		verifier_egal(potentiel.keys(), APTITUDES, "les cinq aptitudes")
		tirages[potentiel.values()] = true
		for valeur: int in potentiel.values():
			bornes = [mini(bornes[0], valeur), maxi(bornes[1], valeur)]
	verifier_egal(tirages.size(), 120, "aucun tirage répété")
	verifier(bornes[0] >= 0 and bornes[0] < 5 and bornes[1] > 95 and bornes[1] <= 100, "toute l'échelle sert : %s" % [bornes])


func test_les_refus_ne_consomment_rien() -> void:
	var p := _partie()
	p.ajouter_creature("patatou", 1, 0, "capture")
	p.ajouter_creature("bouloche", 1, 0, "capture")
	p.ajouter_creature("bouloche", 1, 0, "capture")
	p.demonstration = true
	p.ajouter_rare("bouloche", 1)
	p.demonstration = false
	p.ressources.plats = 10.0
	verifier(p.reproduire(8, 9), "deux Bouloches à la nurserie")
	p.en_duel = func(uid: int) -> bool: return uid == 6
	var avant := p.vers_dict()
	var etat := p.hasard.state
	for cas: Array in [[[], "choix"], [[4, 5], "choix"], [[4, 5, 5], "identique"], [[4, 5, 99], "absent"],
			[[4, 5, 7], "espece"], [[4, 5, 1], "aventure"], [[4, 5, 8], "nurserie"], [[4, 5, 10], "rare"], [[4, 5, 6], "duel"]]:
		var choix: Array[int] = []
		choix.assign(cas[0])
		verifier_egal(p.prevoir_combinaison(choix), cas[1], "motif pour %s" % [choix])
		verifier(p.combiner(choix).is_empty(), "refus au clic pour %s" % [choix])
	verifier_egal([p.vers_dict(), p.hasard.state], [avant, etat], "ni Mon perdu ni hasard consommé")
	p.en_duel = Callable()
	verifier_egal(p.prevoir_combinaison([4, 5, 6]), "", "possible après le duel")


## Le boss capturé prouve la victoire dans la sauvegarde. Le fondre ne doit pas effacer le tampon.
func test_le_boss_combine_garde_sa_victoire_et_son_bonus() -> void:
	var p := _partie()
	for i: int in 150:
		if p.aventure.boss_vaincus.has("tricopaga"):
			break
		p.avancer(1.0, true)
	var boss: int = p.aventure.boss_vaincus.tricopaga
	var choix: Array[int] = [boss]
	for i: int in 2:
		choix.append(p.ajouter_creature("tricopaga", 2, 0, "capture").uid)
	var sorti := p.combiner(choix)
	verifier_egal([sorti.boss, p.aventure.boss_vaincus.tricopaga], [true, sorti.uid], "le titre passe au Mon sorti")
	var copie := Partie.new()
	copie.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict(), "", true, true)))
	verifier_egal([copie.aventure.boss_vaincus.get("tricopaga", 0), copie.aventure.carnet.carte(1).boss], [sorti.uid, true],
		"victoire encore prouvée après relance")


## À la relecture, un record est comparé aux Mons présents. Ceux qui l'ont battu peuvent avoir été combinés depuis.
func test_un_record_survit_a_la_combinaison_de_ses_auteurs() -> void:
	var p := _partie()
	p.avancer(36.0, true)
	var trio: Array[int] = []
	for i: int in 3:
		var mineur := p.ajouter_creature("escarwagon", 30, 0, "capture")
		for cle: String in APTITUDES:
			mineur.potentiel[cle] = 100
		verifier(p.choisir_priorite(mineur.uid, "recolte"), "mineur")
		trio.append(mineur.uid)
	verifier(p.choisir_aventuriers(trio) and p.aventure.choisir_carte(1), "trio de mineurs sur la Mine")
	p.avancer(p.aventure.repos, true)
	for i: int in 200:
		p.avancer(1.0, true)
		if p.aventure.repos > 0:
			break
	var record: int = p.aventure.carnet.carte(1).record_recolte
	verifier(record > 85, "record réservé à ce trio : %d" % record)
	verifier(p.choisir_aventuriers([1, 2, 3]), "trio libéré")
	p.hasard.seed = 1
	verifier(not p.combiner(trio).is_empty(), "les auteurs du record sont combinés")
	for tour: int in 2:
		var copie := Partie.new()
		sans_chance(copie)
		copie.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict(), "", true, true)))
		verifier_egal(copie.aventure.carnet.carte(1).record_recolte, record, "record gardé, relance %d" % (tour + 1))
		p = copie
	var triche := p.vers_dict()
	triche.aventure.carnet.tricopaga.recolte = 400
	p.depuis_dict(triche)
	verifier_egal(p.aventure.carnet.carte(1).record_recolte, 0, "un record impossible reste refusé")
	for abime: Variant in [5, {"inconnu": {}}, {"escarwagon": {"nombre": "x"}}, {"escarwagon": 3}]:
		triche.fondus = abime
		p.depuis_dict(triche)
		verifier(p.combinateur.fondus.is_empty(), "mémoire abîmée ignorée : %s" % [abime])


func test_les_trois_plus_faibles_sont_choisis_parmi_les_mons_libres() -> void:
	var p := _partie()
	verifier_egal([p.trouver(1).espece, p.trouver(1).niveau, p.aventuriers.has(1)], ["bouloche", 1, true], "le plus faible est dans l'équipe")
	verifier_egal(p.plus_faibles("bouloche"), [4, 6, 5] as Array[int], "du plus faible au plus fort, sans l'équipe")
	p.ajouter_creature("bouloche", 4, 0, "capture")
	p.trouver(4).potentiel = Partie.Caracteristiques.potentiel(4, "bouloche", {"combat": 90, "mine": 90, "ferme": 90, "atelier": 90, "cuisine": 90})
	p.trouver(7).potentiel = Partie.Caracteristiques.potentiel(7, "bouloche", {"combat": 89, "mine": 89, "ferme": 89, "atelier": 89, "cuisine": 89})
	verifier_egal(p.plus_faibles("bouloche"), [7, 4, 6] as Array[int], "à niveau égal, les stats départagent")
	p.atelier.pieces[1] = "brassard"
	verifier(p.equiper(7, 1), "le plus faible porte une pièce")
	verifier_egal(p.plus_faibles("bouloche"), [7, 4, 6] as Array[int], "sa pièce retourne au sac, elle ne compte pas")
	p.en_duel = func(uid: int) -> bool: return uid == 7
	verifier_egal(p.plus_faibles("bouloche"), [4, 6, 5] as Array[int], "un Mon en duel est laissé")
	p.en_duel = func(uid: int) -> bool: return uid in [6, 7]
	verifier_egal(p.plus_faibles("bouloche"), [] as Array[int], "moins de trois libres : rien")
