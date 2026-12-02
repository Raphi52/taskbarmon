## Réglages du joueur (panneau, onglet Réglages) : son, bande masquée, langue. Écrits dans reglages.cfg, à côté de la
## partie (user://, ou user://tests/ quand le banc déplace la sauvegarde). Le démarrage avec Windows n'est pas
## gardé ici : c'est le registre de Windows qui fait foi (scripts/interface/demarrage_windows.gd).
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")

const FICHIER := "reglages.cfg"
const SECTION := "joueur"

## Son coupé par défaut : un jeu de fond ne fait pas de bruit sans qu'on le demande.
var son: bool = false
## Bande masquée : créatures, postes et couveuse cachés (le jeu continue) ; seul le bouton du panneau reste.
var bande_masquee: bool = false
## Code de langue (Langues.CODES) ; au premier lancement, celle de Windows.
var langue: String = Langues.langue_du_systeme()


## Relit les réglages ; un fichier absent ou illisible laisse les valeurs par défaut.
func charger(chemin: String) -> void:
	var fichier := ConfigFile.new()
	if chemin == "" or fichier.load(chemin) != OK:
		return
	son = bool(fichier.get_value(SECTION, "son", son))
	bande_masquee = bool(fichier.get_value(SECTION, "bande_masquee", bande_masquee))
	var code: String = str(fichier.get_value(SECTION, "langue", langue))
	langue = code if Langues.CODES.has(code) else langue


## Écrit les réglages ; chemin vide (mode démo) : rien n'est écrit.
func enregistrer(chemin: String) -> bool:
	if chemin == "":
		return false
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var fichier := ConfigFile.new()
	fichier.set_value(SECTION, "son", son)
	fichier.set_value(SECTION, "bande_masquee", bande_masquee)
	fichier.set_value(SECTION, "langue", langue)
	return fichier.save(chemin) == OK


## Applique le son et la langue au moteur (la bande masquée, c'est scripts/interface/interface.gd qui la fait).
func appliquer() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), not son)
	Langues.choisir(langue)
