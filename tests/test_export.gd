## Contenu de la version à distribuer : build/windows/, fabriqué par exporter.ps1.
## L'exécutable exporté cherche la sonde du plein écran à côté de lui (scripts/plein_ecran.gd, chemin_sonde) : sans
## elle, la bande ne se masque plus devant un jeu ou une vidéo en plein écran, sans aucune erreur visible.
## Un dépôt sans export (copie neuve, banc d'un autre poste) n'a pas build/windows/ : le test du vrai dossier le dit
## et ne vérifie rien ; la règle, elle, est toujours vérifiée sur un faux dossier.
extends "res://tests/cas_de_test.gd"

const PleinEcran := preload("res://scripts/plein_ecran.gd")

const DOSSIER_EXPORT := "res://build/windows"
const EXE := "TaskbarMon.exe"
const PCK := "TaskbarMon.pck"
## Posés par l'export de Godot depuis addons/godotsteam/godotsteam.gdextension (bibliothèque « release »).
const FICHIERS_STEAM: Array[String] = ["libgodotsteam.windows.template_release.x86_64.dll", "steam_api64.dll"]
## Jamais livré : lancé par Steam, le jeu reçoit son AppID de Steam (steam/LISEZMOI.md).
const INTERDIT := "steam_appid.txt"


## Ce qui ne va pas dans un dossier exporté (chemin absolu) ; [] = complet.
static func defauts(dossier: String, avec_steam: bool) -> Array[String]:
	var requis: Array[String] = [EXE, PCK, PleinEcran.NOM_SONDE]
	if avec_steam:
		requis.append_array(FICHIERS_STEAM)
	var trouves: Array[String] = []
	for requis_un: String in requis:
		if not FileAccess.file_exists(dossier.path_join(requis_un)):
			trouves.append("manque " + requis_un)
	if FileAccess.file_exists(dossier.path_join(INTERDIT)):
		trouves.append(INTERDIT + " ne doit pas être livré")
	return trouves


static func avec_godotsteam() -> bool:
	return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://addons/godotsteam"))


func test_le_dossier_exporte_a_la_sonde_du_plein_ecran() -> void:
	var dossier: String = ProjectSettings.globalize_path(DOSSIER_EXPORT)
	if not FileAccess.file_exists(dossier.path_join(EXE)):
		print("        (pas d'export dans %s : lancer exporter.ps1 pour le vérifier)" % dossier)
		return
	verifier_egal(defauts(dossier, avec_godotsteam()), [] as Array[String], "dossier exporté " + dossier)


func test_un_dossier_sans_sonde_est_refuse_et_complet_accepte() -> void:
	var dossier: String = _faux_dossier([EXE, PCK] + FICHIERS_STEAM)
	verifier_egal(defauts(dossier, true), ["manque " + PleinEcran.NOM_SONDE] as Array[String], "sans sonde")
	_poser(dossier, PleinEcran.NOM_SONDE)
	verifier_egal(defauts(dossier, true), [] as Array[String], "complet")


func test_godotsteam_exige_ses_deux_bibliotheques() -> void:
	var dossier: String = _faux_dossier([EXE, PCK, PleinEcran.NOM_SONDE, FICHIERS_STEAM[0]])
	verifier_egal(defauts(dossier, true), ["manque " + FICHIERS_STEAM[1]] as Array[String], "steam_api64.dll absente")
	verifier_egal(defauts(dossier, false), [] as Array[String], "projet sans GodotSteam : rien d'autre à livrer")


func test_steam_appid_n_est_jamais_livre() -> void:
	var dossier: String = _faux_dossier([EXE, PCK, PleinEcran.NOM_SONDE, INTERDIT] + FICHIERS_STEAM)
	verifier_egal(defauts(dossier, true), [INTERDIT + " ne doit pas être livré"] as Array[String], "steam_appid.txt")


## Un dossier neuf sous user://tests/export/ avec ces fichiers (vides).
func _faux_dossier(fichiers: Array) -> String:
	var dossier: String = ProjectSettings.globalize_path("user://tests/export")
	if DirAccess.dir_exists_absolute(dossier):
		for fichier: String in DirAccess.get_files_at(dossier):
			DirAccess.remove_absolute(dossier.path_join(fichier))
	DirAccess.make_dir_recursive_absolute(dossier)
	for fichier: Variant in fichiers:
		_poser(dossier, str(fichier))
	return dossier


func _poser(dossier: String, fichier: String) -> void:
	FileAccess.open(dossier.path_join(fichier), FileAccess.WRITE).close()
