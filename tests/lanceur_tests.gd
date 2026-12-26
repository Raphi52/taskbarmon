## Banc de tests sans écran. Lancé par lancer-tests.ps1 :
##   Godot --headless --path <dépôt> -s res://tests/lanceur_tests.gd [-- <fichier> [<part>/<parts>]]
## Joue chaque méthode test_* de chaque fichier tests/**/test_*.gd (qui étend tests/cas_de_test.gd).
## Code de sortie : 0 = tout vert ; 1 = un test raté, un fichier qui ne se charge pas, ou aucun test trouvé.
extends SceneTree

const CasDeTest := preload("res://tests/cas_de_test.gd")


## Les tests partent à la première image, pas dans _initialize : Godot y appelle le script AVANT de poser la
## fenêtre racine dans l'arbre (scene/main/scene_tree.cpp, SceneTree::initialize), et un test qui ajoute une
## scène à root n'aurait ni _ready ni fenêtre.
func _initialize() -> void:
	# Un test qui monte la scène du jeu enregistre la partie : ailleurs que celle du joueur (scripts/jeu/jeu.gd).
	ProjectSettings.set_setting("taskbar_mon/sauvegarde", "user://tests/sauvegarde.json")
	# Jamais le vrai Steam pendant les tests (scripts/en_ligne/service_en_ligne.gd) : un faux Steam les remplace.
	ProjectSettings.set_setting("taskbar_mon/sans_steam", true)
	# Ni le vrai bureau (scripts/bande.gd) : ce que l'utilisateur a en plein écran ne décide pas d'un test.
	ProjectSettings.set_setting("taskbar_mon/ignorer_plein_ecran", true)
	process_frame.connect(_jouer, CONNECT_ONE_SHOT)


func _jouer() -> void:
	var fichiers: Array[String] = []
	_chercher("res://tests", fichiers)
	var arguments := OS.get_cmdline_user_args()
	# Un gros fichier se joue en plusieurs parts, chacune dans son Godot : un test sur `parts`, à partir du numéro `part`.
	var part := 1
	var parts := 1
	if not arguments.is_empty():
		var cible := "res://" + arguments[0]
		if arguments.size() > 2 or cible not in fichiers:
			printerr("Test introuvable dans tests/ : ", arguments[0])
			quit(1)
			return
		if arguments.size() == 2:
			part = arguments[1].get_slice("/", 0).to_int()
			parts = arguments[1].get_slice("/", 1).to_int()
			if arguments[1] != "%d/%d" % [part, parts] or part < 1 or part > parts:
				printerr("Part attendue sous la forme 1/3 : ", arguments[1])
				quit(1)
				return
		fichiers.assign([cible])
	fichiers.sort()
	var reussis: int = 0
	var rates: Array[String] = []
	for chemin: String in fichiers:
		var script: GDScript = load(chemin) as GDScript
		if script == null or not script.can_instantiate():
			rates.append("%s : le fichier ne se charge pas" % chemin)
			continue
		var numero := 0
		for methode: Dictionary in script.get_script_method_list():
			var nom: String = methode["name"]
			if not nom.begins_with("test_"):
				continue
			numero += 1
			if numero % parts != part % parts:
				continue
			# Laisser Godot libérer les cartes et vider les rappels de mise en page
			# entre deux cas, au lieu de cumuler les 40 espèces de tous les écrans.
			await process_frame
			var cas: CasDeTest = script.new() as CasDeTest
			if cas == null:
				rates.append("%s : n'étend pas tests/cas_de_test.gd" % chemin)
				break
			cas.call(nom)
			if cas.echecs.is_empty():
				reussis += 1
				print("  ok    %s :: %s" % [chemin.get_file(), nom])
			else:
				for echec: String in cas.echecs:
					rates.append("%s :: %s : %s" % [chemin.get_file(), nom, echec])
	for rate: String in rates:
		print("  RATÉ  %s" % rate)
	print("BANC : %d réussi(s), %d raté(s)" % [reussis, rates.size()])
	quit(0 if rates.is_empty() and reussis > 0 else 1)


func _chercher(dossier: String, fichiers: Array[String]) -> void:
	for sous_dossier: String in DirAccess.get_directories_at(dossier):
		_chercher(dossier.path_join(sous_dossier), fichiers)
	for fichier: String in DirAccess.get_files_at(dossier):
		if fichier.begins_with("test_") and fichier.ends_with(".gd"):
			fichiers.append(dossier.path_join(fichier))
