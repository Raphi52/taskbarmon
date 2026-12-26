## Un arbre commun à tous les Mons d'une espèce. Seuls le mode et les rangs appartiennent au Mon.
extends RefCounted

const CHEMIN := "res://donnees/competences.json"

var _especes: Dictionary
var _fiches: Dictionary = {}


func _init(donnees: Dictionary) -> void:
	_especes = donnees.especes
	for espece: String in _especes:
		for fiche: Dictionary in arbre(espece):
			_fiches[fiche.id] = fiche


func arbre(espece: String) -> Array:
	return _especes.get(espece, {}).get("competences", [])


func points(mon: Dictionary) -> int:
	return maxi(0, int(mon.niveau) - 1)


func disponibles(mon: Dictionary) -> int:
	var libres := points(mon)
	for valeur: int in mon.rangs.values():
		libres -= valeur
	return libres


func rang(mon: Dictionary, id: String) -> int:
	return mon.rangs.get(id, 0)


func _stade_requis(id: String) -> int:
	return 2 if id.ends_with("_a2") else 1


func _plafond(mon: Dictionary, id: String) -> int:
	if not id.begins_with(mon.espece + "_") or not _fiches.has(id):
		return 0
	if int(mon.stade) < _stade_requis(id):
		return 0
	return int(_fiches[id].rangs)


## Le record peut précéder une réinitialisation gratuite. Seuls le niveau et le stade
## bornent les rangs que ce Mon a pu investir dans son attaque de gisement.
func gisement_possible(mon: Dictionary) -> Dictionary:
	for fiche: Dictionary in arbre(mon.espece):
		if fiche.effet != "gisement":
			continue
		var maximum := mini(points(mon), _plafond(mon, fiche.id))
		if maximum > 0:
			return {"stade": _stade_requis(fiche.id), "periode": int(fiche.periode),
				"valeur": int(fiche.valeurs[maximum - 1])}
	return {}


func peut_placer(mon: Dictionary, id: String) -> bool:
	return disponibles(mon) > 0 and rang(mon, id) < _plafond(mon, id)


func placer(mon: Dictionary, id: String) -> bool:
	if not peut_placer(mon, id):
		return false
	mon.auto_competences = false
	mon.rangs[id] = rang(mon, id) + 1
	return true


func reinitialiser(mon: Dictionary) -> void:
	mon.auto_competences = false
	mon.rangs = {}


## Repartir du début donne le même résultat après migration, évolution ou retour en Auto.
func automatique(mon: Dictionary) -> void:
	mon.auto_competences = true
	mon.rangs = {}
	var libres := points(mon)
	for case_arbre: String in _especes.get(mon.espece, {}).get("ordre", []):
		if libres == 0:
			break
		var id: String = mon.espece + "_" + case_arbre
		if rang(mon, id) < _plafond(mon, id):
			mon.rangs[id] = rang(mon, id) + 1
			libres -= 1


## Le niveau seul donne le budget. Les rangs manuels invalides ne peuvent pas le dépasser.
func restaurer(mon: Dictionary, fiche: Dictionary) -> void:
	if not is_same(fiche.get("auto_competences"), false) or not fiche.get("rangs") is Dictionary:
		automatique(mon)
		return
	reinitialiser(mon)
	for competence: Dictionary in arbre(mon.espece):
		var id: String = competence.id
		var n: Variant = fiche.rangs.get(id)
		if (n is int or n is float) and is_finite(n) and n > 0 and n == int(n) \
				and n <= _plafond(mon, id) and n <= disponibles(mon):
			mon.rangs[id] = int(n)


## Un seul passif, sans dresser la liste des attaques : la production le relit chaque seconde pour chaque Mon.
func passif(mon: Dictionary, effet: String) -> int:
	var valeur := 0
	for fiche: Dictionary in arbre(mon.espece):
		if fiche.effet == effet and not fiche.has("periode"):
			var niveau := rang(mon, fiche.id)
			if niveau > 0:
				valeur = int(fiche.valeurs[niveau - 1])
	return valeur


## Passifs en pourcentages. Les attaques gardent l'identité de leur auteur, même en doublon.
func bonus(mon: Dictionary) -> Dictionary:
	var effets := {"force": 0, "recolte": 0, "riposte": 0, "xp": 0, "metier": 0, "attaques": []}
	for fiche: Dictionary in arbre(mon.espece):
		var id: String = fiche.id
		var niveau := rang(mon, id)
		if niveau == 0:
			continue
		var valeur := int(fiche.valeurs[niveau - 1])
		if fiche.has("periode"):
			effets.attaques.append({"uid": mon.uid, "id": id, "effet": fiche.effet,
				"valeur": valeur, "periode": int(fiche.periode)})
		else:
			effets[fiche.effet] = valeur
	return effets
