## Aperçu du panneau seul, pour ses captures (AGENTS.md : une modification d'écran se prouve par une capture lue).
## La fenêtre montre le panneau sur un fond de bureau, dans la langue demandée, avec une partie de démonstration :
## des espèces obtenues, une vue en liberté, une inconnue, deux rares. La partie du joueur n'est ni lue ni écrite.
## Seul le moteur écrit son journal : sans --log-file, il le range dans user://logs/, où Godot ne garde que 5 journaux
## pour tout le projet. Toujours passer --log-file <dossier>/godot.log, hors du dossier du joueur.
##
## Pour une capture, utiliser une copie de travail sans override.cfg. Le film garde la taille de la bande
## même avec --resolution. Dans cette copie, créer un override.cfg temporaire pour le panneau
## (1200 × 602 avec 26 px de marge de chaque côté), puis le retirer après la capture.
## [display]
## window/size/viewport_width=1252
## window/size/viewport_height=654
##
## Godot_console.exe --path <dépôt> --log-file <dossier>/godot.log --write-movie <dossier>/image.png --fixed-fps 15 --quit-after 6
##     res://scenes/interface/apercu_panneau.tscn -- --sans-steam --langue fr --onglet collection
## Remplacer « --onglet collection » par « --infobulle » pour voir une commune, une rare au stade 2 et une sauvage.
##
## « --debut 36 » remplace la partie de démonstration par une partie neuve jouée 36 secondes sans clic : les premiers
## onglets, la pancarte (scripts/jeu/onglets.gd). « --png <fichier> » photographie le panneau seul puis ferme : ni
## override.cfg ni film, à lancer sur un bureau caché.
##
## Avec --png, « --onglet » et « --langue » acceptent une liste (« collection,village ») ou « tout » : une image par vue
## et par langue, en un lancement. <dossier>/page.png donne alors <dossier>/page-<onglet>-<langue>.png.
## Tous les écrans dans les trois langues : --onglet tout --langue tout --png <dossier>/page.png
##
## « --niveaux 5 » met les quatre bâtiments du village à ce niveau ; avec « --peupler », chaque poste est plein.
## « --survol mine » vise ce bâtiment comme sous la souris ; « --ameliorer mine » le photographie en pleine fête.
##
## « --rare capioche:2 » ouvre la découverte d'une rare ; avec « --carte », la photo est l'image à partager.
## « --surnom Rex » nomme tous les Mons ; avec « --nommer », le champ du petit nom est ouvert dans la fiche.
extends Control

const Langues := preload("res://scripts/interface/langues.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Infobulle := preload("res://scripts/interface/infobulle.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const RevelationRare := preload("res://scripts/interface/revelation_rare.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")
## Les écrans qui s'ouvrent d'un clic depuis un onglet. « menu » : le menu d'un Mon au travail, ouvert au Village.
const ECRANS: Array[String] = ["fiche", "competences", "menu", "duels", "carnet", "succes", "guide", "licences"]


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var langues := liste(_option(arguments, "--langue", "en"), Langues.CODES)
	var onglets := liste(_option(arguments, "--onglet", "aventure"), noms_des_vues())
	var png := _option(arguments, "--png", "")
	var debut := int(_option(arguments, "--debut", "-1"))
	var fond := ColorRect.new()
	fond.color = Color("6f8fb8")
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	if arguments.has("--infobulle"):
		Langues.choisir(langues[0])
		_montrer_infobulles(_partie_de_demo() if debut < 0 else _partie_neuve(debut))
		return
	var erreur := erreur_de_demande(onglets, langues, png)
	if not erreur.is_empty():
		printerr(erreur)
		get_tree().quit(1)
		return
	if png.is_empty():
		var panneau := _panneau(langues[0], debut)
		panneau.position = Vector2(26.0, 26.0)
		add_child(panneau)
		montrer_vue(panneau, onglets[0])
		_annoncer(onglets[0])
		return
	# En mode économe, une page immobile n'est plus redessinée : la photo n'arriverait jamais.
	OS.low_processor_usage_mode = false
	var plusieurs := onglets.size() * langues.size() > 1
	for langue: String in langues:
		for onglet: String in onglets:
			var echec := await _photographier(langue, onglet, debut, fichier_de_vue(png, onglet, langue) if plusieurs else png)
			if echec != OK:
				printerr("Image non écrite : onglet %s, langue %s (erreur %d)." % [onglet, langue, echec])
				get_tree().quit(1)
				return
	get_tree().quit(0)


## Un panneau et une partie neufs à chaque vue : l'image est celle d'un lancement pour cette seule vue.
func _photographier(langue: String, onglet: String, debut: int, png: String) -> Error:
	var panneau := _panneau(langue, debut)
	var cadre := SubViewport.new()
	cadre.size = Panneau.TAILLE
	cadre.transparent_bg = true
	cadre.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(cadre)
	cadre.add_child(panneau)
	montrer_vue(panneau, onglet)
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.has("--nommer"):
		panneau.fiche_mon.detaillee.renommer.pressed.emit()
	var rare := _option(arguments, "--rare", "")
	if not rare.is_empty():
		var decouverte := RevelationRare.Decouverte.new()
		decouverte.espece = rare.get_slice(":", 0)
		decouverte.variante = int(rare.get_slice(":", 1))
		panneau.reveler(decouverte)
		if arguments.has("--carte"):
			cadre.queue_free()
			cadre = panneau.revelation.composer_carte()
			add_child(cadre)
	_preparer_village(panneau, arguments)
	_annoncer(onglet)
	# Assez d'images pour que la pancarte soit descendue.
	await get_tree().create_timer(float(_option(arguments, "--attente", "1.5"))).timeout
	var ameliore := _option(arguments, "--ameliorer", "")
	if not ameliore.is_empty():
		panneau.fiche_mon.village._ameliorer(ameliore)
		await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var echec := cadre.get_texture().get_image().save_png(png)
	cadre.queue_free()
	await cadre.tree_exited
	return echec


## Un village de démonstration à un autre moment de la partie, pour relire les trois apparences de chaque bâtiment.
static func _preparer_village(panneau: Panneau, arguments: PackedStringArray) -> void:
	var partie := panneau.partie
	var niveau := int(_option(arguments, "--niveaux", "0"))
	var especes: Array = partie.especes.keys()
	for poste: Dictionary in partie.postes():
		if niveau > 0:
			partie.village.niveaux[poste.id] = clampi(niveau, 1, partie.village.niveau_max())
		if arguments.has("--ameliorer"):
			partie.ressources[poste.ressource] = partie.plafond_ressource(poste.ressource)
		if arguments.has("--peupler"):
			while partie.creatures.filter(func(c: Dictionary) -> bool: return c.poste == poste.id).size() < partie.village.places(poste.id):
				partie.deplacer(partie.ajouter_creature(especes.pop_front(), 12, 0, "capture").uid, poste.id)
	if arguments.has("--niveaux") or arguments.has("--peupler"):
		panneau.rafraichir()
	var survol := _option(arguments, "--survol", "")
	if not survol.is_empty():
		panneau.fiche_mon.village._previsualiser(survol)


func _panneau(langue: String, debut: int) -> Panneau:
	var reglages: Reglages = Reglages.new()
	reglages.langue = langue
	Langues.choisir(langue)
	var partie: Partie = _partie_de_demo() if debut < 0 else _partie_neuve(debut)
	var petit_nom := _option(OS.get_cmdline_user_args(), "--surnom", "")
	for c: Dictionary in partie.creatures:
		partie.surnommer(c.uid, petit_nom)
	var collection: Collection = Collection.new()
	collection.suivre(partie)
	if debut < 0:
		collection.noter_vue("ornisoc")
	# Démarrage avec Windows : un registre imaginaire, jamais celui du poste.
	var demarrage: DemarrageWindows = DemarrageWindows.new()
	demarrage.executeur = func(_arguments: PackedStringArray) -> int: return 1
	var panneau: Panneau = Panneau.new()
	panneau.preparer(partie, collection, reglages, demarrage)
	return panneau


func _annoncer(onglet: String) -> void:
	print("Aperçu du panneau : langue %s, onglet %s." % [TranslationServer.get_locale(), onglet])


## « a,b » donne a puis b, chacun une fois ; « tout » donne toutes les valeurs connues.
static func liste(demande: String, toutes: Array[String]) -> Array[String]:
	if demande == "tout":
		return toutes.duplicate()
	var valeurs: Array[String] = []
	for valeur: String in demande.split(",", false):
		if not valeurs.has(valeur.strip_edges()):
			valeurs.append(valeur.strip_edges())
	return valeurs


## Chaque page une fois : « stats » est la collection, « expedition » s'ouvre sur la préparation et « aventure » sur le direct.
static func noms_des_vues() -> Array[String]:
	var noms: Array[String] = ["aventure"]
	for nom: String in Panneau.Onglet.keys() + Panneau.Vue.keys():
		if nom != "STATS":
			noms.append(nom.to_lower())
	noms.append_array(ECRANS)
	return noms


## Vide si tout peut être montré : une faute de frappe se dit avant la première image, pas au milieu de la série.
static func erreur_de_demande(onglets: Array[String], langues: Array[String], png: String) -> String:
	if onglets.is_empty() or langues.is_empty():
		return "Il faut au moins un onglet et une langue."
	for onglet: String in onglets:
		if onglet != "stats" and not noms_des_vues().has(onglet.to_lower()):
			return "Onglet inconnu : %s" % onglet
	for langue: String in langues:
		if not Langues.CODES.has(langue):
			return "Langue inconnue : %s (attendues : %s)" % [langue, ", ".join(Langues.CODES)]
	if png.is_empty() and onglets.size() * langues.size() > 1:
		return "Plusieurs vues demandées : ajouter --png <dossier>/page.png."
	return ""


static func fichier_de_vue(png: String, onglet: String, langue: String) -> String:
	return "%s-%s-%s.%s" % [png.get_basename(), onglet, langue, png.get_extension()]


static func _partie_neuve(secondes: int) -> Partie:
	var partie := Partie.new()
	partie.hasard.seed = 13
	partie.hasard_butin.seed = 13
	partie.nouvelle()
	partie.onglets.debuter()
	partie.avancer(secondes, true)
	return partie


## Le direct et la préparation partagent l'onglet Expédition, « combinateur » et « nurserie » l'onglet Collection.
static func montrer_vue(panneau: Panneau, nom: String) -> bool:
	if nom == "aventure":
		panneau.montrer_onglet(Panneau.Onglet.EXPEDITION, true)
	elif nom in ECRANS:
		_montrer_ecran(panneau, nom)
	elif Panneau.Onglet.has(nom.to_upper()):
		panneau.montrer_onglet(Panneau.Onglet[nom.to_upper()])
	elif Panneau.Vue.has(nom.to_upper()):
		panneau.montrer_collection(Panneau.Vue[nom.to_upper()])
	else:
		return false
	return true


static func _montrer_ecran(panneau: Panneau, nom: String) -> void:
	match nom:
		"fiche", "competences":
			panneau.ouvrir_fiche(panneau.partie.aventuriers[0], nom == "competences")
		"menu":
			panneau.montrer_onglet(Panneau.Onglet.VILLAGE)
			var travail := panneau.partie.creatures.filter(func(c: Dictionary) -> bool: return c.poste != "")
			panneau.fiche_mon.ouvrir_menu(travail[0].uid)
			# Le conteneur n'a pas encore posé les Mons : le menu rejoint le sien à l'image suivante.
			panneau.get_tree().process_frame.connect(panneau.fiche_mon._suivre_menu, CONNECT_ONE_SHOT)
		"duels":
			panneau.montrer_onglet(Panneau.Onglet.EQUIPE)
			panneau._ouvrir_duels()
		"carnet", "succes":
			panneau._ouvrir_carnet(0)
			if nom == "succes":
				panneau.expedition.ouvrir_succes()
		"guide":
			panneau.montrer_onglet(Panneau.Onglet.COLLECTION)
			panneau._basculer_guide()
		"licences":
			panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
			panneau._basculer_licences()


## Trois infobulles côte à côte, telles que scripts/interface/interface.gd les montre au survol d'une créature.
func _montrer_infobulles(partie: Partie) -> void:
	# [espèce, niveau, stade, variante, sauvage]
	var cas: Array = [["patatou", 3, 1, 0, false], ["capioche", 7, 2, 2, false], ["ornisoc", 3, 1, 0, true]]
	var x: float = 16.0
	for c: Array in cas:
		var infobulle: Infobulle = Infobulle.new()
		add_child(infobulle)
		infobulle.montrer(partie.especes[c[0]], c[1], c[2], c[3], c[4])
		infobulle.position = Vector2(x, 16.0)
		x += infobulle.get_combined_minimum_size().x + 16.0
	print("Aperçu des infobulles : langue %s." % TranslationServer.get_locale())


static func _option(arguments: PackedStringArray, nom: String, defaut: String) -> String:
	var i: int = arguments.find(nom)
	return arguments[i + 1] if i >= 0 and i + 1 < arguments.size() else defaut


## L'équipe du mode démo (donnees/equilibrage.json, demo), deux rares et un œuf presque prêt.
static func _partie_de_demo() -> Partie:
	var partie: Partie = Partie.new()
	partie.demonstration = true
	var demo: Dictionary = partie.reglages.get("demo", {})
	partie.hasard.seed = int(demo.get("graine", 1))
	partie.nouvelle()
	partie.creatures.clear()
	partie.aventuriers.clear()
	for espece: Variant in demo.get("especes", []):
		partie.ajouter_creature(str(espece), 1 + partie.hasard.randi_range(0, 4), 0, "depart")
	partie.ajouter_rare("capioche", 2)
	partie.ajouter_rare("bouloche", 1)
	partie._equipe_initiale()
	for nom: String in (demo.get("ressources", {}) as Dictionary):
		partie.ressources[nom] = float(demo["ressources"][nom])
	_garnir_le_sac(partie)
	_jouer_des_duels(partie)
	partie.oeuf = {"espece": "tricopaga", "avancement": 0.9 * 3600.0, "duree": 3600.0}
	return partie


## Les équipes d'exemple du jeu sans Steam.
static func _jouer_des_duels(partie: Partie) -> void:
	var regles: Dictionary = Partie.lire_json("res://donnees/croisement.json")
	var equipe: Array = Partie.JournalDuels.Equipe.resumer(partie.creatures)
	var niveau := partie._niveau_evolution()
	for exemple: Dictionary in regles.exemples:
		var resultat: Dictionary = Partie.JournalDuels.Duel.jouer(equipe, exemple.equipe, regles.duel, niveau)
		partie.duels.enregistrer(exemple.nom, equipe, exemple.equipe, niveau, resultat, {"recolte": 0.25})


## Toutes les qualités, des piles prêtes à fusionner, un cadenas, des pièces portées et deux commandes en cours.
static func _garnir_le_sac(partie: Partie) -> void:
	var lot := [["brassard", 0, 4], ["casque", 0, 2], ["panier", 0, 3], ["toque", 0, 1], ["arrosoir", 0, 5],
		["maillet", 1, 2], ["plastron", 1, 1], ["champignon", 1, 3], ["gants", 2, 1], ["tablier", 2, 1],
		["cuirasse", 3, 1], ["bourgeon", 4, 1], ["casque", 2, 1], ["maillet", 3, 1], ["brassard", 1, 1]]
	var numero := 1
	for ligne: Array in lot:
		for i: int in ligne[2]:
			partie.atelier._livrer(numero, ligne[0], ligne[1])
			numero += 1
	partie.atelier._prochain_id = numero
	var uids: Array = partie.creatures.map(func(c: Dictionary) -> int: return c.uid)
	partie.equiper(uids[0], partie.pieces_libres("tete")[0])
	partie.equiper(uids[1], numero - 2)
	partie.equiper(uids[2], numero - 1)
	# Une tenue complète sur le premier Mon, pour lire les six emplacements d'un coup.
	for modele: Array in [["plastron", 1], ["maillet", 2], ["grelot", 3], ["cape", 4], ["bottes", 0]]:
		partie.atelier._livrer(numero, modele[0], modele[1])
		partie.equiper(uids[0], numero)
		numero += 1
	for recette: String in ["foulard", "ailes", "patins"]:
		partie.atelier._livrer(numero, recette, 1)
		numero += 1
	partie.atelier._prochain_id = numero
	partie.verrouiller([partie.pieces_libres("main")[0]] as Array[int], true)
	partie.fabriquer("brassard", 3)
	partie.fabriquer("panier")
	partie.atelier.avancer(7.0)
