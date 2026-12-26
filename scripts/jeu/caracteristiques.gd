## Aptitudes innées du village et du parcours. Les duels utilisent uniquement niveau et stade.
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


## Chaque type retrouve la même base chez son nouveau propriétaire, sans lire les
## valeurs du vendeur ni relancer un dé à chaque reconnexion.
static func shiny(espece: String, variante: int, metier: String, garanties: Array) -> Dictionary:
	var valeurs := potentiel(variante, espece)
	var paire: Array = garanties[variante - 1]
	valeurs.combat = int(paire[0])
	valeurs[metier] = int(paire[1])
	return valeurs


## 10 points au niveau 1 sans potentiel. La spécialité du boss s'applique à son métier seul,
## à l'atelier comme devant une ressource du même type.
static func stats(creature: Dictionary, metier: String, travail: Dictionary, bonus_metier: float) -> Dictionary:
	var resultat := {}
	var progression := _progression(creature, travail)
	for cle: String in APTITUDES:
		resultat[cle] = _valeur(creature, cle, metier, progression, bonus_metier)
	return resultat


static func stat(creature: Dictionary, cle: String, metier: String, travail: Dictionary, bonus_metier: float) -> float:
	return _valeur(creature, cle, metier, _progression(creature, travail), bonus_metier)


static func _progression(creature: Dictionary, travail: Dictionary) -> float:
	var progression: float = 1.0 + float(travail.get("bonus_par_niveau", 0.1)) * (int(creature.niveau) - 1)
	return progression * float(travail.get("multiplicateur_stade2", 1.5)) if int(creature.stade) == 2 else progression


static func _valeur(creature: Dictionary, cle: String, metier: String, progression: float, bonus_metier: float) -> float:
	var valeur: float = (10.0 + 0.04 * float(creature.potentiel[cle])) * progression
	return valeur * (1.0 + bonus_metier) if cle == metier else valeur
