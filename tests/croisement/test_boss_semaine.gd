## Boss de la semaine entre amis (scripts/croisement/boss_semaine.gd) : coup commun au passage d'une équipe, parts des
## amis relues dans leur fichier d'équipe, paliers crédités sans clic et une seule fois, semaine du lundi 0 h UTC,
## sauvegarde et réglages relus sans confiance. « Cas N » : les cas limites numérotés du cadrage.
extends "res://tests/cas_de_test.gd"

const BossSemaine := preload("res://scripts/croisement/boss_semaine.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const Duel := preload("res://scripts/croisement/duel.gd")
const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Croisement := preload("res://scripts/croisement/croisement.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const FauxSteam := preload("res://tests/steam/faux_steam.gd")
const HistoriqueDuels := preload("res://scripts/interface/historique_duels.gd")

## Dimanche 27 décembre 2026 23:59:59 UTC (semaine 2972), puis lundi 28 décembre 2026 0 h UTC (semaine 2973).
const DIMANCHE := 1798415999
const LUNDI := 1798416000
const SEMAINE := 604800
const EVOLUTION := 10
const AMI := 76561190000000021
const AUTRE_AMI := 76561190000000022
const RIVAL := 76561190000000011
const IMAGE := 1.0 / 15.0
const LARGEUR := 1920
const CLES := ["BOSS_SEMAINE_TITRE", "BOSS_SEMAINE_LIGNE", "BOSS_SEMAINE_PV", "BOSS_SEMAINE_PARTS", "BOSS_SEMAINE_AIDE",
	"BOSS_SEMAINE_FIN", "BOSS_SEMAINE_JOURS", "BOSS_SEMAINE_AUTRES", "BOSS_SEMAINE_PALIER"]

var _heure: float = LUNDI
var _credits: Array = []
var _bande: Node2D = null


func _regles() -> Dictionary:
	return Partie.lire_json(BossSemaine.CHEMIN_REGLAGES)


func _duel() -> Dictionary:
	return _regles().duel


func _horloge() -> float:
	return _heure


## Un boss réglé comme le jeu (ou avec `regles`), à l'heure de _heure.
func _boss(regles: Variant = null) -> BossSemaine:
	var b := BossSemaine.new()
	b.configurer(_regles().boss_semaine if regles == null else regles, Partie.lire_json("res://donnees/aventure.json").niveaux)
	b.horloge = _horloge
	b.depuis_dict(null)
	return b


func _crediter(ressource: String, quantite: float) -> float:
	_credits.append([ressource, quantite])
	return quantite


func _membres(niveaux: Array, variante := 0, espece := "bouloche") -> Array:
	var equipe := []
	for niveau: Variant in niveaux:
		equipe.append({"espece": espece, "variante": variante, "niveau": niveau})
	return equipe


func _ami(nom: Variant, d: Variant, s: Variant = 2973, rival := false) -> Dictionary:
	var fantome := {"nom": nom, "score": 10, "equipe": _membres([3]), "boss": {"d": d, "s": s}}
	if rival:
		fantome["rival"] = true
	return fantome


func _monter() -> Jeu:
	effacer_partie_de_test()
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	var jeu: Jeu = _bande.get_node("Jeu") as Jeu
	jeu._sur_place_changee(Vector2i(LARGEUR, Bande.HAUTEUR))
	jeu.partie.boss_semaine.horloge = _horloge
	jeu.partie.boss_semaine.depuis_dict(null)
	return jeu


func _demonter() -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(_bande)
	_bande.free()


func _image(jeu: Jeu) -> void:
	var croisement: Croisement = jeu.croisement as Croisement
	for visuel: CreatureJeu in croisement.visuels:
		visuel._process(IMAGE)
	for enfant: Node in _bande.get_node("Creatures").get_children():
		if enfant is CreatureJeu:
			(enfant as CreatureJeu)._process(IMAGE)
	croisement.avancer(IMAGE)


func test_un_coup_additionne_les_attaques_des_deux_equipes() -> void:
	_heure = LUNDI
	var b := _boss()
	# Attaque du duel (donnees/croisement.json) : 2 + niveau, × 1,5 au stade 2 ; deux coups par passage.
	var coup := b.frapper(_membres([3, 5]), _membres([4]), _duel(), EVOLUTION)
	verifier_egal(coup, (5 + 7 + 6) * 2, "cas 1 : attaques des deux équipes × coups_par_passage")
	verifier_egal(b.ma_part, coup, "cas 1 : le coup s'ajoute à la part du joueur")
	verifier_egal(b.frapper(_membres([12]), [], _duel(), EVOLUTION), roundi(14 * 1.5) * 2, "stade 2 : comme le duel")
	var rare := _boss().frapper(_membres([6, 6], 3, "baobo"), _membres([6], 2, "ornisoc"), _duel(), EVOLUTION)
	var commune := _boss().frapper(_membres([6, 6], 0, "bouloche"), _membres([6], 0, "patatou"), _duel(), EVOLUTION)
	verifier_egal(rare, commune, "cas 4 : rare et commune de même niveau font les mêmes dégâts")


func test_un_membre_mal_forme_compte_au_niveau_1_et_une_equipe_vide_ne_frappe_pas() -> void:
	_heure = LUNDI
	var b := _boss()
	var coup := b.frapper([{"espece": "bouloche", "niveau": "douze"}, 7, {"niveau": NAN}, {}], [], _duel(), EVOLUTION)
	verifier_egal(coup, 4 * 3 * 2, "cas 3 : chaque membre mal formé compte au niveau 1")
	verifier_egal(_boss().frapper([{"niveau": 1e300}], [], _duel(), EVOLUTION), roundi((2 + BossSemaine.NIVEAU_MAX) * 1.5) * 2,
		"niveau absurde : borné, sans débordement")
	var vide := _boss()
	verifier_egal(vide.frapper([], [], _duel(), EVOLUTION), 0, "cas 2 : deux équipes vides, aucun coup")
	verifier_egal(vide.frapper("pas une équipe", null, _duel(), EVOLUTION), 0, "équipes mal formées : aucun coup")
	verifier_egal(vide.ma_part, 0, "cas 2 : la part ne bouge pas")
	verifier_egal(vide.frapper([], _membres([4]), _duel(), EVOLUTION), 6 * 2, "cas 5 : équipe du joueur vide, l'autre frappe seule")
	verifier(_boss().frapper(_membres([1, 1, 1, 1, 1, 1, 1]), [], _duel(), EVOLUTION) == 5 * 3 * 2,
		"au plus 5 créatures par équipe")


func test_les_parts_des_amis_s_additionnent_a_celle_du_joueur() -> void:
	_heure = LUNDI
	var b := _boss()
	var coup := b.frapper(_membres([5]), _membres([4]), _duel(), EVOLUTION)
	verifier(b.recevoir([_ami("Mochi", 400), _ami("Plume", 1600), _ami("Tonio", 800)]), "les parts arrivent")
	verifier_egal(b.parts, {"Mochi": 400, "Plume": 1600, "Tonio": 800}, "une part par ami, sous son nom")
	verifier_egal(b.total(), coup + 2800, "total = part du joueur + parts des amis")
	verifier(not b.recevoir([_ami("Xena", 9000, 2973, true)]) and not b.parts.has("Xena"),
		"cas 6 : la part d'un rival n'est pas additionnée")
	verifier(not b.recevoir([_ami("Mochi", 300)]), "cas 11 : une part plus petite (fichier plus ancien) ne remplace pas")
	verifier(b.recevoir([_ami("Mochi", 500), _ami("Mochi", 450)]) and b.parts["Mochi"] == 500,
		"cas 11 : le même nom deux fois, une seule part, la plus grande")
	verifier(not b.recevoir([_ami("", 700), _ami("   ", 700), _ami(12, 700), "pas un ami", null]), "cas 12 : nom vide ignoré")
	verifier_egal(b.total(), coup + 2900, "total après les répétitions")
	verifier_egal(b.classement()[0], {"nom": "Plume", "degats": 1600, "moi": false}, "le plus gros dégât d'abord")
	verifier(b.classement().any(func(l: Dictionary) -> bool: return l.moi and l.degats == coup), "le joueur figure au classement")
	var foule := _boss()
	var amis: Array = []
	for i: int in 35:
		amis.append(_ami("Ami%02d" % i, 100 + i))
	foule.recevoir(amis)
	verifier_egal(foule.parts.size(), 30, "cas 13 : au plus 30 parts")
	verifier(not foule.parts.has("Ami04") and foule.parts.has("Ami05") and foule.parts.has("Ami34"),
		"cas 13 : les plus grosses parts restent")


func test_un_champ_boss_mal_forme_ou_d_une_autre_semaine_est_ignore() -> void:
	_heure = LUNDI
	var b := _boss()
	verifier(not b.recevoir([{"nom": "Noa", "score": 3, "equipe": _membres([3])}]) and b.parts.is_empty(),
		"cas 7 : fichier d'un ancien jeu, sans champ boss : part 0")
	for champ: Variant in ["texte", 12, [400, 2973], {"d": "400", "s": 2973}, {"d": NAN, "s": 2973},
			{"d": INF, "s": 2973}, {"d": 400}, {"s": 2973}, {"d": 400.5, "s": 2973}, {"d": 400, "s": 2973.5}]:
		verifier_egal(b.part_lue(champ), -1, "cas 8 : %s refusé" % var_to_str(champ))
	verifier_egal(b.part_lue({"d": 400, "s": 2972}), -1, "cas 9 : semaine passée")
	verifier_egal(b.part_lue({"d": 400, "s": 2974}), -1, "cas 9 : semaine à venir")
	verifier_egal(b.part_lue({"d": -5, "s": 2973}), -1, "cas 10 : part négative refusée")
	verifier_egal(b.part_lue({"d": 1e15, "s": 2973}), 8000, "cas 10 : part énorme bornée à la part d'un ami")
	verifier_egal(b.part_lue({"d": 400.0, "s": 2973.0}), 400, "jumeau : entiers relus en flottants par le JSON, acceptés")
	b.recevoir([_ami("Lou", 1e15), _ami("Zoé", 1e15), _ami("Noa", 1e15)])
	verifier_egal(b.total(), b.pv_max, "le total ne dépasse jamais les points de vie du boss")


## Défense contre les robots (AGENTS.md) : sans serveur, le fichier d'un ami peut être forgé. Sa part compte au plus
## pour part_ami_max_pourcent des points de vie : seul, il ne donne jamais tous les paliers.
func test_un_fichier_d_ami_forge_ne_donne_pas_tous_les_paliers() -> void:
	_heure = LUNDI
	_credits.clear()
	var b := _boss()
	verifier(b.recevoir([_ami("Lou", 1e15)]), "la part forgée arrive")
	verifier_egal(b.parts, {"Lou": 8000}, "ramenée à la part maximale d'un ami : 40 % des 20 000 points de vie")
	var pourcents := []
	for palier: Dictionary in b.donner_paliers(_crediter):
		pourcents.append(palier.pourcent)
	verifier_egal(pourcents, [10, 25], "un seul fichier forgé n'atteint ni 50 % ni 100 %")
	var regle := _boss({"pv": 1000, "part_ami_max_pourcent": 500})
	verifier_egal(regle.part_ami_max(), 1000, "réglage au-delà de 100 % : ramené à 100 %")
	regle.configurer({"pv": 1000, "part_ami_max_pourcent": "x"}, null)
	verifier_egal(regle.part_ami_max(), 400, "réglage qui n'est pas un nombre : 40 % par défaut")
	regle.configurer({"pv": 1000, "part_ami_max_pourcent": 0}, null)
	verifier_egal(regle.part_ami_max(), 10, "réglage nul : au moins 1 %")
	regle.configurer({"pv": 1, "part_ami_max_pourcent": 1}, null)
	verifier_egal(regle.part_ami_max(), 1, "un seul point de vie : un ami apporte au moins 1")


func test_coup_borne_boss_vaincu_et_deux_paliers_d_un_coup() -> void:
	_heure = LUNDI
	_credits.clear()
	var b := _boss({"pv": 100, "coups_par_passage": 1, "paliers": [{"pourcent": 10, "gains": {"minerai": 1}},
		{"pourcent": 25, "gains": {"recolte": 2}}, {"pourcent": 100, "gains": {"outils": 3}}]})
	verifier_egal(b.frapper(_membres([8, 8]), _membres([8]), _duel(), EVOLUTION), 30, "(10 + 10 + 10) × 1")
	verifier_egal(b.donner_paliers(_crediter), [{"pourcent": 10, "gains": {"minerai": 1.0}},
		{"pourcent": 25, "gains": {"recolte": 2.0}}], "cas 16 : deux paliers franchis d'un coup, crédités dans l'ordre")
	verifier_egal(b.donner_paliers(_crediter), [], "cas 16 : une seule fois chacun")
	verifier_egal(b.frapper(_membres([30, 30, 30]), _membres([30, 30]), _duel(), EVOLUTION), 70,
		"cas 15 : coup borné aux points de vie restants")
	verifier_egal([b.total(), b.restants()], [100, 0], "boss vaincu")
	verifier_egal(b.donner_paliers(_crediter), [{"pourcent": 100, "gains": {"outils": 3.0}}], "dernier palier")
	verifier_egal(b.frapper(_membres([30]), _membres([30]), _duel(), EVOLUTION), 0, "cas 14 : boss à 0, plus rien ne bouge")
	verifier_egal(b.ma_part, 100, "cas 14 : la part reste aux points de vie du boss")
	verifier_egal(b.donner_paliers(_crediter), [], "cas 14 : aucune récompense en plus")
	verifier_egal(_credits, [["minerai", 1.0], ["recolte", 2.0], ["outils", 3.0]], "chaque gain crédité une seule fois")


func test_caisse_presque_pleine_seul_le_gain_reel_est_compte() -> void:
	_heure = LUNDI
	var p := Partie.new()
	p.nouvelle()
	p.activer_tout_seul(false)
	p.boss_semaine.horloge = _horloge
	p.boss_semaine.depuis_dict(null)
	var plafond: float = p.plafond_ressource("minerai")
	p.ressources.minerai = plafond - 0.25
	var recolte: float = p.ressources.recolte
	p.boss_semaine.recevoir([_ami("Plume", 2000)])
	verifier_egal(p.boss_semaine.donner_paliers(p.crediter), [{"pourcent": 10, "gains": {"minerai": 0.25, "recolte": 12.0}}],
		"cas 17 : seul ce qui entre dans la caisse est compté")
	verifier_egal(p.boss_semaine.donnes, [10], "cas 17 : le palier est quand même marqué donné")
	verifier_egal([p.ressources.minerai, p.ressources.recolte], [plafond, recolte + 12.0], "caisse du compte créditée")
	verifier_egal(p.boss_semaine.donner_paliers(p.crediter), [], "pas de second versement")
	for palier: Dictionary in Partie.lire_json(BossSemaine.CHEMIN_REGLAGES).boss_semaine.paliers:
		for ressource: String in palier.gains:
			verifier(p.ressources.has(ressource), "%s : une ressource de la caisse du compte" % ressource)


func test_la_semaine_change_le_lundi_a_0_h_utc() -> void:
	_heure = DIMANCHE
	_credits.clear()
	var b := _boss({"pv": 1000, "paliers": [{"pourcent": 10, "gains": {"minerai": 1}}]})
	verifier_egal(b.semaine, 2972, "dimanche 23:59:59 UTC : semaine 2972")
	var boss_dimanche := b.boss()
	b.frapper(_membres([5]), _membres([5]), _duel(), EVOLUTION)
	b.recevoir([_ami("Mochi", 400, 2972)])
	b.donner_paliers(_crediter)
	var etat := b.vers_dict()
	_heure = LUNDI - SEMAINE
	verifier(not b.actualiser() and b.vers_dict() == etat, "cas 19 : même semaine (lundi 21 à 0 h), état gardé")
	_heure = LUNDI
	verifier(b.actualiser(), "cas 18 : une seconde plus tard, lundi 0 h UTC, nouvelle semaine")
	verifier(b.vers_dict() == {"s": 2973, "moi": 0, "donnes": []} and b.parts.is_empty(), "cas 18 : parts et paliers remis à zéro")
	verifier_egal(b.restants(), b.pv_max, "cas 18 : points de vie pleins")
	verifier(b.boss() != boss_dimanche and b.boss() != "", "cas 18 : nouveau boss (%s puis %s)" % [boss_dimanche, b.boss()])
	verifier_egal(b.secondes_restantes(), SEMAINE, "le prochain boss dans une semaine")
	b.frapper(_membres([5]), [], _duel(), EVOLUTION)
	var part := b.ma_part
	_heure = DIMANCHE
	verifier(not b.actualiser() and b.ma_part == part, "cas 20 : horloge reculée d'une semaine au plus, état gardé")
	_heure = DIMANCHE - SEMAINE
	verifier(b.actualiser() and b.semaine == 2971 and b.ma_part == 0, "horloge reculée de deux semaines : état remis à zéro")
	_heure = LUNDI + 3 * SEMAINE
	_credits.clear()
	verifier(b.actualiser() and b.semaine == 2976, "cas 19 : jeu fermé 3 semaines, boss de la semaine en cours")
	verifier(b.donner_paliers(_crediter).is_empty() and _credits.is_empty(), "cas 19 : rien pour les semaines manquées")


func test_le_boss_tourne_parmi_les_dix_boss_de_l_aventure() -> void:
	var attendus: Array = []
	for niveau: Dictionary in Partie.lire_json("res://donnees/aventure.json").niveaux:
		attendus.append(niveau.boss)
	var especes: Dictionary = Partie.new().especes
	var vus: Array = []
	for i: int in attendus.size():
		_heure = LUNDI + i * SEMAINE + 4321
		var b := _boss()
		vus.append(b.boss())
		verifier_egal(_boss().boss(), b.boss(), "même semaine, même boss sur tous les PC")
		verifier_egal(b.pv_max, 20000, "mêmes points de vie sur tous les PC")
		verifier(especes.has(b.boss()), "%s : une espèce du jeu" % b.boss())
	vus.sort()
	attendus.sort()
	verifier_egal(vus, attendus, "les 10 boss de l'aventure, chacun son tour")


func test_sauvegarde_relue_sans_confiance() -> void:
	_heure = LUNDI
	_credits.clear()
	var b := _boss()
	b.frapper(_membres([5, 5]), _membres([4]), _duel(), EVOLUTION)
	b.recevoir([_ami("Mochi", 400), _ami("Plume", 1600)])
	verifier_egal(b.donner_paliers(_crediter).size(), 1, "10 % atteints")
	var etat := b.vers_dict()
	var relu: Variant = JSON.parse_string(JSON.stringify(etat))
	var b2 := _boss()
	b2.depuis_dict(relu)
	verifier_egal(b2.vers_dict(), etat, "sauvegarde puis rechargement : état identique")
	verifier(b2.parts.is_empty(), "les parts des amis ne sont pas sauvegardées : elles reviennent avec leurs fichiers")
	b2.recevoir([_ami("Mochi", 400), _ami("Plume", 1600)])
	verifier(b2.donner_paliers(_crediter).is_empty() and _credits.size() == 2, "un palier donné ne l'est jamais deux fois")
	var neuf := {"s": 2973, "moi": 0, "donnes": []}
	var relire := func(sauve: Variant) -> Dictionary:
		var c := _boss()
		c.depuis_dict(sauve)
		return c.vers_dict()
	verifier_egal(relire.call(null), neuf, "cas 21 : sauvegarde absente, état neuf")
	for abimee: Variant in ["texte", [], {"s": "2973", "moi": 1, "donnes": []}, {"s": NAN, "moi": 1, "donnes": []},
			{"s": 2973.5, "moi": 1, "donnes": []}, {"s": -1, "moi": 1, "donnes": []}, {"s": 2973, "moi": "12", "donnes": []},
			{"s": 2973, "moi": INF, "donnes": []}, {"s": 2973, "moi": 12, "donnes": "x"}, {"s": 2973, "moi": 12}]:
		verifier_egal(relire.call(abimee), neuf, "cas 22 : %s refusée" % var_to_str(abimee))
	verifier_egal(relire.call({"s": 2973, "moi": -50, "donnes": [10, 10, 33, "x", 25.5, -10]}),
		{"s": 2973, "moi": 0, "donnes": [10]}, "cas 22 : part négative à 0, palier inconnu ou répété ignoré")
	verifier_egal(relire.call({"s": 2973, "moi": 1e30, "parts": {"Lou": 3}, "donnes": []}),
		{"s": 2973, "moi": 20000, "donnes": []}, "cas 22 : part énorme bornée ; parts d'amis d'un ancien fichier ignorées")
	verifier_egal(relire.call({"s": 2974, "moi": 12, "donnes": []}).moi, 12,
		"cas 20 : sauvegarde en avance d'une semaine (horloge reculée) : gardée")
	verifier_egal(relire.call({"s": 2975, "moi": 12, "donnes": []}), neuf,
		"cas 20 : sauvegarde en avance de plus d'une semaine : refusée")
	verifier_egal(relire.call({"s": 2972, "moi": 12, "donnes": [10]}), neuf, "sauvegarde de la semaine passée : remise à zéro")


func test_la_partie_garde_le_boss_dans_sa_sauvegarde() -> void:
	_heure = LUNDI
	var p := Partie.new()
	p.nouvelle()
	p.boss_semaine.horloge = _horloge
	p.boss_semaine.depuis_dict(null)
	p.boss_semaine.frapper(_membres([5, 5]), _membres([4]), _duel(), EVOLUTION)
	p.boss_semaine.recevoir([_ami("Plume", 1600)])
	p.boss_semaine.donner_paliers(p.crediter)
	var sauve: Dictionary = JSON.parse_string(JSON.stringify(p.vers_dict()))
	verifier(sauve.has("boss_semaine"), "la sauvegarde porte le boss de la semaine")
	var p2 := Partie.new()
	p2.boss_semaine.horloge = _horloge
	p2.depuis_dict(sauve)
	verifier_egal(p2.boss_semaine.vers_dict(), p.boss_semaine.vers_dict(), "relu tel quel")
	sauve.erase("boss_semaine")
	var p3 := Partie.new()
	p3.boss_semaine.horloge = _horloge
	p3.depuis_dict(sauve)
	verifier_egal(p3.boss_semaine.vers_dict(), {"s": 2973, "moi": 0, "donnes": []},
		"cas 21 : ancienne sauvegarde sans la clé, boss neuf")
	p.nouvelle()
	verifier_egal(p.boss_semaine.ma_part, 0, "une nouvelle partie repart de zéro")


func test_reglages_absents_ou_faux() -> void:
	_heure = LUNDI
	var b := BossSemaine.new()
	b.configurer(null, null)
	verifier_egal([b.pv_max, b.coups_par_passage, b.parts_max, b.paliers.size()], [20000, 2, 30, 4],
		"cas 23 : section absente, valeurs par défaut")
	verifier_egal(b.boss(), "", "sans boss connu : aucun")
	b.configurer({"pv": -5, "coups_par_passage": "trois", "parts_max": 0, "paliers": [
		{"pourcent": 50, "gains": {"minerai": 1}}, {"pourcent": 10, "gains": {"recolte": -4, "outils": 2, "plats": "2"}},
		{"pourcent": 250, "gains": {"plats": 3}}, {"pourcent": 50, "gains": {"minerai": 2, "outils": 1}},
		{"pourcent": "x"}, "pas un palier", {"pourcent": 0, "gains": {"minerai": 1}}]},
		[{"boss": "poelpe"}, {"boss": ""}, "x", {"boss": "poelpe"}, {"boss": 3}, {"boss": "baobo"}])
	verifier_egal([b.pv_max, b.coups_par_passage, b.parts_max], [1, 2, 1],
		"cas 23 : au moins 1 point de vie ; réglage qui n'est pas un nombre : défaut")
	verifier_egal(b.paliers, [{"pourcent": 1, "gains": {"minerai": 1.0}}, {"pourcent": 10, "gains": {"outils": 2.0}},
		{"pourcent": 50, "gains": {"minerai": 3.0, "outils": 1.0}}, {"pourcent": 100, "gains": {"plats": 3.0}}],
		"cas 23 : paliers triés, ramenés à 1..100 %, doublons fusionnés, gains faux ignorés")
	verifier_egal(b.boss_possibles, PackedStringArray(["poelpe", "baobo"]), "boss connus, sans doublon")
	b.configurer({"pv": 1e30, "coups_par_passage": 1e30}, null)
	verifier_egal([b.pv_max, b.coups_par_passage], [BossSemaine.VALEUR_MAX, BossSemaine.COUPS_MAX], "réglages énormes bornés")


func test_dans_le_jeu_le_passage_frappe_et_les_equipes_d_exemple_comptent() -> void:
	_heure = LUNDI
	var jeu := _monter()
	var c := jeu.croisement as Croisement
	var p := jeu.partie
	c._rafraichir_amis()
	verifier_egal(p.boss_semaine.parts, {"Mochi": 300, "Plume": 900, "Tonio": 500},
		"sans Steam : la part des équipes d'exemple, pour la semaine en cours")
	verifier(p.boss_semaine.donnes.is_empty(), "1 700 sur 20 000 : sous le premier palier, rien n'est crédité au lancement")
	verifier(c.commencer_passage(), "une équipe passe")
	var images := 0
	while c.phase != Croisement.Phase.RESULTAT and images < 900:
		_image(jeu)
		images += 1
	verifier_egal(c.phase, Croisement.Phase.RESULTAT, "le duel se termine")
	var attendu := 0
	for equipe: Array in [c._equipe_du_duel, c.ami.get("equipe", [])]:
		for membre: Dictionary in equipe:
			attendu += int(Duel.combattant(membre, c.reglages.duel, c._niveau_evolution()).attaque)
	verifier(c.coup_boss > 0 and c.coup_boss == attendu * 2, "le passage frappe avec les deux équipes : %d" % c.coup_boss)
	verifier_egal(p.boss_semaine.ma_part, c.coup_boss, "le coup va à la part du joueur")
	verifier_egal(p.boss_semaine.total(), 1700 + c.coup_boss, "total = part du joueur + parts de Mochi, Plume et Tonio")
	_demonter()


## L'écran Duels ouvert sur le boss suit chaque changement sans clic : le coup d'un passage (et le palier qu'il franchit),
## puis la part d'un ami qui arrive avec son fichier d'équipe.
func test_l_ecran_du_boss_suit_le_coup_du_passage_et_la_part_d_un_ami() -> void:
	_heure = LUNDI
	var jeu := _monter()
	var c := jeu.croisement as Croisement
	var p := jeu.partie
	var b := p.boss_semaine
	c._rafraichir_amis()
	b.ma_part = 2000 - 1700 - 1
	var h := HistoriqueDuels.new(p)
	_bande.add_child(h)
	h.ouvrir()
	h._choisir_boss(true)
	verifier_egal(h._boss_jauge.value, float(b.pv_max - 1999), "avant le passage : 1 point sous le palier de 10 %")
	verifier(c.commencer_passage(), "une équipe passe")
	var images := 0
	while c.phase != Croisement.Phase.RESULTAT and images < 900:
		_image(jeu)
		images += 1
	verifier(c.coup_boss > 0 and b.donnes.has(10), "le passage frappe et franchit le palier de 10 %")
	verifier(h._vue_boss.visible, "le boss choisi reste affiché après le duel")
	verifier_egal(h._boss_jauge.value, float(b.restants()), "la jauge montre le dernier coup")
	verifier_egal(h._boss_pv.text, h.Langues.texte("BOSS_SEMAINE_PV", [b.restants(), b.pv_max]), "les PV montrés aussi")
	verifier_egal(h._boss_paliers[0].get_theme_color("font_color"), h.Style.ENCRE, "le palier de 10 % passe en jaune")
	var recus: Array[Dictionary] = [_ami("Mochi", 3000)]
	c._sur_fantomes_recus(recus)
	verifier_egal(h._boss_jauge.value, float(b.restants()), "la part d'un ami qui grandit est montrée à son arrivée")
	var rangees := h._boss_parts.filter(func(l: Label) -> bool: return l.visible).map(
		func(l: Label) -> String: return "%s · %s" % [l.text, (l.get_node("Degats") as Label).text])
	verifier(rangees.has("1   Mochi · 3,000"), "sa rangée aussi, en tête : %s" % [rangees])
	_demonter()

func test_avec_steam_les_parts_voyagent_dans_le_fichier_d_equipe() -> void:
	_heure = LUNDI
	var jeu := _monter()
	var c := jeu.croisement as Croisement
	var p := jeu.partie
	var faux := FauxSteam.new()
	faux.classements = {Service.CLASSEMENT_EQUIPE: 77}
	faux.noms_amis = {AMI: "Lou", AUTRE_AMI: "Noa", RIVAL: "Xena"}
	var moi := {"score": 30, "steam_id": faux.mon_id, "global_rank": 40, "ugc_handle": -1}
	faux.entrees_amis = {77: [moi, {"score": 50, "steam_id": AMI, "global_rank": 20, "ugc_handle": 301},
		{"score": 20, "steam_id": AUTRE_AMI, "global_rank": 60, "ugc_handle": 302}]}
	faux.entrees_voisins = {77: [{"score": 31, "steam_id": RIVAL, "global_rank": 39, "ugc_handle": 201}, moi]}
	var equipe := [{"espece": "poelpe", "variante": 0, "niveau": 6}]
	faux.fichiers_partages = {301: EquipeFantome.vers_octets(equipe, {"d": 5000, "s": 2973}),
		302: EquipeFantome.vers_octets(equipe), 201: EquipeFantome.vers_octets(equipe, {"d": 9000, "s": 2973})}
	var service := Service.new(FauxSteam.schema_du_jeu())
	service.fantomes_recus.connect(c._sur_fantomes_recus)
	service.classement_amis_recu.connect(c._sur_classement_recu)
	service.brancher_steam(faux, FauxSteam.APP_DU_JEU)
	faux.run_callbacks()
	var tirages := service.tirages_demandes
	var avant: Dictionary = p.ressources.duplicate()
	service.demander_fantomes(p.creatures, p.boss_semaine.semaine_courante())
	for i: int in 12:
		faux.run_callbacks()
	verifier_egal(c.fantomes.size(), 3, "deux amis et un rival reçus")
	verifier_egal(p.boss_semaine.parts, {"Lou": 5000},
		"la part de Lou revient avec son fichier ; Noa (ancien jeu) n'en a pas ; celle du rival ne compte pas")
	verifier_egal(p.boss_semaine.donnes, [10, 25], "25 % atteints grâce à un ami : deux paliers crédités sans clic")
	verifier_egal([p.ressources.minerai - avant.minerai, p.ressources.outils - avant.outils], [30.0, 10.0],
		"les gains des deux paliers sont dans la caisse du compte")
	verifier_egal(service.tirages_demandes, tirages, "aucun tirage d'objet Steam pour un palier")
	c._service = service
	c.demo = false
	c._publier()
	for i: int in 4:
		faux.run_callbacks()
	var sans_part := EquipeFantome.lire(faux.cloud.get(Service.FICHIER_FANTOME, PackedByteArray()), service._especes, 30)
	verifier(not (sans_part.equipe as Array).is_empty() and (sans_part.boss as Dictionary).is_empty(),
		"pas encore frappé : le fichier d'avant, sans part")
	var coup := p.boss_semaine.frapper(EquipeFantome.resumer(p.creatures), equipe, c.reglages.duel, c._niveau_evolution())
	c._publier()
	for i: int in 4:
		faux.run_callbacks()
	var lu := EquipeFantome.lire(faux.cloud.get(Service.FICHIER_FANTOME, PackedByteArray()), service._especes, 30)
	verifier(coup > 0, "le joueur a frappé")
	verifier_egal(lu.boss, {"d": coup, "s": 2973}, "mon fichier publié porte ma part de la semaine")
	verifier_egal(faux.attaches.get(77, 0), faux.fichiers_partages.keys().max(), "attaché à mon entrée du classement")
	c._service = null
	service.free()
	_demonter()


func test_les_textes_du_boss_existent_en_trois_langues() -> void:
	var avant: String = TranslationServer.get_locale()
	for code: String in Croisement.Langues.CODES:
		Croisement.Langues.choisir(code)
		for cle: String in CLES:
			var rendu: String = Croisement.texte(cle)
			verifier(rendu != "" and rendu != cle, "%s en %s : « %s »" % [cle, code, rendu])
	TranslationServer.set_locale(avant)
