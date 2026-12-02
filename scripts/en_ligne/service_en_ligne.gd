## Tout ce qui est en ligne passe par ici (autoload ServiceEnLigne, project.godot) : le jeu n'appelle jamais Steam.
##
## Tirage des rares (AGENTS.md, Steam) : le jeu ne tire JAMAIS une rare lui-même. Il appelle demander_tirage_rare()
## quand une naissance a lieu jeu ouvert ; la réponse arrive, peut-être plus tard, par le signal rare_obtenue.
## Le jeu ne doit donc rien supposer de l'instant de la réponse : elle peut venir pendant l'appel, ou bien après.
##
## Deux modes :
## - « steam » : GodotSteam (addons/godotsteam) est chargé et le client Steam répond. Le tirage est fait par le
##   générateur au temps de jeu de steam/itemdefs.json (ISteamInventory::TriggerItemDrop) : Steam décide s'il donne
##   un objet (intervalle et plafond par semaine du générateur) ; le jeu lit l'objet reçu et le traduit en espèce +
##   variante. L'inventaire est lu au lancement ; le score d'équipe part au classement Steam.
## - « local » : le FAUX service local, repli quand Steam est absent (module non chargé, client fermé, banc de tests,
##   « --sans-steam ») et en mode démo. Il tire avec une petite chance (equilibrage.json, rares.chance_faux_local).
##   Une seule ligne du journal le dit : « Steam absent, mode local : <raison> ».
## Sur l'app de test 480 (steam_appid.txt, développement), notre schéma d'objets n'existe pas : les rares y restent
## tirées par le faux local ; l'inventaire et le classement y sont seulement lus.
extends Node

## Une créature rare est obtenue : espèce de donnees/especes.json, variante 1..3 (0 = normale, jamais émise ici).
signal rare_obtenue(espece_id: String, variante: int)
## Inventaire Steam lu (au lancement, mode Steam) : les rares du compte, [{objet, espece, variante}].
signal inventaire_lu(rares: Array[Dictionary])

const CHEMIN_ESPECES := "res://donnees/especes.json"
const CHEMIN_EQUILIBRAGE := "res://donnees/equilibrage.json"
## Schéma d'inventaire Steam (format ItemDef de Steamworks) : le générateur et la correspondance objet -> rare.
const CHEMIN_ITEMDEFS := "res://steam/itemdefs.json"
## AppID de développement ; absent d'une version exportée, où c'est Steam qui donne l'AppID au lancement.
const CHEMIN_APPID := "res://steam_appid.txt"
## App de test de Valve (Spacewar) : notre schéma d'objets n'y existe pas.
const APP_TEST := 480
const NOMBRE_VARIANTES := 3
## Classement du score d'équipe : créé sur le site Steamworks (steam/A-FAIRE-PAR-RAPHAEL.md), jamais par le jeu.
const CLASSEMENT_EQUIPE := "team_score"
## Steam limite les envois de score (10 par 10 minutes, un seul en cours : doc ISteamUserStats::UploadLeaderboardScore).
const PERIODE_SCORE_MS := 600000
## Lancement sans Steam même s'il est là (essais, preuves) : « -- --sans-steam ».
const ARGUMENT_SANS_STEAM := "--sans-steam"
## Réglage de projet posé par le banc de tests (tests/lanceur_tests.gd) : jamais de vrai Steam pendant les tests.
const REGLAGE_SANS_STEAM := "taskbar_mon/sans_steam"
## Codes de GodotSteam 4.24 : Steam.STEAM_API_INIT_RESULT_OK et Steam.RESULT_OK.
const INIT_OK := 0
const RESULTAT_OK := 1
## ESteamItemFlags (doc ISteamInventory) : objet retiré (échangé, vendu...) ou consommé dans ce résultat.
const DRAPEAUX_PARTI := (1 << 8) | (1 << 9)

## Chance qu'un tirage du faux local donne une rare (0..1).
var chance_faux_local: float = 0.05
## Nombre de tirages demandés depuis le lancement (journal et tests).
var tirages_demandes: int = 0
## « local » ou « steam ».
var mode: String = "local"
## Pourquoi le mode local (journal et tests) ; vide en mode Steam.
var raison_local: String = ""
## Rares de l'inventaire Steam, [{objet, espece, variante}] : lues au lancement, plus celles tirées depuis.
var rares_possedees: Array[Dictionary] = []

var _especes: PackedStringArray = PackedStringArray()
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()
## itemdefid -> {espece, variante} des rares de steam/itemdefs.json.
var _correspondance: Dictionary = {}
## itemdefid du générateur au temps de jeu (type « playtimegenerator ») ; 0 sans schéma.
var _generateur: int = 0
## Le singleton Steam de GodotSteam (ou le faux Steam des tests) ; null en mode local.
var _steam: Object = null
var _app_id: int = 0
## Poignées des résultats d'inventaire attendus : tirages, et lecture de tout l'inventaire.
var _tirages_en_cours: Dictionary = {}
var _lecture_inventaire: Dictionary = {}
var _classement: int = 0
var _score_envoye: int = 0
var _dernier_envoi_ms: int = -PERIODE_SCORE_MS
var _envoi_en_cours: bool = false


func _init() -> void:
	_hasard.randomize()
	var especes: Variant = _lire_json(CHEMIN_ESPECES)
	if especes is Dictionary:
		for espece: Variant in (especes as Dictionary).get("especes", []):
			if espece is Dictionary:
				_especes.append(str((espece as Dictionary).get("id", "")))
	var equilibrage: Variant = _lire_json(CHEMIN_EQUILIBRAGE)
	if equilibrage is Dictionary:
		var rares: Dictionary = (equilibrage as Dictionary).get("rares", {})
		chance_faux_local = float(rares.get("chance_faux_local", chance_faux_local))
	var schema: Variant = _lire_json(CHEMIN_ITEMDEFS)
	if schema is Dictionary:
		for item: Variant in (schema as Dictionary).get("items", []):
			if not item is Dictionary:
				continue
			var definition: Dictionary = item
			if str(definition.get("type", "")) == "playtimegenerator":
				_generateur = int(definition.get("itemdefid", 0))
			elif definition.has("espece") and int(definition.get("variante", 0)) > 0:
				_correspondance[int(definition.get("itemdefid", 0))] = {
					"espece": str(definition["espece"]), "variante": int(definition["variante"])}


## Au lancement du jeu : Steam si on peut, sinon le faux local (une ligne au journal dit pourquoi).
func _ready() -> void:
	set_process(false)
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.has("--demo"):
		_rester_local("mode démo (rien ne part sur Steam)", "Steam laissé de côté")
	elif arguments.has(ARGUMENT_SANS_STEAM):
		_rester_local("lancé avec %s" % ARGUMENT_SANS_STEAM)
	elif bool(ProjectSettings.get_setting(REGLAGE_SANS_STEAM, false)):
		# fix-ok: la sonde Steam pose aussi ce réglage ; son journal disait « banc de tests » (mesuré le 2026-12-02).
		_rester_local("Steam laissé au banc de tests ou à la sonde (%s)" % REGLAGE_SANS_STEAM)
	else:
		brancher_steam(Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null, lire_app_id())


func _process(_delta: float) -> void:
	_steam.call("run_callbacks")


func _exit_tree() -> void:
	if _steam != null:
		_steam.call("steamShutdown")
		_steam = null


## Branche Steam : `steam` est le singleton de GodotSteam (null s'il n'est pas chargé) ou le faux Steam des tests.
## Rend faux, et garde le faux local, si Steam ne démarre pas.
func brancher_steam(steam: Object, app_id: int) -> bool:
	if steam == null:
		return _rester_local("module GodotSteam non chargé (addons/godotsteam)")
	var init: Dictionary = steam.call("steamInitEx", app_id, false)
	if int(init.get("status", -1)) != INIT_OK:
		return _rester_local("Steam ne démarre pas (code %d : %s)" % [int(init.get("status", -1)),
			str(init.get("verbal", "")).strip_edges()])
	_steam = steam
	_app_id = int(steam.call("getAppID"))
	mode = "steam"
	raison_local = ""
	steam.connect("inventory_result_ready", _sur_resultat_inventaire)
	steam.connect("leaderboard_find_result", _sur_classement_trouve)
	steam.connect("leaderboard_score_uploaded", _sur_score_envoye)
	set_process(true)
	print("Steam connecté (app %d) : %s." % [_app_id, "rares tirées par Steam" if tirage_par_steam()
		else "app de test, rares tirées par le faux local"])
	_lecture_inventaire[int(steam.call("getAllItems"))] = true
	steam.call("findLeaderboard", CLASSEMENT_EQUIPE)
	return true


## Vrai quand c'est Steam qui tire les rares (mode Steam, notre AppID, schéma chargé).
func tirage_par_steam() -> bool:
	return mode == "steam" and _app_id != APP_TEST and _generateur > 0


## Demande un tirage de rare. Réponse éventuelle : le signal rare_obtenue. Jamais appelé hors ligne.
func demander_tirage_rare() -> void:
	tirages_demandes += 1
	if tirage_par_steam():
		# Steam décide (intervalle, plafond) ; un objet donné revient par inventory_result_ready.
		_tirages_en_cours[int(_steam.call("triggerItemDrop", _generateur))] = true
		return
	if _especes.is_empty() or _hasard.randf() >= chance_faux_local:
		return
	var espece: String = _especes[_hasard.randi_range(0, _especes.size() - 1)]
	rare_obtenue.emit(espece, _hasard.randi_range(1, NOMBRE_VARIANTES))


## Correspondance d'un objet Steam (itemdefid) : {espece, variante}, ou {} si ce n'est pas une rare.
func objet_vers_rare(definition: int) -> Dictionary:
	return (_correspondance.get(definition, {}) as Dictionary).duplicate()


## Correspondance inverse : l'itemdefid de la variante rare d'une espèce, 0 s'il n'y en a pas.
func rare_vers_objet(espece: String, variante: int) -> int:
	for definition: int in _correspondance:
		var rare: Dictionary = _correspondance[definition]
		if rare["espece"] == espece and int(rare["variante"]) == variante:
			return definition
	return 0


## Objets Steam (getResultItems : {item_id, item_definition, flags, quantity}) -> rares [{objet, espece, variante}].
## Les objets qui ne sont pas des rares (cosmétiques, inconnus) et ceux qui viennent de partir sont ignorés.
func rares_des_objets(objets: Array) -> Array[Dictionary]:
	var rares: Array[Dictionary] = []
	for objet: Variant in objets:
		if not objet is Dictionary or int((objet as Dictionary).get("flags", 0)) & DRAPEAUX_PARTI:
			continue
		var rare: Dictionary = objet_vers_rare(int((objet as Dictionary).get("item_definition", 0)))
		if not rare.is_empty():
			rare["objet"] = int((objet as Dictionary).get("item_id", 0))
			rares.append(rare)
	return rares


## Score d'équipe du classement : la somme des niveaux. Rien de payant ne rend plus fort (AGENTS.md) : une rare
## compte comme une commune.
static func score_equipe(creatures: Array) -> int:
	var score: int = 0
	for creature: Variant in creatures:
		if creature is Dictionary:
			score += int((creature as Dictionary).get("niveau", 0))
	return score


## Classement Steam : envoie le score de l'équipe s'il a monté, au plus une fois par PERIODE_SCORE_MS. Sans Steam,
## ou tant que le classement n'est pas trouvé, ne fait rien (le jeu rappelle à chaque sauvegarde automatique).
func envoyer_score_equipe(creatures: Array) -> void:
	var score: int = score_equipe(creatures)
	var maintenant: int = Time.get_ticks_msec()
	if mode != "steam" or _classement == 0 or _envoi_en_cours or score <= _score_envoye \
			or maintenant - _dernier_envoi_ms < PERIODE_SCORE_MS:
		return
	_envoi_en_cours = true
	_dernier_envoi_ms = maintenant
	_steam.call("uploadLeaderboardScore", score, true, PackedInt32Array(), _classement)
	_score_envoye = score


## AppID de steam_appid.txt (développement : 480) ; 0 sans le fichier.
static func lire_app_id() -> int:
	if not FileAccess.file_exists(CHEMIN_APPID):
		return 0
	return FileAccess.get_file_as_string(CHEMIN_APPID).strip_edges().to_int()


## Tests et mode démo : un hasard reproductible.
func regler_graine(graine: int) -> void:
	_hasard.seed = graine


func _rester_local(raison: String, constat: String = "Steam absent") -> bool:
	mode = "local"
	raison_local = raison
	print("%s, mode local : %s." % [constat, raison])
	return false


func _sur_resultat_inventaire(resultat: int, poignee: int) -> void:
	var tirage: bool = _tirages_en_cours.erase(poignee)
	var lecture: bool = _lecture_inventaire.erase(poignee)
	if not tirage and not lecture:
		return
	var objets: Array = _steam.call("getResultItems", poignee) if resultat == RESULTAT_OK else []
	_steam.call("destroyResult", poignee)
	var rares: Array[Dictionary] = rares_des_objets(objets)
	if lecture:
		rares_possedees = rares
		inventaire_lu.emit(rares)
		return
	for rare: Dictionary in rares:
		rares_possedees.append(rare)
		rare_obtenue.emit(rare["espece"], rare["variante"])


func _sur_classement_trouve(poignee: int, trouve: int) -> void:
	if trouve != 0:
		_classement = poignee
	else:
		print("Classement Steam « %s » absent de l'app %d : le score d'équipe n'est pas envoyé." % [
			CLASSEMENT_EQUIPE, _app_id])


func _sur_score_envoye(reussi: bool, _poignee: int, _score: Dictionary) -> void:
	_envoi_en_cours = false
	if not reussi:
		_score_envoye = 0  # refusé par Steam : le même score repartira à la prochaine période


static func _lire_json(chemin: String) -> Variant:
	if not FileAccess.file_exists(chemin):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))
