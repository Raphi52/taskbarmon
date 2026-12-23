## Données d'inventaire. Seul ServiceEnLigne possède la session et appelle GodotSteam.
## Formats et sources du schéma et des résultats dans steam/LISEZMOI.md.
extends RefCounted

const PARTI := (1 << 8) | (1 << 9)  # ESteamItemFlags, Removed et Consumed

var app_id: int = 0
var charge: bool = false
var fiable: bool = false
var date: int = 0
var _variantes: Dictionary[int, Dictionary] = {}
var _generateurs: Dictionary[String, int] = {}
## Accessoires décoratifs du catalogue : définition -> nom (« cosmetique »).
var _accessoires: Dictionary[int, String] = {}
var _rares: Array[Dictionary] = []
var _cosmetiques: Array[Dictionary] = []
var _annonces: Dictionary[String, bool] = {}


func _init(schema: Dictionary) -> void:
	app_id = int(schema.get("appid", 0))
	for item: Dictionary in schema.get("items", []):
		var id: int = int(item["itemdefid"])
		if item["type"] == "item" and item.has("espece") and item.has("variante"):
			_variantes[id] = {"espece": item["espece"], "variante": int(item["variante"])}
		elif item["type"] == "item" and item.has("cosmetique"):
			_accessoires[id] = str(item["cosmetique"])
		elif item["type"] == "playtimegenerator":
			# « boss » est le champ historique des dix premiers générateurs.
			# Aucun calcul depuis le niveau, la position ou le numéro de l'espèce.
			var espece: String = item.get("espece", item.get("boss", ""))
			if not espece.is_empty():
				_generateurs[espece] = id


## Le catalogue survit à la session. Ni les exemplaires ni l'historique de tirage ne la suivent.
func oublier_compte() -> void:
	_rares.clear()
	_cosmetiques.clear()
	_annonces.clear()
	charge = false
	fiable = false
	date = 0


func a_des_generateurs() -> bool:
	return not _generateurs.is_empty()


func generateur(espece: String) -> int:
	return _generateurs.get(espece, 0)


func variante(definition: int) -> Dictionary:
	return _variantes.get(definition, {}).duplicate()


func definition_de(espece: String, indice: int) -> int:
	for definition: int in _variantes:
		var rare: Dictionary = _variantes[definition]
		if rare.espece == espece and rare.variante == indice:
			return definition
	return 0


func contient_des_objets() -> bool:
	return not _rares.is_empty() or not _cosmetiques.is_empty()


func instances() -> Array:
	return _rares.map(func(rare: Dictionary) -> String: return rare.objet)


func rares() -> Array[Dictionary]:
	return _rares.duplicate(true)


func cosmetiques() -> Array[Dictionary]:
	return _cosmetiques.duplicate(true)


## Une seule ligne incohérente invalide tout le résultat. Un objet inconnu bien formé est légitime.
## {} = erreur, {"rares": [], "cosmetiques": []} = lecture valide sans objet du jeu.
func analyser(objets: Array) -> Dictionary:
	var trouvees: Array[Dictionary] = []
	var parures: Array[Dictionary] = []
	var vus: Dictionary[int, Dictionary] = {}
	for ligne: Variant in objets:
		if not ligne is Dictionary:
			return {}
		var item: Dictionary = ligne
		for cle: String in ["item_id", "item_definition", "flags", "quantity"]:
			if not item.get(cle) is int:
				return {}
		var id: int = item.item_id
		if id == 0 or id == -1 or item.item_definition <= 0 or item.item_definition > 0x7fffffff \
				or item.quantity < 0 or item.quantity > 65535 or item.flags < 0 or item.flags > 65535:
			return {}
		if vus.has(id):
			if vus[id] != item:
				return {}
			continue
		vus[id] = item
		if item.quantity == 0 or int(item.flags) & PARTI or \
				not (_variantes.has(item.item_definition) or _accessoires.has(item.item_definition)):
			continue
		if _accessoires.has(item.item_definition):
			parures.append({"cosmetique": _accessoires[item.item_definition], "objet": String.num_uint64(id),
				"definition": item.item_definition, "quantite": item.quantity})
			continue
		var rare: Dictionary = variante(item.item_definition)
		# SteamItemInstanceID_t est non signé. Ne jamais le faire transiter par un nombre JSON.
		rare.objet = String.num_uint64(id)
		rare.definition = item.item_definition
		rare.quantite = item.quantity
		trouvees.append(rare)
	return {"rares": trouvees, "cosmetiques": parures}


## Seule une lecture complète remplace la collection. Un achat et un tirage ne sont que des notifications.
func remplacer(lecture: Dictionary, horodatage: int) -> void:
	_rares = lecture.rares
	_cosmetiques = lecture.cosmetiques
	date = horodatage
	charge = true
	fiable = true


## Retourne un résultat de tirage, jamais une seconde attribution du même exemplaire.
func gain(espece: String, objets: Array, possedes_avant: Array) -> Dictionary:
	if objets.is_empty():
		return {"objet": {}}
	var details: Dictionary = analyser(objets)
	if objets.size() != 1 or details.is_empty() or details.rares.size() != 1:
		return {}
	var rare: Dictionary = details.rares[0]
	if rare.espece != espece or rare.quantite != 1 or _annonces.has(rare.objet) or possedes_avant.has(rare.objet):
		return {}
	_annonces[rare.objet] = true
	return {"objet": rare}
