## Les langues du jeu (AGENTS.md, Langues) : anglais, chinois simplifié, français dès la sortie.
##
## Textes de l'interface : traductions de Godot, tirées de traductions/interface.csv (une colonne par langue ; Godot
## en fait les fichiers interface.<code>.translation à l'import). Noms des espèces : donnees/especes.json
## (noms et noms_stade2, clés en / fr / zh). Police : assets/polices (Noto Sans SC, licence SIL OFL 1.1), qui a les
## glyphes des trois langues. tests/interface/test_traductions.gd refuse une clé ou un glyphe manquant.
extends RefCounted

## Codes des langues proposées, dans l'ordre du sélecteur. Ce sont les colonnes de traductions/interface.csv.
const CODES: Array[String] = ["en", "zh_CN", "fr"]
## Nom de chaque langue dans SA langue (jamais traduit : un joueur doit reconnaître la sienne).
const NOMS_NATIFS := {"en": "English", "zh_CN": "简体中文", "fr": "Français"}
const MODELE_TRADUCTION := "res://traductions/interface.%s.translation"
const CHEMIN_POLICE := "res://assets/polices/NotoSansSC-Regular.otf"
## Clé de traduction de chaque métier (donnees/especes.json, metiers) et de chaque ressource (equilibrage.json).
const CLES_METIERS := {"mine": "METIER_MINE", "ferme": "METIER_FERME", "atelier": "METIER_ATELIER",
	"cuisine": "METIER_CUISINE"}
const CLES_RESSOURCES := {"minerai": "RESSOURCE_MINERAI", "recolte": "RESSOURCE_RECOLTE", "outils": "RESSOURCE_OUTILS",
	"plats": "RESSOURCE_PLATS"}

static var _chargees: bool = false


## Donne les trois traductions au moteur (une seule fois). Sans elles, tr() rendrait la clé.
static func charger_traductions() -> void:
	if _chargees:
		return
	for code: String in CODES:
		var traduction: Translation = load(MODELE_TRADUCTION % code) as Translation
		if traduction == null:
			push_error("Traduction absente : %s (lancer l'import de Godot)" % (MODELE_TRADUCTION % code))
			continue
		TranslationServer.add_translation(traduction)
	_chargees = true


## Langue proposée au premier lancement : celle de Windows si le jeu la parle, sinon l'anglais.
static func langue_du_systeme() -> String:
	return code_proche(OS.get_locale())


## Code du jeu le plus proche d'une langue quelconque (« fr_BE » → fr, « zh_Hans_CN » → zh_CN, autre → en).
static func code_proche(locale: String) -> String:
	var langue: String = locale.get_slice("_", 0).get_slice("-", 0).to_lower()
	match langue:
		"fr":
			return "fr"
		"zh":
			# Chinois traditionnel (Taïwan, Hong Kong) : pas encore traduit, l'anglais d'ici là.
			var reste: String = locale.to_lower()
			return "en" if reste.contains("hant") or reste.contains("tw") or reste.contains("hk") else "zh_CN"
	return "en"


## Change la langue de tout le jeu ; les contrôles se retraduisent seuls (NOTIFICATION_TRANSLATION_CHANGED).
static func choisir(code: String) -> void:
	charger_traductions()
	TranslationServer.set_locale(code if CODES.has(code) else "en")


## Clé des noms dans donnees/especes.json pour la langue en cours : en, fr ou zh.
static func cle_des_noms() -> String:
	var langue: String = TranslationServer.get_locale().get_slice("_", 0)
	return langue if langue in ["en", "fr", "zh"] else "en"


## Nom d'une espèce (fiche de especes.json) dans la langue en cours, au stade donné ; l'anglais s'il manque.
static func nom_espece(fiche: Dictionary, stade: int = 1) -> String:
	var noms: Dictionary = fiche.get("noms_stade2" if stade == 2 else "noms", {})
	if stade == 2 and noms.is_empty():
		noms = fiche.get("noms", {})
	var nom: String = str(noms.get(cle_des_noms(), noms.get("en", "")))
	return nom if nom != "" else str(fiche.get("id", "?"))


## Nom du métier traduit (« mine » → Mineur…).
static func metier(metier_id: String) -> String:
	return str(TranslationServer.translate(CLES_METIERS.get(metier_id, metier_id)))


static func ressource(ressource_id: String) -> String:
	return str(TranslationServer.translate(CLES_RESSOURCES.get(ressource_id, ressource_id)))


## Seuls les anciens reçus n'ont que la variation du compteur entier.
static func recu(id: String, butin: Dictionary) -> String:
	return gain(id, butin.credite if butin.has("credite") else butin.quantite)


static func gain(id: String, quantite: float) -> String:
	var unite := ressource(id)
	if quantite == 0:
		return texte("GAIN_PLEIN", [unite])
	if quantite == 1 and id in ["outils", "plats", "recolte"]:
		unite = texte({"outils": "GAIN_OUTIL", "plats": "GAIN_PLAT", "recolte": "GAIN_RECOLTE"}[id])
	# Le %d des traductions tronquerait le crédit. Même écriture que dans Aventure.
	return texte("GAIN_RECU").replace("%d", "%s") % [str(quantite).trim_suffix(".0"), unite]


## Texte traduit d'une clé, avec ses valeurs (« COLLECTION_VUES », [3, 10] → « Vues : 3/10 »).
static func texte(cle: String, valeurs: Array = []) -> String:
	var modele: String = str(TranslationServer.translate(cle))
	return modele % valeurs if not valeurs.is_empty() else modele
