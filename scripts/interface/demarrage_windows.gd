## Démarrage avec Windows (panneau, onglet Réglages) : une valeur dans la clé Run de l'utilisateur
## (HKCU\Software\Microsoft\Windows\CurrentVersion\Run), écrite et lue par reg.exe. Le registre fait foi : la case
## montre ce qu'il contient, pas un souvenir du jeu. Les tests remplacent `executeur` : ils n'écrivent jamais le
## registre du poste.
extends RefCounted

const CLE_RUN := "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const VALEUR := "TaskbarMon"

var cle: String = CLE_RUN
## (arguments de reg.exe: PackedStringArray) -> code de sortie. Par défaut : reg.exe, sans console.
var executeur: Callable = _executer_reg


## Vrai sous Windows seulement : ailleurs, la case est grisée.
static func disponible() -> bool:
	return OS.get_name() == "Windows"


func est_actif() -> bool:
	return disponible() and int(executeur.call(PackedStringArray(["query", cle, "/v", VALEUR]))) == 0


## Inscrit (ou retire) le jeu du démarrage de Windows. Rend vrai si reg.exe a réussi.
func activer(actif: bool) -> bool:
	if not disponible():
		return false
	var arguments := PackedStringArray(["delete", cle, "/v", VALEUR, "/f"])
	if actif:
		arguments = PackedStringArray(["add", cle, "/v", VALEUR, "/t", "REG_SZ", "/d", donnee_reg(commande()), "/f"])
	return int(executeur.call(arguments)) == 0


## Ligne de commande qui relance le jeu : l'exécutable exporté seul ; depuis les sources, le Godot portable (sans
## console) et le dossier du projet.
static func commande() -> String:
	var executable: String = OS.get_executable_path()
	if not OS.has_feature("template"):
		var sans_console: String = executable.replace("_console.exe", ".exe")
		if FileAccess.file_exists(sans_console):
			executable = sans_console
		var projet: String = ProjectSettings.globalize_path("res://").rstrip("/\\")
		return "\"%s\" --path \"%s\"" % [_chemin_windows(executable), _chemin_windows(projet)]
	return "\"%s\"" % _chemin_windows(executable)


## Godot entoure de guillemets un argument qui a une espace sans échapper ceux qu'il contient
## (platform/windows/os_windows.cpp, _quote_command_line_argument) : sans « \" », reg.exe couperait la commande
## au premier guillemet intérieur. Aucun chemin ne finit par « \ » (commande() les retire), donc aucun « \\" ».
static func donnee_reg(ligne: String) -> String:
	return ligne.replace("\"", "\\\"")


static func _chemin_windows(chemin: String) -> String:
	return chemin.replace("/", "\\")


static func _executer_reg(arguments: PackedStringArray) -> int:
	var sortie: Array = []
	return OS.execute("reg", arguments, sortie, true, false)
