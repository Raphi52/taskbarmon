## Bureau caché : Godot --path <jeu> -s res://tests/interface/pilote_bande.gd -- --sans-steam essai1
## Sous %TEMP%/Mon-bande-essai1 : écrire dans ordre.txt « identifiant état », attendre identifiant.json.
## États : combat, recolte, boss, capture, sauvage, amis, photo, figer, animer, fin. Un même nom retrouve la partie.
## Panneau déjà ouvert : reglages, aventure, village, deux, grand, masquer, fr, en, zh_CN, fermer.
## duels : un passage joué d'un coup (il frappe le boss de la semaine), puis Mon équipe → Duels sur le boss ; duel : le
## dernier duel de la même page.
## Ces boutons sont activés par leur signal : le bureau caché n'a pas de curseur dans la sous-fenêtre.
## La fenêtre et ses contrôles reçoivent les messages Windows normalement. Seule l'horloge de
## la partie est manuelle pour pouvoir photographier une rencontre au même instant.
extends SceneTree

var dossier: String
var bande: Node
var jeu: Node
var interface: Node
var dernier := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--sans-steam" or not args[1].is_valid_identifier() or OS.get_environment("TEMP").is_empty():
		quit(2)
		return
	dossier = OS.get_environment("TEMP").path_join("Mon-bande-" + args[1])
	DirAccess.make_dir_recursive_absolute(dossier)
	ProjectSettings.set_setting("taskbar_mon/sauvegarde", dossier.path_join("partie.json"))
	ProjectSettings.set_setting("taskbar_mon/sans_steam", true)
	_demarrer.call_deferred()


func _demarrer() -> void:
	var fichier := dossier.path_join("ordre.txt")
	# Une relance ne doit pas rejouer le dernier clic ou l'ordre de fermeture.
	if FileAccess.file_exists(fichier):
		dernier = FileAccess.get_file_as_string(fichier).get_slice(" ", 0)
	bande = load("res://scenes/bande.tscn").instantiate()
	root.add_child(bande)
	root.window_input.connect(_trace_souris)
	jeu = bande.get_node("Jeu")
	interface = bande.get_node("Interface")
	jeu.facteur_temps = 0.0
	if not FileAccess.file_exists(dossier.path_join("partie.json")):
		interface.reglages.langue = "fr"
		interface.reglages.appliquer()
		for seconde: int in 600:
			if not jeu.partie.aventure.boss_vaincus.is_empty():
				break
			jeu.partie.avancer(1.0, true)
		if jeu.partie.aventure.boss_vaincus.is_empty() or not jeu.partie.choisir_aventuriers([1, 2, 3]):
			push_error("Première capture ou trio refusé")
			quit(3)
			return
		jeu.enregistrer()
	await _photo("depart")
	while true:
		await create_timer(0.1).timeout
		if not FileAccess.file_exists(fichier):
			continue
		var ordre := FileAccess.get_file_as_string(fichier).strip_edges().split(" ")
		if ordre.size() != 2 or not ordre[0].is_valid_identifier() or ordre[0] == dernier:
			continue
		dernier = ordre[0]
		match ordre[1]:
			"fin":
				quit()
				return
			"combat", "recolte", "boss", "capture":
				var a = jeu.partie.aventure
				# Laisser se terminer le bilan précédent, y compris si on demande une seconde capture.
				jeu.partie.avancer(float(a.repos), true)
				if not a.rejouer(2):
					quit(4)
					return
				var cible: int = {"combat": 0, "recolte": 1, "boss": 4, "capture": 5}[ordre[1]]
				for seconde: int in 300:
					if (cible == 5 and a.repos > 0) or (a.niveau == 2 and a.etape == cible and a.repos == 0):
						break
					jeu.partie.avancer(1.0, true)
				if (cible == 5 and a.repos == 0) or (cible != 5 and (a.niveau != 2 or a.etape != cible)):
					quit(5)
					return
				jeu.partie.avancer(1.0, true)
			"sauvage":
				jeu.partie.sauvage_apparue.emit({"espece": "ornisoc", "niveau": 3})
			"amis":
				jeu.croisement.commencer_passage()
			"duels":
				var c = jeu.croisement
				if c.phase == c.Phase.ATTENTE and c.commencer_passage():
					c._commencer_duel()
					while c.phase == c.Phase.DUEL:
						c.avancer(1.0)
				if not interface.panneau_ouvert():
					interface.ouvrir_panneau()
					await process_frame
				var p = interface.panneau()
				p.montrer_onglet(p.Onglet.EQUIPE, true)
				p._ouvrir_duels()
				p.duels._choisir_boss()
			"duel":
				var p = interface.panneau()
				if p == null or p.duels == null or not p.duels.visible or p.duels.partie.duels.entrees.is_empty():
					quit(6)
					return
				p.duels._choisir(0)
			"figer", "animer":
				# Comparer la région Win32 et le PNG de la même image, même en grand format.
				paused = ordre[1] == "figer"
			"photo":
				pass
			_:
				if not _commande_panneau(ordre[1]):
					quit(6)
					return
		await _photo(dernier)


func _commande_panneau(action: String) -> bool:
	if not interface.panneau_ouvert():
		return false
	var p = interface.panneau()
	if action == "fermer":
		p._fermer.pressed.emit()
	elif action == "reglages":
		p._boutons_onglets[p.Onglet.REGLAGES].pressed.emit()
	elif p.onglet != p.Onglet.REGLAGES:
		return false
	elif action in p.Reglages.VUES:
		p._vues[p.Reglages.VUES.find(action)].pressed.emit()
	elif action == "masquer":
		p._case_masquer.button_pressed = not p._case_masquer.button_pressed
	elif action in p._boutons_langues:
		p._boutons_langues[action].pressed.emit()
	else:
		return false
	print("Bouton Godot ", action)
	return true


func _trace_souris(evenement: InputEvent) -> void:
	if evenement is InputEventMouse:
		print("Souris ", evenement)


func _photo(nom: String) -> void:
	await process_frame
	await process_frame
	bande.queue_redraw()
	await RenderingServer.frame_post_draw
	var chemin := dossier.path_join(nom)
	var a = jeu.partie.aventure
	var etat := {"pid": OS.get_process_id(), "hwnd": DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE),
		"position": str(root.position), "taille": str(root.size), "utile": str(DisplayServer.screen_get_usable_rect()),
		"dpi": DisplayServer.screen_get_dpi(), "capture": a.boss_vaincus, "equipe": jeu.partie.aventuriers,
		"niveau": a.niveau, "etape": a.etape, "type": a.cible.type, "gain": a.dernier_gain,
		"patte": str(interface.centre_du_bouton()), "clics": jeu._derniers_coups, "membres": {}}
	for uid: int in jeu.affichage.heros:
		var v = jeu.affichage.heros[uid]
		etat.membres[uid] = [v.espece_id, str(v.global_position), v.is_visible_in_tree()]
	if interface.panneau_ouvert():
		var fenetre: Window = interface.fenetre_panneau()
		etat.panneau = [str(fenetre.position), str(fenetre.size), DisplayServer.window_get_native_handle(
			DisplayServer.WINDOW_HANDLE, fenetre.get_window_id())]
		if fenetre.get_texture().get_image().save_png(chemin + "-panneau.png") != OK:
			quit(7)
			return
	if root.get_texture().get_image().save_png(chemin + ".png") != OK:
		quit(8)
		return
	var sortie := FileAccess.open(chemin + ".json", FileAccess.WRITE)
	sortie.store_line(JSON.stringify(etat))
	sortie.close()
	print(nom, " ", etat)
