## Aperçu du panneau seul, pour ses captures (AGENTS.md : une modification d'écran se prouve par une capture lue).
## La fenêtre montre le panneau sur un fond de bureau, dans la langue demandée, avec une partie de démonstration :
## des espèces obtenues, une vue en liberté, une inconnue, deux rares. Rien n'est lu ni écrit sur le disque.
##
## Pour une capture, utiliser une copie de travail sans override.cfg. Le film garde la taille de la bande
## même avec --resolution. Dans cette copie, créer un override.cfg temporaire pour le panneau
## (1200 × 602 avec 26 px de marge de chaque côté), puis le retirer après la capture.
## [display]
## window/size/viewport_width=1252
## window/size/viewport_height=654
##
## Godot_console.exe --path <dépôt> --write-movie <dossier>/image.png --fixed-fps 15 --quit-after 6
##     res://scenes/interface/apercu_panneau.tscn -- --sans-steam --langue fr --onglet collection
## Remplacer « --onglet collection » par « --infobulle » pour voir une commune, une rare au stade 2 et une sauvage.
extends Control

const Langues := preload("res://scripts/interface/langues.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Infobulle := preload("res://scripts/interface/infobulle.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var langue: String = _option(arguments, "--langue", "en")
	var onglet: String = _option(arguments, "--onglet", "aventure")
	var fond := ColorRect.new()
	fond.color = Color("6f8fb8")
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var reglages: Reglages = Reglages.new()
	reglages.langue = langue
	Langues.choisir(langue)
	var partie: Partie = _partie_de_demo()
	if arguments.has("--infobulle"):
		_montrer_infobulles(partie)
		return
	var collection: Collection = Collection.new()
	collection.suivre(partie)
	collection.noter_vue("ornisoc")
	# Démarrage avec Windows : un registre imaginaire, jamais celui du poste.
	var demarrage: DemarrageWindows = DemarrageWindows.new()
	demarrage.executeur = func(_arguments: PackedStringArray) -> int: return 1
	var panneau: Panneau = Panneau.new()
	panneau.preparer(partie, collection, reglages, demarrage)
	panneau.position = Vector2(26.0, 26.0)
	add_child(panneau)
	if not montrer_vue(panneau, onglet):
		printerr("Onglet inconnu : ", onglet)
		get_tree().quit(1)
		return
	print("Aperçu du panneau : langue %s, onglet %s." % [TranslationServer.get_locale(), onglet])


## Le direct et la préparation partagent l'onglet Expédition.
static func montrer_vue(panneau: Panneau, nom: String) -> bool:
	if nom == "aventure":
		panneau.montrer_onglet(Panneau.Onglet.EXPEDITION, true)
	elif Panneau.Onglet.has(nom.to_upper()):
		panneau.montrer_onglet(Panneau.Onglet[nom.to_upper()])
	else:
		return false
	return true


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
	partie.oeuf = {"espece": "tricopaga", "avancement": 0.9 * 3600.0, "duree": 3600.0}
	return partie
