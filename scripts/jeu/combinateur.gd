## Trois Mons d'une espèce entrent, un seul sort : même espèce, meilleur niveau gardé, potentiels tirés au hasard.
extends RefCounted

const Caracteristiques := preload("res://scripts/jeu/caracteristiques.gd")
const MONS := 3

## Espèce → le meilleur de ce qui y est entré. À la relecture, le carnet compare chaque record aux Mons du joueur :
## sans cette mémoire, il effacerait ceux qu'ont battus des Mons combinés depuis.
var fondus := {}


static func tirer(hasard: RandomNumberGenerator) -> Dictionary:
	var potentiel := {}
	for cle: String in Caracteristiques.APTITUDES:
		potentiel[cle] = hasard.randi_range(0, Caracteristiques.PLAFOND)
	return potentiel


func noter(c: Dictionary) -> void:
	var f: Dictionary = fondus.get_or_add(c.espece,
		{"nombre": 0, "niveau": 1, "stade": 1, "boss": false, "potentiel": {}})
	f.nombre += 1
	f.niveau = maxi(f.niveau, c.niveau)
	f.stade = maxi(f.stade, c.stade)
	f.boss = f.boss or c.boss
	for cle: String in Caracteristiques.APTITUDES:
		f.potentiel[cle] = maxi(f.potentiel.get(cle, 0), c.potentiel[cle])


func nombre() -> int:
	var total := 0
	for f: Dictionary in fondus.values():
		total += f.nombre
	return total


## Au plus un trio par espèce : un quatrième ne peut améliorer aucun record.
func anciens() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for espece: String in fondus:
		for i: int in mini(MONS, fondus[espece].nombre):
			liste.append(fondus[espece].merged({"uid": 0, "espece": espece, "variante": 0}))
	return liste


func vers_dict() -> Dictionary:
	return fondus.duplicate(true)


func depuis_dict(donnees: Variant, especes: Dictionary, niveau_max: int) -> void:
	fondus.clear()
	if not donnees is Dictionary:
		return
	for espece: Variant in donnees:
		var f: Variant = donnees[espece]
		if not especes.has(espece) or not f is Dictionary or not f.get("potentiel") is Dictionary \
				or not [f.get("nombre"), f.get("niveau"), f.get("stade")].all(_nombre) \
				or not f.potentiel.values().all(_nombre) or f.nombre < 1:
			continue
		fondus[espece] = {"nombre": int(f.nombre), "niveau": clampi(int(f.niveau), 1, niveau_max),
			"stade": clampi(int(f.stade), 1, 2), "boss": is_same(f.get("boss"), true), "potentiel": {}}
		for cle: String in Caracteristiques.APTITUDES:
			fondus[espece].potentiel[cle] = clampi(int(f.potentiel.get(cle, 0)), 0, Caracteristiques.PLAFOND)


static func _nombre(valeur: Variant) -> bool:
	return (valeur is int or valeur is float) and is_finite(valeur)
