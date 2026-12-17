## Schéma d'inventaire Steam (steam/itemdefs.json) : format ItemDef de Steamworks, recopié de
## https://partner.steamgames.com/doc/features/inventory/schema (lu le 2026-12-02, voir steam/LISEZMOI.md).
## Chaque variante rare de donnees/especes.json a sa définition ; aucune créature commune ; 3 cosmétiques ;
## 40 générateurs au temps de jeu se partageant l'intervalle et le plafond de l'application.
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
## « Extended Schema » et liste figée des identifiants possédables, indépendante de l'ordre des niveaux.
const PROPRIETES_DU_JEU := ["espece", "variante", "cosmetique", "boss"]
const ESPECES := ["bouloche", "escarwagon", "capioche", "patatou", "ornisoc",
	"ratelou", "tricopaga", "bricolin", "baobo", "poelpe",
	"mirelou", "geobon", "boulot", "goutyl", "vrilli",
	"serrile", "blairelle", "pliato", "trufine", "cricuit",
	"poulio", "oursel", "raizo", "loutis", "heriz",
	"nacline", "craboc", "pelou", "macrou", "algumi",
	"tamisou", "mottine", "arroki", "plumail", "volin",
	"lumite", "filili", "pistoupi", "edelune", "moussel"]
const COSMETIQUES := ["casque_chantier", "echarpe_arc_en_ciel", "couveuse_doree"]


func _schema() -> Dictionary:
	var lecteur: JSON = JSON.new()
	verifier_egal(lecteur.parse(FileAccess.get_file_as_string("res://steam/itemdefs.json")), OK, "itemdefs.json se lit")
	return lecteur.data if lecteur.data is Dictionary else {}


## genre : « rare » (a une espèce), « cosmetique », ou un type d'ItemDef (« playtimegenerator »...).
func _items(genre: String) -> Array:
	var choisis: Array = []
	for item: Dictionary in _schema().get("items", []):
		if (genre == "rare" and item.type == "item" and item.has("espece")) or (genre == "cosmetique" and item.has("cosmetique")) \
				or item.get("type") == genre:
			choisis.append(item)
	return choisis


func _variantes_rares() -> Array[Array]:
	var especes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/especes.json"))
	var attendues: Array[Array] = []
	for espece: Dictionary in especes["especes"]:
		var indices: Array = (espece.get("variantes", []) as Array).map(func(v: Dictionary) -> int: return int(v["indice"]))
		verifier_egal(indices, [1, 2, 3], espece.id + " : trois indices explicites")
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
		verifier_egal(definition, 1010 + 10 * ESPECES.find(item["espece"]) + int(item["variante"]), "id stable de la rare")
		verifier(not item.get("auto_stack", false), "une instance distincte par rare")
		verifier(not item.has("price") and not item.has("price_category"), "pas de vente directe de rare")
		if noms.has(item["espece"]):
			var nom: Dictionary = noms[item["espece"]]
			verifier(str(item["name"]).begins_with(nom["en"]) and str(item["name_french"]).begins_with(nom["fr"])
				and str(item["name_schinese"]).begins_with(nom["zh"]), "objet %d : noms en, fr, zh de l'espèce" % definition)


func test_aucune_creature_commune() -> void:
	for item: Dictionary in _schema()["items"]:
		if item.type == "item" and (item.has("espece") or item.has("variante")):
			verifier(int(item.get("variante", 0)) >= 1 and int(item.get("variante", 0)) <= 3,
				"objet %d : seule une variante rare (1..3) a une définition" % int(item["itemdefid"]))
	verifier_egal(_items("rare").size(), _variantes_rares().size(), "autant de définitions que de variantes rares")


func test_trois_cosmetiques_echangeables() -> void:
	var cosmetiques: Array = _items("cosmetique")
	verifier_egal(cosmetiques.size(), 3, "3 cosmétiques")
	for item: Dictionary in cosmetiques:
		verifier(item["type"] == "item" and item["tradable"] == true and item["marketable"] == true,
			"cosmétique %d : objet échangeable et vendable" % int(item["itemdefid"]))
		verifier_egal(int(item["itemdefid"]), 5001 + COSMETIQUES.find(item["cosmetique"]), "id stable du cosmétique")
	for nom: String in COSMETIQUES:
		verifier_egal(cosmetiques.filter(func(c: Dictionary) -> bool: return c["cosmetique"] == nom).size(), 1, nom)


func test_par_espece_trois_variantes_un_plafond_commun() -> void:
	var generateurs: Array = _items("playtimegenerator")
	verifier_egal(generateurs.size(), 40, "un générateur par espèce")
	verifier_egal(_items("rare").size(), 120, "toutes les variantes")
	verifier_egal((_schema()["items"] as Array).size(), 163, "aucune définition parallèle")
	for item: Dictionary in _schema()["items"]:
		verifier(not item.has("promo") and not item.has("exchange"), "aucun autre canal de distribution")
	for i: int in ESPECES.size():
		var selection: Array = generateurs.filter(func(g: Dictionary) -> bool: return g.get("espece", g.get("boss")) == ESPECES[i])
		verifier_egal(selection.size(), 1, "un seul générateur pour %s" % ESPECES[i])
		if selection.size() != 1:
			continue
		var g: Dictionary = selection[0]
		verifier(g.has("espece") != g.has("boss") and (i < 10 or g.has("espece")), "espèce sans ambiguïté")
		verifier_egal(int(g["itemdefid"]), 100 + i, "id du générateur de %s" % ESPECES[i])
		var base: int = 1010 + 10 * i
		verifier_egal(g.get("bundle"), "%d;%d;%d" % [base + 1, base + 2, base + 3], "ses trois variantes à poids égal")
		verifier(g["tradable"] == false and g["marketable"] == false, "générateur non échangeable et invendable")
		for cle: String in ["drop_interval", "use_drop_window", "drop_window", "drop_max_per_window",
				"use_drop_limit", "drop_limit", "price", "price_category"]:
			verifier(not g.has(cle), "%s sans réglage individuel %s, même vide" % [ESPECES[i], cle])


func test_steam_appid_de_developpement() -> void:
	verifier_egal(FileAccess.get_file_as_string("res://steam_appid.txt").strip_edges(), "480", "steam_appid.txt = 480")
