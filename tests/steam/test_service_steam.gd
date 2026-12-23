## Steam derrière le service en ligne (scripts/en_ligne/service_en_ligne.gd), avec un faux Steam (tests/steam/faux_steam.gd) :
## correspondance objets <-> variantes rares, repli sans Steam, tirage par le générateur, inventaire, classement.
extends "res://tests/cas_de_test.gd"

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const FauxSteam := preload("res://tests/steam/faux_steam.gd")
const APP_DU_JEU := FauxSteam.APP_DU_JEU


func _schema() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://steam/itemdefs.json"))


func _service_steam(faux: FauxSteam, app_id: int = APP_DU_JEU) -> Service:
	var service: Service = Service.new() if app_id == 480 else Service.new(FauxSteam.schema_du_jeu())
	verifier(service.brancher_steam(faux, app_id), "Steam branché (faux Steam)")
	return service


func test_correspondance_objets_variantes_dans_les_deux_sens() -> void:
	var service: Service = Service.new()
	var rares: int = 0
	for item: Dictionary in _schema()["items"]:
		var definition: int = int(item["itemdefid"])
		var rare: Dictionary = service.objet_vers_rare(definition)
		if item.type == "item" and item.has("espece"):
			rares += 1
			verifier_egal(rare, {"espece": item["espece"], "variante": int(item["variante"])}, "objet %d" % definition)
			verifier_egal(service.rare_vers_objet(str(item["espece"]), int(item["variante"])), definition,
				"%s variante %d -> objet" % [item["espece"], item["variante"]])
		else:
			verifier(rare.is_empty(), "objet %d (%s) n'est pas une rare" % [definition, item["type"]])
	verifier_egal(rares, 120, "toutes les rares dans le schéma")
	verifier(service.objet_vers_rare(424242).is_empty(), "objet inconnu : pas une rare")
	verifier_egal(service.rare_vers_objet("bouloche", 0), 0, "la variante normale n'a pas d'objet")
	verifier_egal(service.rare_vers_objet("inconnue", 1), 0, "espèce inconnue : pas d'objet")
	service.free()


func test_repli_sans_module_steam() -> void:
	var service: Service = Service.new()
	verifier(not service.brancher_steam(null, 480), "sans module : pas de Steam")
	verifier_egal(service.mode, "local", "mode local")
	verifier(service.raison_local.contains("GodotSteam"), "raison donnée : %s" % service.raison_local)
	verifier_egal(service.etat_inventaire().etat, "indisponible", "absence distincte du mode de simulation")
	verifier(not service.demander_tirage_boss("bouloche", true), "aucune rare de secours")
	verifier(service.lien_steam(true).is_empty(), "pas de marché en panne")
	service.free()


func test_repli_quand_le_client_steam_ne_demarre_pas() -> void:
	var faux: FauxSteam = FauxSteam.new()
	faux.statut_init = 2  # STEAM_API_INIT_RESULT_NO_STEAM_CLIENT
	var service: Service = Service.new()
	verifier(not service.brancher_steam(faux, 480), "client absent : pas de Steam")
	verifier_egal(service.mode, "local", "mode local")
	verifier(service.raison_local.contains("code 2"), "raison donnée : %s" % service.raison_local)
	verifier(not service.demander_tirage_boss("bouloche", true), "aucun gain hors connexion")
	verifier(not service.etat_inventaire().fiable, "aucune possession hors connexion")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun tirage demandé à Steam")
	service.free()


func test_le_banc_de_tests_tourne_sans_le_vrai_steam() -> void:
	var arbre: SceneTree = Engine.get_main_loop() as SceneTree
	var service: Node = arbre.root.get_node_or_null(^"ServiceEnLigne")
	verifier(service != null, "service présent")
	if service != null:
		verifier_egal(service.get("mode"), "local", "l'autoload reste local")
		verifier(str(service.get("raison_local")).contains("banc de tests"), "raison : %s" % service.get("raison_local"))


## Intercepter avant même la recherche du client et la lecture de l'AppID de démarrage.
class Demarrage extends Service:
	var faux := FauxSteam.new()

	func _brancher_steam_du_jeu() -> void:
		brancher_steam(faux, APP_DU_JEU)


func test_lancements_techniques_sans_aucun_appel_steam() -> void:
	var jeu: String = ProjectSettings.get_setting("application/run/main_scene")
	# Isoler chaque motif de refus, même si le script a déjà installé la scène du jeu.
	for cas: Array in [
		[["-s", "res://pixels.gd"], "Windows", jeu],
		[["--script", "pixels.gd"], "Windows", jeu],
		[[], "headless", jeu],
		[[], "Windows", ""],
		[[], "Windows", "res://scenes/interface/apercu_panneau.tscn"],
	]:
		var service := Demarrage.new({"appid": APP_DU_JEU})
		service._demarrage_automatique(PackedStringArray(cas[0]), cas[1], cas[2])
		verifier_egal(service.faux.appels, [], "aucune tentative pour %s" % [cas])
		verifier_egal(service.etat_steam, "local", "local dès le départ pour %s" % [cas])
		service.free()


func test_demarrage_normal_branche_steam_une_seule_fois() -> void:
	var service := Demarrage.new({"appid": APP_DU_JEU})
	service._demarrage_automatique([], "Windows", ProjectSettings.get_setting("application/run/main_scene"))
	verifier_egal(service.mode, "steam", "jeu normal connecté au faux client")
	verifier_egal(service.faux.nombre_appels("steamInitEx"), 1, "une seule connexion")
	verifier_egal(service.faux.nombre_appels("getAllItems"), 1, "inventaire demandé")
	verifier_egal(service.faux.nombre_appels("findLeaderboard"), 1, "classement demandé")
	service.free()


func test_tirage_par_le_generateur_de_steam() -> void:
	var faux := FauxSteam.new()
	var service: Service = _service_steam(faux)
	verifier(service.tirage_par_steam(), "AppID vérifié")
	faux.run_callbacks()
	var recues: Array[Array] = []
	service.tirage_boss_termine.connect(func(e: String, ok: bool, objet: Dictionary) -> void: recues.append([e, ok, objet]))
	verifier_egal(service.tirages_demandes, 0, "aucun tirage à la connexion")
	verifier(not service.demander_tirage_boss("patatou", false), "aucun tirage hors ligne")
	verifier(not service.demander_tirage_boss("inconnu", true), "boss inconnu")
	faux.prochain_objet = service.rare_vers_objet("patatou", 2)
	verifier(service.demander_tirage_boss("patatou", true), "un tirage jeu ouvert")
	verifier(not service.demander_tirage_boss("patatou", true), "aucun deuxième tirage en cours")
	verifier_egal(recues.size(), 0, "réponse différée")
	var poignee: int = faux.derniere_poignee
	faux.run_callbacks()
	faux.inventory_result_ready.emit(1, poignee)
	var objet := {"objet": "9000001", "definition": 1042, "espece": "patatou", "variante": 2, "quantite": 1}
	verifier_egal(recues, [["patatou", true, objet]], "l'objet exact une seule fois")
	verifier_egal(faux.detruits.count(poignee), 1, "une seule libération")
	verifier_egal(faux.appels.filter(func(a: Array) -> bool: return a[0] == "triggerItemDrop"),
		[["triggerItemDrop", 103]], "seul le générateur du boss")
	verifier(service.rares_possedees.is_empty(), "un résultat partiel ne réécrit pas la collection")
	service._process(4.0)
	faux.run_callbacks()
	verifier_egal(service.rares_possedees, [objet], "le gain confirmé une fois par la lecture complète")
	verifier(service.demander_tirage_boss("patatou", true), "deuxième rencontre")
	faux.run_callbacks()
	verifier_egal(recues, [["patatou", true, objet], ["patatou", true, {}]], "zéro gain est un succès possible")
	verifier_egal(service.rares_possedees, [objet], "aucune perte après un tirage vide")
	service.free()


func test_chaque_espece_declenche_son_propre_generateur_et_les_boss_le_partagent() -> void:
	var faux := FauxSteam.new()
	var service: Service = _service_steam(faux)
	faux.run_callbacks()
	for item: Dictionary in _schema().items:
		if item.type != "playtimegenerator":
			continue
		var espece: String = item.get("espece", item.get("boss"))
		verifier(service.demander_tirage_espece(espece, true), espece)
		verifier_egal(faux.appels.back(), ["triggerItemDrop", int(item.itemdefid)], "œuf " + espece)
		faux.run_callbacks()
		if not item.has("boss"):
			verifier(not service.demander_tirage_boss(espece, true), "pas de victoire sur " + espece)
		else:
			verifier(service.demander_tirage_boss(espece, true), espece)
			verifier_egal(faux.appels.back(), ["triggerItemDrop", int(item.itemdefid)], "boss " + espece)
			faux.run_callbacks()
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 50, "40 œufs et les dix boss")
	service.free()


func test_120_apparences_portables_sans_boss_et_sans_puissance() -> void:
	var p := preload("res://scripts/jeu/partie.gd").new()
	p.nouvelle()
	var porteurs := {}
	for espece: String in p.especes:
		porteurs[espece] = p.ajouter_creature(espece, 10, 0, "capture")
	var faux := FauxSteam.new()
	for item: Dictionary in _schema().items:
		if item.type == "item" and item.has("variante"):
			faux.inventaire.append({"item_id": 90000 + int(item.itemdefid), "item_definition": int(item.itemdefid),
				"quantity": 1, "flags": 0})
	var locaux := p.creatures.duplicate(true)
	var revenus := p.revenus()
	var force_avant := p.force_equipe()
	var service := _service_steam(faux)
	faux.run_callbacks()
	verifier(p.steam.synchroniser(p, service) and p.steam.fiable, "lecture des apparences")
	verifier_egal(p.steam.fiches().size(), 120, "toutes possédées sans achat de puissance")
	for tenue: Dictionary in p.steam.fiches():
		var c: Dictionary = porteurs[tenue.espece]
		verifier(tenue.uid < 0 and p.steam.porter(p, tenue.uid, c.uid), tenue.espece)
		var portrait := p.steam.portrait(c)
		verifier_egal([portrait.variante, portrait.stade, c.variante, c.boss], [tenue.variante, 2, 0, false], tenue.espece)
	verifier_egal([p.creatures, p.revenus(), p.force_equipe()], [locaux, revenus, force_avant], "aucun avantage")
	verifier(p.aventure.boss_vaincus.is_empty(), "les apparences ne valident aucune victoire")
	service.free()


func test_app_de_test_480_ne_confere_aucune_propriete() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service: Service = _service_steam(faux, 480)
	verifier(not service.tirage_par_steam(), "notre schéma n'existe pas sur l'app 480")
	verifier(not service.demander_tirage_boss("bouloche", true), "pas de tirage de boss sur 480")
	faux._resultat([{"item_id": 11, "item_definition": 1011, "flags": 0, "quantity": 1}])
	faux.run_callbacks()
	verifier_egal(service.etat_inventaire().etat, "test_480", "480 identifié")
	verifier(not service.etat_inventaire().charge and service.rares_possedees.is_empty(), "aucune propriété présumée")
	verifier_egal(faux.detruits, [1], "rappel Spacewar libéré")
	verifier_egal([service.lien_steam(false), service.lien_steam(true)], ["", ""], "aucun lien Spacewar")
	verifier_egal(faux.nombre_appels("getAllItems"), 0, "aucun inventaire Spacewar traité comme celui du jeu")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun TriggerItemDrop sur l'app de Valve")
	service.free()


func test_app_etrangere_ne_connecte_pas_le_jeu() -> void:
	var faux := FauxSteam.new()
	faux.app_effective = 99999
	var service := Service.new()
	verifier(not service.brancher_steam(faux, 480), "refus de l’AppID inattendu")
	verifier(not service.tirage_par_steam(), "impossible de gagner sur une autre app")
	verifier_egal(service.etat_inventaire().etat, "app_inattendue", "erreur distincte de l'indisponibilité")
	verifier_egal(faux.nombre_appels("steamShutdown"), 1, "session refusée fermée")
	verifier(not service.brancher_steam(faux, 99999), "l’AppID demandé ne remplace pas celui du catalogue")
	verifier(not service.brancher_steam(faux, 0), "une version exportée refuse aussi les apps étrangères")
	verifier_egal(faux.nombre_appels("getAllItems"), 0, "aucune lecture sur une autre app")
	service.free()


func test_lecture_de_l_inventaire() -> void:
	var faux: FauxSteam = FauxSteam.new()
	var service := Service.new(FauxSteam.schema_du_jeu())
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
		{"objet": "11", "espece": "bouloche", "variante": 1, "definition": bouloche_1, "quantite": 1},
		{"objet": "13", "espece": "poelpe", "variante": 3, "definition": poelpe_3, "quantite": 1}],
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
	var signatures: Dictionary = {}
	for native: Dictionary in ClassDB.class_get_method_list("Steam"):
		signatures[native.name] = native
	for methode: Dictionary in propres:
		var nom: String = methode["name"]
		if nom.begins_with("_") or nom in ["nombre_appels", "schema_du_jeu", "apprendre_nom"]:
			continue
		verifier(ClassDB.class_has_method("Steam", nom), "Steam.%s existe" % nom)
		if ClassDB.class_has_method("Steam", nom):
			verifier_egal(ClassDB.class_get_method_argument_count("Steam", nom), (methode["args"] as Array).size(),
				"Steam.%s : nombre d'arguments" % nom)
			if nom in ["getAllItems", "getResultItems", "getResultStatus", "checkResultSteamID",
					"getResultTimestamp", "triggerItemDrop", "destroyResult", "getAppID", "getSteamID",
					"loggedOn", "run_callbacks", "steamShutdown", "steamInitEx", "setAchievement", "storeStats"]:
				var signature: Dictionary = signatures[nom]
				verifier_egal(_arguments(methode), _arguments(signature), "Steam.%s : ordre, noms et types" % nom)
				verifier_egal(methode["return"].type, signature["return"].type, "Steam.%s : type du retour" % nom)
				verifier_egal(methode.default_args, signature.default_args, "Steam.%s : valeurs par défaut" % nom)
	for signal_faux: Dictionary in (faux.get_script() as GDScript).get_script_signal_list():
		var nom: String = signal_faux["name"]
		verifier(ClassDB.class_has_signal("Steam", nom), "signal Steam.%s existe" % nom)
		if ClassDB.class_has_signal("Steam", nom):
			var vrai: Dictionary = ClassDB.class_get_signal("Steam", nom)
			verifier_egal(_arguments(signal_faux), _arguments(vrai), "signal Steam.%s : noms et types" % nom)
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "STEAM_API_INIT_RESULT_OK"), Service.INIT_OK, "INIT_OK")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "RESULT_OK"), Service.RESULTAT_OK, "RESULTAT_OK")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "LEADERBOARD_DATA_REQUEST_FRIENDS"), 2, "demande des amis")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "LEADERBOARD_DATA_REQUEST_GLOBAL_AROUND_USER"), 1, "demande des voisins")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "INVENTORY_RESULT_INVALID"), -1, "résultat invalide")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "ITEM_INSTANCE_ID_INVALID"), -1, "instance invalide")
	verifier_egal(ClassDB.class_get_integer_constant("Steam", "STEAM_ITEM_REMOVED") |
		ClassDB.class_get_integer_constant("Steam", "STEAM_ITEM_CONSUMED"), Service.InventaireSteam.PARTI, "drapeaux")


func _arguments(signature: Dictionary) -> Array:
	return signature.args.map(func(a: Dictionary) -> Array: return [str(a.name), a.type])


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


# --- Rivaux proches : les voisins de classement complètent moins de trois amis --------------------------------------

const RIVAL_X := 76561190000000011
const RIVAL_Y := 76561190000000012
const EQUIPE := [{"espece": "poelpe", "variante": 0, "niveau": 6}]


func _entree(id: int, score: int, rang: int, fichier: int = SANS_FICHIER) -> Dictionary:
	return {"score": score, "steam_id": id, "global_rank": rang, "ugc_handle": fichier}


## `amis` amis (12e, 13e...), le joueur 40e, deux rivaux juste autour de lui. Rend [service, classements, fantomes].
func _croiser(faux: FauxSteam, amis: int) -> Array:
	var service := _service_avec_classement(faux)
	faux.noms_amis.merge({AMI_A: "Alice", AMI_B: "Bruno", AMI_C: "Chloé", RIVAL_X: "Xena", RIVAL_Y: "Yuki"})
	var moi := _entree(faux.mon_id, 30, 40)
	var entrees: Array = [moi]
	for i: int in amis:
		entrees.append(_entree([AMI_A, AMI_B, AMI_C][i], 60 - i, 12 + i, 101 + i))
	faux.entrees_amis = {77: entrees}
	if faux.entrees_voisins.is_empty():
		faux.entrees_voisins = {77: [_entree(RIVAL_X, 31, 39, 201), moi, _entree(RIVAL_Y, 29, 41, 202)]}
	for fichier: int in [101, 102, 103, 201, 202]:
		if not faux.fichiers_partages.has(fichier):
			faux.fichiers_partages[fichier] = EquipeFantome.vers_octets(EQUIPE)
	var classements: Array[Array] = []
	var fantomes: Array[Array] = []
	service.classement_amis_recu.connect(func(lignes: Array[Dictionary]) -> void: classements.append(lignes))
	service.fantomes_recus.connect(func(recus: Array[Dictionary]) -> void: fantomes.append(recus))
	service.demander_fantomes([])
	return [service, classements, fantomes]


func _repondre(faux: FauxSteam, fois: int = 10) -> void:
	for i: int in fois:
		faux.run_callbacks()


func _demandes(faux: FauxSteam) -> Array:
	return faux.appels.filter(func(a: Array) -> bool: return a[0] == "downloadLeaderboardEntries")


func _noms(lignes: Array) -> Array:
	return lignes.map(func(l: Dictionary) -> String: return l["nom"])


func test_moins_de_trois_amis_les_rivaux_proches_completent() -> void:
	for amis: int in 3:
		var faux := FauxSteam.new()
		var s := _croiser(faux, amis)
		verifier_egal(_demandes(faux), [["downloadLeaderboardEntries", 0, 0, 2, 77]], "%d ami : les amis d'abord" % amis)
		_repondre(faux)
		verifier_egal(_demandes(faux).slice(1), [["downloadLeaderboardEntries", -5, 5, 1, 77]], "%d ami : puis les voisins" % amis)
		verifier_egal([s[1].size(), s[2].size()], [1, 1], "%d ami : une seule réponse au jeu" % amis)
		if s[2].size() == 1:
			var attendus: Array = ["Alice", "Bruno"].slice(0, amis) + ["Xena", "Yuki"]
			verifier_egal(_noms(s[2][0]), attendus, "%d ami : amis d'abord, puis rivaux" % amis)
			verifier_egal(s[2][0].map(func(f: Dictionary) -> bool: return f.get("rival", false)),
				attendus.map(func(n: String) -> bool: return n in ["Xena", "Yuki"]), "%d ami : seuls les inconnus sont rivaux" % amis)
		if s[1].size() == 1:
			var lignes: Array = s[1][0]
			verifier_egal(lignes.map(func(l: Dictionary) -> int: return l["rang"]), [12, 13].slice(0, amis) + [39, 40, 41],
				"%d ami : rangs mondiaux pour tous" % amis)
			verifier(lignes.all(func(l: Dictionary) -> bool: return l.get("mondial", false)), "%d ami : et c'est dit" % amis)
			verifier_egal(lignes.filter(func(l: Dictionary) -> bool: return l["moi"]).size(), 1, "le joueur une seule fois")
			verifier(lignes.all(func(l: Dictionary) -> bool: return not l.has("steam_id")), "aucun identifiant Steam ne sort")
		s[0].free()


func test_trois_amis_une_seule_demande_et_rien_ne_change() -> void:
	var faux := FauxSteam.new()
	var s := _croiser(faux, 3)
	_repondre(faux)
	verifier_egal(_demandes(faux).size(), 1, "une seule demande")
	verifier_egal(s[1], [[{"rang": 1, "nom": "Alice", "score": 60, "moi": false}, {"rang": 2, "nom": "Bruno", "score": 59, "moi": false},
		{"rang": 3, "nom": "Chloé", "score": 58, "moi": false}, {"rang": 4, "nom": "", "score": 30, "moi": true}]], "rangs entre amis")
	verifier_egal(s[2][0].map(func(f: Dictionary) -> Array: return f.keys()), [["nom", "score", "equipe"], ["nom", "score", "equipe"],
		["nom", "score", "equipe"]], "mêmes données qu'avant")
	s[0].free()


func test_un_ami_voisin_de_classement_ne_passe_qu_une_fois() -> void:
	var faux := FauxSteam.new()
	faux.entrees_voisins = {77: [_entree(AMI_A, 60, 12, 101), _entree(RIVAL_X, 31, 39, 201), _entree(RIVAL_X, 31, 39, 201),
		_entree(0, 5, 42, 202), "abîmée"]}
	var s := _croiser(faux, 1)
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["Alice", "Xena"]], "sans doublon")
	verifier_egal(s[1].map(_noms), [["Alice", "Xena", ""]], "ni au classement, ni entrée sans identifiant")
	verifier(s[2].size() == 1 and not s[2][0][0].get("rival", false), "elle reste une amie")
	s[0].free()


func test_joueur_sans_entree_au_classement() -> void:
	# Réponse vide, puis réponse où Steam rendrait des entrées sans celle du joueur.
	for voisins: Array in [[], [_entree(RIVAL_X, 31, 39, 201)]]:
		var faux := FauxSteam.new()
		faux.entrees_voisins = {77: voisins}
		var s := _croiser(faux, 0)
		faux.entrees_amis = {}
		_repondre(faux)
		verifier_egal(_demandes(faux).size(), 2, "les voisins sont demandés")
		verifier_egal([s[1].size(), s[2].size()], [1, 1], "le jeu reçoit toujours sa réponse")
		verifier_egal(s[2].map(_noms), [voisins.map(func(_v: Dictionary) -> String: return "Xena")], "aucune invention")
		s[0].demander_fantomes([])
		verifier_egal(_demandes(faux).size(), 3, "rien ne bloque la demande suivante")
		s[0].free()


func test_seconde_demande_en_echec_les_amis_passent_quand_meme() -> void:
	var faux := FauxSteam.new()
	faux.demandes_muettes = [1]
	var s := _croiser(faux, 2)
	_repondre(faux)
	verifier_egal(_demandes(faux).size(), 2, "voisins demandés, sans réponse")
	verifier_egal(s[2].size(), 0, "encore dans le délai")
	s[0].set("_echeance_ms", 1)
	s[0]._process(4.0)
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["Alice", "Bruno"]], "les amis passent")
	verifier(s[1].size() == 1 and s[1][0].map(func(l: Dictionary) -> int: return l["rang"]) == [1, 2, 3], "rangs entre amis")
	# La réponse tardive ne change rien et la demande suivante repart.
	faux.leaderboard_scores_downloaded.emit("", 77, [_entree(RIVAL_X, 31, 39, 201)])
	_repondre(faux)
	verifier_egal([s[1].size(), s[2].size()], [1, 1], "réponse tardive ignorée")
	faux.demandes_muettes = []
	s[0].demander_fantomes([])
	_repondre(faux)
	verifier(s[2].size() == 2 and _noms(s[2][1]) == ["Alice", "Bruno", "Xena", "Yuki"], "les rivaux reviennent ensuite")
	s[0].free()


func test_reponse_pour_un_autre_classement_les_amis_passent() -> void:
	var faux := FauxSteam.new()
	faux.demandes_muettes = [1]
	var s := _croiser(faux, 1)
	_repondre(faux)
	faux.leaderboard_scores_downloaded.emit("", 78, [_entree(RIVAL_X, 31, 39, 201)])
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["Alice"]], "seulement l'amie")
	s[0].free()


func test_fichier_sans_reponse_ne_bloque_pas_les_autres() -> void:
	var faux := FauxSteam.new()
	faux.fichiers_muets = [201]
	var s := _croiser(faux, 1)
	_repondre(faux)
	verifier_egal(s[2].size(), 0, "un fichier attendu")
	s[0].set("_echeance_ms", 1)
	s[0]._process(4.0)
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["Alice", "Yuki"]], "les autres équipes passent")
	s[0].free()


func test_changement_de_compte_entre_les_deux_reponses() -> void:
	var faux := FauxSteam.new()
	var s := _croiser(faux, 1)
	faux.run_callbacks()  # amis reçus, voisins demandés
	verifier_egal(_demandes(faux).size(), 2, "voisins en vol")
	var tardive := faux._differer_rappels()
	faux.mon_id = 76561190000000099
	s[0]._process(4.0)
	tardive.call()
	verifier_egal([s[1].size(), s[2].size()], [0, 0], "rien de l'ancien compte")
	_repondre(faux)
	verifier_egal([s[1].size(), s[2].size()], [0, 0], "ni plus tard")
	s[0].demander_fantomes([])
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["Alice", "Xena", "Yuki"]], "le nouveau compte a sa propre réponse")
	s[0].free()


func test_ancienne_demande_muette_ne_bloque_pas_le_nouveau_compte() -> void:
	var faux := FauxSteam.new()
	faux.demandes_muettes = [1]
	var s := _croiser(faux, 1)
	_repondre(faux)
	faux.mon_id = 76561190000000099
	s[0]._process(4.0)
	_repondre(faux)
	s[0].set("_echeance_ms", 1)
	s[0]._process(4.0)
	verifier_egal([s[1].size(), s[2].size()], [0, 0], "l'échéance ne publie pas les amis de l'ancien compte")
	faux.demandes_muettes = []
	s[0].demander_fantomes([])
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["Alice", "Xena", "Yuki"]], "la demande repart")
	s[0].free()


func test_fichier_d_un_inconnu_relu_sans_confiance() -> void:
	var trop_gros := PackedByteArray()
	trop_gros.resize(EquipeFantome.OCTETS_MAX + 1)
	for octets: PackedByteArray in ["pas une équipe".to_utf8_buffer(), trop_gros,
			EquipeFantome.vers_octets([{"espece": "inconnue", "variante": 0, "niveau": 3}]),
			EquipeFantome.vers_octets([EQUIPE[0], EQUIPE[0], EQUIPE[0], EQUIPE[0], EQUIPE[0], EQUIPE[0]])]:
		var faux := FauxSteam.new()
		faux.fichiers_partages = {201: octets,
			202: EquipeFantome.vers_octets([{"espece": "poelpe", "variante": 99, "niveau": 999999}])}
		var s := _croiser(faux, 0)
		_repondre(faux)
		verifier_egal(s[2].map(_noms), [["Yuki"]], "le fichier refusé ne fait passer personne")
		if s[2].size() == 1 and s[2][0].size() == 1:
			verifier_egal(s[2][0][0].equipe, [{"espece": "poelpe", "variante": 0, "niveau": s[0]._niveau_max}], "valeurs bornées")
		s[0].free()


func test_noms_inconnus_trop_longs_ou_abimes() -> void:
	var faux := FauxSteam.new()
	faux.noms_amis = {RIVAL_X: "[unknown]", RIVAL_Y: "\u202e\u200b\u3164A\nB\tC\u0007" + "W".repeat(40)}
	var s := _croiser(faux, 0)
	_repondre(faux)
	verifier_egal(s[2].map(_noms), [["", "A B CWWWWWWWWWWW"]], "inconnu laissé vide, le reste nettoyé et coupé à 16")
	faux.persona_state_change.emit(AMI_C, 1)
	verifier_egal(s[2].size(), 1, "le nom d'un autre ne relance rien")
	faux.apprendre_nom(RIVAL_X, "Xena")
	_repondre(faux)
	verifier(s[2].size() == 2 and _noms(s[2][1])[0] == "Xena", "le nom arrive ensuite aux équipes")
	verifier(s[1].size() == 2 and _noms(s[1][1])[0] == "Xena", "et au classement")
	faux.persona_state_change.emit(RIVAL_X, 1)
	verifier_egal(s[2].size(), 2, "une fois connu, plus rien à refaire")
	s[0].free()


func test_au_plus_vingt_fichiers_les_amis_d_abord() -> void:
	var faux := FauxSteam.new()
	var voisins: Array = []
	for i: int in 30:
		voisins.append(_entree(RIVAL_X + 100 + i, 30, 41 + i, 1000 + i))
	faux.entrees_voisins = {77: voisins}
	var s := _croiser(faux, 2)
	_repondre(faux, 40)
	var fichiers: Array = faux.appels.filter(func(a: Array) -> bool: return a[0] == "ugcDownload").map(func(a: Array) -> int: return a[1])
	verifier_egal(fichiers.size(), Service.FANTOMES_MAX, "limite tenue")
	verifier_egal(fichiers.slice(0, 2), [101, 102], "amis d'abord")
	s[0].free()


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


func test_liens_officiels_lies_au_jeu_et_a_la_session() -> void:
	var faux := FauxSteam.new()
	var service := _service_steam(faux)
	verifier(service.lien_steam(false).is_empty(), "avant confirmation du compte et de l'inventaire")
	faux.run_callbacks()
	verifier_egal(service.lien_steam(true), "https://steamcommunity.com/market/search?appid=%d" % APP_DU_JEU, "bon marché")
	verifier_egal(service.lien_steam(false), "https://steamcommunity.com/my/inventory/#%d" % APP_DU_JEU, "bon inventaire")
	faux.connecte = false
	verifier(service.lien_steam(true).is_empty() and service.lien_steam(false).is_empty(), "aucun lien périmé")
	service.free()
	var schema := FauxSteam.schema_du_jeu()
	for item: Dictionary in schema.items:
		item.marketable = false
	service = Service.new(schema)
	faux = FauxSteam.new()
	service.brancher_steam(faux, APP_DU_JEU)
	faux.run_callbacks()
	verifier(service.lien_steam(true).is_empty() and not service.lien_steam(false).is_empty(), "marché non configuré")
	service.free()


# --- Succès --------------------------------------------------------------------------------------------------------

const Succes := preload("res://scripts/jeu/succes.gd")
const BOSS := "SUCCES_PREMIER_BOSS"
const MOI := "76561190000000001"


func _faux_avec_succes() -> FauxSteam:
	var faux := FauxSteam.new()
	faux.succes_declares = Succes.LISTE.keys()
	return faux


## Rien ne doit partir avant une minute après un échec : le test avance l'horloge du service.
func _attendre_succes(service: Service) -> void:
	service._dernier_succes_ms -= Service.PERIODE_SUCCES_MS


func test_succes_envoyes_au_jeu_puis_une_seule_fois() -> void:
	var faux := _faux_avec_succes()
	var service := _service_steam(faux)
	faux.appels.clear()
	service.envoyer_succes([BOSS, "SUCCES_FUSION"], MOI)
	verifier_egal(faux.appels, [["setAchievement", BOSS], ["setAchievement", "SUCCES_FUSION"], ["storeStats"]],
		"tous préparés, puis un seul enregistrement")
	service.envoyer_succes([BOSS, "SUCCES_FUSION"], MOI)
	verifier_egal(faux.nombre_appels("storeStats"), 1, "attendre la réponse de Steam")
	faux.run_callbacks()
	service.envoyer_succes([BOSS, "SUCCES_FUSION"], MOI)
	verifier_egal(faux.nombre_appels("setAchievement"), 2, "déjà enregistrés pendant cette session")
	service.envoyer_succes([BOSS, "SUCCES_FUSION", "SUCCES_DUEL"], MOI)
	verifier_egal(faux.nombre_appels("setAchievement"), 3, "seul le nouveau part")
	service.envoyer_succes([], MOI)
	verifier_egal(faux.nombre_appels("storeStats"), 2, "rien à envoyer, aucun appel")
	service.free()


func test_succes_rien_sur_480_ni_en_local() -> void:
	var faux := _faux_avec_succes()
	var service := _service_steam(faux, 480)
	verifier_egal(service.etat_steam, "test_480", "app de test")
	service.envoyer_succes([BOSS], MOI)
	service.envoyer_succes([BOSS], "")
	verifier_egal(faux.nombre_appels("setAchievement") + faux.nombre_appels("storeStats"), 0, "aucun succès sur 480")
	service.free()
	var local := Service.new()
	local.envoyer_succes([BOSS], MOI)
	local.envoyer_succes([BOSS], "")
	verifier_egal(local.mode, "local", "sans Steam : rien, sans erreur")
	local.free()


func test_succes_en_panne_repartent_apres_une_minute_ou_au_lancement_suivant() -> void:
	var faux := _faux_avec_succes()
	var service := _service_steam(faux)
	faux.connecte = false
	service.envoyer_succes([BOSS], MOI)
	verifier_egal(faux.nombre_appels("setAchievement"), 0, "client hors connexion")
	faux.connecte = true
	service._process(2.0)
	for refus: String in ["storeStats", "rappel"]:
		faux.stats_acceptees = refus != "storeStats"
		faux.resultat_stats = 2
		faux.appels.clear()
		service.envoyer_succes([BOSS], MOI)
		faux.run_callbacks()
		service.envoyer_succes([BOSS], MOI)
		verifier_egal(faux.nombre_appels("storeStats"), 1, "pas d'insistance après un refus : " + refus)
		verifier(faux.succes_par_compte.is_empty(), "rien d'acquis chez Steam : " + refus)
		_attendre_succes(service)
	faux.stats_acceptees = true
	faux.resultat_stats = 1
	service.envoyer_succes([BOSS], MOI)
	faux.run_callbacks()
	verifier_egal(faux.succes_par_compte, {int(MOI): {BOSS: true}}, "reçu une fois Steam revenu")
	service.free()
	faux.appels.clear()
	var relance := _service_steam(faux)
	relance.envoyer_succes([BOSS, "SUCCES_DUEL"], MOI)
	faux.run_callbacks()
	verifier_egal(faux.nombre_appels("setAchievement"), 2, "au lancement suivant, tout ce qui est gagné repart")
	verifier(faux.succes_par_compte[int(MOI)].has("SUCCES_DUEL"), "un succès gagné sans Steam arrive")
	relance.free()


func test_succes_pas_encore_declare_ne_bloque_pas_les_autres() -> void:
	var faux := _faux_avec_succes()
	faux.succes_declares = [BOSS]
	var service := _service_steam(faux)
	service.envoyer_succes(["SUCCES_DUEL", BOSS], MOI)
	faux.run_callbacks()
	verifier_egal(faux.succes_par_compte, {int(MOI): {BOSS: true}}, "le succès déclaré arrive")
	service.envoyer_succes(["SUCCES_DUEL", BOSS], MOI)
	verifier_egal(faux.nombre_appels("setAchievement"), 2, "pas d'essai à chaque sauvegarde")
	faux.succes_declares = Succes.LISTE.keys()
	_attendre_succes(service)
	service.envoyer_succes(["SUCCES_DUEL", BOSS], MOI)
	faux.run_callbacks()
	verifier(faux.succes_par_compte[int(MOI)].has("SUCCES_DUEL"), "envoyé dès qu'il est déclaré")
	service.free()


func test_succes_jamais_donnes_a_un_autre_compte() -> void:
	var faux := _faux_avec_succes()
	var service := _service_steam(faux)
	service.envoyer_succes([BOSS], MOI)
	var tardive := faux._differer_rappels()
	faux.mon_id = AMI_A
	service._process(0.1)
	verifier_egal(service.compte_progression(), str(AMI_A), "le second compte est connecté")
	faux.appels.clear()
	service.envoyer_succes([BOSS], MOI)
	verifier_egal(faux.nombre_appels("setAchievement"), 0, "la partie du premier compte n'offre rien au second")
	service.envoyer_succes(["SUCCES_DUEL"], str(AMI_A))
	verifier_egal(faux.nombre_appels("setAchievement"), 0, "la réponse au premier compte est encore attendue")
	tardive.call()
	service.envoyer_succes(["SUCCES_DUEL"], str(AMI_A))
	faux.run_callbacks()
	verifier_egal(faux.succes_par_compte, {int(MOI): {BOSS: true}, AMI_A: {"SUCCES_DUEL": true}}, "chacun les siens")
	service.free()
