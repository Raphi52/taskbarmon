## Règle du plein écran (scripts/plein_ecran.gd) et sonde native qui la nourrit (natif/sonde_plein_ecran.exe).
extends "res://tests/cas_de_test.gd"

const PleinEcran := preload("res://scripts/plein_ecran.gd")


func _etat(fenetre: Array, barre_titre: bool, classe: String = "UnrealWindow", principal: bool = true, quns: int = 5) -> Dictionary:
	return {"quns": quns, "fenetre": fenetre, "ecran": [0, 0, 1920, 1080], "principal": principal,
		"barre_titre": barre_titre, "classe": classe}


func test_jeu_sans_bordure_sur_tout_l_ecran_masque_la_bande() -> void:
	verifier(PleinEcran.est_plein_ecran(_etat([0, 0, 1920, 1080], false)), "plein écran sans bordure")


func test_video_plus_grande_que_l_ecran_masque_la_bande() -> void:
	verifier(PleinEcran.est_plein_ecran(_etat([-8, -8, 1936, 1096], false, "Chrome_WidgetWin_1")), "cadre qui déborde")


func test_fenetre_agrandie_ne_masque_pas() -> void:
	# Agrandie : barre de titre et zone utile seulement (la barre des tâches reste visible).
	verifier(not PleinEcran.est_plein_ecran(_etat([0, 0, 1920, 1032], true, "Chrome_WidgetWin_1")), "agrandie")


func test_fenetre_agrandie_avec_barre_des_taches_masquee_ne_masque_pas() -> void:
	# Barre des tâches en masquage automatique : l'agrandie couvre l'écran, mais garde sa barre de titre.
	verifier(not PleinEcran.est_plein_ecran(_etat([0, 0, 1920, 1080], true, "Notepad")), "agrandie, barre masquée")


func test_fenetre_sans_bordure_plus_petite_ne_masque_pas() -> void:
	verifier(not PleinEcran.est_plein_ecran(_etat([100, 100, 1280, 720], false)), "petite fenêtre sans bordure")


func test_bureau_et_barre_des_taches_ne_masquent_pas() -> void:
	for classe: String in ["Progman", "WorkerW", "Shell_TrayWnd"]:
		verifier(not PleinEcran.est_plein_ecran(_etat([0, 0, 1920, 1080], false, classe)), "bureau : " + classe)


func test_plein_ecran_sur_un_autre_ecran_ne_masque_pas() -> void:
	verifier(not PleinEcran.est_plein_ecran(_etat([0, 0, 1920, 1080], false, "UnrealWindow", false)), "autre écran")


func test_jeu_direct3d_exclusif_et_presentation_masquent() -> void:
	verifier(PleinEcran.est_plein_ecran(_etat([0, 0, 640, 480], true, "x", true, PleinEcran.QUNS_D3D_PLEIN_ECRAN)), "D3D")
	verifier(PleinEcran.est_plein_ecran(_etat([0, 0, 640, 480], true, "x", false, PleinEcran.QUNS_PRESENTATION)), "diaporama")


func test_sans_sonde_la_bande_reste_visible() -> void:
	verifier(not PleinEcran.est_plein_ecran({}), "réponse vide")
	verifier(not PleinEcran.est_plein_ecran({"fenetre": "?", "ecran": [0, 0], "barre_titre": false, "principal": true}), "réponse abîmée")


func test_la_sonde_native_repond_puis_s_arrete() -> void:
	var sonde: PleinEcran = PleinEcran.new()
	verifier(sonde.demarrer(PleinEcran.chemin_sonde()), "la sonde démarre : " + PleinEcran.chemin_sonde())
	var etat: Dictionary = sonde.interroger()
	for cle: String in ["quns", "fenetre", "ecran", "principal", "barre_titre", "classe", "barre"]:
		verifier(etat.has(cle), "réponse de la sonde sans « %s » : %s" % [cle, etat])
	verifier(etat.get("fenetre") is Array and (etat.get("fenetre") as Array).size() == 4, "fenetre = [x, y, l, h]")
	var pid: int = sonde._pid
	sonde.arreter()
	var attente: int = 0
	while OS.is_process_running(pid) and attente < 3000:
		OS.delay_msec(50)
		attente += 50
	verifier(not OS.is_process_running(pid), "la sonde s'arrête quand le jeu le demande")


## Une fois le jeu démarré, la sonde rend à Windows les pages que seul le démarrage a touchées (AGENTS.md, Légèreté).
## Ici le « jeu » est le banc : sa mémoire de travail doit baisser, et la sonde répondre ensuite au plein écran.
func test_la_sonde_rend_la_memoire_du_demarrage() -> void:
	var sonde: PleinEcran = PleinEcran.new()
	verifier(sonde.demarrer(PleinEcran.chemin_sonde()), "la sonde démarre : " + PleinEcran.chemin_sonde())
	var reponse: Dictionary = sonde.rendre_memoire_de_demarrage()
	verifier(bool(reponse.get("memoire_rendue", false)), "la sonde n'a pas rendu la mémoire du jeu : %s" % reponse)
	verifier(int(reponse.get("apres", 0)) < int(reponse.get("avant", 0)),
		"mémoire de travail du jeu pas réduite : %s" % reponse)
	verifier(sonde.interroger().has("quns"), "la sonde répond encore au plein écran après avoir rendu la mémoire")
	sonde.arreter()


## Lancée par le jeu exporté (qui n'a pas de console), une sonde « console » fait ouvrir à Windows une console cachée
## (conhost.exe : 7,2 Mo de mémoire de travail mesurés). Sous-système du fichier PE : 2 = Windows, 3 = console.
func test_la_sonde_ne_fait_pas_ouvrir_de_console() -> void:
	var octets: PackedByteArray = FileAccess.get_file_as_bytes(PleinEcran.chemin_sonde())
	verifier(octets.size() > 0x40, "sonde illisible : " + PleinEcran.chemin_sonde())
	if octets.size() <= 0x40:
		return
	var pe: int = octets.decode_u32(0x3C)
	verifier_egal(octets.decode_u32(pe), 0x4550, "signature PE de la sonde")
	verifier_egal(octets.decode_u16(pe + 0x5C), 2, "sous-système de la sonde (2 = Windows, 3 = console)")


func test_la_bande_se_masque_puis_revient() -> void:
	var arbre: SceneTree = Engine.get_main_loop() as SceneTree
	var bande: Node = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	arbre.root.add_child(bande)
	var place: Vector2i = bande.get_window().position
	var creatures: Node = bande.get_node("Creatures")
	bande._masquer(true)
	verifier_egal(bande.get_window().position, bande.POSITION_MASQUEE, "plein écran : la bande sort de l'écran")
	verifier_egal(creatures.process_mode, Node.PROCESS_MODE_INHERIT, "la simulation et les déplacements continuent")
	bande._masquer(false)
	verifier_egal(bande.get_window().position, place, "fin du plein écran : la bande revient à sa place")
	verifier_egal(creatures.process_mode, Node.PROCESS_MODE_INHERIT, "fin du plein écran : les créatures repartent")
	arbre.root.remove_child(bande)
	bande.free()
