## Ancien départ du jeu : trois Mons et trois places d'équipe. Décor des tests dont le sujet n'est pas le départ :
## leurs mesures (durées, stocks, records) ont été prises avec lui. Le vrai départ, un seul Mon et Renfort dans
## l'arbre du village, est vérifié par tests/jeu/test_places_equipe.gd.
## « Tout seul » y est éteint : le village ne dépense rien pendant une mesure. Allumé, comme au vrai départ, il est
## vérifié par tests/jeu/test_tout_seul.gd.
extends RefCounted

const DEPART := {"especes": ["bouloche", "patatou", "bricolin"],
	"priorites": {"bouloche": "recolte", "patatou": "combat", "bricolin": "combat"},
	"ressources": {"minerai": 0, "recolte": 0, "outils": 0, "plats": 0}}
## Les talents du village que ce décor possède sans les avoir achetés.
const TALENTS := {"renfort": 2}


## À la place de Partie.nouvelle(). Les places viennent de Renfort, au rang max : elles restent à la relecture.
static func nouvelle(partie: RefCounted) -> void:
	partie.reglages.depart = DEPART.duplicate(true)
	partie.nouvelle()
	partie.activer_tout_seul(false)
	partie._talents_village.offrir_places()
	partie.automatique()


## Partie que le jeu vient d'ouvrir lui-même (scenes/bande.tscn). Neuve, elle reçoit les deux Mons qui manquent,
## comme à l'ancien départ ; relue, elle garde ses Mons. Les deux suivent les réglages de départ du décor,
## « Tout seul » éteint.
static func completer(partie: RefCounted) -> void:
	partie.reglages.depart = DEPART.duplicate(true)
	partie.activer_tout_seul(false)
	if partie.creatures.size() != 1:
		return
	partie.trouver(1).priorite = DEPART.priorites.bouloche
	partie._talents_village.offrir_places()
	for espece: String in DEPART.especes.slice(1):
		partie.ajouter_creature(espece, 1, 0, "depart")
	partie.automatique()


## Le jeu ouvre aussi une partie neuve quand le compte Steam change (Jeu._changer_profil) : même décor pour elle.
static func suivre_les_comptes(jeu: Node) -> void:
	var service: Object = jeu.get("_service")
	if service == null:
		return
	service.set("accepter_profil", func() -> bool:
		var accepte: bool = jeu.call("_changer_profil")
		completer(jeu.get("partie"))
		return accepte)
