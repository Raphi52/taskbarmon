## Réglages du joueur (panneau, onglet Réglages) : son, bande masquée, langue. Écrits dans reglages.cfg, à côté de la
## partie (user://, ou user://tests/ quand le banc déplace la sauvegarde). Le démarrage avec Windows n'est pas
## gardé ici : c'est le registre de Windows qui fait foi (scripts/interface/demarrage_windows.gd).
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")

const FICHIER := "reglages.cfg"
const SECTION := "joueur"
const VUES := ["aventure", "village", "deux", "grand"]
const LARGEUR_MIN := 320
const LARGEUR_DEFAUT := 365
const VOLUME_DEFAUT := 60

var vue := "aventure"
## La poignée peut aussi être ramenée exactement à 365 px. Seule la largeur
## initiale peut s'adapter à l'espace entre les boutons de Windows.
var largeur_manuelle := false
var largeur := LARGEUR_DEFAUT:
	set(valeur):
		largeur = valeur
		largeur_manuelle = true
## En pixels depuis le bord utile, indépendant de l'origine du bureau virtuel.
var decalage := 0
var au_dessus := false
## Vide tant que le joueur n'a pas choisi de bâtiment à suivre.
var objectif := ""

## Son coupé par défaut : un jeu de fond ne fait pas de bruit sans qu'on le demande.
var son: bool = false
## Volume audio doux par défaut (0 à 100 %), respectueux d'un jeu posé sur le bureau.
var volume_son: int = VOLUME_DEFAUT:
	set(valeur):
		volume_son = clampi(valeur, 0, 100)
## Bande masquée : créatures, postes et couveuse cachés (le jeu continue) ; seul le bouton du panneau reste.
var bande_masquee: bool = false
## Bandes, éclairs blancs et secousses des attaques spéciales d'Aventure. Les couper laisse les élans et les chiffres.
var flashs: bool = true
## Anglais par défaut à la construction ; au premier lancement normal sans reglages.cfg, détecté (Steam puis OS).
var langue: String = Langues.PAR_DEFAUT


## Relit les réglages ; un fichier absent ou illisible laisse les valeurs par défaut.
## Si `detecter_langue` est vrai et qu'aucun fichier n'existe encore, détecte Steam puis OS.get_locale().
func charger(chemin: String, detecter_langue: bool = false, langue_client_steam: String = "",
		locale_systeme: String = "") -> void:
	var fichier := ConfigFile.new()
	if chemin == "" or fichier.load(chemin) != OK:
		if detecter_langue and chemin != "" and not FileAccess.file_exists(chemin):
			var source_steam := langue_client_steam if not langue_client_steam.is_empty() else Langues.langue_steam()
			langue = Langues.detecter(source_steam, locale_systeme)
		return
	son = bool(fichier.get_value(SECTION, "son", son))
	volume_son = clampi(int(fichier.get_value(SECTION, "volume_son", volume_son)), 0, 100)
	bande_masquee = bool(fichier.get_value(SECTION, "bande_masquee", bande_masquee))
	flashs = bool(fichier.get_value(SECTION, "flashs", flashs))
	var code: String = str(fichier.get_value(SECTION, "langue", langue))
	langue = code if Langues.CODES.has(code) else langue
	var choix := str(fichier.get_value(SECTION, "vue", vue))
	vue = choix if choix in VUES else "aventure"
	largeur = maxi(LARGEUR_MIN, str(fichier.get_value(SECTION, "largeur", largeur)).to_int())
	# Les anciens fichiers écrivaient toujours la largeur, même sans redimensionnement.
	largeur_manuelle = largeur != LARGEUR_DEFAUT or fichier.get_value(SECTION, "largeur_manuelle", false) == true
	decalage = maxi(0, str(fichier.get_value(SECTION, "decalage", decalage)).to_int())
	au_dessus = fichier.get_value(SECTION, "au_dessus", false) == true
	objectif = str(fichier.get_value(SECTION, "objectif", ""))


## Écrit les réglages ; chemin vide (mode démo) : rien n'est écrit.
func enregistrer(chemin: String) -> bool:
	if chemin == "":
		return false
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var fichier := ConfigFile.new()
	fichier.set_value(SECTION, "son", son)
	fichier.set_value(SECTION, "volume_son", volume_son)
	fichier.set_value(SECTION, "bande_masquee", bande_masquee)
	fichier.set_value(SECTION, "flashs", flashs)
	fichier.set_value(SECTION, "langue", langue)
	fichier.set_value(SECTION, "vue", vue)
	fichier.set_value(SECTION, "largeur", largeur)
	fichier.set_value(SECTION, "largeur_manuelle", largeur_manuelle)
	fichier.set_value(SECTION, "decalage", decalage)
	fichier.set_value(SECTION, "au_dessus", au_dessus)
	fichier.set_value(SECTION, "objectif", objectif)
	return fichier.save(chemin) == OK


## Applique le son, son volume et la langue au moteur (la bande masquée, c'est scripts/interface/interface.gd qui la fait).
func appliquer() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(bus, not son or volume_son <= 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(float(maxi(1, volume_son)) / 100.0))
	Langues.choisir(langue)
