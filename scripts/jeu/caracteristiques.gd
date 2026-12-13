## Les aptitudes innées restent indépendantes de la progression. Ni variante ni score de duel ici.
extends RefCounted

const APTITUDES := ["combat", "mine", "ferme", "atelier", "cuisine"]
const PLAFOND := 100


## Les valeurs manquantes (notamment en v1) se reconstituent sans consommer le hasard de la partie.
static func potentiel(uid: int, espece: String, valeurs: Dictionary = {}) -> Dictionary:
	var resultat := {}
	for cle: String in APTITUDES:
		var empreinte: int = ("%s/%d/%s" % [espece, uid, cle]).hash()
		resultat[cle] = clampi(int(valeurs.get(cle, empreinte % (PLAFOND + 1))), 0, PLAFOND)
	return resultat


## 10 points au niveau 1 sans potentiel. La spécialité du boss s'applique à son métier seul,
## à l'atelier comme devant une ressource du même type.
static func stats(creature: Dictionary, metier: String, travail: Dictionary, bonus_metier: float) -> Dictionary:
	var progression: float = 1.0 + float(travail.get("bonus_par_niveau", 0.1)) * (int(creature.niveau) - 1)
	if int(creature.stade) == 2:
		progression *= float(travail.get("multiplicateur_stade2", 1.5))
	var resultat := {}
	for cle: String in APTITUDES:
		var valeur: float = (10.0 + 0.04 * float(creature.potentiel[cle])) * progression
		if cle == metier:
			valeur *= 1.0 + bonus_metier
		resultat[cle] = valeur
	return resultat
