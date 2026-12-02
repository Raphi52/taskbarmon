## Sauvegarde locale (user://) puis rechargement, avec le temps passé jeu fermé rattrapé (scripts/jeu/partie.gd).
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const CHEMIN := "user://tests/partie_essai.json"
const MAINTENANT := 1_800_000_000.0


func _partie_avancee() -> Partie:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 21
	partie.nouvelle()
	partie.ressources = {"minerai": 80.0, "recolte": 80.0, "outils": 80.0, "plats": 0.0}
	partie.prochain_sauvage = 1.0e9
	partie.avancer(5.0 * 3600.0, false)
	partie.ajouter_rare("tricopaga", 3)
	partie.avancer(60.0, false)  # un œuf en cours
	return partie


func test_sauvegarde_puis_rechargement_redonne_la_meme_partie() -> void:
	var partie: Partie = _partie_avancee()
	verifier(not partie.oeuf.is_empty(), "un œuf couve au moment de la sauvegarde")
	verifier(partie.creatures.size() >= 4, "une équipe agrandie (%d)" % partie.creatures.size())
	verifier(partie.sauvegarder(CHEMIN, MAINTENANT), "écrite")
	verifier(not FileAccess.file_exists(CHEMIN + ".tmp"), "aucun fichier provisoire laissé")
	var relue: Partie = Partie.new()
	var bilan: Dictionary = relue.charger(CHEMIN, MAINTENANT)
	verifier_egal(float(bilan.get("secondes", -1.0)), 0.0, "relue aussitôt : rien à rattraper")
	verifier_egal(relue.vers_dict(), partie.vers_dict(), "même partie : équipe (niveaux, XP, stades, rares), ressources, œuf")
	var rares: Array = relue.creatures.filter(func(c: Dictionary) -> bool: return int(c["variante"]) == 3)
	verifier_egal(rares.size(), 1, "la rare garde sa variante")
	var neuve: Dictionary = relue.ajouter_creature("baobo", 1, 0, "capture")
	verifier(int(neuve["uid"]) > 0 and relue.creatures.filter(func(c: Dictionary) -> bool: return c["uid"] == neuve["uid"]).size() == 1,
		"les identifiants restent uniques après rechargement")


func test_le_temps_passe_jeu_ferme_est_rattrape_au_rechargement() -> void:
	var partie: Partie = _partie_avancee()
	partie.sauvegarder(CHEMIN, MAINTENANT)
	var attendue: Partie = Partie.new()
	attendue.charger(CHEMIN, MAINTENANT)
	attendue.hasard.seed = 5
	attendue.simuler_hors_ligne(2.0 * 3600.0)
	var relue: Partie = Partie.new()
	relue.hasard.seed = 5
	var bilan: Dictionary = relue.charger(CHEMIN, MAINTENANT + 2.0 * 3600.0)
	verifier_egal(float(bilan["secondes"]), 2.0 * 3600.0, "2 h d'absence rattrapées")
	verifier_egal(relue.vers_dict(), attendue.vers_dict(), "comme 2 h de simulation hors ligne")
	var longue: Partie = Partie.new()
	verifier_egal(float(longue.charger(CHEMIN, MAINTENANT + 3.0 * 86400.0)["secondes"]), 8.0 * 3600.0, "3 jours d'absence : 8 h seulement")


func test_une_sauvegarde_illisible_ne_casse_rien() -> void:
	var fichier: FileAccess = FileAccess.open(CHEMIN, FileAccess.WRITE)
	fichier.store_string("{ pas du json")
	fichier.close()
	var partie: Partie = Partie.new()
	partie.nouvelle()
	var avant: Dictionary = partie.vers_dict()
	verifier(partie.charger(CHEMIN, MAINTENANT).is_empty(), "illisible : rien chargé")
	verifier_egal(partie.vers_dict(), avant, "la partie reste telle quelle")
	verifier(Partie.new().charger("user://tests/aucune.json", MAINTENANT).is_empty(), "absente : rien chargé")
