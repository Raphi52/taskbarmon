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
	# Les deux chemins repartent du tirage sauvegardé, y compris si un œuf éclot pendant ces deux heures.
	verifier_egal(attendue.hasard.state, partie.hasard.state, "état du hasard relu avant rattrapage")
	attendue.simuler_hors_ligne(2.0 * 3600.0)
	var relue: Partie = Partie.new()
	var bilan: Dictionary = relue.charger(CHEMIN, MAINTENANT + 2.0 * 3600.0)
	verifier_egal(relue.hasard.state, attendue.hasard.state, "mêmes tirages pendant l'absence")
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


func test_migration_v1_sans_perdre_uid_rare_oeuf_ni_stocks() -> void:
	var ancienne := {"version": 1, "horodatage": MAINTENANT, "prochain_uid": 89, "prochain_sauvage": 321.0,
		"ressources": {"minerai": 35.25, "recolte": 1.0, "outils": 6.0, "plats": 12.0},
		"oeuf": {"espece": "capioche", "avancement": 23.0, "duree": 100.0},
		"creatures": [
			{"uid": 7, "espece": "bouloche", "niveau": 10, "xp": 2.5, "stade": 2, "variante": 3},
			{"uid": 12, "espece": "patatou", "niveau": 3, "xp": 1.0, "stade": 1, "variante": 0},
			{"uid": 50, "espece": "bricolin", "niveau": 4, "xp": 3.0, "stade": 1, "variante": 0}]}
	var fichier := FileAccess.open(CHEMIN, FileAccess.WRITE)
	fichier.store_string(JSON.stringify(ancienne))
	fichier.close()
	var p := Partie.new()
	p.charger(CHEMIN, MAINTENANT)
	verifier_egal(p.vers_dict().version, 2, "version migrée")
	verifier_egal(p.creatures.size(), 3, "même trio")
	for fiche: Dictionary in ancienne.creatures:
		var c: Dictionary = p.trouver(fiche.uid)
		for cle: String in fiche:
			verifier_egal(c[cle], fiche[cle], "%s conservé" % cle)
		verifier_egal(c.potentiel.size(), 5, "les cinq potentiels ajoutés")
	verifier_egal([p.ressources, p.oeuf, p.prochain_uid, p.prochain_sauvage],
		[ancienne.ressources, ancienne.oeuf, 89, 321.0], "stocks, œuf, prochain UID et temps conservés")
	verifier_egal(p.aventuriers, [50], "un aventurier sans renuméroter")
	verifier(p.aventure.boss_vaincus.is_empty(), "aucun déblocage inventé")
	var bis := Partie.new()
	bis.charger(CHEMIN, MAINTENANT)
	verifier_egal(bis.vers_dict(), p.vers_dict(), "migration reproductible")


func test_reprendre_un_boss_en_cours_sans_double_victoire_ni_rattrapage() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	p.nouvelle()
	for i: int in 120:
		if p.aventure.etape == 4 and p.aventure.restant < int(p.aventure.cible.total):
			break
		p.avancer(1.0, true)
	p.avancer(1.25, true)
	verifier(p.aventure.etape == 4 and p.aventure.vie < p.aventure.vie_max, "boss entamé et riposte")
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "partie en plein boss enregistrée")
	var relue := Partie.new()
	var ids: Array[int] = []
	relue.victoire_boss.connect(func(_s: String, id: int, _c: Dictionary) -> void: ids.append(id))
	var bilan := relue.charger(CHEMIN, MAINTENANT + 86400.0)
	verifier_egal(bilan.secondes, 28800.0, "absence plafonnée à huit heures")
	verifier_egal(relue.aventure.vers_dict(), p.aventure.vers_dict(), "rencontre figée pendant l'absence")
	verifier(ids.is_empty() and relue.steam.fiches().is_empty(), "ni victoire ni possession Steam après reprise")
	relue.charger(CHEMIN, MAINTENANT)
	verifier_egal(relue.vers_dict(), p.vers_dict(), "vie des deux camps, équipe, stocks et fraction de seconde")
	var id: int = p.aventure.id_rencontre
	p.avancer(24.75, true)
	relue.avancer(24.75, true)
	verifier_egal(relue.vers_dict(), p.vers_dict(), "même issue après reprise")
	verifier_egal(ids, [id], "une seule victoire, même rencontre")
	verifier(relue.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde après capture")
	relue.charger(CHEMIN, MAINTENANT)
	verifier_egal(relue.aventure.vers_dict(), p.aventure.vers_dict(), "déblocage, capture et prochain adversaire")
	relue.avancer(1.0, true)
	verifier_egal(ids, [id], "pas de nouvel événement en relisant la victoire")


func test_priorites_et_choix_explicites_des_anciennes_parties() -> void:
	var p := Partie.new()
	p.nouvelle()
	verifier(p.deplacer(2, "cuisine") and p.choisir_aventuriers([3, 1]), "équipe incomplète et poste choisi")
	verifier(p.choisir_priorite(3, "recolte") and p.choisir_priorite(1, "combat"), "priorités inversées")
	var etat := p.vers_dict()
	verifier(not p.choisir_priorite(3, "mine") and not p.choisir_priorite(42, "combat"), "choix inconnus refusés")
	verifier_egal(p.vers_dict(), etat, "aucun effet du refus")
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde des priorités")
	var suite := Partie.new()
	suite.charger(CHEMIN, MAINTENANT)
	verifier_egal(suite.vers_dict(), etat, "priorités, équipe et village relus")
	for fiche: Dictionary in etat.creatures:
		fiche.erase("priorite")
	for version: int in [1, 2]:
		etat.version = version
		suite.depuis_dict(etat)
		verifier_egal([suite.aventuriers, suite.trouver(2).poste, suite.trouver(1).priorite, suite.trouver(3).priorite],
			[[3, 1], "cuisine", "recolte", "combat"], "migration v%d sans compléter ni réordonner" % version)
	etat.aventuriers = [3]
	suite.depuis_dict(etat)
	verifier_egal(suite.aventuriers, [3], "pas de remplissage automatique de l'ancien solo")


func test_ancienne_aventure_puis_boucle_hors_ligne_sans_aucune_prise() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	p.nouvelle()
	for seconde: int in 120:
		if p.aventure.niveau == 2 and p.aventure.vie < p.aventure.vie_max:
			break
		p.avancer(1.0, true)
	var ancienne := p.vers_dict()
	for cle: String in ["carte_ciblee", "niveau_progression", "suspensions", "plafond_gisement"]:
		ancienne.aventure.erase(cle)
	var suite := Partie.new()
	suite.depuis_dict(ancienne)
	verifier_egal(suite.vers_dict(), p.vers_dict(), "ancienne v2 reprise en progression, même combat")
	verifier(suite.aventure.choisir_carte(1), "combat suspendu")
	for seconde: int in 30:
		if suite.aventure.etape == 1 and suite.aventure.restant < suite.aventure.cible.total:
			break
		suite.avancer(1.0, true)
	suite.avancer(1.25, true)
	var rencontre := suite.aventure.vers_dict()
	verifier(rencontre.etape == 1 and rencontre.plafond_gisement > 0 and rencontre.suspensions.has("2"),
		"filon ciblé et combat laissé en chemin")
	verifier(suite.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde de la boucle")
	var relue := Partie.new()
	var victoires: Array[int] = []
	relue.victoire_boss.connect(func(_s: String, id: int, _c: Dictionary) -> void: victoires.append(id))
	var bilan := relue.charger(CHEMIN, MAINTENANT + 86400.0)
	verifier_egal([bilan.secondes, relue.aventure.vers_dict(), relue.fraction_seconde, victoires],
		[28800.0, rencontre, 0.25, []], "huit heures au village, zéro seconde d'aventure")
	# Le témoin a la même équipe, en progression libre, sans carte ciblée.
	p.charger(CHEMIN, MAINTENANT)
	p.aventure.reprendre_progression()
	p.simuler_hors_ligne(28800.0)
	verifier_egal([relue.ressources, relue.creatures.size()], [p.ressources, p.creatures.size()],
		"même travail et mêmes éclosions, aucune récolte de plus")


## Extrait de la sauvegarde produite par 9366b5e (graine 43), après le brassard,
## la Mine 2 et le déplacement de Patatou. Aucun champ de la refonte dans l'entrée.
func test_reprendre_le_solo_de_la_version_precedente_et_le_completer() -> void:
	var ancienne := {"version": 2, "horodatage": MAINTENANT, "fraction_seconde": 0.25,
		"prochain_uid": 6, "aventuriers": [3], "prochain_sauvage": 2180.606842041667,
		"ressources": {"minerai": 5.906742333333334, "outils": 7.020458, "plats": 3120000.0 / Partie.PRECISION,
			"recolte": 10.109333333333334},
		"atelier": {"file": [], "pieces": [{"id": 1, "recette": "brassard"}], "prochain_id": 2},
		"village": {"atelier": 1, "cuisine": 1, "ferme": 1, "mine": 2},
		"aventure": {"niveau": 3, "niveau_debloque": 3, "etape": 2, "id_rencontre": 13,
			"restant": 73, "vie": 100, "secondes": 2, "repos": 0, "boss_vaincus": {"tricopaga": 4, "capioche": 5},
			"dernier_gain": {"poste": "mine", "type": "ressource", "quantite": 3, "xp": 3, "espece": "",
				"id_rencontre": 12, "capture": false, "defaite": false}},
		"creatures": [
			{"uid": 1, "espece": "bouloche", "niveau": 1, "xp": 1.5416666666666667},
			{"uid": 2, "espece": "patatou", "niveau": 1, "xp": 1.5416666666666667, "consigne": "cuisine"},
			{"uid": 3, "espece": "bricolin", "niveau": 3, "xp": 14.0, "equipement": 1},
			{"uid": 4, "espece": "tricopaga", "niveau": 1, "xp": 0.9916666666666667, "boss": true},
			{"uid": 5, "espece": "capioche", "niveau": 1, "xp": 0.31666666666666665, "boss": true}]}
	var fichier := FileAccess.open(CHEMIN, FileAccess.WRITE)
	fichier.store_string(JSON.stringify(ancienne, "", true, true))
	fichier.close()
	var p := Partie.new()
	p.charger(CHEMIN, MAINTENANT)
	var a := p.aventure
	verifier_egal([p.aventuriers, a.niveau, a.etape, a.restant, a.secondes, p.fraction_seconde],
		[[3], 3, 2, 73, 2, 0.25], "solo, rencontre et prochain coup conservés")
	verifier_egal([p.ressources, p.village.niveaux, a.boss_vaincus, a.dernier_gain.credite],
		[ancienne.ressources, ancienne.village, ancienne.aventure.boss_vaincus, 3.0], "dernier butin relu sans recrédit")
	p.avancer(0.75, true)
	verifier_egal(a.restant, 52, "le coup du seul porteur du brassard tombe à la bonne seconde")
	verifier_egal(p.equipements(3), {"main": 0, "corps": 1, "tete": 0}, "le brassard historique rejoint le corps")
	for nom: String in p.ressources:
		p.crediter(nom, 20.0)
	for recette: String in ["panier", "casque", "toque"]:
		verifier(p.fabriquer(recette), "commande après migration")
	p.avancer(33.25, false)
	verifier(p.equiper(3, 2) and p.equiper(3, 3), "deux places encore libres")
	verifier(p.choisir_aventuriers([3, 1, 4], true), "les deux places sont accessibles")
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde du nouveau trio")
	var suite := Partie.new()
	suite.charger(CHEMIN, MAINTENANT)
	verifier_egal([suite.aventuriers, suite.trouver(2).poste, suite.porteur(1), suite.aventure.restant],
		[[3, 1, 4], "cuisine", 3, 52], "trio, consigne, équipement et rencontre relus")
	verifier_egal(suite.equipements(3), {"main": 2, "corps": 1, "tete": 3}, "tenue complète après rechargement")
	verifier(not suite.vers_dict().creatures[2].has("equipement"), "une seule représentation sauvegardée")
	verifier_egal(suite.atelier.secondes_restantes(), 23.75, "toque en cours, fraction conservée")
	verifier_egal(suite.vers_dict(), p.vers_dict(), "toute la progression est identique")


func test_reprise_conserve_le_prochain_tirage_local() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	p.nouvelle()
	p.avancer(6.375, true)
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde en cours de combat")
	var relue := Partie.new()
	relue.charger(CHEMIN, MAINTENANT)
	verifier_egal(relue.hasard.state, p.hasard.state, "la rencontre ne change pas le prochain œuf ou la prochaine sauvage")


func test_les_fractions_de_travail_et_de_temps_survivent_au_json() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	p.nouvelle()
	var relue := Partie.new()
	for i: int in 360:
		p.avancer(7.25, true)
		var etat := p.vers_dict()
		relue.depuis_dict(JSON.parse_string(JSON.stringify(etat, "", true, true)))
		if relue.vers_dict() != etat:
			verifier_egal(relue.vers_dict(), etat, "écart après %d passages en JSON" % (i + 1))
			return
