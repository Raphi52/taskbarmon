## Allure provisoire des espèces, dessinées par le code tant que leurs images IA n'existent pas (règle de coupe du
## plan : aucun lot n'attend les images). Couleurs et forme reprises de art/demandes.json (« Main colors »,
## « Readable shape ») : quand l'image arrive, la créature garde la même identité.
extends RefCounted

const CreatureProvisoire := preload("res://scripts/creature_provisoire.gd")

const ALLURES := {
	"bouloche": {"couleur": "b99be0", "accent": "f5c542", "forme": CreatureProvisoire.Forme.ROND},
	"escarwagon": {"couleur": "a8d94e", "accent": "7fc8f0", "forme": CreatureProvisoire.Forme.GOUTTE},
	"capioche": {"couleur": "c98a4e", "accent": "f5c542", "forme": CreatureProvisoire.Forme.CARRE},
	"patatou": {"couleur": "dcb46c", "accent": "6cc24a", "forme": CreatureProvisoire.Forme.ROND},
	"ornisoc": {"couleur": "43aab8", "accent": "f28c28", "forme": CreatureProvisoire.Forme.ROND},
	"ratelou": {"couleur": "e2683c", "accent": "f6e6c8", "forme": CreatureProvisoire.Forme.GOUTTE},
	"tricopaga": {"couleur": "f4a9ca", "accent": "8fd9b6", "forme": CreatureProvisoire.Forme.ROND},
	"bricolin": {"couleur": "c9ccd3", "accent": "f39c34", "forme": CreatureProvisoire.Forme.GOUTTE},
	"baobo": {"couleur": "f7f2e8", "accent": "f29bb2", "forme": CreatureProvisoire.Forme.GOUTTE},
	"poelpe": {"couleur": "f590ba", "accent": "4a4f57", "forme": CreatureProvisoire.Forme.ROND},
}

## Outil tenu selon le métier (la cuisine tient une poêle, dessinée par scripts/jeu/creature_jeu.gd).
const OUTILS := {
	"mine": CreatureProvisoire.Outil.PIOCHE,
	"ferme": CreatureProvisoire.Outil.ARROSOIR,
	"atelier": CreatureProvisoire.Outil.MARTEAU,
}


## {couleur, accent, forme, outil} d'une espèce ; une espèce nouvelle reçoit des couleurs tirées de son id.
static func de(espece_id: String, metier: String) -> Dictionary:
	var allure: Dictionary = ALLURES.get(espece_id, {})
	var couleur: Color
	var accent: Color
	var forme: int
	if allure.is_empty():
		var teinte: float = float(hash(espece_id) % 360) / 360.0
		couleur = Color.from_hsv(teinte, 0.45, 0.95)
		accent = Color.from_hsv(fmod(teinte + 0.5, 1.0), 0.7, 0.95)
		forme = absi(hash(espece_id)) % 3
	else:
		couleur = Color(str(allure["couleur"]))
		accent = Color(str(allure["accent"]))
		forme = int(allure["forme"])
	return {"couleur": couleur, "accent": accent, "forme": forme,
		"outil": int(OUTILS.get(metier, CreatureProvisoire.Outil.MARTEAU)), "poele": metier == "cuisine"}
