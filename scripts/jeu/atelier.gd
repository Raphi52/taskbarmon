## L'identifiant d'une pièce est réservé au paiement. Un seul exemplaire passe de la
## file au stock. Une tenue ne contient que les identifiants des pièces portées.
extends RefCounted

const TENUE_VIDE := {"main": 0, "corps": 0, "tete": 0}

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


func emplacement(piece: int) -> String:
	if not pieces.has(piece):
		return ""
	return recettes[pieces[piece]].emplacement


## Les anciennes fiches ne contenaient qu'un identifiant. Seule sa recette
## détermine sa place. Une commande en cours n'est pas encore une pièce.
func relire_equipements(fiche: Dictionary, portes: Dictionary, ancien_champ := "equipement") -> Dictionary:
	var tenue := TENUE_VIDE.duplicate()
	var sauvegarde: Variant = fiche.get("equipements", {})
	if not sauvegarde is Dictionary:
		return tenue
	for place: String in tenue:
		var id: Variant = sauvegarde.get(place, 0) if fiche.has("equipements") else fiche.get(ancien_champ, 0)
		if not (id is int or (id is float and is_finite(id) and id == int(id))):
			continue
		var piece := int(id)
		if emplacement(piece) == place and not portes.has(piece):
			tenue[place] = piece
			portes[piece] = true
	return tenue


func facteur(c: Dictionary, effet: String) -> float:
	var resultat := 1.0
	var tenue: Dictionary = c.get("equipements", TENUE_VIDE)
	for place: String in TENUE_VIDE:
		var id: int = tenue[place]
		if id == 0 or emplacement(id) != place:
			continue
		var recette: Dictionary = recettes[pieces[id]]
		if recette.effet == effet:
			resultat *= 1.0 + float(recette.bonus)
	return resultat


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
