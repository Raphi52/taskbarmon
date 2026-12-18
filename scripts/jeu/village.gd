## La même répartition sert à la prévision, à la bande et à la reprise hors ligne.
extends RefCounted

const RESERVE := "reserve"
const AUTO := "auto"
const AVENTURE := "aventure"

var niveaux: Dictionary = {}
var _reglages: Dictionary
var _postes: Dictionary = {}
var _especes: Dictionary
var _paliers: Array
var _bonus_boss: float
var _vaincus: Dictionary


func _init(reglages: Dictionary, especes: Dictionary, vaincus: Dictionary) -> void:
	_reglages = reglages
	_especes = especes
	_vaincus = vaincus
	var regles: Dictionary = reglages.get("village", {})
	_paliers = regles.get("ameliorations", [])
	_bonus_boss = float(regles.get("bonus_par_boss_du_metier", 0))
	for poste: Dictionary in reglages.get("postes", []):
		_postes[poste.id] = poste
	depuis_dict({})


func depuis_dict(donnees: Dictionary) -> void:
	for id: String in _postes:
		niveaux[id] = clampi(int(donnees.get(id, 1)), 1, _paliers.size() + 1)


func niveau_max() -> int:
	return _paliers.size() + 1


func poste_de_ressource(ressource: String) -> String:
	for id: String in _postes:
		if str(_postes[id].get("ressource", "")) == ressource:
			return id
	return ""


func plafond_stock(id: String) -> float:
	var base := float(_reglages.get("plafond_stock", INF))
	if not niveaux.has(id):
		return base
	var niveau: int = niveaux[id]
	if niveau <= 1:
		return base
	return float(_paliers[niveau - 2].get("plafond_stock", base))


func places(id: String) -> int:
	var base := int(_postes[id].get("places", 3))
	var niveau: int = niveaux[id]
	return base if niveau == 1 else base + int(_paliers[niveau - 2].places_en_plus)


func bonus_boss(id: String) -> float:
	var nombre := 0
	for espece: String in _vaincus:
		if _especes.has(espece) and _especes[espece].metier == id:
			nombre += 1
	return nombre * _bonus_boss


func bonus(id: String) -> float:
	var niveau: int = niveaux[id]
	return bonus_boss(id) + (0.0 if niveau == 1 else float(_paliers[niveau - 2].bonus))


func amelioration(id: String) -> Dictionary:
	if not niveaux.has(id) or niveaux[id] > _paliers.size():
		return {}
	var palier: Dictionary = _paliers[niveaux[id] - 1]
	var poste: Dictionary = _postes[id]
	var cout := {poste.ressource: int(palier.cout_local)}
	var secondaire := str(poste.get("ressource_secondaire", ""))
	var cout_sec := int(palier.get("cout_secondaire", 0))
	if cout_sec > 0 and secondaire != "" and secondaire != poste.ressource:
		cout[secondaire] = cout_sec
	return {"cout": cout,
		"places": int(poste.places) + int(palier.places_en_plus),
		"bonus": float(palier.bonus) + bonus_boss(id),
		"plafond_stock": float(palier.get("plafond_stock", float(_reglages.get("plafond_stock", INF))))}


## Une consigne explicite passe avant tout placement automatique. La simulation ne touche
## jamais aux créatures, même si la destination ou l'équipe s'avère impossible.
func repartir(creatures: Array[Dictionary], equipe: Array[int], uid: int = 0, choix: String = "") -> Dictionary:
	var libres := {}
	for id: String in _postes:
		libres[id] = places(id)
	var resultat := {}
	var ordre: Array[Dictionary] = []
	for c: Dictionary in creatures:
		resultat[c.uid] = ""
		if equipe.has(c.uid):
			continue
		var poste: String = choix if c.uid == uid else c.consigne
		if poste == RESERVE:
			continue
		if libres.get(poste, 0) > 0:
			resultat[c.uid] = poste
			libres[poste] -= 1
		else:
			ordre.append(c)
	ordre.sort_custom(_passe_avant)
	for c: Dictionary in ordre:
		var prefere: String = _especes[c.espece].metier
		if libres.get(prefere, 0) > 0:
			resultat[c.uid] = prefere
			libres[prefere] -= 1
	for c: Dictionary in ordre:
		if resultat[c.uid] != "":
			continue
		for id: String in libres:
			if libres[id] > 0:
				resultat[c.uid] = id
				libres[id] -= 1
				break
	return resultat


static func _passe_avant(a: Dictionary, b: Dictionary) -> bool:
	if a.boss != b.boss:
		return a.boss
	if (a.variante > 0) != (b.variante > 0):
		return a.variante > 0
	if a.niveau != b.niveau:
		return a.niveau > b.niveau
	return a.uid < b.uid
