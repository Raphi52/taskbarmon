## Faux Steam des tests : les méthodes et signaux de GodotSteam 4.24 (singleton « Steam ») dont se sert
## scripts/en_ligne/service_en_ligne.gd, mêmes noms, mêmes arguments, mêmes clés de dictionnaire, sans client Steam
## ni réseau. Comme les rappels de Steam, les réponses n'arrivent qu'au prochain run_callbacks().
## tests/steam/test_service_steam.gd vérifie qu'il ne s'écarte pas de la vraie classe Steam.
extends RefCounted

const APP_DU_JEU := 4000000  # Fictif, jamais transmis à Steam.

signal inventory_result_ready(result: int, inventory_handle: int)
signal inventory_full_update(inventory_handle: int)
signal overlay_toggled(active: bool, user_initiated: bool, app_id: int)
signal leaderboard_find_result(leaderboard_handle: int, found: int)
signal leaderboard_score_uploaded(success: bool, this_handle: int, this_score: Dictionary)
signal file_share_result(result: int, handle: int, name: String)
signal leaderboard_ugc_set(leaderboard_handle: int, result: int)
signal leaderboard_scores_downloaded(message: String, leaderboard_handle: int, leaderboard_entries: Array)
signal download_ugc_result(result: int, download_data: Dictionary)
signal persona_state_change(steam_id: int, flags: int)
signal user_stats_stored(game_id: int, result: int)

## Réponse de steamInitEx : 0 = démarré ; 2 = pas de client Steam (Steam.SteamAPIInitResult).
var statut_init: int = 0
var connecte: bool = true
## -1 simule le client lancé avec l'AppID fourni à steamInitEx.
var app_effective: int = -1
var automatique: bool = true
var prochaine_poignee_invalide: int = 1
var derniere_poignee: int = 0
var detruits: Array[int] = []
## Inventaire du compte : {item_id, item_definition, flags, quantity}, comme getResultItems.
var inventaire: Array[Dictionary] = []
## itemdefid que donnera le prochain triggerItemDrop ; 0 = Steam ne donne rien (intervalle ou plafond atteint).
var prochain_objet: int = 0
## Classements existants : nom -> poignée.
var classements: Dictionary = {}
## Chaque appel reçu : [nom, arguments...].
var appels: Array[Array] = []
var scores_envoyes: Array[int] = []
var scores_par_compte: Dictionary = {}
## Le compte connecté (getSteamID) et les noms des amis : steam_id -> nom.
var mon_id: int = 76561190000000001
var noms_amis: Dictionary = {}
## Entrées des amis sur un classement : poignée -> [{score, steam_id, global_rank, ugc_handle}], comme
## leaderboard_scores_downloaded. Les fichiers partagés : poignée UGC -> octets.
var entrees_amis: Dictionary = {}
var fichiers_partages: Dictionary = {}
## Entrées autour du joueur (LEADERBOARD_DATA_REQUEST_GLOBAL_AROUND_USER), même forme. Vide : joueur sans entrée.
var entrees_voisins: Dictionary = {}
## Échec d'entrée-sortie : GodotSteam 4.24 écrit une erreur et n'émet AUCUN signal (godotsteam.cpp,
## leaderboard_scores_downloaded et download_ugc_result). Types de demande et fichiers muets.
var demandes_muettes: Array[int] = []
var fichiers_muets: Array[int] = []
## Steam Cloud du compte : nom -> octets écrits. cloud_accepte à faux : fileWrite refuse (quota plein).
var cloud: Dictionary = {}
var cloud_accepte: bool = true
## Fichier attaché à l'entrée du joueur, par classement : poignée du classement -> poignée UGC.
var attaches: Dictionary = {}
## Résultat que rendra attachLeaderboardUGC (2 = k_EResultFail : pas encore d'entrée au classement).
var resultat_attache: int = 1
## Succès déclarés sur Steamworks, et ceux que Steam a enregistrés par compte. Comme le vrai client, setAchievement
## ne fait que préparer : rien n'est acquis avant storeStats.
var succes_declares: Array = []
var succes_par_compte: Dictionary = {}
var succes_prepares: Array[String] = []
## storeStats refuse tout de suite, ou user_stats_stored rend ce code (2 = k_EResultFail).
var stats_acceptees: bool = true
var resultat_stats: int = 1

var _app_id: int = 0
var _prochaine_poignee: int = 1
var _prochain_objet_id: int = 9000001
var _resultats: Dictionary = {}
var _rappels: Array[Callable] = []


static func schema_du_jeu() -> Dictionary:
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://steam/itemdefs.json"))
	schema.appid = APP_DU_JEU
	return schema


func steamInitEx(app_id: int = 0, embed_callbacks: bool = false) -> Dictionary:
	appels.append(["steamInitEx", app_id, embed_callbacks])
	if statut_init == 0:
		_app_id = app_id
	return {"status": statut_init, "verbal": "" if statut_init == 0 else "faux Steam : pas de client"}


func getAppID() -> int:
	return _app_id if app_effective == -1 else app_effective


func loggedOn() -> bool:
	return connecte


func run_callbacks() -> void:
	_differer_rappels().call()


## Conserver les événements déjà émis par le client pour les livrer après un changement de compte.
func _differer_rappels() -> Callable:
	var rappels: Array[Callable] = _rappels
	_rappels = []
	return func() -> void:
		for rappel: Callable in rappels:
			rappel.call()


func triggerItemDrop(definition: int) -> int:
	appels.append(["triggerItemDrop", definition])
	var donnes: Array[Dictionary] = []
	if prochain_objet != 0 and prochaine_poignee_invalide > 0:
		var objet: Dictionary = {"item_id": _prochain_objet_id, "item_definition": prochain_objet, "flags": 0,
			"quantity": 1}
		_prochain_objet_id += 1
		prochain_objet = 0
		inventaire.append(objet)
		donnes.append(objet)
	return _resultat(donnes)


func getAllItems() -> int:
	appels.append(["getAllItems"])
	return _resultat(inventaire, true)


func checkResultSteamID(steam_id_expected: int, this_inventory_handle: int = 0) -> bool:
	appels.append(["checkResultSteamID", steam_id_expected, this_inventory_handle])
	return _resultats.has(this_inventory_handle) and _resultats[this_inventory_handle].compte == steam_id_expected


func getResultStatus(this_inventory_handle: int = 0) -> int:
	return _resultats.get(this_inventory_handle, {}).get("statut", 8)


func getResultTimestamp(this_inventory_handle: int = 0) -> int:
	return _resultats.get(this_inventory_handle, {}).get("date", 0)


func getResultItems(this_inventory_handle: int = 0) -> Array:
	appels.append(["getResultItems", this_inventory_handle])
	return _resultats.get(this_inventory_handle, {}).get("objets", []).duplicate(true)


func destroyResult(this_inventory_handle: int = 0) -> void:
	detruits.append(this_inventory_handle)
	_resultats.erase(this_inventory_handle)


func findLeaderboard(leaderboard_name: String) -> void:
	appels.append(["findLeaderboard", leaderboard_name])
	var poignee: int = int(classements.get(leaderboard_name, 0))
	_rappels.append(leaderboard_find_result.emit.bind(poignee, 1 if poignee != 0 else 0))


func uploadLeaderboardScore(score: int, keep_best: bool, details: PackedInt32Array, this_leaderboard: int) -> void:
	appels.append(["uploadLeaderboardScore", score, keep_best, details, this_leaderboard])
	scores_envoyes.append(score)
	if not scores_par_compte.has(mon_id):
		scores_par_compte[mon_id] = []
	scores_par_compte[mon_id].append(score)
	_rappels.append(leaderboard_score_uploaded.emit.bind(true, this_leaderboard,
		{"score": score, "score_changed": 1, "global_rank_new": 1, "global_rank_prev": 0}))


func getSteamID() -> int:
	return mon_id


func getFriendPersonaName(steam_id: int) -> String:
	return str(noms_amis.get(steam_id, ""))


func fileWrite(file: String, data: PackedByteArray, size: int) -> bool:
	appels.append(["fileWrite", file, data, size])
	if cloud_accepte:
		cloud[file] = data
	return cloud_accepte


func fileShare(file: String) -> void:
	appels.append(["fileShare", file])
	var poignee: int = 0
	if cloud.has(file):
		poignee = 5000000 + _prochaine_poignee
		_prochaine_poignee += 1
		fichiers_partages[poignee] = cloud[file]
	_rappels.append(file_share_result.emit.bind(1 if poignee != 0 else 9, poignee, file))


func attachLeaderboardUGC(ugc_handle: int, this_leaderboard: int) -> void:
	appels.append(["attachLeaderboardUGC", ugc_handle, this_leaderboard])
	if resultat_attache == 1:
		attaches[this_leaderboard] = ugc_handle
	_rappels.append(leaderboard_ugc_set.emit.bind(this_leaderboard, resultat_attache))


func downloadLeaderboardEntries(start: int, end: int, type: int, this_leaderboard: int) -> void:
	appels.append(["downloadLeaderboardEntries", start, end, type, this_leaderboard])
	if type in demandes_muettes:
		return
	var source: Dictionary = entrees_voisins if type == 1 else entrees_amis
	var entrees: Array = (source.get(this_leaderboard, []) as Array).duplicate(true)
	# Le message n'est posé que dans la boucle des entrées : vide sans entrée.
	_rappels.append(leaderboard_scores_downloaded.emit.bind(
		"" if entrees.is_empty() else "Leaderboard entries successfully retrieved", this_leaderboard, entrees))


func ugcDownload(content: int, priority: int) -> void:
	appels.append(["ugcDownload", content, priority])
	if content in fichiers_muets:
		return
	var octets: PackedByteArray = fichiers_partages.get(content, PackedByteArray())
	_rappels.append(download_ugc_result.emit.bind(1 if fichiers_partages.has(content) else 9, {"handle": content,
		"app_id": _app_id, "size": octets.size(), "filename": "equipe_fantome.json", "owner_id": 0}))


func ugcRead(content: int, data_size: int, offset: int, action: int) -> PackedByteArray:
	appels.append(["ugcRead", content, data_size, offset, action])
	return (fichiers_partages.get(content, PackedByteArray()) as PackedByteArray).slice(offset, offset + data_size)


func setAchievement(achievement_name: String) -> bool:
	appels.append(["setAchievement", achievement_name])
	if achievement_name not in succes_declares:
		return false
	succes_prepares.append(achievement_name)
	return true


func storeStats() -> bool:
	appels.append(["storeStats"])
	if not stats_acceptees:
		return false
	if resultat_stats == 1:
		for nom: String in succes_prepares:
			succes_par_compte.get_or_add(mon_id, {})[nom] = true
	succes_prepares.clear()
	_rappels.append(user_stats_stored.emit.bind(_app_id, resultat_stats))
	return true


func steamShutdown() -> void:
	appels.append(["steamShutdown"])


## Steam apprend le nom d'un inconnu et le dit (k_EPersonaChangeName = 1).
func apprendre_nom(steam_id: int, nom: String) -> void:
	noms_amis[steam_id] = nom
	_rappels.append(persona_state_change.emit.bind(steam_id, 1))


## Nombre d'appels reçus à `nom`.
func nombre_appels(nom: String) -> int:
	return appels.filter(func(appel: Array) -> bool: return appel[0] == nom).size()


## Une notification d'achat est partielle. Seul getAllItems donne une lecture complète.
func _resultat(objets: Array, mise_a_jour: bool = false) -> int:
	if prochaine_poignee_invalide <= 0:
		var invalide: int = prochaine_poignee_invalide
		prochaine_poignee_invalide = 1
		return invalide
	derniere_poignee = _prochaine_poignee
	_prochaine_poignee += 1
	_resultats[derniere_poignee] = {"objets": objets.duplicate(true), "compte": mon_id,
		"date": 1700000000 + derniere_poignee, "statut": 1, "mise_a_jour": mise_a_jour}
	if automatique:
		_rappels.append(_livrer.bind(derniere_poignee))
	return derniere_poignee


## En mode manuel, le test impose l'ordre, les données et le code du rappel indépendamment du statut.
func _livrer(poignee: int, modifications: Dictionary = {}, code: int = -1) -> void:
	if not _resultats.has(poignee):
		return
	var reponse: Dictionary = _resultats[poignee]
	reponse.merge(modifications, true)
	if reponse.mise_a_jour and reponse.statut == 1:
		inventory_full_update.emit(poignee)
	inventory_result_ready.emit(reponse.statut if code == -1 else code, poignee)
