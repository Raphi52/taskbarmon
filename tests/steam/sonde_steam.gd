## Lecture seule, pilotée par steam/verifier-marche.ps1. Aucune scène du jeu ne démarre.
## La sortie native de Steam peut contenir un identifiant. Le pilote ne relaie que les lignes SONDE.
extends SceneTree

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const DELAI_MS := 25000
var lecture: Lecture
var depart: int
var termine := false


## Un seul ServiceEnLigne hors de l'arbre. Aucun traitement périodique ni reconnexion automatique.
class Lecture extends Service:
	var erreur := ""
	var inventaire_ok := false
	var classement_ok := false
	var definitions_ok := false
	var _attendues: Array[int] = []
	var _spacewar := false
	var _classement_test := false

	func commencer(client: Object, app: int, schema: Dictionary) -> void:
		_spacewar = app == APP_TEST
		for item: Dictionary in schema.items:
			_attendues.append(int(item.itemdefid))
		inventaire_lu.connect(func(_rares: Array[Dictionary]) -> void: inventaire_ok = true)
		inventaire_indisponible.connect(func() -> void: erreur = "inventaire non vérifié")
		if not brancher_steam(client, app):
			erreur = "connexion, licence ou AppID refusé (%s)" % etat_steam
			return
		if _spacewar:
			# Simple lecture de diagnostic. Ces données ne vont jamais dans l'inventaire du jeu.
			definitions_ok = true
			if not _suivre(int(_steam.call("getAllItems")), ""):
				erreur = "lecture Spacewar refusée"
		else:
			# https://partner.steamgames.com/doc/api/ISteamInventory#LoadItemDefinitions
			_steam.connect("inventory_definition_update", _definitions)
			if not _steam.call("loadItemDefinitions"):
				erreur = "chargement des définitions refusé"

	func _definitions(ids: Array) -> void:
		var recue: Array[int] = []
		for id: Variant in ids:
			if not id is int:
				erreur = "format des identifiants Steam à vérifier"
				return
			recue.append(id)
		recue.sort()
		_attendues.sort()
		definitions_ok = recue == _attendues
		if not definitions_ok:
			erreur = "identifiants Steam différents du catalogue"

	func _sur_resultat_inventaire(resultat: int, poignee: int) -> void:
		if not _spacewar:
			super._sur_resultat_inventaire(resultat, poignee)
			return
		if not _attentes.has(poignee):
			return
		inventaire_ok = resultat == RESULTAT_OK and _steam.call("getResultStatus", poignee) == RESULTAT_OK \
				and _steam.call("checkResultSteamID", _compte, poignee) and _steam.call("getResultItems", poignee) is Array
		_liberer(poignee, true)
		if not inventaire_ok:
			erreur = "lecture Spacewar non confirmée"

	func _sur_classement_trouve(poignee: int, trouve: int) -> void:
		# La recherche de team_score lancée par le service doit finir avant celle de Spacewar.
		if _spacewar and not _classement_test:
			_classement_test = true
			_steam.call("findLeaderboard", "Quickest Win")
		elif trouve != 1 or poignee == 0:
			erreur = "classement absent"
		elif _spacewar:
			_classement = poignee
			_steam.call("downloadLeaderboardEntries", 1, 5, 0, poignee)
		else:
			classement_ok = true

	func _sur_classement_amis(_message: String, poignee: int, entrees: Array) -> void:
		classement_ok = _spacewar and poignee == _classement and not entrees.is_empty()

	func avancer() -> bool:
		if erreur.is_empty():
			_steam.call("run_callbacks")
			if not _session_valide():
				erreur = "session modifiée"
		return not erreur.is_empty() or (inventaire_ok and classement_ok and definitions_ok)


static func compatible(schema: Dictionary, app: int, test: bool) -> bool:
	if app <= 0 or app >= 4294967295 or app == 4000000 or (app == Service.APP_TEST) != test:
		return false
	if schema.get("appid") != app or not schema.get("items") is Array or schema.items.size() != 163:
		return false
	var ids := {}
	for item: Variant in schema.items:
		if not item is Dictionary or not item.has("itemdefid") or ids.has(item.itemdefid):
			return false
		ids[item.itemdefid] = true
	return true


func _initialize() -> void:
	ProjectSettings.set_setting(Service.REGLAGE_SANS_STEAM, true)
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[0] != "--sans-steam" or args[1] not in ["--lecture", "--spacewar"] \
			or str(args[2].to_int()) != args[2] or not FileAccess.file_exists(args[3]):
		_fin("utiliser verifier-marche.ps1 avec une demande explicite")
		return
	var app := args[2].to_int()
	var schema: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[3]))
	if not schema is Dictionary or not compatible(schema, app, args[1] == "--spacewar"):
		_fin("catalogue ou AppID incompatible")
		return
	if not Engine.has_singleton("Steam"):
		_fin("GodotSteam absent")
		return
	depart = Time.get_ticks_msec()
	lecture = Lecture.new(schema)
	lecture.commencer(Engine.get_singleton("Steam"), app, schema)


func _process(_delta: float) -> bool:
	if not termine:
		if lecture.avancer():
			_fin(lecture.erreur)
		elif Time.get_ticks_msec() - depart > DELAI_MS:
			_fin("délai dépassé, inventaire=%s classement=%s définitions=%s" % [
				lecture.inventaire_ok, lecture.classement_ok, lecture.definitions_ok])
	return termine


func _fin(motif: String) -> void:
	termine = true
	if lecture != null:
		lecture.free()
	if motif.is_empty():
		print("SONDE OK lecture seule, sans conclusion sur le marché")
	else:
		print("SONDE REFUS ", motif)
	quit(0 if motif.is_empty() else 1)
