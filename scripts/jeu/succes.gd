## Les succès : leur liste, ce qui les mérite et ceux déjà gagnés. Un succès gagné ne se perd jamais.
## L'identifiant sert à la fois de clé de traduction et de nom d'API sur Steamworks. La liste à recopier dans
## steam/A-FAIRE-PAR-RAPHAEL.md est comparée à celle-ci par tests/jeu/test_succes.gd.
## Presque tout se mesure dans l'état de la partie : une ancienne sauvegarde reçoit donc ce qu'elle a déjà fait.
## Une sauvage attrapée et une fusion ne laissent aucune trace : elles comptent à partir de la prochaine.
extends RefCounted

const Partie := preload("res://scripts/jeu/partie.gd")
const Duel := preload("res://scripts/croisement/duel.gd")
const CHEMIN_CROISEMENT := "res://donnees/croisement.json"
const FUSION := "SUCCES_FUSION"
const SAUVAGE := "SUCCES_SAUVAGE"
const COLLECTION := "SUCCES_COLLECTION"
## Dans l'ordre de la page. `but` : la mesure à atteindre. La collection vise toutes les espèces du jeu.
const LISTE := {
	"SUCCES_PREMIER_BOSS": {"aide": "SUCCES_PREMIER_BOSS_AIDE", "but": 1},
	"SUCCES_DIX_BOSS": {"aide": "SUCCES_DIX_BOSS_AIDE", "but": 10},
	"SUCCES_TAMPONS": {"aide": "SUCCES_TAMPONS_AIDE", "but": 30},
	"SUCCES_EVOLUTION": {"aide": "SUCCES_EVOLUTION_AIDE", "but": 1},
	"SUCCES_NIVEAU_30": {"aide": "SUCCES_NIVEAU_30_AIDE", "but": 30},
	COLLECTION: {"aide": "SUCCES_COLLECTION_AIDE", "but": 0},
	"SUCCES_PIECE_RARE": {"aide": "SUCCES_PIECE_RARE_AIDE", "but": 1},
	"SUCCES_PIECE_EPIQUE": {"aide": "SUCCES_PIECE_EPIQUE_AIDE", "but": 1},
	"SUCCES_PIECE_LEGENDAIRE": {"aide": "SUCCES_PIECE_LEGENDAIRE_AIDE", "but": 1},
	FUSION: {"aide": "SUCCES_FUSION_AIDE", "but": 1},
	"SUCCES_COMBINAISON": {"aide": "SUCCES_COMBINAISON_AIDE", "but": 1},
	"SUCCES_NAISSANCE": {"aide": "SUCCES_NAISSANCE_AIDE", "but": 1},
	SAUVAGE: {"aide": "SUCCES_SAUVAGE_AIDE", "but": 1},
	"SUCCES_RARE": {"aide": "SUCCES_RARE_AIDE", "but": 1},
	"SUCCES_DUEL": {"aide": "SUCCES_DUEL_AIDE", "but": 1},
	"SUCCES_ASCENSION_2": {"aide": "SUCCES_ASCENSION_2_AIDE", "but": 2},
	"SUCCES_ASCENSION_5": {"aide": "SUCCES_ASCENSION_5_AIDE", "but": 5},
	"SUCCES_ASCENSION_10": {"aide": "SUCCES_ASCENSION_10_AIDE", "but": 10},
}
## Rang de qualité (donnees/recettes.json) à partir duquel une pièce compte.
const RANGS := {"SUCCES_PIECE_RARE": 2, "SUCCES_PIECE_EPIQUE": 3, "SUCCES_PIECE_LEGENDAIRE": 4}

static var _exemples: Array = []

## Identifiant → true.
var acquis := {}
## Gagnés mais pas encore annoncés sur la bande, puis pas encore lus sur la page.
var a_annoncer: Array[String] = []
var a_lire: Array[String] = []
## Découvertes du profil (Collection.obtenues et .rares), partagées par le jeu. Elles survivent à une vente.
var especes_obtenues := {}
var rares_obtenus := {}


## Une mesure par succès encore à gagner ou non, jamais au-dessus du but.
func avancement(p: Partie, id: String) -> int:
	return but(p, id) if acquis.has(id) else mini(but(p, id), _mesure(p, id))


static func but(p: Partie, id: String) -> int:
	return p.especes.size() if id == COLLECTION else int(LISTE[id].but)


## Espèces déjà obtenues : l'historique du profil et l'équipe du moment. Identifiant → true.
func especes_connues(p: Partie) -> Dictionary:
	var especes := especes_obtenues.duplicate()
	for c: Dictionary in p.creatures:
		especes[c.espece] = true
	return especes


func _mesure(p: Partie, id: String) -> int:
	match id:
		"SUCCES_PREMIER_BOSS", "SUCCES_DIX_BOSS":
			return p.aventure.boss_vaincus.size()
		"SUCCES_TAMPONS":
			return p.aventure.carnet.total()
		"SUCCES_EVOLUTION":
			return int(_mons(p).any(func(c: Dictionary) -> bool: return int(c.stade) >= 2))
		"SUCCES_NIVEAU_30":
			return _mons(p).reduce(func(n: int, c: Dictionary) -> int: return maxi(n, int(c.niveau)), 0)
		COLLECTION:
			return especes_connues(p).keys().filter(func(id_espece: String) -> bool: return p.especes.has(id_espece)).size()
		"SUCCES_PIECE_RARE", "SUCCES_PIECE_EPIQUE", "SUCCES_PIECE_LEGENDAIRE":
			return int(p.atelier.recettes.keys().any(func(recette: String) -> bool:
				# Les rangs sont triés, pièces fondues ou recyclées comprises.
				var rangs := p.atelier.meilleurs_rangs(recette)
				return not rangs.is_empty() and rangs[0] >= int(RANGS[id])))
		"SUCCES_COMBINAISON":
			return mini(1, p.combinateur.nombre())
		"SUCCES_NAISSANCE":
			return int(p.creatures.any(func(c: Dictionary) -> bool: return c.has("ascendance")))
		"SUCCES_RARE":
			return int(not rares_obtenus.is_empty() or p.creatures.any(func(c: Dictionary) -> bool: return c.variante > 0)
				or p.steam.fiches().any(func(c: Dictionary) -> bool: return p.steam.confirmee(c.uid)))
		"SUCCES_DUEL":
			return int(p.duels.entrees.any(func(d: Dictionary) -> bool:
				return d.vainqueur == Duel.VAINQUEUR_JOUEUR and not contre_un_exemple(d)))
		"SUCCES_ASCENSION_2", "SUCCES_ASCENSION_5", "SUCCES_ASCENSION_10":
			return p.aventure.ascension_max
	return 0


## Les Mons présents et le meilleur de ce qui est entré dans le combinateur.
static func _mons(p: Partie) -> Array:
	return p.creatures + p.combinateur.anciens()


## Les équipes du mode local ne sont pas des joueurs. Le journal garde leur équipe exacte.
static func contre_un_exemple(duel: Dictionary) -> bool:
	if _exemples.is_empty():
		for exemple: Dictionary in Partie.lire_json(CHEMIN_CROISEMENT).get("exemples", []):
			_exemples.append(_signature(exemple.nom, exemple.equipe))
	return _exemples.has(_signature(duel.nom, duel.fantome))


static func _signature(nom: String, equipe: Array) -> Array:
	var mons := equipe.map(func(c: Dictionary) -> String: return "%s/%d/%d" % [c.espece, int(c.niveau), int(c.variante)])
	mons.sort()
	return [nom, mons]


## Rend vrai si quelque chose vient d'être gagné.
func relever(p: Partie) -> bool:
	var nouveau := false
	for id: String in LISTE:
		if not acquis.has(id) and _mesure(p, id) >= but(p, id) and gagner(id):
			nouveau = true
	return nouveau


func gagner(id: String) -> bool:
	if acquis.has(id) or not LISTE.has(id):
		return false
	acquis[id] = true
	a_annoncer.append(id)
	a_lire.append(id)
	return true


func lus() -> void:
	a_annoncer.clear()
	a_lire.clear()


func vers_dict() -> Array:
	return acquis.keys()


func depuis_dict(donnees: Variant) -> void:
	acquis.clear()
	lus()
	if donnees is Array:
		for id: Variant in donnees:
			if LISTE.has(id):
				acquis[id] = true
