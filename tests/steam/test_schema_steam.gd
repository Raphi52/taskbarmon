## Schéma d'inventaire Steam (steam/itemdefs.json) : format ItemDef de Steamworks, recopié de
## https://partner.steamgames.com/doc/features/inventory/schema (lu le 2026-12-02, voir steam/LISEZMOI.md).
## Chaque variante rare de donnees/especes.json a sa définition ; aucune créature commune ; 3 cosmétiques ;
## un générateur au temps de jeu (TriggerItemDrop) qui tire les rares, avec intervalle et plafond.
extends "res://tests/cas_de_test.gd"

const TYPES := ["item", "bundle", "generator", "playtimegenerator", "tag_generator"]
## Propriétés du tableau « ItemDef Properties » de la page officielle.
const PROPRIETES_STEAM := ["appid", "name", "description", "display_type", "itemdefid", "type", "bundle", "promo",
	"drop_start_time", "exchange", "price", "price_category", "background_color", "name_color", "icon_url",
	"icon_url_large", "marketable", "tradable", "tags", "tag_generators", "tag_generator_name",
	"tag_generator_values", "container_contents_generator", "store_tags", "store_images", "game_only", "hidden",
	"store_hidden", "use_drop_limit", "drop_limit", "drop_interval", "use_drop_window", "drop_window",
	"drop_max_per_window", "granted_manually", "use_bundle_price", "auto_stack", "purchase_limit"]
## Traductions (name_<langue>... ; langues de l'API Steam) : anglais de base, français, chinois simplifié.
const LANGUES := ["english", "french", "schinese"]
## « Extended Schema » de la même page (propriétés propres au jeu), et délai de revente en jours (champs de
## https://partner.steamgames.com/doc/features/inventory/economy/GetAssetClassInfo, « Valve games use a value of 7 »).
const PROPRIETES_DU_JEU := ["espece", "variante", "cosmetique", "market_tradable_restriction",
	"market_marketable_restriction"]
const DELAI_JOURS := 7


func _schema() -> Dictionary:
	var lecteur: JSON = JSON.new()
	verifier_egal(lecteur.parse(FileAccess.get_file_as_string("res://steam/itemdefs.json")), OK, "itemdefs.json se lit")
	return lecteur.data if lecteur.data is Dictionary else {}


## genre : « rare » (a une espèce), « cosmetique », ou un type d'ItemDef (« playtimegenerator »...).
func _items(genre: String) -> Array:
	var choisis: Array = []
	for item: Dictionary in _schema().get("items", []):
		if (genre == "rare" and item.has("espece")) or (genre == "cosmetique" and item.has("cosmetique")) \
				or item.get("type") == genre:
			choisis.append(item)
	return choisis


func _variantes_rares() -> Array[Array]:
	var especes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/especes.json"))
	var attendues: Array[Array] = []
	for espece: Dictionary in especes["especes"]:
		var indices: Array = (espece.get("variantes", []) as Array).map(func(v: Dictionary) -> int: return int(v["indice"]))
		if indices.is_empty():
			indices = [1, 2, 3]  # 3 variantes rares par espèce tant que especes.json ne les liste pas
		for indice: int in indices:
			attendues.append([str(espece["id"]), indice])
	return attendues


func test_le_format_est_celui_de_steamworks() -> void:
	var schema: Dictionary = _schema()
	verifier_egal(schema.keys(), ["appid", "items"], "un objet { appid, items } comme l'exemple officiel")
	verifier_egal(int(schema.get("appid", 0)), 480, "AppID de développement (steam_appid.txt)")
	var ids: Dictionary = {}
	for item: Dictionary in schema.get("items", []):
		var definition: int = int(item.get("itemdefid", 0))
		verifier(definition > 0 and definition < 1000000, "itemdefid %d sous 1 000 000" % definition)
		verifier(not ids.has(definition), "itemdefid %d unique" % definition)
		ids[definition] = true
		verifier(TYPES.has(item.get("type", "")), "objet %d : type officiel (%s)" % [definition, item.get("type")])
		verifier(item.get("name", "") is String and not str(item.get("name", "")).is_empty(), "objet %d : name" % definition)
		for cle: String in item:
			var base: String = cle
			for langue: String in LANGUES:
				base = base.trim_suffix("_" + langue)
			verifier(PROPRIETES_STEAM.has(base) or PROPRIETES_DU_JEU.has(cle), "objet %d : propriété %s connue" % [definition, cle])
		for booleen: String in ["tradable", "marketable"]:
			verifier(item.get(booleen) is bool, "objet %d : %s est false / true" % [definition, booleen])
		for couleur: String in ["name_color", "background_color"]:
			if item.has(couleur):
				verifier(str(item[couleur]).is_valid_hex_number() and str(item[couleur]).length() == 6,
					"objet %d : %s en 6 chiffres hexadécimaux" % [definition, couleur])


func test_chaque_variante_rare_a_sa_definition() -> void:
	var especes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/especes.json"))
	var noms: Dictionary = {}
	for espece: Dictionary in especes["especes"]:
		noms[espece["id"]] = espece["noms"]
	var rares: Array = _items("rare")
	var trouvees: Array[Array] = []
	for item: Dictionary in rares:
		trouvees.append([str(item["espece"]), int(item["variante"])])
	for attendue: Array in _variantes_rares():
		verifier_egal(trouvees.count(attendue), 1, "%s variante %d : une définition" % attendue)
	for item: Dictionary in rares:
		var definition: int = int(item["itemdefid"])
		verifier(noms.has(item["espece"]), "objet %d : espèce %s de especes.json" % [definition, item["espece"]])
		verifier_egal(item["type"], "item", "objet %d : un objet d'inventaire" % definition)
		verifier(item["tradable"] == true and item["marketable"] == true, "objet %d : échangeable et vendable" % definition)
		# fix-ok: Godot lit tout nombre JSON en décimal (banc du 2026-12-02 : « obtenu [7.0, 7.0], attendu [7, 7] »).
		verifier_egal([int(item.get("market_tradable_restriction", 0)), int(item.get("market_marketable_restriction", 0))],
			[DELAI_JOURS, DELAI_JOURS], "objet %d : délai de 7 jours avant échange et revente" % definition)
		if noms.has(item["espece"]):
			var nom: Dictionary = noms[item["espece"]]
			verifier(str(item["name"]).begins_with(nom["en"]) and str(item["name_french"]).begins_with(nom["fr"])
				and str(item["name_schinese"]).begins_with(nom["zh"]), "objet %d : noms en, fr, zh de l'espèce" % definition)


func test_aucune_creature_commune() -> void:
	for item: Dictionary in _schema()["items"]:
		if item.has("espece") or item.has("variante"):
			verifier(int(item.get("variante", 0)) >= 1 and int(item.get("variante", 0)) <= 3,
				"objet %d : seule une variante rare (1..3) a une définition" % int(item["itemdefid"]))
	verifier_egal(_items("rare").size(), _variantes_rares().size(), "autant de définitions que de variantes rares")


func test_trois_cosmetiques_echangeables() -> void:
	var cosmetiques: Array = _items("cosmetique")
	verifier_egal(cosmetiques.size(), 3, "3 cosmétiques")
	for item: Dictionary in cosmetiques:
		verifier(item["type"] == "item" and item["tradable"] == true and item["marketable"] == true,
			"cosmétique %d : objet échangeable et vendable" % int(item["itemdefid"]))
		verifier_egal(int(item.get("market_marketable_restriction", 0)), DELAI_JOURS, "cosmétique : délai de 7 jours")


func test_le_generateur_au_temps_de_jeu_tire_les_rares() -> void:
	var generateurs: Array = _items("playtimegenerator")
	verifier_egal(generateurs.size(), 1, "un générateur au temps de jeu (TriggerItemDrop)")
	if generateurs.is_empty():
		return
	var generateur: Dictionary = generateurs[0]
	# Format officiel : recettes séparées par « ; », chacune « itemdefid » ou « itemdefid x poids ».
	var tires: Array[int] = []
	for recette: String in str(generateur["bundle"]).split(";"):
		var morceaux: PackedStringArray = recette.split("x")
		verifier(morceaux.size() <= 2 and morceaux[0].is_valid_int() and (morceaux.size() == 1 or morceaux[1].is_valid_int()),
			"recette « %s » au format officiel" % recette)
		tires.append(int(morceaux[0]))
	var rares: Array = _items("rare").map(func(item: Dictionary) -> int: return int(item["itemdefid"]))
	tires.sort()
	rares.sort()
	verifier_egal(tires, rares, "le générateur tire chaque rare, et rien d'autre")
	verifier(generateur["tradable"] == false and generateur["marketable"] == false, "le générateur ne s'échange pas")
	verifier(int(generateur.get("drop_interval", 0)) > 0, "intervalle : minutes de jeu avant un tirage")
	verifier_egal(generateur.get("use_drop_window"), "true", "plafond actif (use_drop_window)")
	verifier(int(generateur.get("drop_window", 0)) > 0, "fenêtre du plafond, en minutes")
	var plafond: int = int(generateur.get("drop_max_per_window", 0))
	verifier(plafond >= 1 and plafond <= 10, "plafond par fenêtre entre 1 et 10 (limite de Steam) : %d" % plafond)


func test_steam_appid_de_developpement() -> void:
	verifier_egal(FileAccess.get_file_as_string("res://steam_appid.txt").strip_edges(), "480", "steam_appid.txt = 480")
