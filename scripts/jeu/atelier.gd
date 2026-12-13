## L'identifiant d'une pièce est réservé au paiement. Un seul exemplaire passe de la
## file au stock. Le porteur est connu par son champ equipement, sans copie de l'objet.
extends RefCounted

## Même précision que le travail et l'horloge de la partie. Les durées de la file
## sont des nombres entiers pour conserver le reliquat de chaque commande en JSON.
const UNITES_PAR_SECONDE := 3600 * 100000

var recettes: Dictionary
var capacite: int
var file: Array[Dictionary] = []
var pieces: Dictionary = {}
var _prochain_id := 1


func _init(catalogue: Dictionary) -> void:
	recettes = catalogue.recettes
	capacite = int(catalogue.capacite)


func disponible(recette: String) -> bool:
	return recettes.has(recette) and file.size() < capacite


func commander(recette: String, payer: Callable) -> bool:
	if not disponible(recette):
		return false
	var fiche: Dictionary = recettes[recette]
	if not payer.call(fiche.cout):
		return false
	file.append({"id": _prochain_id, "recette": recette, "reste": int(fiche.secondes) * UNITES_PAR_SECONDE})
	_prochain_id += 1
	return true


func avancer(secondes: float) -> void:
	var temps := roundi(secondes * UNITES_PAR_SECONDE)
	while temps > 0 and not file.is_empty():
		var tete: Dictionary = file[0]
		var ecoule := mini(temps, tete.reste)
		tete.reste -= ecoule
		temps -= ecoule
		if tete.reste == 0:
			pieces[tete.id] = tete.recette
			file.pop_front()


func secondes_restantes() -> float:
	return 0.0 if file.is_empty() else float(file[0].reste) / UNITES_PAR_SECONDE


func bonus(c: Dictionary, effet: String) -> float:
	var piece: int = c.get("equipement", 0)
	if piece == 0:
		return 0.0
	var fiche: Dictionary = recettes[pieces[piece]]
	return float(fiche.bonus) if fiche.effet == effet else 0.0


func vers_dict() -> Dictionary:
	var objets: Array[Dictionary] = []
	for id: int in pieces:
		objets.append({"id": id, "recette": pieces[id]})
	return {"pieces": objets, "file": file.duplicate(true), "prochain_id": _prochain_id}


func depuis_dict(donnees: Dictionary) -> void:
	pieces.clear()
	file.clear()
	_prochain_id = maxi(1, int(donnees.get("prochain_id", 1)))
	var vus := {}
	for groupe: String in ["pieces", "file"]:
		for objet: Dictionary in donnees.get(groupe, []):
			var id := int(objet.get("id", 0))
			var recette := str(objet.get("recette", ""))
			if id <= 0 or vus.has(id) or not recettes.has(recette):
				continue
			if groupe == "pieces":
				pieces[id] = recette
			else:
				var reste := int(objet.get("reste", 0))
				if reste <= 0:
					continue
				file.append({"id": id, "recette": recette, "reste": reste})
			vus[id] = true
			_prochain_id = maxi(_prochain_id, id + 1)
