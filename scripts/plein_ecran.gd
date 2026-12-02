## Dit si une application est en plein écran sur l'écran principal, pour masquer la bande.
##
## Godot ne voit pas les fenêtres des autres programmes : une petite sonde native
## (natif/sonde_plein_ecran.exe, source natif/sonde_plein_ecran.c) répond à chaque ligne reçue par l'état de la
## fenêtre au premier plan, en JSON. La règle, elle, est ici (est_plein_ecran), couverte par
## tests/test_plein_ecran.gd. Sans sonde, la bande reste simplement visible.
extends RefCounted

## SHQueryUserNotificationState : jeu Direct3D en plein écran exclusif (son cadre peut ne rien dire).
const QUNS_D3D_PLEIN_ECRAN := 3
## SHQueryUserNotificationState : mode présentation (diaporama).
const QUNS_PRESENTATION := 4
## Fenêtres du bureau et de la barre des tâches : elles couvrent l'écran sans être un plein écran.
const CLASSES_DU_BUREAU: Array[String] = ["Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd"]
const NOM_SONDE := "sonde_plein_ecran.exe"
## Légèreté (AGENTS.md : 150 Mo en tâche de fond). Windows garde dans la mémoire de travail du jeu les pages que seul son
## démarrage a touchées (moteur, pilote graphique) : mesuré sur le jeu exporté, 157 Mo, dont il ne retouche ensuite
## qu'environ 36 Mo. Une fois, ce délai après le lancement, la sonde les rend à Windows (rendre_memoire_de_demarrage).
const DELAI_MEMOIRE_MS := 5000  # fix-ok: mémoire de travail du jeu exporté vidée à t+20 s : 157 Mo → 36 Mo revenus en 60 s (EmptyWorkingSet, mesuré le 2026-12-02)

var _pid: int = -1
var _tuyau: FileAccess = null
var _memoire_rendue: bool = false


## Règle du plein écran. `etat` = une réponse de la sonde (voir natif/sonde_plein_ecran.c) ; {} = pas de sonde.
static func est_plein_ecran(etat: Dictionary) -> bool:
	var quns: int = int(etat.get("quns", 0))
	if quns == QUNS_D3D_PLEIN_ECRAN or quns == QUNS_PRESENTATION:
		return true
	# La bande vit sur l'écran principal : un plein écran sur un autre écran ne la gêne pas.
	if not bool(etat.get("principal", false)):
		return false
	# Une fenêtre agrandie garde sa barre de titre ; un plein écran (jeu, vidéo, F11) n'en a pas.
	if bool(etat.get("barre_titre", true)):
		return false
	if CLASSES_DU_BUREAU.has(str(etat.get("classe", ""))):
		return false
	var ecran: Rect2i = _rect(etat.get("ecran"))
	if ecran.size.x <= 0 or ecran.size.y <= 0:
		return false
	return _rect(etat.get("fenetre")).encloses(ecran)


## Chemin de la sonde : à côté de l'exécutable du jeu une fois exporté, dans natif/ depuis les sources.
static func chemin_sonde() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join(NOM_SONDE)
	return ProjectSettings.globalize_path("res://natif").path_join(NOM_SONDE)


## Lance la sonde. Faux si elle est absente ou ne démarre pas (la bande reste alors visible).
func demarrer(chemin: String) -> bool:
	if not FileAccess.file_exists(chemin):
		push_warning("Sonde du plein écran absente : %s — la bande ne se masquera pas." % chemin)
		return false
	var processus: Dictionary = OS.execute_with_pipe(chemin, PackedStringArray())
	if processus.is_empty():
		push_warning("Sonde du plein écran non démarrée : %s" % chemin)
		return false
	_pid = int(processus["pid"])
	_tuyau = processus["stdio"] as FileAccess
	return true


## Une réponse de la sonde ({} si elle ne tourne pas ou ne répond pas).
func interroger() -> Dictionary:
	if _tuyau == null or not OS.is_process_running(_pid):
		return {}
	if not _memoire_rendue and Time.get_ticks_msec() >= DELAI_MEMOIRE_MS:
		rendre_memoire_de_demarrage()
	_tuyau.store_line("?")
	_tuyau.flush()
	var reponse: Variant = JSON.parse_string(_tuyau.get_line())
	return reponse as Dictionary if reponse is Dictionary else {}


## Demande à la sonde de rendre à Windows la mémoire de travail du jeu (son parent) et la sienne ; les pages que le jeu
## retouche reviennent seules. Réponse : {"memoire_rendue": bool, "avant": octets, "apres": octets} (mémoire de travail
## du jeu), {} sans sonde. Une seule fois par sonde : interroger() l'appelle après DELAI_MEMOIRE_MS.
func rendre_memoire_de_demarrage() -> Dictionary:
	_memoire_rendue = true
	if _tuyau == null or not OS.is_process_running(_pid):
		return {}
	_tuyau.store_line("m")
	_tuyau.flush()
	var reponse: Variant = JSON.parse_string(_tuyau.get_line())
	return reponse as Dictionary if reponse is Dictionary else {}


func arreter() -> void:
	if _tuyau != null and OS.is_process_running(_pid):
		_tuyau.store_line("q")
		_tuyau.flush()
	_tuyau = null
	_pid = -1


static func _rect(valeur: Variant) -> Rect2i:
	if not (valeur is Array) or (valeur as Array).size() != 4:
		return Rect2i()
	var v: Array = valeur as Array
	return Rect2i(int(v[0]), int(v[1]), int(v[2]), int(v[3]))
