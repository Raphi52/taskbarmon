## Sauvegarde locale (user://) puis rechargement, avec le temps passé jeu fermé rattrapé (scripts/jeu/partie.gd).
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CHEMIN := "user://tests/partie_essai.json"
const MAINTENANT := 1_800_000_000.0
## Une sauvegarde d'avant les biomes relit ses trois Essences à 0, à côté des stocks qu'elle avait.
const ESSENCES_A_ZERO := {"essence_souterrains": 0.0, "essence_rivages": 0.0, "essence_hauteurs": 0.0}


func _partie_avancee() -> Partie:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 21
	DepartTrio.nouvelle(partie)
	partie.ressources.merge({"minerai": 80.0, "recolte": 80.0, "outils": 80.0, "plats": 0.0}, true)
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
	verifier(not FileAccess.file_exists(CHEMIN + ".%d.tmp" % OS.get_process_id()), "aucun fichier provisoire laissé")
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
	var chemin := "user://tests/illisible_sans_secours.json"
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var fichier: FileAccess = FileAccess.open(chemin, FileAccess.WRITE)
	fichier.store_string("{ pas du json")
	fichier.close()
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	var avant: Dictionary = partie.vers_dict()
	verifier(partie.charger(chemin, MAINTENANT).is_empty(), "illisible : rien chargé")
	verifier_egal(partie.vers_dict(), avant, "la partie reste telle quelle")
	verifier(Partie.new().charger("user://tests/aucune.json", MAINTENANT).is_empty(), "absente : rien chargé")


func test_reprise_sans_equipe_valide_ne_vide_pas_la_partie() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var chemin := "user://tests/incomplete_sans_secours.json"
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	for contenu: String in ['{"version":2}', '{"creatures":[]}', '{"creatures":[{"espece":"inconnue"}]}',
			'{"creatures":[{"espece":"bouloche"}],"atelier":{"file":[null]}}']:
		var fichier := FileAccess.open(chemin, FileAccess.WRITE)
		fichier.store_string(contenu)
		fichier.close()
		verifier(p.charger(chemin, MAINTENANT).is_empty(), "partie incomplète refusée " + contenu)
		verifier_egal(p.aventuriers, [1, 2, 3], "le trio reste jouable")


func _preparer_secours(chemin: String, p: Partie) -> void:
	verifier(p.sauvegarder(chemin, MAINTENANT), "partie écrite")
	verifier_egal(DirAccess.rename_absolute(chemin, chemin + ".bak"), OK, "seule la copie de secours subsiste")


func test_une_version_plus_recente_ne_peut_pas_etre_retrogradee() -> void:
	var chemin := "user://tests/version_future.json"
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var futur := p.vers_dict()
	futur.version = Partie.VERSION_SAUVEGARDE + 1
	futur.nouveaute = "à conserver"
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	for suffixe: String in ["", ".bak"]:
		var fichier := FileAccess.open(chemin + suffixe, FileAccess.WRITE)
		fichier.store_string(JSON.stringify(futur))
		fichier.close()
	var empreinte := FileAccess.get_sha256(chemin)
	verifier(p.charger(chemin, MAINTENANT).is_empty(), "aucune interprétation d'une version future")
	verifier(not p.sauvegarder(chemin, MAINTENANT), "pas de réécriture en version ancienne")
	verifier_egal(FileAccess.get_sha256(chemin), empreinte, "fichier futur intact")
	verifier_egal(FileAccess.get_sha256(chemin + ".bak"), empreinte, "secours futur intact")


func test_deux_fenetres_preservent_la_progression_plus_recente() -> void:
	var chemin := "user://tests/deux_parties.json"
	var a := Partie.new()
	DepartTrio.nouvelle(a)
	verifier(a.sauvegarder(chemin, MAINTENANT), "départ commun")
	var b := Partie.new()
	b.charger(chemin, MAINTENANT)
	a.crediter("minerai", 15)
	verifier(a.sauvegarder(chemin, MAINTENANT + 10), "mise à jour par la première fenêtre")
	var empreinte := FileAccess.get_sha256(chemin)
	verifier(not b.sauvegarder(chemin, MAINTENANT + 11), "seconde fenêtre périmée refusée")
	verifier_egal(FileAccess.get_sha256(chemin), empreinte, "progression plus récente intacte")
	b.charger(chemin, MAINTENANT + 11)
	verifier(b.sauvegarder(chemin, MAINTENANT + 12), "réécriture possible après relecture")


func test_reprise_si_seul_le_secours_subsiste() -> void:
	var chemin := "user://tests/secours_seul.json"
	var p := _partie_avancee()
	_preparer_secours(chemin, p)
	var relue := Partie.new()
	var bilan := relue.charger(chemin, MAINTENANT)
	verifier_egal(bilan.get("secondes"), 0.0, "secours retrouvé en l'absence du fichier principal")
	verifier_egal(relue.creatures.size(), p.creatures.size(), "collection conservée")
	verifier_egal(relue.oeuf, p.oeuf, "couveuse conservée")


func test_relecture_partielle_ne_perd_pas_les_mons_du_secours() -> void:
	var chemin := "user://tests/equipe_incomplete.json"
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.avancer(75.0, true)
	_preparer_secours(chemin, p)
	for defaut: Dictionary in [{"espece": null}, {"espece": ""}, {"boss": null}]:
		var etat := p.vers_dict()
		etat.creatures[1].merge(defaut, true)
		var fichier := FileAccess.open(chemin, FileAccess.WRITE)
		fichier.store_string(JSON.stringify(etat, "", true, true))
		fichier.close()
		var reprise := Partie.new()
		var bilan := reprise.charger(chemin, MAINTENANT)
		verifier_egal(bilan.get("secondes"), 0.0, "secours chargé malgré " + str(defaut))
		verifier_egal(reprise.creatures.size(), p.creatures.size(), "aucun Mon perdu " + str(defaut))
		verifier_egal(reprise.aventuriers, p.aventuriers, "équipe complète " + str(defaut))
		verifier_egal(reprise.aventure.boss_vaincus, p.aventure.boss_vaincus, "captures conservées")


func test_sans_secours_les_fiches_lisibles_et_le_stock_restent_jouables() -> void:
	var chemin := "user://tests/equipe_partielle.json"
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.crediter("outils", 7)
	var etat := p.vers_dict()
	etat.creatures[1].espece = null
	var fichier := FileAccess.open(chemin, FileAccess.WRITE)
	fichier.store_string(JSON.stringify(etat))
	fichier.close()
	var empreinte := FileAccess.get_sha256(chemin)
	var reprise := Partie.new()
	verifier(not reprise.charger(chemin, MAINTENANT).is_empty(), "reprise même sans copie")
	verifier_egal(reprise.aventuriers, [1, 3], "les deux fiches lisibles sont restées en place")
	verifier_egal(reprise.ressources, p.ressources, "stock conservé")
	verifier(reprise.sauvegarder(chemin, MAINTENANT), "sauvegarde après récupération partielle")
	verifier(FileAccess.file_exists(chemin + ".illisible-" + empreinte), "original endommagé archivé")


func test_reprise_sans_recu_affichable_conserve_le_combat_et_le_stock() -> void:
	var chemin := "user://tests/recu_incomplet.json"
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.avancer(75.0, true)
	var donnees := p.vers_dict()
	donnees.aventure.repos = 3
	for recu: Dictionary in [{}, {"type": "boss"}, {"type": "ennemi", "defaite": false, "niveau": 999,
			"etape": 74, "poste": "mine", "id_rencontre": 1, "xp": 1, "quantite": 2, "espece": "inconnue",
			"vie": 30, "restant": 3, "capture": false}]:
		donnees.aventure.dernier_gain = recu
		var fichier := FileAccess.open(chemin, FileAccess.WRITE)
		fichier.store_string(JSON.stringify(donnees, "", true, true))
		fichier.close()
		var relue := Partie.new()
		verifier(not relue.charger(chemin, MAINTENANT).is_empty(), "la partie reste jouable")
		verifier_egal(relue.aventure.dernier_gain, {}, "aucun reçu illisible à afficher")
		verifier_egal(relue.aventure.repos, 0, "pas de bilan sans cible ou sans points de vie")
		verifier_egal(relue.aventure.id_rencontre, p.aventure.id_rencontre, "même rencontre")
		verifier_egal(relue.ressources, p.ressources, "stock gardé sans recréditer le butin")


func test_reprise_si_un_champ_est_inexploitable() -> void:
	var chemin := "user://tests/secours_champ.json"
	var p := _partie_avancee()
	_preparer_secours(chemin, p)
	for fragment: Dictionary in [{"ressources": {"minerai": null}}, {"horodatage": []},
			{"creatures": [{"espece": "bouloche"}, {"espece": "patatou", "niveau": null}]},
			{"creatures": [{"espece": "bouloche", "potentiel": []}]},
			{"oeuf": {"espece": "capioche", "duree": null}}, {"aventure": {"dernier_gain": null}},
			{"atelier": {"file": [{"id": null, "recette": "brassard"}]}}]:
		var donnees := {"creatures": [{"espece": "bouloche"}]}
		donnees.merge(fragment, true)
		var fichier := FileAccess.open(chemin, FileAccess.WRITE)
		fichier.store_string(JSON.stringify(donnees))
		fichier.close()
		var relue := Partie.new()
		var bilan := relue.charger(chemin, MAINTENANT)
		verifier_egal(bilan.get("secondes"), 0.0, "secours disponible pour %s" % fragment)
		verifier_egal(relue.creatures.size(), p.creatures.size(), "équipe entière pour %s" % fragment)
		verifier_egal(relue.ressources, p.ressources, "stocks intacts pour %s" % fragment)


func test_reprise_du_dernier_enregistrement_intact_apres_coupure() -> void:
	var chemin := "user://tests/reprise_coupure.json"
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.avancer(75.25, true)
	var avant := p.vers_dict()
	verifier(p.sauvegarder(chemin, MAINTENANT), "premier enregistrement")
	p.avancer(12.0, true)
	verifier(p.sauvegarder(chemin, MAINTENANT + 12), "deuxième enregistrement")
	var relue := Partie.new()
	relue.charger(chemin, MAINTENANT + 12)
	verifier_egal(relue.vers_dict(), p.vers_dict(), "la version complète la plus récente est prioritaire")
	var fichier := FileAccess.open(chemin, FileAccess.WRITE)
	fichier.store_string('{"version":2,"creatures":[')
	fichier.close()
	var empreinte := FileAccess.get_sha256(chemin)
	var reprise := Partie.new()
	var bilan := reprise.charger(chemin, MAINTENANT + 60)
	verifier_egal(bilan.get("secondes", -1), 60.0, "temps mesuré depuis la sauvegarde de secours")
	verifier_egal(reprise.aventuriers, [1, 2, 3], "trio restauré après coupure")
	verifier_egal(reprise.aventure.niveau, avant.aventure.niveau, "carte conservée")
	verifier_egal(reprise.aventure.boss_vaincus, avant.aventure.boss_vaincus, "captures conservées")
	if not bilan.is_empty():
		verifier(reprise.sauvegarder(chemin, MAINTENANT + 60), "enregistrement après récupération")
		verifier_egal(FileAccess.get_sha256(chemin + ".illisible-" + empreinte), empreinte,
			"fichier endommagé conservé à l'identique")
		verifier_egal(Partie.lire_json(chemin + ".bak").get("horodatage"), MAINTENANT, "secours intact")
		relue.charger(chemin, MAINTENANT + 60)
		verifier_egal(relue.vers_dict(), reprise.vers_dict(), "reprise enregistrée sans second rattrapage")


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
	verifier_egal(p.vers_dict().version, Partie.VERSION_SAUVEGARDE, "version migrée")
	verifier_egal(p.creatures.size(), 3, "même trio")
	for fiche: Dictionary in ancienne.creatures:
		var c: Dictionary = p.trouver(fiche.uid)
		for cle: String in fiche:
			verifier_egal(c[cle], fiche[cle], "%s conservé" % cle)
		verifier_egal(c.potentiel.size(), 5, "les cinq potentiels ajoutés")
	verifier_egal([p.ressources, p.oeuf, p.prochain_uid, p.prochain_sauvage],
		[ancienne.ressources.merged(ESSENCES_A_ZERO), ancienne.oeuf, 89, 321.0], "stocks, œuf, prochain UID et temps conservés")
	verifier_egal(p.aventuriers, [50], "un aventurier sans renuméroter")
	verifier(p.aventure.boss_vaincus.is_empty(), "aucun déblocage inventé")
	var bis := Partie.new()
	bis.charger(CHEMIN, MAINTENANT)
	verifier_egal(bis.vers_dict(), p.vers_dict(), "migration reproductible")


func test_reprendre_un_boss_en_cours_sans_double_victoire_ni_rattrapage() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	DepartTrio.nouvelle(p)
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
	DepartTrio.nouvelle(p)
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
	# Une priorité absente reprend celle que les réglages donnent à l'espèce : ceux du décor.
	suite.reglages.depart = DepartTrio.DEPART.duplicate(true)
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
	DepartTrio.nouvelle(p)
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
	sans_chance(p)
	p.charger(CHEMIN, MAINTENANT)
	var a := p.aventure
	verifier_egal([p.aventuriers, a.niveau, a.etape, a.restant, a.secondes, p.fraction_seconde],
		[[3], 3, 2, 73, 2, 0.25], "solo, rencontre et prochain coup conservés")
	verifier_egal([p.ressources, p.village.niveaux, a.boss_vaincus, a.dernier_gain.credite],
		[ancienne.ressources.merged(ESSENCES_A_ZERO), ancienne.village, ancienne.aventure.boss_vaincus, 3.0],
		"dernier butin relu sans recrédit")
	var force_nue: float = p.stats(p.avec_piece(p.trouver(3), "corps", 0)).combat
	var restant := 73 - roundi(force_nue * (1.0 + p.atelier.recettes.brassard.bonus))
	p.avancer(0.75, true)
	verifier_egal(a.restant, restant, "le brassard historique applique le bonus actuel à la bonne seconde")
	verifier_egal(p.equipements(3), {"main": 0, "corps": 1, "tete": 0, "cou": 0, "dos": 0, "pieds": 0}, "le brassard historique rejoint le corps")
	for nom: String in p.ressources:
		p.crediter(nom, 20.0)
	for recette: String in ["panier", "casque", "toque"]:
		verifier(p.fabriquer(recette), "commande après migration")
	p.avancer(33.25, false)
	verifier(p.equiper(3, 2) and p.equiper(3, 3), "deux places encore libres")
	verifier(p.choisir_aventuriers([3, 1, 4], true), "les deux places sont accessibles")
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde du nouveau trio")
	var suite := Partie.new()
	sans_chance(suite)
	suite.charger(CHEMIN, MAINTENANT)
	verifier_egal([suite.aventuriers, suite.trouver(2).poste, suite.porteur(1), suite.aventure.restant],
		[[3, 1, 4], "cuisine", 3, restant], "trio, consigne, équipement et rencontre relus")
	verifier_egal(suite.equipements(3), {"main": 2, "corps": 1, "tete": 3, "cou": 0, "dos": 0, "pieds": 0}, "tenue complète après rechargement")
	verifier(not suite.vers_dict().creatures[2].has("equipement"), "une seule représentation sauvegardée")
	verifier_egal(suite.atelier.secondes_restantes(), 23.75, "toque en cours, fraction conservée")
	verifier_egal(suite.vers_dict(), p.vers_dict(), "toute la progression est identique")


func test_reprise_conserve_le_prochain_tirage_local() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	DepartTrio.nouvelle(p)
	p.avancer(6.375, true)
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde en cours de combat")
	var relue := Partie.new()
	relue.charger(CHEMIN, MAINTENANT)
	verifier_egal(relue.hasard.state, p.hasard.state, "la rencontre ne change pas le prochain œuf ou la prochaine sauvage")


func test_les_fractions_de_travail_et_de_temps_survivent_au_json() -> void:
	var p := Partie.new()
	p.hasard.seed = 89
	DepartTrio.nouvelle(p)
	var relue := Partie.new()
	for i: int in 360:
		p.avancer(7.25, true)
		var etat := p.vers_dict()
		relue.depuis_dict(JSON.parse_string(JSON.stringify(etat, "", true, true)))
		if relue.vers_dict() != etat:
			verifier_egal(relue.vers_dict(), etat, "écart après %d passages en JSON" % (i + 1))
			return


func test_retrocompatibilite_v2_pieces_t2_t3_deja_possedees_et_niveaux_village() -> void:
	var ancienne := {"version": 2, "horodatage": MAINTENANT, "prochain_uid": 4, "aventuriers": [1, 2, 3],
		"ressources": {"minerai": 12000.0, "recolte": 500.0, "outils": 500.0, "plats": 500.0},
		"village": {"mine": 3, "ferme": 1, "atelier": 2, "cuisine": 1},
		"atelier": {"pieces": [{"id": 1, "recette": "tablier", "qualite": 1}, {"id": 2, "recette": "plastron"}],
			"file": [{"id": 3, "recette": "gants", "reste": 10 * Partie.Atelier.UNITES_PAR_SECONDE, "nombre": 1}],
			"prochain_id": 4},
		"aventure": {"niveau": 2, "niveau_debloque": 2},
		"creatures": [
			{"uid": 1, "espece": "bouloche", "niveau": 3, "equipements": {"corps": 1}},
			{"uid": 2, "espece": "patatou", "niveau": 3},
			{"uid": 3, "espece": "bricolin", "niveau": 3}]}
	var fichier := FileAccess.open(CHEMIN, FileAccess.WRITE)
	fichier.store_string(JSON.stringify(ancienne, "", true, true))
	fichier.close()
	var p := Partie.new()
	sans_chance(p)
	verifier(not p.charger(CHEMIN, MAINTENANT).is_empty(), "ancienne sauvegarde v2 chargée")
	verifier_egal([p.village.niveaux.mine, p.plafond_ressource("minerai"), p.plafond_ressource("recolte")],
		[3, 13500.0, 9999.0], "plafonds cohérents avec les anciens niveaux de bâtiment")
	verifier_egal(p.equipements(1).corps, 1, "tablier T3 déjà porté conservé même carte 2")
	verifier_egal(p.pieces_libres("corps"), [2] as Array[int], "plastron T2 déjà en stock conservé")
	verifier_egal(p.atelier.file.size(), 1, "commande T3 déjà en cours conservée")
	verifier(not p.fabriquer("tablier") and not p.fabriquer("plastron"), "nouvelles commandes T2/T3 bloquées carte 2")
	p.atelier.avancer(10.0)
	verifier_egal(p.atelier.pieces.get(3), "gants", "commande T3 en cours livrée normalement")
	p.village.niveaux.mine = 10
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde au niveau 10")
	var relue := Partie.new()
	relue.charger(CHEMIN, MAINTENANT)
	verifier_egal([relue.village.niveaux.mine, relue.plafond_ressource("minerai")],
		[10, 40000.0], "niveau 10 et plafond 40 000 conservés")
