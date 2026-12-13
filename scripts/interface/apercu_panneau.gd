## Aperçu du panneau seul, pour ses captures (AGENTS.md : une modification d'écran se prouve par une capture lue).
## La fenêtre montre le panneau sur un fond de bureau, dans la langue demandée, avec une partie de démonstration :
## des espèces obtenues, une vue en liberté, une inconnue, deux rares. Rien n'est lu ni écrit sur le disque.
##
## Le bureau caché ne lit pas le dessin de Godot : l'image vient du moteur lui-même (--write-movie). Exemple :
##   Godot_console.exe --path <dépôt> --resolution 520x400 --write-movie <dossier>\image.png --fixed-fps 15
##     --quit-after 12 res://scenes/interface/apercu_panneau.tscn -- --langue zh_CN --onglet collection
extends Control

const Langues := preload("res://scripts/interface/langues.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")

const ONGLETS := {"collection": Panneau.Onglet.COLLECTION, "ressources": Panneau.Onglet.RESSOURCES,
	"reglages": Panneau.Onglet.REGLAGES}


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var langue: String = _option(arguments, "--langue", "en")
	var onglet: String = _option(arguments, "--onglet", "collection")
	var fond := ColorRect.new()
	fond.color = Color("6f8fb8")
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var reglages: Reglages = Reglages.new()
	reglages.langue = langue
	Langues.choisir(langue)
	var partie: Partie = _partie_de_demo()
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
	panneau.montrer_onglet(ONGLETS.get(onglet, Panneau.Onglet.COLLECTION))
	print("Aperçu du panneau : langue %s, onglet %s." % [TranslationServer.get_locale(), onglet])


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
	for espece: Variant in demo.get("especes", []):
		partie.ajouter_creature(str(espece), 1 + partie.hasard.randi_range(0, 4), 0, "depart")
	partie.ajouter_rare("capioche", 2)
	partie.ajouter_rare("bouloche", 1)
	for nom: String in (demo.get("ressources", {}) as Dictionary):
		partie.ressources[nom] = float(demo["ressources"][nom])
	partie.oeuf = {"espece": "tricopaga", "avancement": 0.9 * 3600.0, "duree": 3600.0}
	return partie
