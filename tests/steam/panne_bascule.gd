## Uniquement sous le banc, dans son profil temporaire. Voir test_profils.gd.
extends SceneTree


func _initialize() -> void:
	ProjectSettings.set_setting("taskbar_mon/sans_steam", true)
	ProjectSettings.set_setting("taskbar_mon/sauvegarde", "user://tests/sauvegarde.json")
	process_frame.connect(_essayer, CONNECT_ONE_SHOT)


func _essayer() -> void:
	var cas := preload("res://tests/steam/test_profils.gd").new()
	cas.faux.automatique = false
	cas.faux.classements[cas.Service.CLASSEMENT_EQUIPE] = 77
	cas._ouvrir(cas.A)
	var jeu := cas.jeu
	var a := jeu.partie
	var chemin := jeu.chemin_sauvegarde
	var chemin_b := cas.Session.chemin_profil(cas.local, str(cas.B))
	a.ressources.plats = 27.0
	cas.verifier(jeu.enregistrer(), "première sauvegarde de A")
	var original := FileAccess.get_sha256(chemin)
	a.ressources.plats = 113.0
	# Un dossier au nom du fichier de préparation interdit son ouverture en écriture.
	var obstacle := chemin + ".%d.tmp" % OS.get_process_id()
	cas.verifier_egal(DirAccess.make_dir_absolute(obstacle), OK, "installation de la panne")
	cas.faux.mon_id = cas.B
	cas.service._process(2.0)
	cas.faux.run_callbacks()
	cas.service.publier_equipe_fantome(a.creatures)
	cas.verifier(jeu.partie == a and jeu.chemin_sauvegarde == chemin and jeu.echec_sauvegarde,
		"partie A et alerte conservées")
	cas.verifier(cas.service.mode == "local" and cas.faux.cloud.is_empty(), "aucun partage de A chez B")
	cas.verifier(FileAccess.get_sha256(chemin) == original and not FileAccess.file_exists(chemin_b),
		"aucun des deux fichiers modifié")
	cas.verifier_egal(DirAccess.remove_absolute(obstacle), OK, "fin de la panne")
	cas.service._process(2.0)
	cas.verifier(jeu.chemin_sauvegarde == chemin_b and not jeu.echec_sauvegarde and cas.service.mode == "steam",
		"ouverture automatique de B après la reprise")
	cas.verifier_egal(jeu.partie.ressources.plats, 0.0, "aucun transfert vers B")
	cas._changer(cas.A)
	cas.verifier_egal(jeu.partie.ressources.plats, 113.0, "derniers progrès de A retrouvés")
	cas._fermer()
	if cas.echecs.is_empty():
		print("BASCULE_OK")
	else:
		printerr("\n".join(cas.echecs))
	quit(0 if cas.echecs.is_empty() else 1)
