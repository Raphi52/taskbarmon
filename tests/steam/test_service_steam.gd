## Steam derrière le service en ligne (scripts/en_ligne/service_en_ligne.gd), avec un faux Steam (tests/steam/faux_steam.gd) :
## correspondance objets <-> variantes rares, repli sans Steam, tirage par le générateur, inventaire, classement.
extends "res://tests/cas_de_test.gd"

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const FauxSteam := preload("res://tests/steam/faux_steam.gd")
## Une AppID qui n'est pas l'app de test 480 : celle du vrai jeu, où Steam tire les rares.
const APP_DU_JEU := 4000000


func _schema() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://steam/itemdefs.json"))


func _service_steam(faux: FauxSteam, app_id: int = APP_DU_JEU) -> Service:
	var service: Service = Service.new()
	verifier(service.brancher_steam(faux, app_id), "Steam branché (faux Steam)")
	return service


func test_correspondance_objets_variantes_dans_les_deux_sens() -> void:
	var service: Service = Service.new()
	var rares: int = 0
	for item: Dictionary in _schema()["items"]:
		var definition: int = int(item["itemdefid"])
		var rare: Dictionary = service.objet_vers_rare(definition)
		if item.has("espece"):
			rares += 1
			verifier_egal(rare, {"espece": item["espece"], "variante": int(item["variante"])}, "objet %d" % definition)
			verifier_egal(service.rare_vers_objet(str(item["espece"]), int(item["variante"])), definition,
				"%s variante %d -> objet" % [item["espece"], item["variante"]])
		else:
			verifier(rare.is_empty(), "objet %d (%s) n'est pas une rare" % [definition, item["type"]])
	verifier(rares > 0, "des rares dans le schéma")
	verifier(service.objet_vers_rare(424242).is_empty(), "objet inconnu : pas une rare")
	verifier_egal(service.rare_vers_objet("bouloche", 0), 0, "la variante normale n'a pas d'objet")
	verifier_egal(service.rare_vers_objet("inconnue", 1), 0, "espèce inconnue : pas d'objet")
	service.free()


func test_repli_sans_module_steam() -> void:
	var service: Service = Service.new()
	verifier(not service.brancher_steam(null, 480), "sans module : pas de Steam")
	verifier_egal(service.mode, "local", "mode local")
	verifier(service.raison_local.contains("GodotSteam"), "raison donnée : %s" % service.raison_local)
	service.chance_faux_local = 1.0
	var recues: Array[Array] = []
	service.rare_obtenue.connect(func(espece: String, variante: int) -> void: recues.append([espece, variante]))
	service.demander_tirage_rare()
	verifier_egal(recues.size(), 1, "le faux local tire toujours")
	service.free()


func test_repli_quand_le_client_steam_ne_demarre_pas() -> void:
	var faux: FauxSteam = FauxSteam.new()
	faux.statut_init = 2  # STEAM_API_INIT_RESULT_NO_STEAM_CLIENT
	var service: Service = Service.new()
	verifier(not service.brancher_steam(faux, 480), "client absent : pas de Steam")
	verifier_egal(service.mode, "local", "mode local")
	verifier(service.raison_local.contains("code 2"), "raison donnée : %s" % service.raison_local)
	service.chance_faux_local = 1.0
	var recues: Array[int] = [0]
	service.rare_obtenue.connect(func(_e: String, _v: int) -> void: recues[0] += 1)
	service.demander_tirage_rare()
	faux.run_callbacks()
	verifier_egal(recues[0], 1, "rare du faux local")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun tirage demandé à Steam")
	service.free()


func test_le_banc_de_tests_tourne_sans_le_vrai_steam() -> void:
	var arbre: SceneTree = Engine.get_main_loop() as SceneTree
	var service: Node = arbre.root.get_node_or_null(^"ServiceEnLigne")
	verifier(service != null, "service présent")
	if service != null:
		verifier_egal(service.get("mode"), "local", "l'autoload reste local")
		verifier(str(service.get("raison_local")).contains("banc de tests"), "raison : %s" % service.get("raison_local"))


func test_tirage_par_le_generateur_de_steam() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_steam(faux)
	verifier(service.tirage_par_steam(), "Steam tire les rares hors de l'app de test")
	faux.run_callbacks()  # lecture de l'inventaire du lancement
	service.chance_faux_local = 1.0  # le faux local ne doit plus jamais servir
	var recues: Array[Array] = []
	service.rare_obtenue.connect(func(espece: String, variante: int) -> void: recues.append([espece, variante]))
	faux.prochain_objet = service.rare_vers_objet("patatou", 2)
	service.demander_tirage_rare()
	verifier_egal(recues.size(), 0, "la réponse de Steam n'est pas encore arrivée")
	faux.run_callbacks()
	verifier_egal(recues, [["patatou", 2]], "l'objet donné par Steam devient la rare")
	var generateurs: Array = (_schema()["items"] as Array).filter(
		func(item: Dictionary) -> bool: return item["type"] == "playtimegenerator")
	verifier_egal(faux.appels.filter(func(a: Array) -> bool: return a[0] == "triggerItemDrop"),
		[["triggerItemDrop", int(generateurs[0]["itemdefid"])]], "TriggerItemDrop sur le générateur au temps de jeu")
	service.demander_tirage_rare()  # Steam ne donne rien (intervalle ou plafond) : pas de rare
	faux.run_callbacks()
	verifier_egal(recues.size(), 1, "rien de plus quand Steam ne donne rien")
	verifier_egal(service.rares_possedees.size(), 1, "la rare tirée compte dans l'inventaire")
	service.free()


func test_app_de_test_480_garde_le_faux_local_pour_les_rares() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_steam(faux, 480)
	verifier(not service.tirage_par_steam(), "notre schéma n'existe pas sur l'app 480")
	service.chance_faux_local = 1.0
	var recues: Array[int] = [0]
	service.rare_obtenue.connect(func(_e: String, _v: int) -> void: recues[0] += 1)
	service.demander_tirage_rare()
	verifier_egal(recues[0], 1, "rare du faux local")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun TriggerItemDrop sur l'app de Valve")
	service.free()


func test_lecture_de_l_inventaire() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = Service.new()
	var bouloche_1: int = service.rare_vers_objet("bouloche", 1)
	var poelpe_3: int = service.rare_vers_objet("poelpe", 3)
	faux.inventaire = [
		{"item_id": 11, "item_definition": bouloche_1, "flags": 0, "quantity": 1},
		{"item_id": 12, "item_definition": 5001, "flags": 0, "quantity": 1},  # cosmétique
		{"item_id": 13, "item_definition": poelpe_3, "flags": 0, "quantity": 1},
		{"item_id": 14, "item_definition": 424242, "flags": 0, "quantity": 1},  # inconnu
		{"item_id": 15, "item_definition": bouloche_1, "flags": 1 << 8, "quantity": 1},  # vendu : parti
	]
	var lues: Array[Array] = []
	service.inventaire_lu.connect(func(rares: Array[Dictionary]) -> void: lues.append(rares))
	verifier(service.brancher_steam(faux, APP_DU_JEU), "Steam branché")
	verifier_egal(faux.nombre_appels("getAllItems"), 1, "inventaire demandé au lancement")
	faux.run_callbacks()
	verifier_egal(lues.size(), 1, "inventaire lu une fois")
	verifier_egal(service.rares_possedees, [
		{"objet": 11, "espece": "bouloche", "variante": 1}, {"objet": 13, "espece": "poelpe", "variante": 3}],
		"deux rares, ni cosmétique, ni objet inconnu, ni objet parti")
	service.free()


func test_classement_score_d_equipe() -> void:
	var faux: FauxSteam = FauxSteam.new()
	faux.classements = {Service.CLASSEMENT_EQUIPE: 77}
	var service: Service = _service_steam(faux)
	var equipe: Array[Dictionary] = [{"niveau": 4, "variante": 0}, {"niveau": 6, "variante": 0}]
	service.envoyer_score_equipe(equipe)
	verifier_egal(faux.scores_envoyes.size(), 0, "rien avant que Steam ait trouvé le classement")
	faux.run_callbacks()
	verifier_egal(faux.nombre_appels("findLeaderboard"), 1, "classement cherché, jamais créé par le jeu")
	service.envoyer_score_equipe(equipe)
	verifier_egal(faux.scores_envoyes, [10], "score = somme des niveaux")
	var dernier: Array = faux.appels.filter(func(a: Array) -> bool: return a[0] == "uploadLeaderboardScore")[0]
	verifier_egal([dernier[2], dernier[4]], [true, 77], "garde le meilleur score, sur le bon classement")
	faux.run_callbacks()
	equipe.append({"niveau": 3, "variante": 2})
	service.envoyer_score_equipe(equipe)
	verifier_egal(faux.scores_envoyes, [10], "pas un second envoi avant la période (limite de Steam)")
	verifier_egal(Service.score_equipe([{"niveau": 5, "variante": 3}]), Service.score_equipe([{"niveau": 5, "variante": 0}]),
		"une rare ne compte pas plus qu'une commune")
	service.free()


func test_classement_absent_ou_mode_local_rien_ne_part() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_steam(faux)
	faux.run_callbacks()  # classement introuvable
	service.envoyer_score_equipe([{"niveau": 9}])
	verifier_egal(faux.scores_envoyes.size(), 0, "classement absent : aucun envoi")
	service.free()
	var local: Service = Service.new()
	local.envoyer_score_equipe([{"niveau": 9}])  # sans Steam : ne fait rien, sans erreur
	verifier_egal(local.mode, "local", "mode local")
	local.free()


func test_le_faux_steam_suit_la_vraie_classe_de_godotsteam() -> void:
	verifier(ClassDB.class_exists("Steam"), "GodotSteam chargé (addons/godotsteam)")
	if not ClassDB.class_exists("Steam"):
		return
	var faux: FauxSteam = FauxSteam.new()
	var propres: Array = (faux.get_script() as GDScript).get_script_method_list()
	for methode: Dictionary in propres:
		var nom: String = methode["name"]
		if nom.begins_with("_") or nom == "nombre_appels":
			continue
		verifier(ClassDB.class_has_method("Steam", nom), "Steam.%s existe" % nom)
		if ClassDB.class_has_method("Steam", nom):
			verifier_egal(ClassDB.class_get_method_argument_count("Steam", nom), (methode["args"] as Array).size(),
				"Steam.%s : nombre d'arguments" % nom)
	for signal_faux: Dictionary in (faux.get_script() as GDScript).get_script_signal_list():
		var nom: String = signal_faux["name"]
		verifier(ClassDB.class_has_signal("Steam", nom), "signal Steam.%s existe" % nom)
		if ClassDB.class_has_signal("Steam", nom):
			var vrai: Dictionary = ClassDB.class_get_signal("Steam", nom)
			verifier_egal((vrai["args"] as Array).map(func(a: Dictionary) -> String: return a["name"]),
				(signal_faux["args"] as Array).map(func(a: Dictionary) -> String: return a["name"]),
				"signal Steam.%s : arguments" % nom)
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "STEAM_API_INIT_RESULT_OK"), Service.INIT_OK, "INIT_OK")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "RESULT_OK"), Service.RESULTAT_OK, "RESULTAT_OK")


# --- Croisement des barres : équipe-fantôme et classement des amis -------------------------------------------------

const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const AMI_A := 76561190000000002
const AMI_B := 76561190000000003
const AMI_C := 76561190000000004
## k_UGCHandleInvalid (0xFFFFFFFFFFFFFFFF) tel que GodotSteam le rend : une entrée sans fichier attaché.
const SANS_FICHIER := -1


func _service_avec_classement(faux: FauxSteam) -> Service:
	faux.classements = {Service.CLASSEMENT_EQUIPE: 77}
	var service: Service = _service_steam(faux)
	faux.run_callbacks()  # classement trouvé
	return service


func test_equipe_fantome_publiee_puis_attachee_au_classement() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_avec_classement(faux)
	var equipe: Array[Dictionary] = [{"uid": 1, "espece": "bouloche", "niveau": 4, "variante": 0},
		{"uid": 2, "espece": "patatou", "niveau": 7, "variante": 2}]
	service.publier_equipe_fantome(equipe)
	verifier_egal(faux.cloud.get(Service.FICHIER_FANTOME), EquipeFantome.vers_octets(EquipeFantome.resumer(equipe)),
		"le résumé de l'équipe écrit dans Steam Cloud")
	verifier_egal(faux.nombre_appels("fileShare"), 1, "puis partagé")
	faux.run_callbacks()  # partage fait : attache au classement
	var attaches: Array = faux.appels.filter(func(a: Array) -> bool: return a[0] == "attachLeaderboardUGC")
	verifier_egal(attaches.size(), 1, "attaché à l'entrée du joueur")
	if attaches.size() == 1:
		verifier_egal(attaches[0][2], 77, "sur le classement team_score")
		verifier_egal(faux.fichiers_partages.get(attaches[0][1]), faux.cloud[Service.FICHIER_FANTOME], "le fichier partagé")
	faux.run_callbacks()  # attache confirmée
	service.publier_equipe_fantome(equipe)
	verifier_egal(faux.nombre_appels("fileWrite"), 1, "même équipe : rien ne repart")
	equipe[0]["niveau"] = 5
	service.publier_equipe_fantome(equipe)
	verifier_egal(faux.nombre_appels("fileWrite"), 2, "équipe changée : republiée")
	service.free()


func test_attache_refusee_l_essai_suivant_repart() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_avec_classement(faux)
	faux.resultat_attache = 2  # k_EResultFail : pas encore de score au classement
	var equipe: Array[Dictionary] = [{"uid": 1, "espece": "bouloche", "niveau": 4, "variante": 0}]
	service.publier_equipe_fantome(equipe)
	faux.run_callbacks()
	faux.run_callbacks()
	verifier(faux.attaches.is_empty(), "Steam a refusé")
	faux.resultat_attache = 1
	service.publier_equipe_fantome(equipe)
	faux.run_callbacks()
	faux.run_callbacks()
	verifier_egal(faux.nombre_appels("fileWrite"), 2, "la même équipe repart")
	verifier(faux.attaches.has(77), "attachée cette fois")
	service.free()


func test_sans_classement_ou_sans_steam_rien_n_est_publie() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_steam(faux)
	faux.run_callbacks()  # classement introuvable
	service.publier_equipe_fantome([{"uid": 1, "espece": "bouloche", "niveau": 4, "variante": 0}])
	verifier_egal(faux.nombre_appels("fileWrite"), 0, "classement absent : rien n'est écrit")
	service.free()
	var local: Service = Service.new()
	local.publier_equipe_fantome([{"uid": 1, "espece": "bouloche", "niveau": 4, "variante": 0}])
	verifier_egal(local.mode, "local", "sans Steam : ne fait rien, sans erreur")
	local.free()


func test_fantomes_et_classement_des_amis_par_steam() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_avec_classement(faux)
	var equipe_a: Array = [{"espece": "baobo", "variante": 1, "niveau": 12}, {"espece": "poelpe", "variante": 0, "niveau": 6}]
	faux.fichiers_partages = {111: EquipeFantome.vers_octets(equipe_a), 333: "pas une équipe".to_utf8_buffer()}
	faux.noms_amis = {AMI_A: "Alice", AMI_B: "Bruno", AMI_C: "Chloé"}
	faux.entrees_amis = {77: [
		{"score": 50, "steam_id": AMI_A, "global_rank": 12, "ugc_handle": 111},
		{"score": 30, "steam_id": faux.mon_id, "global_rank": 40, "ugc_handle": 222},
		{"score": 30, "steam_id": AMI_C, "global_rank": 41, "ugc_handle": 333},
		{"score": 10, "steam_id": AMI_B, "global_rank": 90, "ugc_handle": SANS_FICHIER},
	]}
	var classements: Array[Array] = []
	var fantomes: Array[Array] = []
	service.classement_amis_recu.connect(func(lignes: Array[Dictionary]) -> void: classements.append(lignes))
	service.fantomes_recus.connect(func(recus: Array[Dictionary]) -> void: fantomes.append(recus))
	service.demander_fantomes([])
	verifier_egal(faux.appels.filter(func(a: Array) -> bool: return a[0] == "downloadLeaderboardEntries"),
		[["downloadLeaderboardEntries", 0, 0, 2, 77]], "les entrées des AMIS (LEADERBOARD_DATA_REQUEST_FRIENDS) de team_score")
	for i: int in 6:
		faux.run_callbacks()
	verifier_egal(classements, [[
		{"rang": 1, "nom": "Alice", "score": 50, "moi": false},
		{"rang": 2, "nom": "", "score": 30, "moi": true},
		{"rang": 3, "nom": "Chloé", "score": 30, "moi": false},
		{"rang": 4, "nom": "Bruno", "score": 10, "moi": false},
	]], "classement des amis, joueur compris, sans son identifiant Steam")
	verifier_egal(fantomes, [[{"nom": "Alice", "score": 50, "equipe": equipe_a}]],
		"seul le fichier valide d'un ami devient un fantôme (ni le mien, ni un fichier abîmé, ni une entrée sans fichier)")
	verifier_egal(faux.appels.filter(func(a: Array) -> bool: return a[0] == "ugcDownload").map(func(a: Array) -> int: return a[1]),
		[111, 333], "les fichiers des amis, un à la fois")
	service.free()


func test_sans_steam_les_equipes_d_exemple() -> void:
	var service: Service = Service.new()
	var classements: Array[Array] = []
	var fantomes: Array[Array] = []
	service.classement_amis_recu.connect(func(lignes: Array[Dictionary]) -> void: classements.append(lignes))
	service.fantomes_recus.connect(func(recus: Array[Dictionary]) -> void: fantomes.append(recus))
	service.demander_fantomes([{"niveau": 3}, {"niveau": 4}])
	verifier_egal(fantomes.size(), 1, "réponse tout de suite")
	verifier_egal(classements.size(), 1, "classement tout de suite")
	if fantomes.size() == 1 and classements.size() == 1:
		var exemples: Array = (JSON.parse_string(FileAccess.get_file_as_string(Service.CHEMIN_CROISEMENT)) as Dictionary)["exemples"]
		verifier_egal(fantomes[0].size(), exemples.size(), "les équipes d'exemple de donnees/croisement.json")
		var moi: Array = classements[0].filter(func(l: Dictionary) -> bool: return l["moi"])
		verifier_egal(moi.size(), 1, "le joueur est classé")
		if moi.size() == 1:
			verifier_egal(int(moi[0]["score"]), 7, "avec son score d'équipe (somme des niveaux)")
	service.free()
