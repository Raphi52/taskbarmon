## Raphaël, 2026-12-16 : le jeu ouvert deux fois n'enregistrait plus. L'ancienne session écrivait la partie en se fermant,
## la nouvelle la croyait modifiée par un autre et s'arrêtait d'écrire jusqu'à sa propre fermeture.
## De vrais processus, dans un profil à part : deux parties montées dans le banc partageraient leurs fichiers ouverts.
## Les vérifications portent sur l'ordre des écritures et des fermetures, jamais sur une durée : un PC chargé met parfois
## plusieurs secondes à arrêter un processus.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Session := preload("res://scripts/session.gd")
const PATIENCE := 40.0

var _dossier := ""


## Le jeu se ferme de lui-même après ce nombre d'images (15 par seconde), par le même chemin que sa fenêtre.
func _ouvrir_jeu(images: int) -> int:
	return OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--quit-after", str(images), "--", "--sans-steam"]))


## Attend que l'un de ces processus s'arrête et rend l'heure.
func _attendre_fin(pids: Array[int]) -> float:
	var limite := Time.get_ticks_msec() + PATIENCE * 1000.0
	while pids.all(OS.is_process_running):
		if Time.get_ticks_msec() > limite:
			verifier(false, "le jeu ne se ferme pas")
			pids.map(OS.kill)
			break
		OS.delay_msec(50)
	return Time.get_unix_time_from_system()


## Attend qu'une session pose ce fichier : sur un PC chargé, le jeu met parfois plus de 3 s à démarrer.
func _attendre_fichier(chemin: String) -> bool:
	var limite := Time.get_ticks_msec() + PATIENCE * 1000.0
	while not FileAccess.file_exists(_fichier(chemin)) and Time.get_ticks_msec() < limite:
		OS.delay_msec(50)
	return FileAccess.file_exists(_fichier(chemin))


func _dans_un_profil_neuf(essai: Callable) -> void:
	var avant := OS.get_environment("APPDATA")
	var profil := ProjectSettings.globalize_path("user://tests/session-%d" % Time.get_ticks_usec())
	_dossier = profil.path_join("Godot/app_userdata").path_join(ProjectSettings.get_setting("application/config/name"))
	DirAccess.make_dir_recursive_absolute(_dossier)
	OS.set_environment("APPDATA", profil.replace("/", "\\"))
	essai.call()
	OS.set_environment("APPDATA", avant)


func _fichier(chemin: String) -> String:
	return _dossier.path_join(chemin.get_file())


## L'heure écrite dans la partie par la dernière session qui l'a enregistrée.
func _derniere_ecriture() -> float:
	return Partie.lire_json(_fichier("sauvegarde.json")).get("horodatage", 0.0)


func test_rouvrir_le_jeu_ne_bloque_jamais_l_enregistrement() -> void:
	_dans_un_profil_neuf(func() -> void:
		var ancienne := _ouvrir_jeu(120)
		verifier(_attendre_fichier(Session.VERROU), "le premier jeu est ouvert")
		var nouvelle := _ouvrir_jeu(200)
		var premiere_fin := _attendre_fin([ancienne, nouvelle])
		verifier(OS.is_process_running(ancienne), "la deuxième ouverture s'est refermée, le premier jeu continue")
		_attendre_fin([ancienne])
		_attendre_fin([nouvelle])
		verifier(_derniere_ecriture() > premiere_fin, "la dernière session fermée a enregistré la partie"))


## L'ancienne session se ferme : elle tient encore le verrou mais ne répond plus. Le banc joue son rôle. Son fichier
## reste sur le disque, comme après un plantage.
func test_relance_pendant_la_fermeture_le_jeu_attend_puis_s_ouvre() -> void:
	_dans_un_profil_neuf(func() -> void:
		var verrou := FileAccess.open(_fichier(Session.VERROU), FileAccess.WRITE)
		var nouvelle := _ouvrir_jeu(90)
		verifier(_attendre_fichier(Session.APPEL), "elle a appelé l'ancienne")
		verifier(OS.is_process_running(nouvelle), "la nouvelle session attend son tour")
		verifier_egal(_derniere_ecriture(), 0.0, "elle ne joue pas encore")
		verrou.close()
		_attendre_fin([nouvelle])
		verifier(_derniere_ecriture() > 0.0, "elle a joué et enregistré")
		verifier(not FileAccess.file_exists(_fichier(Session.APPEL)), "l'appel ne reste pas"))


func test_le_jeu_deja_ouvert_se_montre_et_lui_seul_repond() -> void:
	var bande := (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	var interface := bande.get_node("Interface")
	Session.appeler()
	bande._process(bande.PERIODE_SURVEILLANCE + 0.1)
	verifier(Session.appel_en_attente() and not interface.panneau_ouvert(), "une session sans verrou (la démo) se tait")
	verifier(Session.prendre(), "la session du banc")
	verifier(not Session.appel_en_attente(), "un vieil appel ne rouvre rien")
	Session.appeler()
	bande._process(bande.PERIODE_SURVEILLANCE + 0.1)
	verifier(interface.panneau_ouvert() and not Session.appel_en_attente(), "le panneau s'ouvre, une seule fois")
	Session._verrou = null
	bande.free()
	effacer_partie_de_test()
