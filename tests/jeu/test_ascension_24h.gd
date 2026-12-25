## Les paliers de l'Ascension mesurés sur 24 h de jeu sans clic. À part de test_ascension.gd : le plus long test du
## banc, que lancer-tests.ps1 fait partir en premier dans son propre Godot.
extends "res://tests/cas_de_test.gd"

const Ascension := preload("res://tests/jeu/test_ascension.gd")
const Partie := Ascension.Partie
const HEURE := Ascension.HEURE

var _appui := Ascension.new()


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
	var p := _appui._neuve()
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
	verifier_egal([dix, carnet, ouvertures[0]], [4167, Ascension.CARNET_COMPLET, 4167], "références du palier 1 intactes")
	verifier(ouvertures.size() >= 4, "au moins trois paliers montés après le premier")
	for i: int in range(1, ouvertures.size()):
		verifier(ouvertures[i] - ouvertures[i - 1] <= 6 * HEURE, "un nouveau palier au moins toutes les six heures")
	verifier(pire <= 2 and defaites <= 12, "aucune boucle de défaites (%d, pire suite %d)" % [defaites, pire])
	verifier(releves[8].pieces <= 40 and releves[24].pieces <= 80, "loin des 425 pièces")
	verifier(releves[8].legendaires <= 2 and releves[24].legendaires <= 4, "le légendaire reste rare")
	# Le sommet ne se rejoue plus sans clic : son record d'avant l'Ascension est encore là.
	verifier_egal(a.carnet.vers_dict().keys(), records.keys(), "dix records")
	verifier(_appui._relue(p.vers_dict()).aventure.carnet.total() == 30, "tampons toujours crédibles après 24 h")
