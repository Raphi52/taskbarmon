## Tout ce qui est en ligne passe par ici (autoload ServiceEnLigne, project.godot) : le jeu n'appelle jamais Steam.
##
## Le service expose uniquement les lectures complètes du compte vérifié. Boss et couveuse
## partagent les mêmes générateurs et une seule demande en vol. Voir steam/LISEZMOI.md.
## Croisement des barres (scripts/croisement/), sans serveur à soi : l'équipe-fantôme du joueur est un petit fichier
## (scripts/croisement/equipe_fantome.gd) écrit dans Steam Cloud, partagé, puis attaché à son entrée du classement
## « team_score » ; les entrées des amis sur ce classement donnent leur score (classement des amis) et leur fichier
## (leur équipe-fantôme). Avec moins de trois amis, les voisins de classement complètent : les rivaux proches. En mode local, les équipes d'exemple de donnees/croisement.json passent à la place.
extends Node

const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const InventaireSteam := preload("res://scripts/en_ligne/inventaire_steam.gd")

signal inventaire_lu(rares: Array[Dictionary])
signal inventaire_indisponible()
signal inventaire_en_verification()
## Une demande acceptée donne une seule réponse. Succès avec objet vide = aucun gain.
signal tirage_boss_termine(espece: String, succes: bool, objet: Dictionary)
## Une apparence à porter exige en plus sa présence dans l'inventaire complet.
signal tirage_confirme(espece: String, succes: bool, objet: Dictionary)
## Réponse à demander_fantomes : les équipes-fantômes, amis d'abord, [{nom, score, equipe: [{espece, variante, niveau}]}],
## plus rival = true pour un voisin de classement inconnu. Nom vide : Steam ne le connaît pas encore.
## Une équipe qui porte sa part du boss de la semaine ajoute boss = {d, s} (scripts/croisement/boss_semaine.gd).
signal fantomes_recus(fantomes: Array[Dictionary])
## Réponse à demander_fantomes : le classement des amis, joueur compris, [{rang, nom, score, moi}] (nom vide pour moi).
## Complété par des rivaux, chaque ligne porte aussi rival et mondial = true : `rang` est alors le rang mondial.
signal classement_amis_recu(lignes: Array[Dictionary])

const CHEMIN_AVENTURE := "res://donnees/aventure.json"
const CHEMIN_ESPECES := "res://donnees/especes.json"
const CHEMIN_EQUILIBRAGE := "res://donnees/equilibrage.json"
## Schéma d'inventaire Steam livré avec le jeu.
const CHEMIN_ITEMDEFS := "res://steam/itemdefs.json"
## AppID de développement ; absent d'une version exportée, où c'est Steam qui donne l'AppID au lancement.
const CHEMIN_APPID := "res://steam_appid.txt"
## App de test de Valve (Spacewar) : notre schéma d'objets n'y existe pas.
const APP_TEST := 480
## Classement du score d'équipe : créé sur le site Steamworks (steam/A-FAIRE-PAR-RAPHAEL.md), jamais par le jeu.
const CLASSEMENT_EQUIPE := "team_score"
## Steam limite les envois de score (10 par 10 minutes, un seul en cours : doc ISteamUserStats::UploadLeaderboardScore).
const PERIODE_SCORE_MS := 600000
## Un envoi de succès refusé ou resté sans réponse repart après ce délai.
const PERIODE_SUCCES_MS := 60000
## Équipes-fantômes d'exemple du mode local et réglages du croisement.
const CHEMIN_CROISEMENT := "res://donnees/croisement.json"
## Nom du fichier de l'équipe-fantôme dans Steam Cloud (partagé, puis attaché au classement).
const FICHIER_FANTOME := "equipe_fantome.json"
## Steam.LEADERBOARD_DATA_REQUEST_FRIENDS, ..._GLOBAL_AROUND_USER et Steam.UGC_READ_CLOSE de GodotSteam 4.24.
## downloadLeaderboardEntries(start, end, type, this_leaderboard) :
## https://codeberg.org/godotsteam/godotsteam/src/tag/v4.24-gde/godotsteam.cpp
const DEMANDE_AMIS := 2
const DEMANDE_VOISINS := 1
const LECTURE_PUIS_FERMETURE := 2
## En dessous de ce nombre d'amis classés, les voisins de classement complètent : autant avant qu'après le joueur.
const AMIS_SUFFISANTS := 3
const VOISINS := 5
## Attente maximale d'une réponse du classement ou d'un fichier d'équipe.
const DELAI_CROISEMENT_MS := 15000
## Au plus ce nombre de fichiers d'équipe téléchargés par lecture du classement.
const FANTOMES_MAX := 20
## Un nom plus long est coupé (il tient au-dessus d'une équipe, sur la bande).
const NOM_MAX := 16
## Lancement sans Steam même s'il est là (essais, preuves) : « -- --sans-steam ».
const ARGUMENT_SANS_STEAM := "--sans-steam"
## Réglage de projet posé par le banc de tests (tests/lanceur_tests.gd) : jamais de vrai Steam pendant les tests.
const REGLAGE_SANS_STEAM := "taskbar_mon/sans_steam"
## Codes de GodotSteam 4.24 : Steam.STEAM_API_INIT_RESULT_OK et Steam.RESULT_OK.
const INIT_OK := 0
const RESULTAT_OK := 1
const RESULTAT_EN_ATTENTE := 22  # https://partner.steamgames.com/doc/api/steam_api#EResult
const PERIODE_INVENTAIRE := 300.0

## Le jeu doit avoir pu quitter l'ancien profil avant tout échange du nouveau.
var accepter_profil: Callable
var _profil_en_attente := false
## Nombre de tirages demandés depuis le lancement (journal et tests).
var tirages_demandes: int = 0
## « local » ou « steam ».
var mode: String = "local"
## Pourquoi le mode local (journal et tests) ; vide en mode Steam.
var raison_local: String = ""
## local (test ou démo), test_480, indisponible, app_inattendue ou jeu.
var etat_steam: String = "local"
var rares_possedees: Array[Dictionary]:
	get:
		return _inventaire.rares() if tirage_par_steam() else ([] as Array[Dictionary])

var _boss := PackedStringArray()
var _especes: PackedStringArray = PackedStringArray()
var _marche_configure := false
var _retour_page := false
var _inventaire: InventaireSteam
var _steam: Object = null
var _app_id: int = 0
var _compte: int = 0
var _attentes: Dictionary[int, Dictionary] = {}
var _liberes: Array[int] = []
var _zero_abandonne := false
# Les poignées Steam ne donnent pas l'ordre des demandes et deux réponses peuvent dater de la même seconde.
var _lecture_demandee: int = 0
var _lecture_traitee: int = 0
var _lecture_avant_retour: int = 0
var _tirage := {}
var _prochaine_verification: float = 0.0
var _prochaine_lecture: float = 0.0
var _confirmation_vide: bool = false
var _classement: int = 0
var _score_envoye: int = 0
var _dernier_envoi_ms: int = -PERIODE_SCORE_MS
## Succès que Steam a enregistrés pendant cette session, et ceux de l'envoi en cours. Propres au compte connecté.
var _succes_enregistres := {}
var _succes_en_cours: Array[String] = []
var _dernier_succes_ms := -PERIODE_SUCCES_MS
## Le dernier envoi a échoué au moins en partie : attendre PERIODE_SUCCES_MS avant le suivant.
var _succes_refuses := false
## Les réponses du classement ne portent pas le compte demandeur. Une seule demande
## par signal reste en vol, même pendant une bascule A → B → A.
var _session := 0
var _rappels: Dictionary[Callable, int] = {}
## Plus haut niveau d'une créature (equilibrage.json) : borne les niveaux lus dans le fichier d'un ami.
var _niveau_max: int = 30
## Équipes-fantômes d'exemple (mode local) : [{nom, score, equipe}].
var _exemples: Array[Dictionary] = []
## Octets de l'équipe-fantôme déjà attachée au classement, et ceux en cours de publication.
var _octets_publies: PackedByteArray = PackedByteArray()
var _octets_en_cours: PackedByteArray = PackedByteArray()
## Joueurs du dernier classement reçu, amis d'abord : steam_id -> {nom, score, rang (mondial), moi, rival, fichier}.
var _joueurs: Dictionary[int, Dictionary] = {}
## La demande de classement en vol est celle des voisins, et l'heure où ne plus attendre (0 : rien en vol).
var _voisins_demandes := false
var _echeance_ms := 0
## Parmi eux, ceux dont le fichier reste à télécharger, un à la fois (GodotSteam ne suit qu'un téléchargement).
var _a_telecharger: Array[Dictionary] = []
var _telechargement: Dictionary = {}
## Équipes relues : [{joueur, equipe}].
var _fantomes_lus: Array[Dictionary] = []


func _init(schema_test: Dictionary = {}) -> void:
	var especes: Variant = _lire_json(CHEMIN_ESPECES)
	if especes is Dictionary:
		for espece: Variant in (especes as Dictionary).get("especes", []):
			if espece is Dictionary:
				_especes.append(str((espece as Dictionary).get("id", "")))
	# Les œufs utilisent tout le catalogue. Seules les cartes d'aventure définissent les boss.
	var aventure: Variant = _lire_json(CHEMIN_AVENTURE)
	if aventure is Dictionary:
		for niveau: Dictionary in aventure.get("niveaux", []):
			if niveau.get("boss", "") in _especes:
				_boss.append(niveau.boss)
	var equilibrage: Variant = _lire_json(CHEMIN_EQUILIBRAGE)
	if equilibrage is Dictionary:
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
				# Sa part du boss de la semaine : datée à chaque demande (demander_fantomes), bornée comme un fichier d'ami.
				var degats: Variant = (exemple as Dictionary).get("boss_degats")
				if (degats is float or degats is int) and is_finite(float(degats)) and float(degats) >= 1.0:
					_exemples[-1]["boss_degats"] = int(minf(float(degats), EquipeFantome.BOSS_MAX))
	var schema: Variant = _lire_json(CHEMIN_ITEMDEFS) if schema_test.is_empty() else schema_test
	_inventaire = InventaireSteam.new(schema if schema is Dictionary else {})
	if schema is Dictionary:
		for item: Dictionary in schema.get("items", []):
			if item.has("espece") and item.get("marketable") == true:
				_marche_configure = true
				break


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
		var scene := get_tree().current_scene
		_demarrage_automatique(OS.get_cmdline_args(), DisplayServer.get_name(), scene.scene_file_path if scene else "")


func _demarrage_automatique(moteur: PackedStringArray, affichage: String, scene: String) -> void:
	# Godot garde -s et --script dans les arguments moteur, mais consomme --headless.
	# Une scène d'aperçu charge aussi le service. Seul le jeu ouvre une session automatiquement.
	if moteur.has("-s") or moteur.has("--script"):
		_rester_local("script Godot")
	elif affichage == "headless":
		_rester_local("lancement sans écran")
	elif scene.is_empty() or scene != ProjectSettings.get_setting("application/run/main_scene"):
		_rester_local("hors de la scène principale")
	else:
		_brancher_steam_du_jeu()


func _brancher_steam_du_jeu() -> void:
	brancher_steam(Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null, lire_app_id())


func _process(delta: float) -> void:
	_steam.call("run_callbacks")
	_prochaine_verification -= delta
	_prochaine_lecture -= delta
	if _prochaine_verification > 0.0 and int(_steam.call("getSteamID")) == _compte:
		return
	_prochaine_verification = 1.0
	if not _session_valide():
		_connecter_compte()
		return
	if _echeance_ms > 0 and Time.get_ticks_msec() >= _echeance_ms:
		_croisement_sans_reponse()
	if etat_steam != "jeu":
		return
	for poignee: int in _attentes.keys():
		# Une requête sans rappel ne doit ni fuir ni empêcher tous les tirages suivants.
		if _attentes[poignee].expiration <= Time.get_ticks_msec():
			_sur_resultat_inventaire(0, poignee)
	if _prochaine_lecture <= 0.0 and _lecture_traitee == _lecture_demandee:
		actualiser_inventaire()


func _exit_tree() -> void:
	_fermer()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_IN and _retour_page:
		_retour_page = false
		if _session_jeu():
			_changement_externe()
	if quoi == NOTIFICATION_PREDELETE and _steam != null:
		_fermer()  # Service utilisé sans arbre (tests).


func _fermer() -> void:
	set_process(false)
	if _steam != null:
		_liberer_demandes()
		for lien: Dictionary in get_incoming_connections():
			var source: Signal = lien.signal
			if source.get_object() == _steam:
				source.disconnect(lien.callable)
		_steam.call("steamShutdown")
		_steam = null
		_oublier_compte()
		_rappels.clear()
		_echeance_ms = 0
		_liberes.clear()
		_zero_abandonne = false
		_app_id = 0
		etat_steam = "indisponible"
		mode = "local"
		inventaire_indisponible.emit()


func _oublier_compte() -> void:
	_inventaire.oublier_compte()
	_profil_en_attente = false
	_retour_page = false
	_confirmation_vide = false
	_compte = 0
	_classement = 0
	_score_envoye = 0
	_dernier_envoi_ms = -PERIODE_SCORE_MS
	_succes_enregistres.clear()
	_succes_en_cours.clear()
	_succes_refuses = false
	_octets_publies.clear()
	_octets_en_cours.clear()
	_joueurs.clear()
	_voisins_demandes = false  # _echeance_ms reste : elle libère la demande en vol de l'ancien compte.
	_a_telecharger.clear()
	_telechargement = {}
	_fantomes_lus.clear()


## L'AppID de démarrage (0 pour une version lancée par Steam) n'est jamais une preuve.
## La valeur attendue vient du schéma livré avec le jeu. Le banc injecte sa propre copie.
func brancher_steam(steam: Object, app_id: int) -> bool:
	if _steam != null:
		return false
	etat_steam = "indisponible"
	if steam == null:
		return _rester_local("module GodotSteam non chargé (addons/godotsteam)")
	var init: Dictionary = steam.call("steamInitEx", app_id, false)
	if int(init.get("status", -1)) != INIT_OK:
		return _rester_local("Steam ne démarre pas (code %d : %s)" % [int(init.get("status", -1)),
			str(init.get("verbal", "")).strip_edges()])
	_app_id = int(steam.call("getAppID"))
	if _app_id <= 0 or _app_id != _inventaire.app_id or (app_id != 0 and app_id != _app_id):
		etat_steam = "app_inattendue"
		steam.call("steamShutdown")
		return _rester_local("AppID Steam inattendu")
	# Le client est initialisé pour la bonne application. Même hors connexion,
	# garder cette session pour détecter l'arrivée du compte, sans relancer Steam.
	_steam = steam
	steam.connect("inventory_full_update", _sur_mise_a_jour)
	steam.connect("inventory_result_ready", _sur_resultat_inventaire)
	steam.connect("overlay_toggled", _sur_overlay)
	steam.connect("leaderboard_find_result", _sur_classement_trouve)
	steam.connect("leaderboard_score_uploaded", _sur_score_envoye)
	steam.connect("file_share_result", _sur_fichier_partage)
	steam.connect("leaderboard_ugc_set", _sur_fichier_attache)
	steam.connect("leaderboard_scores_downloaded", _sur_classement_amis)
	steam.connect("download_ugc_result", _sur_fichier_telecharge)
	steam.connect("persona_state_change", _sur_nom_change)
	steam.connect("user_stats_stored", _sur_succes_enregistres)
	set_process(true)
	if not _connecter_compte():
		return _rester_local("aucun compte Steam connecté")
	return true


func _connecter_compte() -> bool:
	var steam := _steam
	if int(steam.call("getAppID")) != _app_id or not steam.call("loggedOn"):
		return false
	var joueur := int(steam.call("getSteamID"))
	if joueur <= 0:
		return false
	if joueur != _compte:
		if _compte != 0:
			_oublier_compte()
		_session += 1
		_compte = joueur
	# Les signaux de sauvegarde sont synchrones : même pendant l'acceptation,
	# aucun échange n'est permis avec le nouveau compte. Réessai par _process.
	_profil_en_attente = _app_id != APP_TEST and accepter_profil.is_valid()
	if _profil_en_attente and not accepter_profil.call():
		etat_steam = "indisponible"
		raison_local = "changement de profil en attente"
		return false
	_profil_en_attente = false
	etat_steam = "test_480" if _app_id == APP_TEST else "jeu"
	mode = "steam"
	raison_local = ""
	print("Steam connecté (app %d), état %s." % [_app_id, etat_steam])
	if etat_steam == "jeu":
		inventaire_en_verification.emit()
		actualiser_inventaire()
	_chercher_classement()
	return true


## Un rappel peut invalider une session, jamais en ouvrir une au milieu d'une action de jeu.
## Même après une coupure, seule _connecter_compte annonce le profil avant la reprise des échanges.
func _session_valide() -> bool:
	if _steam == null or mode != "steam":
		return false
	if int(_steam.call("getAppID")) != _app_id:
		etat_steam = "app_inattendue"
	elif not _steam.call("loggedOn") or int(_steam.call("getSteamID")) != _compte:
		etat_steam = "indisponible"
	else:
		return true
	mode = "local"
	_liberer_demandes()
	_echec_lecture()
	return false


func _session_jeu() -> bool:
	return _session_valide() and etat_steam == "jeu"


func tirage_par_steam() -> bool:
	return _session_jeu() and _inventaire.a_des_generateurs()


## Liens Steam Community. Aucun achat ni ordre de vente dans le jeu.
## https://steamcommunity.com/my/inventory/ et BValidateHashParams dans
## https://community.fastly.steamstatic.com/public/javascript/economy.js
## Filtre officiel du marché : https://steamcommunity.com/market/search?appid=730
func lien_steam(marche: bool) -> String:
	if not tirage_par_steam() or not _inventaire.fiable or (marche and not _marche_configure):
		return ""
	if marche:
		return "https://steamcommunity.com/market/search?appid=%d" % _app_id
	return "https://steamcommunity.com/my/inventory/#%d" % _app_id


func ouvrir_page(marche: bool) -> bool:
	var lien := lien_steam(marche)
	if lien.is_empty() or OS.shell_open(lien) != OK:
		return false
	_retour_page = true
	return true


func objet_vers_rare(definition: int) -> Dictionary:
	return _inventaire.variante(definition)


func rare_vers_objet(espece: String, variante: int) -> int:
	return _inventaire.definition_de(espece, variante)


## À lire après abonnement. Une erreur de lecture conserve la dernière copie du même compte, fiable=false.
func etat_inventaire() -> Dictionary:
	var jeu: bool = _session_jeu()
	return {"etat": etat_steam, "compte": str(_compte) if jeu else "", "charge": jeu and _inventaire.charge,
		"fiable": jeu and _inventaire.fiable, "rares": _inventaire.rares() if jeu else [],
		"cosmetiques": _inventaire.cosmetiques() if jeu else []}


## Une coupure réseau n'efface pas un combat joué sur le poste. Cette identité
## déjà vérifiée ne sert qu'à la progression locale, jamais à prouver la propriété.
func compte_progression() -> String:
	if _steam == null or _compte == 0 or _app_id == APP_TEST or int(_steam.call("getAppID")) != _app_id \
			or int(_steam.call("getSteamID")) != _compte:
		return ""
	return str(_compte)


func actualiser_inventaire() -> bool:
	if not _session_jeu():
		return false
	var poignee: int = int(_steam.call("getAllItems"))
	if not _suivre(poignee, ""):
		_echec_lecture()
		return false
	_lecture_demandee += 1
	_attentes[poignee].lecture = _lecture_demandee
	_prochaine_lecture = PERIODE_INVENTAIRE
	return true


func demander_tirage_boss(espece: String, jeu_ouvert: bool) -> bool:
	return espece in _boss and _demander_tirage(espece, jeu_ouvert, false)


func demander_tirage_espece(espece: String, jeu_ouvert: bool) -> bool:
	# Il faut savoir quels exemplaires étaient déjà présents avant la naissance.
	return _inventaire.fiable and _demander_tirage(espece, jeu_ouvert, true)


## https://partner.steamgames.com/doc/api/ISteamInventory#TriggerItemDrop
## https://partner.steamgames.com/doc/features/inventory/schema#PlaytimeDrops
## Les générateurs sans réglage individuel partagent le plafond de l'application.
func _demander_tirage(espece: String, jeu_ouvert: bool, confirmer: bool) -> bool:
	var generateur: int = _inventaire.generateur(espece)
	if not jeu_ouvert or generateur <= 0 or not _tirage.is_empty() or not tirage_par_steam():
		return false
	if not _suivre(int(_steam.call("triggerItemDrop", generateur)), espece):
		return false
	_tirage = {"espece": espece, "confirmer": confirmer}
	tirages_demandes += 1
	return true


func _terminer_tirage(succes: bool, objet: Dictionary = {}) -> void:
	var demande := _tirage
	_tirage = {}
	if demande.confirmer:
		tirage_confirme.emit(demande.espece, succes, objet)
	else:
		tirage_boss_termine.emit(demande.espece, succes, objet)


func _chercher_classement() -> void:
	if _classement == 0 and not _rappels.has(_sur_classement_trouve):
		_rappels[_sur_classement_trouve] = _session
		_steam.call("findLeaderboard", CLASSEMENT_EQUIPE)


func _reponse_actuelle(rappel: Callable) -> bool:
	var origine: int = _rappels.get(rappel, 0)
	_rappels.erase(rappel)
	return origine == _session and _session_valide()


## Même effectif que pour les duels, avant la sélection des cinq meilleurs.
static func score_equipe(creatures: Array) -> int:
	var score: int = 0
	for creature: Dictionary in EquipeFantome.pour_competition(creatures):
		score += int(creature.get("niveau", 0))
	return score


## Classement Steam : envoie le score de l'équipe s'il a monté, au plus une fois par PERIODE_SCORE_MS. Sans Steam,
## ou tant que le classement n'est pas trouvé, ne fait rien (le jeu rappelle à chaque sauvegarde automatique).
func envoyer_score_equipe(creatures: Array) -> void:
	var score: int = score_equipe(creatures)
	var maintenant: int = Time.get_ticks_msec()
	if not _session_jeu() or _classement == 0 or _rappels.has(_sur_score_envoye) or score <= _score_envoye \
			or maintenant - _dernier_envoi_ms < PERIODE_SCORE_MS:
		return
	_rappels[_sur_score_envoye] = _session
	_dernier_envoi_ms = maintenant
	_steam.call("uploadLeaderboardScore", score, true, PackedInt32Array(), _classement)
	_score_envoye = score


## Envoie les succès gagnés que Steam n'a pas encore enregistrés pendant cette session. Tous repartent au premier
## appel d'un lancement : ceux gagnés sans Steam arrivent alors, et Steam ignore ceux qu'il connaît déjà.
## `compte` : le propriétaire de la partie. Un autre compte connecté n'en reçoit aucun. Jamais sur l'app de test.
## setAchievement(achievement_name: String) -> bool, storeStats() -> bool, user_stats_stored(game_id, result) :
## https://codeberg.org/godotsteam/godotsteam/src/tag/v4.24-gde/godotsteam.cpp
func envoyer_succes(ids: Array, compte: String) -> void:
	if not _session_jeu() or compte != str(_compte):
		return
	var maintenant := Time.get_ticks_msec()
	# La réponse d'un ancien compte se laisse aussi attendre : elle ne dit pas de qui elle parle.
	if maintenant - _dernier_succes_ms < PERIODE_SUCCES_MS and (_succes_refuses or _rappels.has(_sur_succes_enregistres)):
		return
	var nouveaux := ids.filter(func(id: String) -> bool: return not _succes_enregistres.has(id))
	if nouveaux.is_empty():
		return
	_dernier_succes_ms = maintenant
	# Steam rend faux pour un succès qui n'est pas déclaré sur Steamworks. Les autres partent quand même.
	_succes_en_cours.assign(nouveaux.filter(func(id: String) -> bool: return bool(_steam.call("setAchievement", id))))
	_succes_refuses = _succes_en_cours.size() < nouveaux.size()
	if _succes_en_cours.is_empty():
		return
	_rappels[_sur_succes_enregistres] = _session
	if not bool(_steam.call("storeStats")):
		_rappels.erase(_sur_succes_enregistres)
		_succes_refuses = true


func _sur_succes_enregistres(_jeu: int, resultat: int) -> void:
	if not _reponse_actuelle(_sur_succes_enregistres):
		return
	if resultat != RESULTAT_OK:
		_succes_refuses = true
		return
	for id: String in _succes_en_cours:
		_succes_enregistres[id] = true


## Équipe-fantôme : publie le résumé de l'équipe (scripts/croisement/equipe_fantome.gd) avec le score du classement.
## Mode Steam : écrit le fichier dans Steam Cloud, le partage, puis l'attache à l'entrée du joueur sur « team_score »
## (il faut donc un score déjà envoyé : envoyer_score_equipe ; sinon Steam refuse et l'essai suivant repart).
## Rien ne part si l'équipe résumée n'a pas changé depuis la dernière publication. Mode local : ne fait rien.
## `boss` : la part du joueur au boss de la semaine {d, s} (BossSemaine.publication), {} s'il n'a pas frappé.
func publier_equipe_fantome(creatures: Array, boss: Dictionary = {}) -> void:
	if not _session_jeu() or _classement == 0 or _rappels.has(_sur_fichier_partage) or _rappels.has(_sur_fichier_attache):
		return
	var octets: PackedByteArray = EquipeFantome.vers_octets(EquipeFantome.resumer(creatures), boss)
	if octets == _octets_publies:
		return
	if not bool(_steam.call("fileWrite", FICHIER_FANTOME, octets, 0)):
		print("Équipe-fantôme : Steam Cloud refuse l'écriture de %s (quota de l'app ?)." % FICHIER_FANTOME)
		return
	_rappels[_sur_fichier_partage] = _session
	_octets_en_cours = octets
	_steam.call("fileShare", FICHIER_FANTOME)


## Demande les équipes-fantômes et le classement des amis ; réponses : fantomes_recus et classement_amis_recu.
## `creatures` : l'équipe du joueur (son score, en mode local). Mode Steam : les entrées des amis sur « team_score »,
## complétées par les voisins de classement s'il y a moins de AMIS_SUFFISANTS amis,
## puis le fichier attaché à chacune, un à la fois. Mode local : les exemples de donnees/croisement.json ; avec
## `semaine` (BossSemaine.semaine_courante), leur part du boss (boss_degats) est comptée pour cette semaine.
func demander_fantomes(creatures: Array, semaine: int = -1) -> void:
	# Le croisement se branche pendant l'ouverture du profil. Ne pas initialiser
	# son classement avec les exemples locaux avant l'acceptation du compte.
	if _profil_en_attente:
		return
	if mode != "steam":
		var lignes: Array[Dictionary] = [{"nom": "", "score": score_equipe(creatures), "moi": true}]
		for exemple: Dictionary in _exemples:
			lignes.append({"nom": exemple["nom"], "score": exemple["score"], "moi": false})
		classement_amis_recu.emit(_classer(lignes))
		var recus: Array[Dictionary] = []
		for exemple: Dictionary in _exemples:
			var fantome: Dictionary = exemple.duplicate(true)
			var degats: int = int(fantome.get("boss_degats", 0))
			fantome.erase("boss_degats")
			if semaine >= 0 and degats > 0:
				fantome["boss"] = {"d": degats, "s": semaine}
			recus.append(fantome)
		fantomes_recus.emit(recus)
		return
	if not _session_valide() or _classement == 0 or _rappels.has(_sur_classement_amis) \
			or _rappels.has(_sur_fichier_telecharge):
		return
	_voisins_demandes = false
	_demander_entrees(0, 0, DEMANDE_AMIS)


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


func _rester_local(raison: String, constat: String = "Steam absent") -> bool:
	mode = "local"
	raison_local = raison
	print("%s, mode local : %s." % [constat, raison])
	return false


## Valve limite les lectures fréquentes. Grouper les notifications d'achat et la fermeture de l'overlay.
func _sur_overlay(actif: bool, _utilisateur: bool, app: int) -> void:
	if not actif and app == _app_id and etat_steam == "jeu":
		_changement_externe()


func _changement_externe(date: int = 0) -> void:
	_lecture_avant_retour = _lecture_demandee
	_prevoir_lecture(date)
	if _inventaire.fiable:
		_inventaire.fiable = false
		inventaire_en_verification.emit()


func _prevoir_lecture(date_changement: int = 0) -> void:
	# Seul un changement daté rend les lectures en vol obsolètes. Fermer la surcouche
	# programme une vérification sans perdre l'unique avis de vente de la lecture en cours.
	if date_changement > 0:
		_confirmation_vide = false
		_inventaire.date = date_changement
		_lecture_traitee = _lecture_demandee
	_prochaine_lecture = minf(_prochaine_lecture, 3.0)


func _suivre(poignee: int, espece: String) -> bool:
	# Valve invalide -1. Sur 480, la première lecture reçoit réellement 0.
	# https://partner.steamgames.com/doc/api/ISteamInventory#GetResultStatus
	# GodotSteam utilise aussi 0 pour le dernier résultat. Ne suivre ce numéro que
	# sur une première lecture identifiable, jamais sur une demande concurrente ou un tirage.
	if poignee < 0 or _attentes.has(poignee):
		return false
	if poignee == 0 and (not espece.is_empty() or not _attentes.is_empty() or not _liberes.is_empty() \
			or int(_steam.call("getResultStatus", 0)) not in [RESULTAT_EN_ATTENTE, RESULTAT_OK]):
		return false
	_liberes.erase(poignee)
	_attentes[poignee] = {"espece": espece, "expiration": Time.get_ticks_msec() + 60000}
	if not espece.is_empty():
		_attentes[poignee].possedes = _inventaire.instances()
		_attentes[poignee].date_min = _inventaire.date
	return true


func _liberer(poignee: int, dans_rappel: bool = false) -> void:
	_attentes.erase(poignee)
	# inventory_result_ready remet la poignée courante juste avant le signal.
	# https://codeberg.org/godotsteam/godotsteam/src/tag/v4.24-gde/godotsteam.cpp
	if poignee == 0 and not dans_rappel:
		_zero_abandonne = true  # Hors rappel, destroyResult(0) pourrait détruire une autre demande.
	else:
		_steam.call("destroyResult", poignee)
	# Valve envoie un seul rappel par résultat. Tolérer aussi un rappel tardif après abandon.
	_liberes.append(poignee)
	if _liberes.size() > 64:
		_liberes.pop_front()


func _liberer_demandes() -> void:
	for poignee: int in _attentes.keys():
		_liberer(poignee)
	_lecture_traitee = _lecture_demandee
	if not _tirage.is_empty():
		_terminer_tirage(false)


func _echec_lecture() -> void:
	_lecture_traitee = _lecture_demandee
	_inventaire.fiable = false
	# Une erreur n'annule pas la première lecture vide validée pour ce compte.
	# Steam ne renvoie pas inventory_full_update tant que l'inventaire est inchangé.
	_prochaine_lecture = 60.0
	if _tirage.has("objet"):
		_terminer_tirage(false)
	inventaire_indisponible.emit()


## Ce signal facultatif précède le rappel final pour la même poignée. Ne rien attribuer ni libérer ici.
func _sur_mise_a_jour(poignee: int) -> void:
	if _attentes.has(poignee) and _attentes[poignee].has("lecture"):
		_attentes[poignee].mise_a_jour = true


## Seul un getAllItems lancé ici peut remplacer la collection.
func _sur_resultat_inventaire(resultat: int, poignee: int) -> void:
	if poignee < 0 or (poignee != 0 and _liberes.has(poignee)):
		return
	var session: bool = _session_jeu()
	# La vérification de session elle-même peut avoir annulé la demande.
	if poignee == 0 and _zero_abandonne and resultat != 0:
		_zero_abandonne = false
		_steam.call("destroyResult", 0)
		return
	if (poignee == 0 and not _attentes.has(0)) or _liberes.has(poignee):
		return  # Perte de session pendant la vérification.
	var demande: Dictionary = _attentes.get(poignee, {})
	var espece: String = demande.get("espece", "")
	var numero: int = demande.get("lecture", 0)
	var lecture: bool = numero > _lecture_traitee
	# run_callbacks précède le contrôle périodique. Une réponse arrivée après
	# l'échéance reste périmée même si elle est la première de cette image.
	var expiree: bool = not demande.is_empty() and demande.expiration <= Time.get_ticks_msec()
	var valide: bool = session and not expiree and resultat == RESULTAT_OK \
		and int(_steam.call("getResultStatus", poignee)) == RESULTAT_OK \
		and bool(_steam.call("checkResultSteamID", _compte, poignee))
	var date: int = int(_steam.call("getResultTimestamp", poignee)) if valide else 0
	# Un inventaire plus récent peut avoir déjà livré le gain de cette demande.
	# Il reste l'autorité : le rappel ne peut alors qu'illustrer un objet identique.
	var tardif := not espece.is_empty() and date < _inventaire.date
	valide = date > 0 and date >= int(demande.get("date_min", _inventaire.date))
	var objets: Array = []
	if valide and (lecture or not espece.is_empty()):
		objets = _steam.call("getResultItems", poignee)
	_liberer(poignee, resultat != 0)  # 0 comme résultat est l'expiration simulée par _process.
	if demande.is_empty():
		if valide:
			# Achat, échange, etc. Jeu seul propriétaire des résultats. Aucune fusion partielle.
			_changement_externe(date)
	elif not espece.is_empty():
		if tardif:
			var details := _inventaire.analyser(objets)
			valide = valide and _inventaire.fiable and details.get("rares", []).size() == 1 \
				and _inventaire.rares().has(details.rares[0])
		var gain: Dictionary = _inventaire.gain(espece, objets, demande.possedes) if valide else {}
		var objet: Dictionary = gain.get("objet", {})
		if not tardif and not objet.is_empty():
			_prevoir_lecture(date)
		if _tirage.confirmer and not objet.is_empty() and not tardif:
			# Le prochain inventaire doit contenir exactement cette instance, quantité comprise.
			_tirage.objet = objet
		else:
			_terminer_tirage(not gain.is_empty(), objet)
	elif lecture:
		_lecture_traitee = numero
		_appliquer_lecture(objets, date, valide, demande.get("mise_a_jour", false))


func _appliquer_lecture(objets: Array, date: int, valide: bool, mise_a_jour: bool) -> void:
	# Une lecture lancée avant le retour du marché peut encore porter l'unique
	# avis de vente du dernier objet, mais elle ne peut plus rétablir les droits.
	var derniere: bool = _lecture_traitee == _lecture_demandee and _lecture_traitee > _lecture_avant_retour
	var lecture: Dictionary = _inventaire.analyser(objets) if valide else {}
	# L'extension renvoie aussi [] si la copie native des objets échoue. Pour effacer la dernière
	# rare ou le dernier accessoire, exiger un changement signalé par Steam, puis une seconde lecture au moins aussi récente.
	var vide: bool = objets.is_empty() and _inventaire.contient_des_objets()
	if lecture.is_empty() or (vide and not mise_a_jour and not _confirmation_vide):
		if derniere:
			_echec_lecture()
		return
	# Deux lectures peuvent se chevaucher. La première peut constater le changement,
	# mais seule la dernière peut publier. Une demande déjà en vol sert de confirmation.
	if not derniere or (vide and not _confirmation_vide):
		_inventaire.date = date
		_confirmation_vide = vide
		if vide and _inventaire.fiable:
			_inventaire.fiable = false
			inventaire_en_verification.emit()
		if derniere:
			_prevoir_lecture()
		return
	_confirmation_vide = false
	_inventaire.remplacer(lecture, date)
	inventaire_lu.emit(_inventaire.rares())
	if _tirage.has("objet"):
		var confirme: bool = _inventaire.fiable and lecture.rares.has(_tirage.objet)
		_terminer_tirage(confirme, _tirage.objet if confirme else {})


func _sur_classement_trouve(poignee: int, trouve: int) -> void:
	if not _reponse_actuelle(_sur_classement_trouve):
		if _session_valide():
			_chercher_classement()
		return
	if trouve != 0:
		_classement = poignee
	else:
		print("Classement Steam « %s » absent de l'app %d : le score d'équipe n'est pas envoyé." % [
			CLASSEMENT_EQUIPE, _app_id])


func _sur_score_envoye(reussi: bool, poignee: int, _score: Dictionary) -> void:
	if _reponse_actuelle(_sur_score_envoye) and poignee == _classement and not reussi:
		_score_envoye = 0  # refusé par Steam : le même score repartira à la prochaine période


func _sur_fichier_partage(resultat: int, poignee: int, nom: String) -> void:
	if nom != FICHIER_FANTOME or not _reponse_actuelle(_sur_fichier_partage) or resultat != RESULTAT_OK:
		return
	_rappels[_sur_fichier_attache] = _session
	_steam.call("attachLeaderboardUGC", poignee, _classement)


func _sur_fichier_attache(poignee_classement: int, resultat: int) -> void:
	if not _reponse_actuelle(_sur_fichier_attache) or poignee_classement != _classement:
		return
	if resultat == RESULTAT_OK:
		_octets_publies = _octets_en_cours


## Entrées sur « team_score » : {score, steam_id, global_rank, ugc_handle} (GodotSteam 4.24).
## Une entrée sans fichier a ugc_handle = k_UGCHandleInvalid (0xFFFFFFFFFFFFFFFF, lu -1) ou 0.
## Amis et voisins répondent par ce même signal, sans dire leur type. Une seule demande est en vol (_rappels) et
## une nouvelle annule l'ancienne dans GodotSteam (un seul callResultEntries) : _voisins_demandes dit laquelle répond.
func _sur_classement_amis(_message: String, poignee: int, entrees: Array) -> void:
	if not _reponse_actuelle(_sur_classement_amis):
		return  # L'échéance, toujours armée, publiera les amis déjà reçus si le compte est resté le même.
	_echeance_ms = 0
	if _voisins_demandes:
		_voisins_demandes = false
		if poignee == _classement:
			_retenir_joueurs(entrees, true)
		_publier_croisement()
		return
	if poignee != _classement:
		return
	_joueurs.clear()
	_retenir_joueurs(entrees, false)
	if _joueurs.keys().filter(func(id: int) -> bool: return id != _compte).size() < AMIS_SUFFISANTS:
		# « The current user's entry is always included » : Valve ne dit pas ce que Steam rend quand le joueur n'a
		# aucune entrée (https://partner.steamgames.com/doc/api/ISteamUserStats#ELeaderboardDataRequest). Une réponse
		# vide ou sans lui est donc acceptée telle quelle ; son score part à la sauvegarde automatique suivante et
		# les voisins sont redemandés au prochain rafraîchissement, bien avant le premier passage.
		_voisins_demandes = true
		_demander_entrees(-VOISINS, VOISINS, DEMANDE_VOISINS)
		return
	_publier_croisement()


func _demander_entrees(debut: int, fin: int, type: int) -> void:
	_attendre(_sur_classement_amis)
	_steam.call("downloadLeaderboardEntries", debut, fin, type, _classement)


func _attendre(rappel: Callable) -> void:
	_rappels[rappel] = _session
	_echeance_ms = Time.get_ticks_msec() + DELAI_CROISEMENT_MS


## GodotSteam 4.24 n'émet aucun signal après un échec d'entrée-sortie (io_failure, godotsteam.cpp :
## leaderboard_scores_downloaded et download_ugc_result). Sans délai, la demande bloquerait toutes les suivantes.
## Les réponses tardives sont ignorées ; les données d'un ancien compte ont déjà été oubliées.
func _croisement_sans_reponse() -> void:
	_echeance_ms = 0
	_rappels.erase(_sur_classement_amis)
	_rappels.erase(_sur_fichier_telecharge)
	if _voisins_demandes:
		_voisins_demandes = false
		_publier_croisement()
	elif not _telechargement.is_empty():
		_telecharger_suivant()


## Garde chaque joueur une seule fois, dans l'ordre reçu : les amis restent des amis s'ils sont aussi des voisins.
func _retenir_joueurs(entrees: Array, rivaux: bool) -> void:
	for entree: Variant in entrees:
		if not entree is Dictionary:
			continue
		var steam_id: int = int((entree as Dictionary).get("steam_id", 0))
		if steam_id <= 0 or _joueurs.has(steam_id):
			continue
		var moi: bool = steam_id == _compte
		_joueurs[steam_id] = {"nom": "" if moi else _nom_de(steam_id), "moi": moi, "rival": rivaux and not moi,
			"score": int((entree as Dictionary).get("score", 0)), "rang": int((entree as Dictionary).get("global_rank", 0)),
			"fichier": int((entree as Dictionary).get("ugc_handle", 0))}


## Le nom affichable, vide tant que Steam ne le connaît pas (le croisement écrit alors un nom de repli traduit).
## GodotSteam 4.24 demande lui-même le nom d'un inconnu (RequestUserInformation, dans getFriendPersonaName) et rend
## "" en attendant ; persona_state_change annonce l'arrivée du nom.
## "" ou « [unknown] » : https://partner.steamgames.com/doc/api/ISteamFriends#GetFriendPersonaName
func _nom_de(steam_id: int) -> String:
	var brut: String = str(_steam.call("getFriendPersonaName", steam_id))
	if brut.strip_edges().to_lower() == "[unknown]":
		return ""
	var nom := ""
	for i: int in brut.length():
		var code: int = brut.unicode_at(i)
		if code in [0x09, 0x0A, 0x0D, 0xA0, 0x3000]:
			nom += " "
		elif not _invisible(code):
			nom += brut[i]
	return nom.strip_edges().left(NOM_MAX).strip_edges()


## Caractères de contrôle, sens d'écriture forcé, espaces sans largeur et blancs qui font un nom « vide ».
static func _invisible(code: int) -> bool:
	return code < 0x20 or (code >= 0x7F and code <= 0x9F) or code in [0xAD, 0x61C, 0x115F, 0x1160, 0x180E, 0x2800,
		0x3164, 0xFEFF, 0xFFA0] or (code >= 0x200B and code <= 0x200F) or (code >= 0x2028 and code <= 0x202E) \
		or (code >= 0x2060 and code <= 0x206F) or (code >= 0xD800 and code <= 0xDFFF) or (code >= 0xE0000 and code <= 0xE0FFF)


func _sur_nom_change(steam_id: int, _drapeaux: int) -> void:
	var joueur: Dictionary = _joueurs.get(steam_id, {})
	if joueur.is_empty() or joueur["moi"] or joueur["nom"] != "" or not _session_valide():
		return
	joueur["nom"] = _nom_de(steam_id)
	# Pendant les demandes, la réponse complète partira avec ce nom.
	if joueur["nom"] == "" or _voisins_demandes:
		return
	classement_amis_recu.emit(_lignes_classement())
	if _telechargement.is_empty():
		_publier_fantomes()


## Entre amis : rang parmi les amis. Avec au moins un rival : rang mondial de Steam pour toutes les lignes, et
## chacune le dit (mondial), pour ne jamais mélanger les deux.
func _lignes_classement() -> Array[Dictionary]:
	var lignes: Array[Dictionary] = []
	var mondial: bool = _joueurs.values().any(func(j: Dictionary) -> bool: return j["rival"])
	for joueur: Dictionary in _joueurs.values():
		var ligne := {"nom": joueur["nom"], "score": joueur["score"], "moi": joueur["moi"]}
		if mondial:
			ligne.merge({"rang": joueur["rang"], "rival": joueur["rival"], "mondial": true})
		lignes.append(ligne)
	if not mondial:
		return _classer(lignes)
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rang"] < b["rang"])
	return lignes


func _publier_croisement() -> void:
	classement_amis_recu.emit(_lignes_classement())
	_a_telecharger.clear()
	_fantomes_lus.clear()
	for joueur: Dictionary in _joueurs.values():
		if not joueur["moi"] and joueur["fichier"] > 0 and _a_telecharger.size() < FANTOMES_MAX:
			_a_telecharger.append(joueur)
	_telecharger_suivant()


func _publier_fantomes() -> void:
	var fantomes: Array[Dictionary] = []
	for lu: Dictionary in _fantomes_lus:
		var joueur: Dictionary = lu["joueur"]
		var fantome := {"nom": joueur["nom"], "score": joueur["score"], "equipe": (lu["equipe"] as Array).duplicate(true)}
		if joueur["rival"]:
			fantome["rival"] = true
		if not (lu["boss"] as Dictionary).is_empty():
			fantome["boss"] = (lu["boss"] as Dictionary).duplicate()
		fantomes.append(fantome)
	fantomes_recus.emit(fantomes)


func _telecharger_suivant() -> void:
	if _a_telecharger.is_empty():
		_telechargement = {}
		_publier_fantomes()
		return
	_telechargement = _a_telecharger.pop_front()
	_attendre(_sur_fichier_telecharge)
	_steam.call("ugcDownload", _telechargement["fichier"], 0)


## Fichier d'équipe téléchargé : download_data = {handle, app_id, size, filename, owner_id} (GodotSteam 4.24).
func _sur_fichier_telecharge(resultat: int, donnees: Dictionary) -> void:
	if not _reponse_actuelle(_sur_fichier_telecharge):
		return
	if _telechargement.is_empty() or int(donnees.get("handle", 0)) != int(_telechargement["fichier"]):
		return
	_echeance_ms = 0
	var taille: int = int(donnees.get("size", 0))
	if resultat == RESULTAT_OK and taille > 0 and taille <= EquipeFantome.OCTETS_MAX:
		var octets: PackedByteArray = _steam.call("ugcRead", _telechargement["fichier"], taille, 0, LECTURE_PUIS_FERMETURE)
		var lu: Dictionary = EquipeFantome.lire(octets, _especes, _niveau_max)
		if not (lu["equipe"] as Array).is_empty():
			_fantomes_lus.append({"joueur": _telechargement, "equipe": lu["equipe"], "boss": lu["boss"]})
	_telecharger_suivant()


static func _lire_json(chemin: String) -> Variant:
	if not FileAccess.file_exists(chemin):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))
