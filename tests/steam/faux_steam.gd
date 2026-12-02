## Faux Steam des tests : les méthodes et signaux de GodotSteam 4.24 (singleton « Steam ») dont se sert
## scripts/en_ligne/service_en_ligne.gd, mêmes noms, mêmes arguments, mêmes clés de dictionnaire, sans client Steam
## ni réseau. Comme les rappels de Steam, les réponses n'arrivent qu'au prochain run_callbacks().
## tests/steam/test_service_steam.gd vérifie qu'il ne s'écarte pas de la vraie classe Steam.
extends RefCounted

signal inventory_result_ready(result: int, inventory_handle: int)
signal leaderboard_find_result(leaderboard_handle: int, found: int)
signal leaderboard_score_uploaded(success: bool, this_handle: int, this_score: Dictionary)

## Réponse de steamInitEx : 0 = démarré ; 2 = pas de client Steam (Steam.SteamAPIInitResult).
var statut_init: int = 0
## Inventaire du compte : {item_id, item_definition, flags, quantity}, comme getResultItems.
var inventaire: Array[Dictionary] = []
## itemdefid que donnera le prochain triggerItemDrop ; 0 = Steam ne donne rien (intervalle ou plafond atteint).
var prochain_objet: int = 0
## Classements existants : nom -> poignée.
var classements: Dictionary = {}
## Chaque appel reçu : [nom, arguments...].
var appels: Array[Array] = []
var scores_envoyes: Array[int] = []

var _app_id: int = 0
var _prochaine_poignee: int = 1
var _prochain_objet_id: int = 9000001
var _resultats: Dictionary = {}
var _rappels: Array[Callable] = []


func steamInitEx(app_id: int, embed_callbacks: bool) -> Dictionary:
	appels.append(["steamInitEx", app_id, embed_callbacks])
	if statut_init == 0:
		_app_id = app_id
	return {"status": statut_init, "verbal": "" if statut_init == 0 else "faux Steam : pas de client"}


func getAppID() -> int:
	return _app_id


func run_callbacks() -> void:
	var rappels: Array[Callable] = _rappels
	_rappels = []
	for rappel: Callable in rappels:
		rappel.call()


func triggerItemDrop(definition: int) -> int:
	appels.append(["triggerItemDrop", definition])
	var donnes: Array[Dictionary] = []
	if prochain_objet != 0:
		var objet: Dictionary = {"item_id": _prochain_objet_id, "item_definition": prochain_objet, "flags": 0,
			"quantity": 1}
		_prochain_objet_id += 1
		prochain_objet = 0
		inventaire.append(objet)
		donnes.append(objet)
	return _resultat(donnes)


func getAllItems() -> int:
	appels.append(["getAllItems"])
	return _resultat(inventaire.duplicate(true))


func getResultItems(this_inventory_handle: int) -> Array:
	return _resultats.get(this_inventory_handle, [])


func destroyResult(this_inventory_handle: int) -> void:
	_resultats.erase(this_inventory_handle)


func findLeaderboard(leaderboard_name: String) -> void:
	appels.append(["findLeaderboard", leaderboard_name])
	var poignee: int = int(classements.get(leaderboard_name, 0))
	_rappels.append(leaderboard_find_result.emit.bind(poignee, 1 if poignee != 0 else 0))


func uploadLeaderboardScore(score: int, keep_best: bool, details: PackedInt32Array, this_leaderboard: int) -> void:
	appels.append(["uploadLeaderboardScore", score, keep_best, details, this_leaderboard])
	scores_envoyes.append(score)
	_rappels.append(leaderboard_score_uploaded.emit.bind(true, this_leaderboard,
		{"score": score, "score_changed": 1, "global_rank_new": 1, "global_rank_prev": 0}))


func steamShutdown() -> void:
	appels.append(["steamShutdown"])


## Nombre d'appels reçus à `nom`.
func nombre_appels(nom: String) -> int:
	return appels.filter(func(appel: Array) -> bool: return appel[0] == nom).size()


func _resultat(objets: Array[Dictionary]) -> int:
	var poignee: int = _prochaine_poignee
	_prochaine_poignee += 1
	_resultats[poignee] = objets
	_rappels.append(inventory_result_ready.emit.bind(1, poignee))
	return poignee
