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
##
## Croisement des barres (scripts/croisement/), sans serveur à soi : l'équipe-fantôme du joueur est un petit fichier
## (scripts/croisement/equipe_fantome.gd) écrit dans Steam Cloud, partagé, puis attaché à son entrée du classement
## « team_score » ; les entrées des amis sur ce classement donnent leur score (classement des amis) et leur fichier
## (leur équipe-fantôme). En mode local, les équipes d'exemple de donnees/croisement.json passent à la place.
extends Node

const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")

## Une créature rare est obtenue : espèce de donnees/especes.json, variante 1..3 (0 = normale, jamais émise ici).
signal rare_obtenue(espece_id: String, variante: int)
## Inventaire Steam lu (au lancement, mode Steam) : les rares du compte, [{objet, espece, variante}].
signal inventaire_lu(rares: Array[Dictionary])
## Réponse à demander_fantomes : les équipes-fantômes des amis, [{nom, score, equipe: [{espece, variante, niveau}]}].
signal fantomes_recus(fantomes: Array[Dictionary])
## Réponse à demander_fantomes : le classement des amis, joueur compris, [{rang, nom, score, moi}] (nom vide pour moi).
signal classement_amis_recu(lignes: Array[Dictionary])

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
## Équipes-fantômes d'exemple du mode local et réglages du croisement.
const CHEMIN_CROISEMENT := "res://donnees/croisement.json"
## Nom du fichier de l'équipe-fantôme dans Steam Cloud (partagé, puis attaché au classement).
const FICHIER_FANTOME := "equipe_fantome.json"
## Steam.LEADERBOARD_DATA_REQUEST_FRIENDS et Steam.UGC_READ_CLOSE de GodotSteam 4.24.
const DEMANDE_AMIS := 2
const LECTURE_PUIS_FERMETURE := 2
## Au plus ce nombre de fichiers d'amis téléchargés par lecture du classement.
const FANTOMES_MAX := 20
## Un nom d'ami plus long est coupé (il tient au-dessus d'une équipe, sur la bande).
const NOM_MAX := 16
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
## Plus haut niveau d'une créature (equilibrage.json) : borne les niveaux lus dans le fichier d'un ami.
var _niveau_max: int = 30
## Équipes-fantômes d'exemple (mode local) : [{nom, score, equipe}].
var _exemples: Array[Dictionary] = []
## Octets de l'équipe-fantôme déjà attachée au classement, et ceux en cours de publication.
var _octets_publies: PackedByteArray = PackedByteArray()
var _octets_en_cours: PackedByteArray = PackedByteArray()
var _publication_en_cours: bool = false
var _lecture_amis_en_cours: bool = false
## Fichiers d'amis à télécharger, un à la fois (GodotSteam ne suit qu'un téléchargement) : [{nom, score, fichier}].
var _a_telecharger: Array[Dictionary] = []
var _telechargement: Dictionary = {}
var _fantomes_lus: Array[Dictionary] = []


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
		_niveau_max = int(((equilibrage as Dictionary).get("niveaux", {}) as Dictionary).get("niveau_max", _niveau_max))
	var croisement: Variant = _lire_json(CHEMIN_CROISEMENT)
	if croisement is Dictionary:
		for exemple: Variant in (croisement as Dictionary).get("exemples", []):
			if not exemple is Dictionary:
				continue
			# Les exemples passent par la même relecture qu'un fichier d'ami : un seul format, les mêmes bornes.
			var equipe: Array[Dictionary] = EquipeFantome.depuis_octets(EquipeFantome.vers_octets(
				(exemple as Dictionary).get("equipe", [])), _especes, _niveau_max)
			if not equipe.is_empty():
				_exemples.append({"nom": str((exemple as Dictionary).get("nom", "")).left(NOM_MAX), "equipe": equipe,
					"score": int((exemple as Dictionary).get("score", score_equipe(equipe)))})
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
	steam.connect("file_share_result", _sur_fichier_partage)
	steam.connect("leaderboard_ugc_set", _sur_fichier_attache)
	steam.connect("leaderboard_scores_downloaded", _sur_classement_amis)
	steam.connect("download_ugc_result", _sur_fichier_telecharge)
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


## Équipe-fantôme : publie le résumé de l'équipe (scripts/croisement/equipe_fantome.gd) avec le score du classement.
## Mode Steam : écrit le fichier dans Steam Cloud, le partage, puis l'attache à l'entrée du joueur sur « team_score »
## (il faut donc un score déjà envoyé : envoyer_score_equipe ; sinon Steam refuse et l'essai suivant repart).
## Rien ne part si l'équipe résumée n'a pas changé depuis la dernière publication. Mode local : ne fait rien.
func publier_equipe_fantome(creatures: Array) -> void:
	if mode != "steam" or _classement == 0 or _publication_en_cours:
		return
	var octets: PackedByteArray = EquipeFantome.vers_octets(EquipeFantome.resumer(creatures))
	if octets == _octets_publies:
		return
	if not bool(_steam.call("fileWrite", FICHIER_FANTOME, octets, 0)):
		print("Équipe-fantôme : Steam Cloud refuse l'écriture de %s (quota de l'app ?)." % FICHIER_FANTOME)
		return
	_publication_en_cours = true
	_octets_en_cours = octets
	_steam.call("fileShare", FICHIER_FANTOME)


## Demande les équipes-fantômes et le classement des amis ; réponses : fantomes_recus et classement_amis_recu.
## `creatures` : l'équipe du joueur (son score, en mode local). Mode Steam : les entrées des amis sur « team_score »,
## puis le fichier attaché à chacune, un à la fois. Mode local : les exemples de donnees/croisement.json.
func demander_fantomes(creatures: Array) -> void:
	if mode != "steam":
		var lignes: Array[Dictionary] = [{"nom": "", "score": score_equipe(creatures), "moi": true}]
		for exemple: Dictionary in _exemples:
			lignes.append({"nom": exemple["nom"], "score": exemple["score"], "moi": false})
		classement_amis_recu.emit(_classer(lignes))
		fantomes_recus.emit(_exemples.duplicate(true))
		return
	if _classement == 0 or _lecture_amis_en_cours or not _telechargement.is_empty():
		return
	_lecture_amis_en_cours = true
	_steam.call("downloadLeaderboardEntries", 0, 0, DEMANDE_AMIS, _classement)


## Le classement trié (score décroissant, puis nom), avec son rang : [{rang, nom, score, moi}].
static func _classer(lignes: Array[Dictionary]) -> Array[Dictionary]:
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		return str(a["nom"]) < str(b["nom"]))
	for i: int in lignes.size():
		lignes[i]["rang"] = i + 1
	return lignes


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


func _sur_fichier_partage(resultat: int, poignee: int, nom: String) -> void:
	if not _publication_en_cours or nom != FICHIER_FANTOME:
		return
	if resultat != RESULTAT_OK:
		_publication_en_cours = false
		return
	_steam.call("attachLeaderboardUGC", poignee, _classement)


func _sur_fichier_attache(poignee_classement: int, resultat: int) -> void:
	if not _publication_en_cours or poignee_classement != _classement:
		return
	_publication_en_cours = false
	if resultat == RESULTAT_OK:
		_octets_publies = _octets_en_cours


## Entrées des amis (et du joueur) sur « team_score » : {score, steam_id, global_rank, ugc_handle} (GodotSteam 4.24).
## Une entrée sans fichier a ugc_handle = k_UGCHandleInvalid (0xFFFFFFFFFFFFFFFF, lu -1) ou 0.
func _sur_classement_amis(_message: String, poignee: int, entrees: Array) -> void:
	if not _lecture_amis_en_cours or poignee != _classement:
		return
	_lecture_amis_en_cours = false
	var moi: int = int(_steam.call("getSteamID"))
	var lignes: Array[Dictionary] = []
	_a_telecharger.clear()
	_fantomes_lus.clear()
	for entree: Variant in entrees:
		if not entree is Dictionary:
			continue
		var steam_id: int = int((entree as Dictionary).get("steam_id", 0))
		var score: int = int((entree as Dictionary).get("score", 0))
		if steam_id == moi:
			lignes.append({"nom": "", "score": score, "moi": true})
			continue
		var nom: String = str(_steam.call("getFriendPersonaName", steam_id)).left(NOM_MAX)
		lignes.append({"nom": nom, "score": score, "moi": false})
		var fichier: int = int((entree as Dictionary).get("ugc_handle", 0))
		if fichier > 0 and _a_telecharger.size() < FANTOMES_MAX:
			_a_telecharger.append({"nom": nom, "score": score, "fichier": fichier})
	classement_amis_recu.emit(_classer(lignes))
	_telecharger_suivant()


func _telecharger_suivant() -> void:
	if _a_telecharger.is_empty():
		_telechargement = {}
		fantomes_recus.emit(_fantomes_lus.duplicate(true))
		return
	_telechargement = _a_telecharger.pop_front()
	_steam.call("ugcDownload", _telechargement["fichier"], 0)


## Fichier d'un ami téléchargé : download_data = {handle, app_id, size, filename, owner_id} (GodotSteam 4.24).
func _sur_fichier_telecharge(resultat: int, donnees: Dictionary) -> void:
	if _telechargement.is_empty() or int(donnees.get("handle", 0)) != int(_telechargement["fichier"]):
		return
	var taille: int = int(donnees.get("size", 0))
	if resultat == RESULTAT_OK and taille > 0 and taille <= EquipeFantome.OCTETS_MAX:
		var octets: PackedByteArray = _steam.call("ugcRead", _telechargement["fichier"], taille, 0, LECTURE_PUIS_FERMETURE)
		var equipe: Array[Dictionary] = EquipeFantome.depuis_octets(octets, _especes, _niveau_max)
		if not equipe.is_empty():
			_fantomes_lus.append({"nom": _telechargement["nom"], "score": _telechargement["score"], "equipe": equipe})
	_telecharger_suivant()


static func _lire_json(chemin: String) -> Variant:
	if not FileAccess.file_exists(chemin):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))
