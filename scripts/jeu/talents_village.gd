## Talents achetés pour tout le village. Les bonus sont en points de pourcentage, sauf les places d'équipe de Renfort.
extends RefCounted

# Le Mon seul du départ, sans clic (graine 13, mesuré le 2026-12-25) : une branche à 3 min, sa spécialité à 9 min 30,
# Renfort rang 1 à 25 min, rang 2 à 2 h 09. Les plats n'interviennent qu'aux rangs suivants, sous les plafonds du
# village niveau 1.
const PRIX_BASE := [
	{"minerai": 6, "recolte": 5, "outils": 4},
	{"minerai": 75, "recolte": 60, "outils": 45, "plats": 20},
	{"minerai": 400, "recolte": 320, "outils": 240, "plats": 120},
]
const PRIX_SPECIALITE := [
	{"minerai": 18, "recolte": 10, "outils": 10},
	{"minerai": 150, "recolte": 120, "outils": 90, "plats": 40},
	{"minerai": 800, "recolte": 640, "outils": 480, "plats": 240},
]
## Places de l'équipe d'aventure, comme dans Task Bar Hero : la 2e tôt et pour peu, la 3e comme grand objectif.
## Un rang = une place de plus que la place de départ.
const PRIX_RENFORT := [
	{"minerai": 40, "recolte": 15, "outils": 30},
	{"minerai": 1200, "recolte": 1000, "outils": 800, "plats": 400},
]
const PLACES := "places_equipe"

# Les identifiants sont aussi les clés de sauvegarde. Le centre Village n'est pas achetable.
var _catalogue := {
	"production": _fiche("Coup de patte", "", ["mine", "atelier", "ferme", "cuisine"]),
	"mine_atelier": _fiche("Pattes de fer", "production", ["mine", "atelier"]),
	"ferme_cuisine": _fiche("Pattes vertes", "production", ["ferme", "cuisine"]),
	"apprentissage": _fiche("Soif de savoir", "", ["xp_travail", "xp_aventure"]),
	"xp_travail": _fiche("À l’ouvrage", "apprentissage", ["xp_travail"]),
	"xp_aventure": _fiche("En vadrouille", "apprentissage", ["xp_aventure"]),
	"couveuse": _fiche("Nid douillet", "", ["jeu_ouvert", "hors_ligne"]),
	"jeu_ouvert": _fiche("Veille attentive", "couveuse", ["jeu_ouvert"]),
	"hors_ligne": _fiche("Douce nuit", "couveuse", ["hors_ligne"]),
	# Tout près du centre, comme la 2e place de Task Bar Hero. Bonus en places, pas en pourcentage.
	"renfort": _fiche("Renfort", "", [PLACES], PRIX_RENFORT, 1),
}
var _rangs := {}
var _bonus := {}


static func _fiche(nom: String, parent: String, effets: Array, prix: Array = [], points := 0) -> Dictionary:
	if prix.is_empty():
		prix = PRIX_BASE if parent == "" else PRIX_SPECIALITE
	if points == 0:
		points = 2 if parent == "" else 4
	return {"nom": nom, "parent": parent, "effets": effets, "prix": prix,
		"maximum": prix.size(), "bonus_par_rang": points}


func catalogue() -> Dictionary:
	return _catalogue.duplicate(true)


func consulter(id: String, peut_payer: Callable) -> Dictionary:
	var fiche: Dictionary = _catalogue.get(id, {})
	var rang: int = _rangs.get(id, 0)
	var maximum: int = fiche.get("maximum", 0)
	var parent: String = fiche.get("parent", "")
	var points: int = fiche.get("bonus_par_rang", 0)
	var prix: Dictionary = fiche.prix[rang].duplicate() if rang < maximum else {}
	var refus := ""
	if fiche.is_empty():
		refus = "inconnu"
	elif rang == maximum:
		refus = "maximum"
	elif parent != "" and not _rangs.has(parent):
		refus = "parent"
	elif not peut_payer.call(prix):
		refus = "ressources"
	return {"id": id, "nom": fiche.get("nom", ""), "rang": rang, "maximum": maximum,
		"parent": parent, "prix": prix, "bonus_actuel": rang * points,
		"bonus_suivant": mini(rang + 1, maximum) * points, "refus": refus}


func acheter(id: String, peut_payer: Callable, payer: Callable) -> bool:
	var offre := consulter(id, peut_payer)
	if offre.refus != "" or not payer.call(offre.prix):
		return false
	_rangs[id] = offre.rang + 1
	_recalculer_bonus()
	return true


## Une seule somme par cible, commune aux projections et au déroulement réel.
func bonus(cible: String) -> int:
	return _bonus.get(cible, 0)


func facteur(cible: String) -> float:
	return 1.0 + bonus(cible) / 100.0


## Parties d'avant les places à débloquer : leur équipe de trois reste entière, Renfort déjà au rang max.
func offrir_places() -> void:
	_rangs.renfort = _catalogue.renfort.maximum
	_recalculer_bonus()


func _recalculer_bonus() -> void:
	_bonus.clear()
	for id: String in _rangs:
		var fiche: Dictionary = _catalogue[id]
		for cible: String in fiche.effets:
			_bonus[cible] = bonus(cible) + _rangs[id] * fiche.bonus_par_rang


func vers_dict() -> Dictionary:
	return _rangs.duplicate()


func depuis_dict(donnees: Variant) -> void:
	_rangs.clear()
	if donnees is Dictionary:
		for id: String in _catalogue:
			var rang: Variant = donnees.get(id)
			# Les nombres du JSON reviennent en flottants. Ni arrondi ni rang offert en cas d'erreur.
			if (rang is int or rang is float) and rang >= 1 and rang <= _catalogue[id].maximum and rang == int(rang):
				_rangs[id] = int(rang)
		# Vérifier après lecture de tous les parents, quel que soit l'ordre du fichier.
		for id: String in _rangs.keys():
			var parent: String = _catalogue[id].parent
			if parent != "" and not _rangs.has(parent):
				_rangs.erase(id)
	_recalculer_bonus()
