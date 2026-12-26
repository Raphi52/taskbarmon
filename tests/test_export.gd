## tests/verifier-export.ps1 lit le paquet hors du projet. steam/verifier-marche.ps1 compare aussi les sources.
## L'exécutable exporté cherche la sonde du plein écran à côté de lui (scripts/plein_ecran.gd, chemin_sonde) : sans
## elle, la bande ne se masque plus devant un jeu ou une vidéo en plein écran, sans aucune erreur visible.
## TASKBARMON_EXPORT désigne explicitement le dossier à tester, même hors du dépôt.
extends "res://tests/cas_de_test.gd"

const PleinEcran := preload("res://scripts/plein_ecran.gd")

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


func test_la_selection_windows_couvre_les_lectures_fileaccess() -> void:
	var config := ConfigFile.new()
	verifier_egal(config.load("res://export_presets.cfg"), OK, "préréglage Windows")
	var inclus: String = config.get_value("preset.0", "include_filter", "")
	var exclus: String = config.get_value("preset.0", "exclude_filter", "")
	for nom: String in ["aventure", "competences", "cosmetiques", "croisement", "equilibrage", "especes", "recettes"]:
		verifier(inclus.split(",").has("donnees/%s.json" % nom), "JSON explicite " + nom)
	verifier(inclus.split(",").has("steam/itemdefs.json"), "catalogue")
	for notice: String in ["assets/polices/OFL.txt", "addons/godotsteam/license.md"]:
		verifier(inclus.split(",").has(notice), "notice incluse " + notice)
	var icone: String = config.get_value("preset.0.options", "application/icon", "")
	verifier(icone.begins_with("res://assets/") and ResourceLoader.exists(icone), "icône Windows du jeu")
	verifier_egal(icone, ProjectSettings.get_setting("application/config/icon"), "même icône dans la fenêtre et Windows")
	for nom: String in ["tests/*", "steam/rendre_icones.gd", "steam_appid.txt", "scripts/interface/apercu_panneau.gd",
			"scenes/interface/apercu_panneau.tscn"]:
		verifier(exclus.split(",").has(nom), "hors distribution " + nom)


## Chaque dossier d'images du jeu est copié par l'export et contrôlé ensuite dans le paquet.
func test_l_export_prend_tous_les_dossiers_d_images() -> void:
	var copie := FileAccess.get_file_as_string("res://exporter.ps1")
	var controle := FileAccess.get_file_as_string("res://steam/verifier-distribution.ps1")
	for dossier: String in DirAccess.get_directories_at("res://assets"):
		if dossier in ["creatures", "polices"]:
			continue
		for motif: String in ["'assets/%s/*.png'" % dossier, "'assets/%s/*.png.import'" % dossier]:
			verifier(copie.contains(motif), "export : " + motif)
		verifier(controle.contains("'assets/%s/*.png'" % dossier), "contrôle du paquet : " + dossier)
	verifier(copie.contains("'assets/creatures/*/stade[12]*-nu.png'"), "export : Mons sans coiffe")
	verifier(controle.contains("'assets/creatures/*-nu.png'"), "contrôle du paquet : Mons sans coiffe")


func test_le_dossier_exporte_a_la_sonde_du_plein_ecran() -> void:
	var dossier := OS.get_environment("TASKBARMON_EXPORT")
	if dossier.is_empty():
		dossier = ProjectSettings.globalize_path("res://build/windows")
		if not DirAccess.dir_exists_absolute(dossier):
			print("        (aucun export dans build/windows ni désigné par TASKBARMON_EXPORT)")
			return
	verifier_egal(defauts(dossier, true), [] as Array[String], "dossier exporté " + dossier)


## Un export explicitement soumis au banc doit être jouable au même niveau que les sources.
## Sans cible, le développeur peut tester ses changements avant de reconstruire son jeu local.
func test_contenu_du_paquet_designe() -> void:
	var dossier := OS.get_environment("TASKBARMON_EXPORT")
	if dossier.is_empty():
		print("        (lecture du PCK réservée aux exports désignés par TASKBARMON_EXPORT)")
		return
	# Le lanceur console démarre l'exécutable sans suffixe. Reprendre son jumeau
	# pour récupérer la sortie du lecteur sans monter le PCK dans ce projet.
	var moteur := OS.get_executable_path()
	var console := moteur.get_basename().trim_suffix("_console") + "_console.exe"
	var script := ProjectSettings.globalize_path("res://tests/verifier-export.ps1")
	# OS.execute décode la console Windows avec une autre page de codes que PowerShell.
	var journal := ProjectSettings.globalize_path("user://export-%d.log" % Time.get_ticks_usec())
	var sortie := []
	var code := OS.execute("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass",
		"-File", script, "-Godot", console, "-Distribution", dossier, "-JournalUtf8", journal], sortie, true)
	if not sortie.is_empty():
		print("\n".join(sortie))
	verifier_egal(code, 0, "lecture du paquet désigné " + dossier)
	if not FileAccess.file_exists(journal):
		verifier(false, "journal de l’export manquant")
		return
	var texte := FileAccess.get_file_as_string(journal)
	print(texte.strip_edges())
	for langue: String in ["fr", "en", "zh_CN"]:
		var traduction := load("res://traductions/interface.%s.translation" % langue) as Translation
		var alerte := traduction.get_message("SAUVEGARDE_ECHEC")
		verifier(not alerte.is_empty() and texte.contains("ALERTE_OK %s %s" % [langue, alerte]),
			"alerte du paquet lisible dans le journal en " + langue)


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
