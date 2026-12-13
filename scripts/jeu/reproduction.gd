## L'œuf est autonome dès le paiement. Il ne contient ni référence aux parents
## vivants ni copie de leur inventaire. Les mêmes données expliquent la naissance.
extends RefCounted

const Caracteristiques := preload("res://scripts/jeu/caracteristiques.gd")
const CLES := Caracteristiques.APTITUDES
const PARENTS := ["a", "b"]

var oeuf: Dictionary = {}


func reserve(uid: int) -> bool:
	return not oeuf.is_empty() and (oeuf.a.uid == uid or oeuf.b.uid == uid)


func absents(equipe: Array[int]) -> Array[int]:
	if oeuf.is_empty():
		return equipe
	var liste := equipe.duplicate()
	liste.append(oeuf.a.uid)
	liste.append(oeuf.b.uid)
	return liste


static func _parent(c: Dictionary) -> Dictionary:
	return {"uid": int(c.uid), "espece": str(c.espece),
		"potentiel": Caracteristiques.potentiel(c.uid, c.espece, c.potentiel)}


static func valeur(parent: Dictionary, cle: String, gain: int) -> int:
	return mini(Caracteristiques.PLAFOND, int(parent.potentiel[cle]) + gain)


## Deux aptitudes différentes, une par parent. Si leurs meilleurs domaines
## coïncident, montrer la paire dont le total est le plus élevé.
static func objectifs(a: Dictionary, b: Dictionary, gain: int) -> Dictionary:
	var total := -1
	var paire := {}
	for x: String in CLES:
		for y: String in CLES:
			var somme: int = a.potentiel[x] + b.potentiel[y]
			if x != y and somme > total:
				total = somme
				paire = {"a": x, "b": y}
	# 4 filiations équiprobables pour ces deux colonnes. Même l'autre parent
	# peut suffire pour atteindre le seuil, notamment près du plafond.
	var succes := 0
	for premier: Dictionary in [a, b]:
		for second: Dictionary in [a, b]:
			if valeur(premier, paire.a, gain) >= a.potentiel[paire.a] \
					and valeur(second, paire.b, gain) >= b.potentiel[paire.b]:
				succes += 1
	paire.chance = succes * 25
	return paire


func commencer(a: Dictionary, b: Dictionary, offre: Dictionary, hasard: RandomNumberGenerator) -> void:
	var sources := {}
	for cle: String in CLES:
		sources[cle] = PARENTS[hasard.randi_range(0, 1)]
	oeuf = {"a": _parent(a), "b": _parent(b), "sources": sources, "gain": offre.gain,
		"cout": offre.cout.duplicate(), "duree": offre.duree, "restant": float(offre.duree)}


## Retirer l'œuf avant les signaux de naissance, y compris si un abonné sauvegarde.
func avancer(secondes: float) -> Dictionary:
	if oeuf.is_empty():
		return {}
	oeuf.restant = maxf(0.0, float(oeuf.restant) - secondes)
	if oeuf.restant > 0.0:
		return {}
	var naissance := oeuf
	oeuf = {}
	naissance.erase("restant")
	return naissance


static func potentiel(filiation: Dictionary) -> Dictionary:
	var resultat := {}
	for cle: String in CLES:
		resultat[cle] = valeur(filiation[filiation.sources[cle]], cle, filiation.gain)
	return resultat


## Liste blanche commune au chargement de l'œuf et de l'ascendance du bébé.
## Les UID historiques n'ont plus besoin de désigner des créatures présentes.
static func relire(d: Dictionary, especes: Dictionary) -> Dictionary:
	if d.is_empty() or not d.get("sources") is Dictionary or not d.get("cout") is Dictionary:
		return {}
	var fiche := {}
	for id: String in PARENTS:
		if not d.get(id) is Dictionary:
			return {}
		var parent: Dictionary = d[id]
		if not especes.has(parent.get("espece", "")) or int(parent.get("uid", 0)) <= 0 \
				or not parent.get("potentiel") is Dictionary:
			return {}
		fiche[id] = _parent(parent)
	if fiche.a.uid == fiche.b.uid:
		return {}
	fiche.sources = {}
	for cle: String in CLES:
		if d.sources.get(cle) not in PARENTS:
			return {}
		fiche.sources[cle] = d.sources[cle]
	fiche.gain = clampi(int(d.get("gain", 0)), 0, Caracteristiques.PLAFOND)
	fiche.cout = {"plats": maxi(0, int(d.cout.get("plats", 0)))}
	fiche.duree = maxi(1, int(d.get("duree", 1)))
	return fiche


func depuis_dict(d: Dictionary, especes: Dictionary) -> void:
	oeuf = relire(d, especes)
	if not oeuf.is_empty():
		oeuf.restant = clampf(float(d.get("restant", oeuf.duree)), 0.0, oeuf.duree)
