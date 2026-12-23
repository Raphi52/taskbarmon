## Les paliers au-delà des trente tampons : mêmes dix cartes, plus de vie, de riposte, de récolte et d'XP.
## Croissance de puissance faible : elle reste finie à tout palier. Le palier 1 rend les cartes d'origine, sans copie.
extends RefCounted

var _regles: Dictionary
var _niveaux: Array
## Une seule table gardée : on joue ou on regarde un palier à la fois, jamais tous.
var _palier := 1
var _cartes: Array


func _init(regles: Dictionary, niveaux: Array) -> void:
	_regles = regles
	_niveaux = niveaux
	_cartes = niveaux


func facteur(nom: String, palier: int) -> float:
	var part := float(_regles.get("parts", {}).get(nom, 0.0))
	return 1.0 + part * pow(maxi(1, palier) - 1, float(_regles.get("exposant", 1.0)))


func regle(nom: String) -> int:
	return int(_regles.get(nom, 0))


func cartes(palier: int) -> Array:
	if palier <= 1:
		return _niveaux
	if palier != _palier:
		_palier = palier
		_cartes = _niveaux.map(_renforcer.bind(palier))
	return _cartes


func _renforcer(origine: Dictionary, palier: int) -> Dictionary:
	var fiche := origine.duplicate()
	# Ces champs ne servent qu'à relire d'anciennes positions du palier 1.
	for ancien: String in ["avant_reequilibrage", "riposte_avant_competences", "riposte_precedente"]:
		fiche.erase(ancien)
	for cle: String in ["pv", "pv_boss"]:
		if fiche.has(cle):
			fiche[cle] = roundi(float(fiche[cle]) * facteur("vie", palier))
	fiche.riposte = roundi(float(fiche.riposte) * facteur("riposte", palier))
	var richesse := {}
	for poste: String in fiche.postes:
		richesse[poste] = float(fiche.get("richesse", {}).get(poste, 1.0)) * facteur("recolte", palier)
	fiche.richesse = richesse
	return fiche


## Chances par qualité, en dix-millièmes. Elles glissent vers celles du sommet sans jamais les dépasser.
func chances(ligne: Array, palier: int) -> Array[int]:
	var sommet: Array = _regles.get("qualites_sommet", ligne)
	var rang := float(maxi(1, palier) - 1)
	var part := rang / (rang + maxf(1.0, float(_regles.get("qualites_demi", 1))))
	var resultat: Array[int] = []
	for i: int in ligne.size():
		resultat.append(roundi(100.0 * lerpf(float(ligne[i]), float(sommet[i]), part)))
	return resultat
