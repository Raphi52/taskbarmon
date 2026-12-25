## Une même installation de test, deux identités fictives et la vraie scène du jeu.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Faux := preload("res://tests/steam/faux_steam.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Session := preload("res://scripts/session.gd")
const A := 9007199254740992
const B := A + 1
const BOSS := "tricopaga"

var local := "user://tests/profils-%d/partie.json" % Time.get_ticks_usec()
var faux := Faux.new()
var service: Service
var bande: Node
var jeu: Jeu


func _ouvrir(compte: int, app := Faux.APP_DU_JEU, demo := false, en_direct := false) -> void:
	faux.mon_id = compte
	service = Service.new() if app == 480 else Service.new(Faux.schema_du_jeu())
	if en_direct:
		(Engine.get_main_loop() as SceneTree).root.add_child(service)
	if compte != 0:
		verifier_egal(service.brancher_steam(faux, app), faux.connecte, "état initial du client simulé")
	_monter(demo)


func _monter(demo := false) -> void:
	var ancien: String = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, local)
	bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	jeu = bande.get_node("Jeu")
	jeu._service = service
	jeu.demo = demo
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	DepartTrio.suivre_les_comptes(bande.get_node("Jeu"))
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, ancien)


func _fermer() -> void:
	bande.free()
	service.free()


func _changer(compte: int) -> void:
	faux.mon_id = compte
	service._process(2.0)
	verifier_egal(service.compte_progression(), str(compte), "identité indépendante de la lecture des objets")


func _personnaliser(stock: int, uid: int, espece: String) -> void:
	var p := jeu.partie
	p.ressources.plats = float(stock)
	p.atelier.pieces = {1: "brassard"}
	verifier(p.equiper(uid, 1) and p.choisir_aventuriers([uid]), "tenue et choix personnel")
	p.oeuf = {"espece": espece, "duree": 3600.0, "avancement": float(stock)}
	p.gagner_xp(p.trouver(uid), p.xp_pour_niveau(1))


func _retrouver(stock: int, uid: int, espece: String, avance := 0.0) -> void:
	var p := jeu.partie
	verifier_egal([p.ressources.plats, p.porteur(1), p.aventuriers, p.trouver(uid).niveau, p.oeuf.get("espece")],
		[float(stock), uid, [uid], 2, espece], "solde, tenue, héros, niveau et couveuse du bon compte")
	var attendu := Partie._quantite(stock + avance + jeu.bilan_retour.get("secondes", 0.0))
	verifier_egal(p.oeuf.get("avancement"), attendu,
		"seule la durée d'absence de ce compte s'ajoute à son œuf")


func test_a_b_a_a_chaud_puis_relances_sans_inventaire() -> void:
	faux.automatique = false
	_ouvrir(A)
	var chemin_a := jeu.chemin_sauvegarde
	verifier(chemin_a != local and chemin_a.begins_with(local.get_base_dir() + "/"), "chemin de test isolé")
	_personnaliser(413, 1, "bouloche")
	var partie_a := jeu.partie
	bande.get_node("Interface").collection.noter_vue(BOSS)
	bande.get_node("Interface").ouvrir_panneau()
	_changer(B)
	var chemin_b := jeu.chemin_sauvegarde
	verifier(chemin_b != chemin_a and chemin_b != local, "deux comptes voisins, deux sauvegardes")
	verifier(jeu.partie != partie_a and not bande.get_node("Interface").panneau_ouvert(), "ancienne partie détachée")
	verifier(not bande.get_node("Interface").collection.est_vue(BOSS), "historique de A absent chez B")
	verifier_egal([jeu.partie.ressources.plats, jeu.partie.atelier.pieces, jeu.partie.aventuriers,
		jeu.partie.oeuf, jeu.partie.trouver(1).niveau, jeu.bilan_retour], [0.0, {}, [1, 2, 3], {}, 1, {}], "B démarre neuf")
	_personnaliser(207, 2, "patatou")
	_changer(A)
	_retrouver(413, 1, "bouloche")
	var avance := float(jeu.partie.oeuf.avancement) - 413.0
	verifier(bande.get_node("Interface").collection.est_vue(BOSS), "carnet de A restauré")
	_fermer()
	_ouvrir(B)
	verifier_egal(jeu.chemin_sauvegarde, chemin_b, "chemin stable à la relance de B")
	_retrouver(207, 2, "patatou")
	_fermer()
	_ouvrir(A)
	_retrouver(413, 1, "bouloche", avance)
	_fermer()
	verifier(not FileAccess.file_exists(local), "aucune sauvegarde commune créée")


func test_ecriture_impossible_pendant_le_changement_de_compte() -> void:
	# Refus initial, puis vérification automatique du service après une seconde.
	_verifier_panne("partie", "partie.json", 2)


func test_disparition_du_principal_puis_retour_identique_ou_concurrent() -> void:
	_verifier_panne("absence", "partie.json", 0)


func test_absence_des_le_chargement_et_premiere_ecriture_concurrente() -> void:
	var chemin := Session.chemin_profil(local, str(A))
	var maintenant := Time.get_unix_time_from_system()
	var premiere := Partie.new()
	DepartTrio.nouvelle(premiere)
	var autre := Partie.new()
	DepartTrio.nouvelle(autre)
	verifier(premiere.charger(chemin, maintenant).is_empty() and autre.charger(chemin, maintenant).is_empty(),
		"deux ouvertures du même profil neuf")
	premiere.ressources.plats = 27.0
	verifier(premiere.sauvegarder(chemin, maintenant), "premier enregistrement autorisé")
	var original := FileAccess.get_sha256(chemin)
	verifier(not autre.sauvegarder(chemin, maintenant) and autre.conflit_sauvegarde,
		"le fichier apparu entre-temps appartient à la première partie")
	verifier_egal(FileAccess.get_sha256(chemin), original, "première écriture intacte")
	verifier_egal(DirAccess.rename_absolute(chemin, chemin + ".bak"), OK, "seul le secours subsiste")
	autre.charger(chemin, maintenant)
	verifier(autre.ressources.plats == 27.0 and autre.sauvegarder(chemin, maintenant),
		"recréation du principal depuis le secours")
	verifier_egal(FileAccess.get_sha256(chemin + ".bak"), original, "secours préservé")


func test_decouverte_retablie_avant_la_bascule() -> void:
	_verifier_panne("carnet", "collection.json", 1)


func test_decouverte_encore_bloquee_pendant_la_bascule() -> void:
	_verifier_panne("persistante", "collection.json", 2)


func test_retour_du_proprietaire_pendant_la_panne() -> void:
	_verifier_panne("retour", "partie.json", 1)


func test_decouverte_et_fermeture_normale() -> void:
	_verifier_panne("sortie", "collection.json", 2)
	_verifier_panne("fermeture", "collection.json", 1)


func test_fermeture_windows_refusee_pendant_la_panne() -> void:
	_verifier_panne("windows", "collection.json", 2)


func _verifier_panne(scenario: String, fichier: String, refus: int) -> void:
	var moteur := OS.get_executable_path()
	if OS.get_name() == "Windows":
		moteur = moteur.get_basename().trim_suffix("_console") + "_console.exe"
	var sortie := []
	var code := OS.execute(moteur, ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--fixed-fps", "30", "--quit-after", "150", "--script", "res://tests/steam/panne_bascule.gd",
		"--", "--sans-steam", scenario], sortie, true)
	var journal := "\n".join(sortie)
	var obstacle := journal.get_slice("OBSTACLE ", 1).get_slice("\n", 0).strip_edges()
	var dossier := obstacle.get_slice("/partie.json.profils/", 0)
	var chemin_a := Session.chemin_profil(dossier.path_join("partie.json"), str(A))
	var valide := code == 0 and journal.contains("BASCULE_OK " + scenario) \
		and dossier.begins_with("user://tests/profils-") and journal.count("ERROR:") == refus
	if scenario == "absence":
		verifier(valide and obstacle == chemin_a and not journal.contains("WARNING:"), journal)
		return
	# Exiger le nombre exact de refus et le fichier temporaire de A, PID compris.
	var prefixe := chemin_a.get_base_dir().path_join(fichier) + "."
	var erreur := "ERROR: Sauvegarde impossible (%s) : %s" % [obstacle, error_string(ERR_FILE_CANT_OPEN)]
	verifier(valide and obstacle.begins_with(prefixe)
		and obstacle.ends_with(".tmp") and obstacle.trim_prefix(prefixe).trim_suffix(".tmp").is_valid_int()
		and journal.count(erreur) == refus, journal)


func test_ancien_fichier_et_secours_restent_locaux_meme_avec_une_trace_steam() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var donnees := p.vers_dict()
	donnees.steam.victoires[str(A)] = []
	donnees.ressources.plats = 91
	verifier(Partie.ecrire_json(local, donnees, true), "ancienne partie")
	donnees.ressources.plats = 92
	verifier(Partie.ecrire_json(local, donnees, true), "ancienne partie et secours distincts")
	var original := FileAccess.get_sha256(local)
	var secours := FileAccess.get_sha256(local + ".bak")
	for compte: int in [A, B]:
		_ouvrir(compte)
		faux.run_callbacks()
		verifier_egal(jeu.partie.ressources.plats, 0, "aucun héritage implicite")
		_fermer()
	verifier_egal([FileAccess.get_sha256(local), FileAccess.get_sha256(local + ".bak")],
		[original, secours], "les deux fichiers sont intacts octet pour octet")
	_ouvrir(A, 480, true)
	verifier(jeu.partie.demonstration and not jeu.enregistrer(), "démo en mémoire")
	_fermer()
	verifier_egal(FileAccess.get_sha256(local), original, "la démo n'écrit rien")
	for compte: int in [0, A]:
		_ouvrir(compte, 480)
		verifier_egal([jeu.chemin_sauvegarde, jeu.partie.ressources.plats], [local, 92.0], "local et 480 inchangés")
		_fermer()


func _envoyer_score() -> void:
	jeu._attente_sauvegarde = 0.0
	jeu._process(0.0)


func test_reponses_de_classement_tardives_et_score_du_bon_joueur() -> void:
	faux.classements[Service.CLASSEMENT_EQUIPE] = 77
	faux.entrees_amis[77] = [{"steam_id": A, "score": 12}]
	_ouvrir(A)
	faux.run_callbacks()
	jeu.partie.trouver(1).niveau = 10
	_envoyer_score()
	service.demander_fantomes(jeu.partie.creatures)
	service.publier_equipe_fantome(jeu.partie.creatures)
	var retard := faux._differer_rappels()
	_changer(B)
	faux.run_callbacks()
	faux.entrees_amis[77] = [{"steam_id": B, "score": 3}]
	service.demander_fantomes(jeu.partie.creatures)
	service.publier_equipe_fantome(jeu.partie.creatures)
	retard.call()
	verifier(jeu.croisement.classement.is_empty(), "le classement reçu pour A ne répond pas à B")
	verifier(faux.attaches.is_empty(), "le fichier de A ne rejoint jamais le classement de B")
	_envoyer_score()
	verifier_egal(faux.scores_par_compte, {A: [12], B: [3]}, "le score plus bas de B est bien le sien")
	service.demander_fantomes(jeu.partie.creatures)
	service.publier_equipe_fantome(jeu.partie.creatures)
	faux.run_callbacks()
	faux.run_callbacks()  # B est sans ami classé : ses voisins de classement répondent au second passage
	verifier_egal(jeu.croisement.classement, [{"nom": "", "score": 3, "moi": true, "rang": 1}], "classement de B")
	verifier(faux.attaches.has(77) and faux.fichiers_partages[faux.attaches[77]] == faux.cloud[Service.FICHIER_FANTOME],
		"seule l'équipe du compte courant est attachée")
	_fermer()


func test_changement_avant_le_premier_rappel_et_victoire_retardee() -> void:
	faux.classements[Service.CLASSEMENT_EQUIPE] = 77
	_ouvrir(A)
	faux.run_callbacks()
	var ancienne := jeu.partie
	for i: int in 180:
		ancienne.avancer(1.0, true)
		if ancienne.aventure.boss_vaincus.has(BOSS):
			break
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "une victoire de A")
	var poignee := faux.derniere_poignee
	var retard := faux._differer_rappels()
	service.publier_equipe_fantome(ancienne.creatures)
	_changer(B)
	verifier(faux.attaches.is_empty(), "le partage ne doit pas aboutir pendant le changement de compte")
	faux.run_callbacks()
	var avant := FileAccess.get_sha256(jeu.chemin_sauvegarde)
	ancienne.victoire_boss.emit(BOSS, ancienne.aventure.dernier_gain.id_rencontre, {})
	retard.call()
	faux.inventory_result_ready.emit(1, poignee)
	verifier_egal(faux.detruits.count(poignee), 1, "résultat tardif déjà libéré")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "pas de deuxième tirage")
	verifier(jeu.partie.aventure.boss_vaincus.is_empty() and not jeu.affichage.revelation.visible, "aucun gain de A")
	verifier_egal(FileAccess.get_sha256(jeu.chemin_sauvegarde), avant, "aucune écriture de B sur événement de A")
	_changer(A)
	verifier(jeu.partie.aventure.boss_vaincus.has(BOSS), "la victoire appartient toujours à A")
	_fermer()


func test_coupure_identite_absente_reconnexion_puis_fermeture() -> void:
	_ouvrir(A)
	faux.run_callbacks()
	var chemin_a := jeu.chemin_sauvegarde
	var partie_a := jeu.partie
	verifier(partie_a.steam.fiable, "lecture initiale")
	faux.connecte = false
	faux.mon_id = 0
	service._process(2)
	verifier(not partie_a.steam.fiable and service.compte_progression().is_empty(), "droits suspendus sans identité")
	verifier(jeu.partie == partie_a and jeu.chemin_sauvegarde == chemin_a, "la coupure ne charge pas la partie locale")
	partie_a.ressources.plats = 88.0
	verifier(jeu.enregistrer(), "écriture hors réseau sur A")
	faux.connecte = true
	_changer(A)
	verifier(jeu.partie == partie_a and not partie_a.steam.fiable, "même partie sans rétablissement prématuré des droits")
	faux.run_callbacks()
	verifier(partie_a.steam.fiable and partie_a.ressources.plats == 88, "reconnexion au même compte")
	partie_a.ressources.plats = 89.0
	faux.mon_id = B
	verifier(jeu.preparer_sortie(), "fermeture entre deux vérifications du client")
	service._process(2)
	faux.run_callbacks()
	_fermer()
	verifier_egal([Partie.lire_json(chemin_a).ressources.plats, Partie.lire_json(chemin_a + ".bak").ressources.plats],
		[89.0, 88.0], "fermeture unique de A sans écraser le dernier secours")
	verifier(not FileAccess.file_exists(local) and not FileAccess.file_exists(Session.chemin_profil(local, str(B))),
		"aucune écriture locale ou chez B à la fermeture")


func test_coupure_entre_initialisation_et_ouverture_de_la_bande() -> void:
	service = Service.new(Faux.schema_du_jeu())
	faux.mon_id = A
	verifier(service.brancher_steam(faux, Faux.APP_DU_JEU), "client initialisé avant l'ouverture de la bande")
	faux.mon_id = 0
	faux.connecte = false
	service._process(2)
	_monter()
	verifier_egal(jeu.chemin_sauvegarde, local, "aucun compte vérifiable au démarrage")
	jeu.partie.ressources.plats = 52.0
	faux.prochaine_poignee_invalide = -1
	faux.connecte = true
	_changer(A)
	verifier_egal(jeu.chemin_sauvegarde, Session.chemin_profil(local, str(A)), "profil retrouvé dès la reconnexion")
	verifier(jeu.partie.ressources.plats == 0 and not jeu.partie.steam.fiable, "aucun transfert malgré l'échec de lecture")
	_fermer()
	verifier_egal(Partie.lire_json(local).ressources.plats, 52.0, "la progression hors compte reste locale")


func test_secours_rattrapage_et_naissance_une_seule_fois() -> void:
	faux.automatique = false
	var chemin := Session.chemin_profil(local, str(A))
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	p.oeuf = {"espece": BOSS, "duree": 30.0, "avancement": 0.0}
	verifier(p.sauvegarder(chemin + ".bak", Time.get_unix_time_from_system() - 90), "secours ancien de A")
	var secours := FileAccess.get_sha256(chemin + ".bak")
	verifier(Partie.ecrire_json(chemin, {"incomplet": true}, false), "fichier principal incomplet")
	var abime := FileAccess.get_sha256(chemin)
	_ouvrir(B)
	verifier(jeu.bilan_retour.is_empty() and jeu.partie.creatures.size() == 3, "B ne rattrape rien du secours de A")
	jeu.partie.ressources.plats = 27.0
	_changer(A)
	verifier(jeu.bilan_retour.get("secondes", 0) >= 90 and jeu.bilan_retour.get("naissances") == 1,
		"le secours détermine l'absence de A et son unique éclosion")
	verifier_egal(Partie.lire_json(chemin).creatures.size(), 4, "naissance immédiatement enregistrée chez A")
	verifier_egal(FileAccess.get_sha256(chemin + ".bak"), secours, "secours intact après récupération")
	verifier_egal(FileAccess.get_sha256(chemin + ".illisible-" + abime), abime, "archive du fichier incomplet")
	_changer(B)
	verifier(jeu.partie.ressources.plats == 27 and jeu.partie.creatures.size() == 3, "aucun bébé importé")
	_changer(A)
	verifier(jeu.partie.creatures.size() == 4 and jeu.bilan_retour.get("naissances", 0) == 0, "aucun rejeu")
	_fermer()


func test_version_future_et_conflit_limites_au_profil() -> void:
	var chemin := Session.chemin_profil(local, str(A))
	var futur := {"version": Partie.VERSION_SAUVEGARDE + 1, "inconnu": 7}
	verifier(Partie.ecrire_json(chemin, futur, true), "fichier futur de A")
	verifier(Partie.ecrire_json(chemin + ".bak", futur, true), "secours futur de A")
	var empreinte := FileAccess.get_sha256(chemin)
	_ouvrir(A)
	faux.run_callbacks()
	verifier(jeu.partie.version_future and jeu.service_inventaire() == null and not jeu.enregistrer(), "A protégé")
	_changer(B)
	var chemin_b := jeu.chemin_sauvegarde
	verifier(jeu.enregistrer(), "le format futur de A n'empêche pas B de jouer")
	var autre := Partie.new()
	autre.charger(chemin_b, Time.get_unix_time_from_system())
	autre.ressources.plats = 71.0
	verifier(autre.sauvegarder(chemin_b, Time.get_unix_time_from_system()), "écriture concurrente de B")
	var concurrent := FileAccess.get_sha256(chemin_b)
	verifier(not jeu.enregistrer() and jeu.partie.conflit_sauvegarde, "conflit de B détecté")
	_changer(A)
	verifier(jeu.partie.version_future and not jeu.partie.conflit_sauvegarde, "chaque refus reste sur sa partie")
	verifier_egal(FileAccess.get_sha256(chemin_b), concurrent, "écriture concurrente protégée lors du changement")
	_changer(B)
	verifier(jeu.partie.ressources.plats == 71 and jeu.enregistrer(), "B reprend le dernier fichier sur disque")
	_fermer()
	verifier_egal([FileAccess.get_sha256(chemin), FileAccess.get_sha256(chemin + ".bak")],
		[empreinte, empreinte], "fichier et secours futurs intacts")
