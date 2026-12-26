## Un seul Mon porte chaque coup, à tour de rôle. Les forces, la durée et le butin ignorent qui frappe.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Aventure := Partie.Aventure
const DepartTrio := preload("res://tests/depart_trio.gd")


func _partie(places: int) -> Partie:
	var p := Partie.new()
	p.hasard.seed = 7
	p.hasard_butin.seed = 7
	DepartTrio.nouvelle(p)
	verifier(p.choisir_aventuriers([1, 2, 3].slice(0, places)), "%d places" % places)
	return p


func test_designer_ne_change_ni_degats_ni_duree_ni_butin() -> void:
	for places: int in [1, 2, 3]:
		var regles := Partie.lire_json("res://donnees/aventure.json")
		var avec := Aventure.new(regles)
		var sans := Aventure.new(regles)
		var forces := _partie(places)._forces_equipe(_partie(places).creatures.slice(0, places))
		var muettes := forces.duplicate(true)
		muettes.erase("membres")
		var coups := 0
		for s: int in 1800:
			var a := avec.avancer(forces[avec.aptitude()], forces)
			var b := sans.avancer(muettes[sans.aptitude()], muettes)
			coups += int(not a.coup.is_empty())
			if a.gain != b.gain or a.speciales != b.speciales or avec.vers_dict() != sans.vers_dict() or not b.coup.is_empty():
				verifier(false, "%d places : écart à la seconde %d" % [places, s])
				return
		verifier(coups > 200, "%d places : %d coups comparés" % [places, coups])


func test_chacun_son_tour_a_une_deux_et_trois_places() -> void:
	for places: int in [1, 2, 3]:
		var membres := [11, 12, 13].slice(0, places)
		var a := Aventure.new(Partie.lire_json("res://donnees/aventure.json"))
		var forces := {"membres": membres, "effectif": places}
		var suite: Array[int] = []
		while suite.size() < 12:
			var coup: Dictionary = a.avancer(4.0, forces).coup
			if not coup.is_empty():
				suite.append(coup.porteur)
				verifier(coup.speciale.is_empty(), "aucune spéciale sans compétence")
		for i: int in suite.size():
			verifier_egal(suite[i], membres[i % places], "%d places, coup %d" % [places, i])


func test_la_speciale_est_portee_par_son_auteur_et_personne_n_est_oublie() -> void:
	for periodes: Array in [[2, 2, 0], [3, 3, 3], [2, 0, 0], [1, 0, 0], [2, 3, 5]]:
		var a := Aventure.new(Partie.lire_json("res://donnees/aventure.json"))
		var forces := {"membres": [11, 12, 13], "effectif": 3, "attaques": []}
		for i: int in 3:
			if periodes[i] > 0:
				forces.attaques.append({"uid": 11 + i, "id": "a%d" % i, "effet": "degats", "valeur": 0, "periode": periodes[i]})
		var dernier := {11: 0, 12: 0, 13: 0}
		var vus := {}
		var n := 0
		var prevu: Array[Dictionary] = []
		while n < 60:
			if a.secondes == a.secondes_par_coup - 1 and a.repos == 0:
				prevu = a.prochains_tours(forces, 3)
			var coup: Dictionary = a.avancer(1.0, forces).coup
			if coup.is_empty():
				continue
			n += 1
			verifier_egal([coup.porteur, coup.speciale], [prevu[0].porteur, prevu[0].speciale], "le coup annoncé est le coup joué")
			if not coup.speciale.is_empty():
				verifier_egal(coup.speciale.uid, coup.porteur, "l'auteur porte sa spéciale")
				vus[coup.porteur] = true
			dernier[coup.porteur] = n
			for uid: int in dernier:
				verifier(n - dernier[uid] <= 8, "%s : le Mon %d attend %d coups" % [periodes, uid, n - dernier[uid]])
		for i: int in 3:
			verifier(periodes[i] == 0 or vus.has(11 + i), "%s : la spéciale du Mon %d se voit" % [periodes, 11 + i])


func test_la_partie_annonce_le_coup_avant_ses_gains() -> void:
	var p := _partie(3)
	var recus: Array[Dictionary] = []
	p.coup_porte.connect(func(coup: Dictionary) -> void: recus.append(coup))
	var avant := p.vers_dict()
	verifier_egal(p.aventure.prochains_tours(p.forces_en_route(), 3).map(func(t: Dictionary) -> int: return t.porteur), [1, 2, 3], "annonce")
	verifier_egal(p.vers_dict(), avant, "annoncer ne joue rien")
	p.avancer(9, true)
	verifier_egal(recus.size(), 3, "un signal par coup")
	verifier_egal(recus[0].id_rencontre, 1, "rencontre qui a reçu le coup")
	verifier(not p.vers_dict().aventure.has("tours"), "rien de neuf dans la sauvegarde")
