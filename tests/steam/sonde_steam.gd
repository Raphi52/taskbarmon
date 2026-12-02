# Sonde Steam RÉELLE (client Steam lancé et connecté requis) — app de test Valve 480 (Spacewar).
# Vérifie : init GodotSteam, compte connecté, classement « Quickest Win » + 5 scores, inventaire Steam.
# Prérequis : addons/godotsteam (GodotSteam GDExtension 4.24, Godot 4.4+) dans le projet.
# Lancer depuis la racine du dépôt :
#   .outils/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/steam/sonde_steam.gd
# Code de sortie : 0 = tout vert, 1 = une étape rouge (voir « SONDE BILAN »), 2 = module Steam absent.
# Prouvée verte le 2026-12-01 (conv-2259) dans un projet à part, en 1,1 s.
# N'affiche aucune donnée personnelle (ni pseudo, ni identifiant Steam) ; la bibliothèque Steam elle-même
# peut afficher l'identifiant du compte dans sa ligne « SetMinidumpSteamID » : ne pas recopier cette sortie.
# Note : le classement « Feet Traveled » n'existe pas (ou plus) sur l'app 480 ; « Quickest Win » existe.
extends SceneTree

var etapes := {"init": false, "connecte": false, "classement": false, "scores": false, "inventaire": false}
var temps := 0.0
var fini := false

func _initialize() -> void:
	# La sonde mène Steam seule : le service du jeu (autoload ServiceEnLigne) reste local. Sinon il redémarre Steam
	# (« Steam is already initialized ») et sa recherche de classement remplace celle de la sonde : GodotSteam n'en
	# suit qu'une à la fois (mesuré le 2026-12-02 : « Quickest Win » jamais rendu, sonde en code 1).
	ProjectSettings.set_setting("taskbar_mon/sans_steam", true)
	if not Engine.has_singleton("Steam"):
		print("SONDE KO : module Steam non chargé")
		quit(2)
		return
	var steam = Engine.get_singleton("Steam")
	var r: Dictionary = steam.steamInitEx(480, false)
	print("SONDE init : ", r)
	etapes["init"] = int(r.get("status", -1)) == 0
	if not etapes["init"]:
		_fin()
		return
	etapes["connecte"] = steam.loggedOn()
	print("SONDE app=", steam.getAppID(), " connecte=", etapes["connecte"])
	steam.leaderboard_find_result.connect(_sur_classement)
	steam.leaderboard_scores_downloaded.connect(_sur_scores)
	steam.inventory_result_ready.connect(_sur_inventaire)
	steam.findLeaderboard("Quickest Win")
	var h = steam.getAllItems()
	print("SONDE inventaire demandé : ", h)

func _sur_classement(handle, trouve) -> void:
	etapes["classement"] = int(trouve) == 1
	print("SONDE classement handle=", handle, " trouvé=", trouve)
	if etapes["classement"]:
		Engine.get_singleton("Steam").downloadLeaderboardEntries(1, 5, 0, handle)

func _sur_scores(message, handle, resultat) -> void:
	etapes["scores"] = resultat is Array and (resultat as Array).size() > 0
	print("SONDE scores reçus : ", (resultat as Array).size() if resultat is Array else -1, " entrées, message=", message)

func _sur_inventaire(resultat, handle) -> void:
	var steam = Engine.get_singleton("Steam")
	var objets = steam.getResultItems(handle)
	etapes["inventaire"] = int(resultat) == 1
	print("SONDE inventaire résultat=", resultat, " objets=", (objets as Array).size() if objets is Array else objets)
	steam.destroyResult(handle)

func _process(delta: float) -> bool:
	if fini:
		return true
	Engine.get_singleton("Steam").run_callbacks()
	temps += delta
	if (etapes["scores"] and etapes["inventaire"]) or temps > 25.0:
		_fin()
	return fini

func _fin() -> void:
	fini = true
	print("SONDE BILAN ", etapes, " en ", snappedf(temps, 0.1), " s")
	if etapes["init"] and not etapes["connecte"]:
		print("SONDE indice : le client Steam n'est pas connecté aux serveurs (compte ouvert sur un autre PC ?) — voir « Logged In Elsewhere » dans Steam/logs/connection_log.txt")
	if Engine.has_singleton("Steam") and etapes["init"]:
		Engine.get_singleton("Steam").steamShutdown()
	var ok := true
	for k in etapes:
		ok = ok and etapes[k]
	quit(0 if ok else 1)
