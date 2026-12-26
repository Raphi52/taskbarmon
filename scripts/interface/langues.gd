## Les langues du jeu (AGENTS.md, Langues) : anglais, chinois simplifié, français dès la sortie.
##
## Textes de l'interface : traductions de Godot, tirées de traductions/interface.csv (une colonne par langue ; Godot
## en fait les fichiers interface.<code>.translation à l'import). Noms des espèces : donnees/especes.json
## (noms et noms_stade2, clés en / fr / zh). Police : assets/polices (Noto Sans SC, licence SIL OFL 1.1), qui a les
## glyphes des trois langues. tests/interface/test_traductions.gd refuse une clé ou un glyphe manquant.
extends RefCounted

## Le jeu démarre en anglais jusqu'au choix d'une autre langue dans les réglages.
const PAR_DEFAUT := "en"
## Codes des langues proposées, dans l'ordre du sélecteur. Ce sont les colonnes de traductions/interface.csv.
const CODES: Array[String] = ["en", "zh_CN", "fr"]
## Nom de chaque langue dans SA langue (jamais traduit : un joueur doit reconnaître la sienne).
const NOMS_NATIFS := {"en": "English", "zh_CN": "简体中文", "fr": "Français"}
const MODELE_TRADUCTION := "res://traductions/interface.%s.translation"
const CHEMIN_POLICE := "res://assets/polices/NotoSansSC-Regular.otf"
## Unités comptables du jeu : un stock et un manque s'affichent au centième à partir d'elles.
const Partie := preload("res://scripts/jeu/partie.gd")
## Clé de traduction de chaque métier (donnees/especes.json, metiers) et de chaque ressource (equilibrage.json),
## Essences de biome comprises (donnees/aventure.json, biomes).
const CLES_METIERS := {"mine": "METIER_MINE", "ferme": "METIER_FERME", "atelier": "METIER_ATELIER",
	"cuisine": "METIER_CUISINE"}
const CLES_RESSOURCES := {"minerai": "RESSOURCE_MINERAI", "recolte": "RESSOURCE_RECOLTE", "outils": "RESSOURCE_OUTILS",
	"plats": "RESSOURCE_PLATS", "essence_souterrains": "RESSOURCE_ESSENCE_SOUTERRAINS",
	"essence_rivages": "RESSOURCE_ESSENCE_RIVAGES", "essence_hauteurs": "RESSOURCE_ESSENCE_HAUTEURS"}

static var _chargees: bool = false
## Repère les jetons d'un modèle (« %s », « %d », « %.2f », « %% ») pour retrouver la valeur de chacun.
static var _jetons := RegEx.create_from_string("%[-+ 0#]*[0-9]*(?:\\.[0-9]+)?([a-zA-Z%])")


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


## Change la langue de tout le jeu ; les contrôles se retraduisent seuls (NOTIFICATION_TRANSLATION_CHANGED).
static func choisir(code: String) -> void:
	charger_traductions()
	TranslationServer.set_locale(code if CODES.has(code) else PAR_DEFAUT)


## Convertit un code Steam (english, french, schinese…) ou système (en_US, fr_FR, zh-Hans…)
## vers l'un des codes du jeu (en, fr, zh_CN), ou "" si la langue n'est pas prise en charge.
## Codes API Steamworks : https://partner.steamgames.com/doc/store/localization/languages
static func normaliser(code: String) -> String:
	var brut := code.strip_edges().to_lower().replace("-", "_")
	if brut.is_empty():
		return ""
	match brut:
		"french", "fr":
			return "fr"
		"schinese", "tchinese", "chinese", "zh", "zh_cn", "zh_sg", "zh_hans", "zh_hans_cn", "zh_tw", "zh_hk", "zh_hant":
			return "zh_CN"
		"english", "en":
			return "en"
	var prefixe := brut.get_slice("_", 0)
	if prefixe == "fr":
		return "fr"
	if prefixe == "zh":
		return "zh_CN"
	if prefixe == "en":
		return "en"
	return ""


## Lit la langue Steam si le client est initialisé (ServiceEnLigne branché), sans jamais appeler
## GodotSteam hors session active (évite « Apps class not found »). Un faux client peut être injecté.
static func langue_steam(steam: Object = null) -> String:
	var client: Object = steam
	if client == null:
		if bool(ProjectSettings.get_setting("taskbar_mon/sans_steam", false)):
			return ""
		var arbre := Engine.get_main_loop() as SceneTree
		var service := arbre.root.get_node_or_null(^"ServiceEnLigne") if arbre != null and arbre.root != null else null
		if service == null or (str(service.get("mode")) != "steam" and service.get("_steam") == null):
			return ""
		client = service.get("_steam") as Object
		if client == null and Engine.has_singleton("Steam"):
			client = Engine.get_singleton("Steam")
	if client == null:
		return ""
	var repli := ""
	for methode: String in ["getCurrentGameLanguage", "getSteamUILanguage"]:
		if client.has_method(methode):
			var valeur := str(client.call(methode)).strip_edges()
			if not valeur.is_empty():
				if not normaliser(valeur).is_empty():
					return valeur
				if repli.is_empty():
					repli = valeur
	return repli


## Choisit la langue au premier lancement : Steam d'abord, puis la locale système (OS.get_locale()), sinon l'anglais.
static func detecter(langue_client_steam: String = "", locale_systeme: String = "") -> String:
	var depuis_steam := normaliser(langue_client_steam)
	if not depuis_steam.is_empty():
		return depuis_steam
	var systeme := locale_systeme if not locale_systeme.is_empty() else OS.get_locale()
	var depuis_os := normaliser(systeme)
	if not depuis_os.is_empty():
		return depuis_os
	return PAR_DEFAUT


## Clé des noms dans donnees/especes.json pour la langue en cours : en, fr ou zh.
static func cle_des_noms() -> String:
	var langue: String = TranslationServer.get_locale().get_slice("_", 0)
	return langue if langue in ["en", "fr", "zh"] else PAR_DEFAUT


## Nom d'une espèce (fiche de especes.json) dans la langue en cours, au stade donné ; l'anglais s'il manque.
static func nom_espece(fiche: Dictionary, stade: int = 1) -> String:
	var noms: Dictionary = fiche.get("noms_stade2" if stade == 2 else "noms", {})
	if stade == 2 and noms.is_empty():
		noms = fiche.get("noms", {})
	var nom: String = str(noms.get(cle_des_noms(), noms.get(PAR_DEFAUT, "")))
	return nom if nom != "" else str(fiche.get("id", "?"))


## Le petit nom donné au Mon par le joueur, sinon celui de son espèce.
static func nom_mon(fiche: Dictionary, creature: Dictionary) -> String:
	return str(creature.surnom) if creature.has("surnom") else nom_espece(fiche, creature.get("stade", 1))


## Nom du métier traduit (« mine » → Mineur…).
static func metier(metier_id: String) -> String:
	return str(TranslationServer.translate(CLES_METIERS.get(metier_id, metier_id)))


static func ressource(ressource_id: String) -> String:
	return str(TranslationServer.translate(CLES_RESSOURCES.get(ressource_id, ressource_id)))


## Même prix en unités entières dans l'inventaire et à l'atelier. Couper entre ingrédients.
## Un `manque` suit le stock au centième (convention de stock()), jamais un prix arrondi à l'unité.
static func quantites(montants: Dictionary, par_ligne := 0, manque := false) -> String:
	var lignes: PackedStringArray = []
	var ligne: PackedStringArray = []
	for id: String in montants:
		if par_ligne > 0 and ligne.size() == par_ligne:
			lignes.append(" + ".join(ligne))
			ligne.clear()
		var montant := stock(montants[id] if manque else ceilf(montants[id]), true)
		ligne.append("%s %s" % [montant, ressource(id)])
	if not ligne.is_empty():
		lignes.append(" + ".join(ligne))
	return "\n".join(lignes)


## Repartir des unités comptables du jeu : 1,15 × 100 peut tomber juste sous 115.
## Tronquer le stock et arrondir le manque vers le haut, même à une unité du prix : jamais « 12 » quand
## 11,996 ne paie pas 12. Sans zéros inutiles (« 13 », « 0 »), les grands montants en entier (« 11 799,75 »).
static func stock(quantite: float, manque := false) -> String:
	var centiemes := roundf(quantite * Partie.PRECISION) / (Partie.PRECISION / 100.0)
	return nombre((ceilf(centiemes) if manque else floorf(centiemes)) / 100.0)


## Un nombre comme on l'écrit : sans zéros inutiles (« 13 », « 2,5 »), virgule décimale en français. Les milliers
## sont groupés : espace insécable en français (« 9 999 »), virgule ailleurs (« 9,999 »).
static func nombre(valeur: float, decimales := 2) -> String:
	var ecrit := String.num(valeur + 0.0, decimales).trim_suffix(".0")
	if ecrit == "-0":
		ecrit = "0"
	var francais := TranslationServer.get_locale().begins_with("fr")
	var entier := ecrit.get_slice(".", 0)
	var fraction := ecrit.substr(entier.length())
	var debut := 1 if entier.begins_with("-") else 0
	for i: int in range(entier.length() - 3, debut, -3):
		entier = entier.insert(i, "\u00a0" if francais else ",")
	return entier + (fraction.replace(".", ",") if francais else fraction)


## Le même nombre sans séparateur de milliers, pour la bande : sa place est comptée au pixel (« 26999/27000 »).
static func serrer(ecrit: String) -> String:
	return ecrit.replace("\u00a0" if TranslationServer.get_locale().begins_with("fr") else ",", "")


## L'état d'une place de couveuse : « Œuf : 90 % », ou « Couveuse vide » quand l'avancement est négatif.
static func etat_oeuf(avancement: float) -> String:
	return texte("RESSOURCES_COUVEUSE_VIDE") if avancement < 0.0 else texte("RESSOURCES_OEUF", [int(avancement * 100)])


## Un débit, à trois chiffres significatifs au plus : « 271 », « 71,8 », « 2,5 », « 0,25 ».
static func taux(valeur: float) -> String:
	var ordre := absf(valeur)
	return nombre(valeur, 0 if ordre >= 100.0 else (1 if ordre >= 10.0 else 2))


## Garder les fractions pour les bâtiments. L'affichage les montre au centième (quantites(..., true)).
static func manques(cout: Dictionary, stocks: Dictionary) -> Dictionary:
	var resultat := {}
	for id: String in cout:
		var ecart := float(cout[id]) - float(stocks.get(id, 0.0))
		if ecart > 0:
			resultat[id] = ecart
	return resultat


## Seuls les anciens reçus n'ont que la variation du compteur entier.
static func recu(id: String, butin: Dictionary, cle := "GAIN_RECU") -> String:
	var credit: float = butin.credite if butin.has("credite") else butin.quantite
	return gain(id, credit, cle, butin.get("maitrise", 0.0))


static func gain(id: String, quantite: float, cle := "GAIN_RECU", maitrise := 0.0) -> String:
	var unite := ressource(id)
	var conversion := ""
	if maitrise > 0:
		conversion = texte("GAIN_MAITRISE", [_montant(maitrise)])
		if quantite == 0:
			return unite + " → " + conversion
	elif quantite == 0:
		return texte("GAIN_PLEIN", [unite])
	if quantite == 1 and id in ["outils", "plats", "recolte"]:
		unite = texte({"outils": "GAIN_OUTIL", "plats": "GAIN_PLAT", "recolte": "GAIN_RECOLTE"}[id])
	var stock := texte(cle, [_montant(quantite), unite])
	return stock + " · " + conversion if maitrise > 0 else stock


static func _montant(valeur: float) -> String:
	return nombre(valeur, 9)


## Texte traduit d'une clé, avec ses valeurs (« COLLECTION_VUES », [3, 10] → « Vues : 3/10 »).
static func texte(cle: String, valeurs: Array = []) -> String:
	var modele: String = str(TranslationServer.translate(cle))
	return modele % _ecrire_nombres(modele, valeurs) if not valeurs.is_empty() else modele


## Un nombre placé dans un « %s » s'écrit comme nombre() : « +0,2 XP » en français, « +8 XP » et non « +8.0 XP »,
## « max 9 999 ». Un « %d » reste brut : niveau, rang, numéro de Mon.
static func _ecrire_nombres(modele: String, valeurs: Array) -> Array:
	var chiffre := false
	for valeur: Variant in valeurs:
		chiffre = chiffre or valeur is float or valeur is int
	if not chiffre:
		return valeurs
	var ecrites := valeurs.duplicate()
	var rang := 0
	for jeton: RegExMatch in _jetons.search_all(modele):
		var type := jeton.get_string(1)
		if type == "%":
			continue
		if type == "s" and rang < ecrites.size() and (ecrites[rang] is float or ecrites[rang] is int):
			ecrites[rang] = nombre(ecrites[rang], 9)
		rang += 1
	return ecrites


static func duree(secondes: float) -> String:
	if secondes < 1:
		return "< " + texte("VILLAGE_TEMPS", [1])
	var morceaux := PackedStringArray()
	if secondes >= 3600:
		morceaux.append(texte("RETOUR_HEURES", [int(secondes / 3600.0)]))
	var minutes := int(secondes / 60.0) % 60
	if minutes > 0:
		morceaux.append(texte("RETOUR_MINUTES", [minutes]))
	if int(secondes) % 60 > 0:
		morceaux.append(texte("VILLAGE_TEMPS", [int(secondes) % 60]))
	return " ".join(morceaux)
