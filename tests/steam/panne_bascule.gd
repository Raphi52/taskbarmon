## Uniquement sous le banc, dans son profil temporaire. Voir test_profils.gd.
extends SceneTree

const Panneau := preload("res://scripts/interface/panneau.gd")
const Interface := preload("res://scripts/interface/interface.gd")
var cas := preload("res://tests/steam/test_profils.gd").new()
var obstacle: String
var chemin_b: String


func _initialize() -> void:
	ProjectSettings.set_setting("taskbar_mon/sans_steam", true)
	ProjectSettings.set_setting("taskbar_mon/sauvegarde", "user://tests/sauvegarde.json")
	process_frame.connect(_essayer, CONNECT_ONE_SHOT)


func _essayer() -> void:
	var scenario := OS.get_cmdline_user_args()[-1]
	cas.faux.automatique = false
	cas.faux.classements[cas.Service.CLASSEMENT_EQUIPE] = 77
	cas._ouvrir(cas.A, cas.Faux.APP_DU_JEU, false, true)
	chemin_b = cas.Session.chemin_profil(cas.local, str(cas.B))
	if scenario in ["partie", "retour"]:
		await _partie(scenario == "retour")
	else:
		await _carnet(scenario)
	cas._fermer()
	if cas.echecs.is_empty():
		print("BASCULE_OK ", scenario)
	else:
		printerr("\n".join(cas.echecs))
	quit(0 if cas.echecs.is_empty() else 1)


func _bloquer(chemin: String) -> void:
	# Un dossier au nom du fichier de préparation interdit son ouverture en écriture.
	var profil_a := cas.Session.chemin_profil(cas.local, str(cas.A)).get_base_dir()
	cas.verifier_egal(chemin.get_base_dir(), profil_a, "panne dans le profil de A")
	obstacle = chemin + ".%d.tmp" % OS.get_process_id()
	print("OBSTACLE ", obstacle)
	cas.verifier_egal(DirAccess.make_dir_absolute(obstacle), OK, "installation de la panne")


func _retablir() -> void:
	cas.verifier_egal(DirAccess.remove_absolute(obstacle), OK, "fin de la panne")


func _attendre_b() -> void:
	for i in 35:
		if cas.jeu.chemin_sauvegarde == chemin_b:
			break
		await process_frame
	cas.verifier(cas.jeu.chemin_sauvegarde == chemin_b and not cas.jeu.echec_sauvegarde
		and cas.service.mode == "steam" and cas.bande.can_process(), "ouverture automatique de B après la reprise")


func _touche(vue: Viewport, code: Key, ctrl := false) -> void:
	for appui: bool in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.ctrl_pressed = ctrl
		evenement.pressed = appui
		vue.push_input(evenement, true)


func _clic(vue: Viewport, point: Vector2) -> void:
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	mouvement.global_position = point
	vue.push_input(mouvement, true)
	for appui: bool in [true, false]:
		var evenement := InputEventMouseButton.new()
		evenement.position = point
		evenement.global_position = point
		evenement.button_index = MOUSE_BUTTON_LEFT
		evenement.pressed = appui
		vue.push_input(evenement, true)


func _gestes(p: Panneau, accessible: bool) -> void:
	var a := cas.jeu.partie
	var vue := p.get_viewport()
	cas.verifier_egal(p.onglet, Panneau.Onglet.REGLAGES, "départ dans Réglages")
	var debut: float = a.oeuf.avancement
	for i in 35:
		await process_frame
	print("35 images : ", debut, " -> ", a.oeuf.avancement)
	cas.verifier_egal(a.oeuf.avancement, debut + (3.0 if accessible else 0.0), "une seconde de simulation")
	for i in 9:
		if p.onglet == Panneau.Onglet.ATELIER:
			break
		_touche(vue, KEY_PAGEDOWN, true)
		await process_frame
	var bouton := p.atelier.fabriquer
	if bouton.is_visible_in_tree():
		bouton.grab_focus()
	cas.verifier_egal(bouton.is_visible_in_tree() and not bouton.disabled and bouton.has_focus(),
		accessible, "Ctrl+PgSuiv jusqu’à Fabriquer")
	_touche(vue, KEY_SPACE)
	print("Espace : ", a.ressources, " commandes=", a.atelier.file.size())
	cas.verifier_egal([a.ressources.minerai, a.ressources.recolte, a.atelier.file.size()],
		[96.0, 97.0, 1] if accessible else [100.0, 100.0, 0], "brassard au clavier")
	# Comme test_parcours_carnet : le clavier a utilisé la vraie fenêtre.
	# Sans curseur Windows, donner une souris au même panneau dans cette fenêtre.
	var souris := SubViewport.new()
	souris.size = Panneau.TAILLE
	vue.add_child(souris)
	p.reparent(souris)
	souris.notify_mouse_entered()
	_clic(souris, p._boutons_onglets[Panneau.Onglet.RESSOURCES].get_global_rect().get_center())
	cas.verifier_egal(p.onglet, Panneau.Onglet.RESSOURCES if accessible else Panneau.Onglet.REGLAGES,
		"clic sur l’onglet des stocks")
	var avant_clic: float = a.oeuf.avancement
	_clic(root, cas.jeu.cadre_couveuse().get_center())
	cas.verifier_egal(a.oeuf.avancement > avant_clic, accessible, "clic sur la couveuse")


func _partie(retour: bool) -> void:
	var jeu := cas.jeu
	var a := jeu.partie
	var chemin := jeu.chemin_sauvegarde
	var ui := cas.bande.get_node("Interface") as Interface
	ui.reglages.langue = "fr"
	ui.reglages.vue = "village"
	ui.reglages.appliquer()
	cas.bande.poser(Rect2i(154, 0, 365, 48))
	for cle: String in a.ressources:
		a.ressources[cle] = 100.0
	a.oeuf = {"espece": "bouloche", "duree": 3600.0, "avancement": 10.0}
	a.ressources.plats = 27.0
	cas.verifier(jeu.enregistrer(), "première sauvegarde de A")
	var original := FileAccess.get_sha256(chemin)
	a.ressources.plats = 113.0
	ui.ouvrir_panneau()
	var p := ui.panneau()
	p.montrer_onglet(Panneau.Onglet.ATELIER)
	p.atelier.choisir("brassard")
	await process_frame
	_bloquer(chemin)
	# Une réaction synchrone à l'alerte ne doit pas voir une session B utilisable.
	jeu.etat_sauvegarde_change.connect(func() -> void:
		cas.verifier(not cas.service.actualiser_inventaire(), "pas d’échange pendant l’alerte"), CONNECT_ONE_SHOT)
	cas.faux.mon_id = cas.B
	cas.service._process(2.0)
	cas.faux.run_callbacks()
	cas.service.publier_equipe_fantome(a.creatures)
	cas.verifier(jeu.partie == a and jeu.chemin_sauvegarde == chemin and jeu.echec_sauvegarde,
		"partie A et alerte conservées")
	cas.verifier(cas.service.mode == "local" and cas.faux.cloud.is_empty(), "aucun partage de A chez B")
	cas.verifier(FileAccess.get_sha256(chemin) == original and not FileAccess.file_exists(chemin_b),
		"aucun des deux fichiers modifié")
	if retour:
		# Déconnexion après B : ne débloquer A qu'une fois son identité vérifiée.
		cas.faux.connecte = false
		cas.faux.mon_id = 0
		await process_frame
		cas.verifier(not cas.bande.can_process() and cas.service.mode == "local", "coupure après changement")
		cas.faux.connecte = true
		cas.faux.mon_id = cas.A
		await process_frame
		cas.verifier(jeu.partie == a and cas.service.mode == "steam" and cas.bande.can_process(),
			"A peut rejouer sans rechargement")
		_retablir()
		await _gestes(p, true)
		cas.verifier(not jeu.echec_sauvegarde and not DirAccess.dir_exists_absolute(chemin_b.get_base_dir()),
			"sauvegarde de A rétablie sans ouverture de B")
		return
	var avant := a.vers_dict().duplicate(true)
	await _gestes(p, false)
	cas.verifier(a.vers_dict() == avant and jeu._derniers_coups.is_empty(), "A entièrement immobile")
	ui.fenetre_panneau().close_requested.emit()
	cas.verifier(jeu.echec_sauvegarde and ui.panneau_ouvert() and p._etat_sauvegarde.is_visible_in_tree(),
		"alerte toujours visible après un clic extérieur")
	# Le contrôle Windows compare le libellé effectivement affiché au CSV du dépôt.
	# Transporter les trois textes sans dépendre de la page de codes de la console.
	for langue: String in ["en", "zh_CN", "fr"]:
		ui.reglages.langue = langue
		ui.reglages.appliquer()
		p.rafraichir()
		cas.verifier(p._etat_sauvegarde.is_visible_in_tree(), "alerte visible en " + langue)
		print("ALERTE ", langue, " ", Marshalls.utf8_to_base64(p._etat_sauvegarde.text))
	cas.verifier(not DirAccess.dir_exists_absolute(chemin_b.get_base_dir()) and cas.faux.cloud.is_empty()
		and cas.faux.scores_par_compte.is_empty() and cas.faux.nombre_appels("getAllItems") == 1,
		"aucune écriture, publication ou lecture d’inventaire chez B")
	_retablir()
	await _attendre_b()
	cas.verifier_egal(jeu.partie.ressources.plats, 0.0, "aucun transfert vers B")
	cas.verifier(jeu.partie.atelier.file.is_empty() and jeu.partie.oeuf.is_empty(), "B sans commande ni œuf")
	cas._changer(cas.A)
	cas.verifier_egal(jeu.partie.ressources.plats, 113.0, "derniers progrès de A retrouvés")
	cas.verifier_egal(jeu.partie.atelier.file.size(), 0, "aucune commande persistée chez A")
	cas.verifier_egal(jeu.partie.oeuf.avancement, cas.Partie._quantite(10.0 + jeu.bilan_retour.get("secondes", 0.0)),
		"aucun rattrapage de la panne")


func _carnet(scenario: String) -> void:
	var a := cas.jeu.partie
	var ui := cas.bande.get_node("Interface") as Interface
	var carnet := ui.collection
	var chemin := carnet.chemin
	_bloquer(chemin)
	carnet.noter_vue(cas.BOSS)
	cas.verifier(carnet.est_vue(cas.BOSS) and cas.BOSS not in cas.Partie.lire_json(chemin).vues,
		"tricopaga en mémoire seulement")
	cas.verifier(cas.jeu.echec_sauvegarde and ui.panneau_ouvert() and cas.bande.can_process(),
		"alerte du carnet sans bloquer son propriétaire")
	if scenario == "sortie":
		cas.verifier(not cas.jeu.preparer_sortie() and cas.jeu.echec_sauvegarde, "sortie refusée avec alerte")
	if scenario == "windows":
		cas.verifier(not auto_accept_quit, "la fenêtre doit attendre la sauvegarde")
		cas.bande.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		cas.verifier(cas.jeu.echec_sauvegarde and not cas.jeu._sortie_preparee and cas.bande._sonde._pid > 0,
			"pas de sortie ni d’arrêt de la sonde en cas de refus")
	if scenario in ["sortie", "fermeture", "windows"]:
		_retablir()
		if scenario in ["sortie", "windows"]:
			cas.verifier(cas.jeu.preparer_sortie(), "sortie possible après rétablissement")
		cas._fermer()
		cas._ouvrir(cas.A)
	elif scenario == "persistante":
		ui.fermer_panneau()
		cas._changer(cas.B)
		await process_frame
		cas.verifier(cas.jeu.partie == a and cas.jeu.echec_sauvegarde and not cas.bande.can_process()
			and ui.panneau_ouvert() and ui.panneau()._etat_sauvegarde.is_visible_in_tree()
			and cas.service.mode == "local" and not DirAccess.dir_exists_absolute(chemin_b.get_base_dir()),
			"le carnet seul retient A et interdit B")
		_retablir()
		await _attendre_b()
	else:
		_retablir()
		cas._changer(cas.B)
	if scenario in ["carnet", "persistante"]:
		cas.verifier(cas.jeu.chemin_sauvegarde == chemin_b and cas.bande.can_process()
			and not cas.bande.get_node("Interface").collection.est_vue(cas.BOSS), "B sans tricopaga")
		cas._changer(cas.A)
	var visible: bool = cas.bande.get_node("Interface").collection.est_vue(cas.BOSS)
	var enregistre: bool = cas.BOSS in cas.Partie.lire_json(chemin).vues
	print("Découverte ", cas.BOSS, " chez A : visible=", visible, " enregistrée=", enregistre)
	cas.verifier(visible and enregistre, "tricopaga retrouvé chez A")
