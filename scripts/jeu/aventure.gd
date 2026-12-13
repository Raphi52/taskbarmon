## Une rencontre à la fois. La partie fournit les forces et applique les gains retournés une seule fois.
## L'horloge ne reçoit que des secondes de jeu ouvert, jamais l'heure Windows.
extends RefCounted

const MAX_AVENTURIERS := 3
const COMBAT := "combat"
const RECOLTE := "recolte"

var niveaux: Array
var etapes: Array
var priorites: Dictionary
var recolte: Dictionary
var vie_max: int
var secondes_par_coup: int
var secondes_demo_par_coup: float
var niveau := 1
var niveau_debloque := 1
var etape := 0
var id_rencontre := 0
var boss_vaincus: Dictionary = {}
var cible: Dictionary
var restant: int
var vie: int
var secondes := 0
var dernier_gain: Dictionary = {}
var repos := 0
var specialites: Dictionary = {}


func _init(regles: Dictionary) -> void:
	niveaux = regles.niveaux
	etapes = regles.etapes
	priorites = regles.priorites
	recolte = regles.recolte
	vie_max = int(regles.vie_equipe)
	secondes_par_coup = maxi(1, int(regles.secondes_par_coup))
	secondes_demo_par_coup = float(regles.secondes_demo_par_coup)
	for fiche: Dictionary in niveaux:
		specialites[fiche.boss] = float(fiche.bonus_metier)
	_commencer(1, 0)


func _commencer(numero: int, index: int) -> void:
	niveau = numero
	etape = index
	id_rencontre += 1
	secondes = 0
	vie = vie_max
	var fiche: Dictionary = niveaux[niveau - 1]
	var regle: Dictionary = etapes[etape]
	var espece := ""
	if regle.type == "boss":
		espece = fiche.boss
	elif regle.type == "ennemi":
		espece = fiche.ennemis[etape >> 1]
	restant = _resistance(fiche, regle)
	cible = {"type": regle.type, "espece": espece, "total": restant,
		"poste": _poste(fiche, etape), "riposte": int(fiche.riposte)}


static func _resistance(fiche: Dictionary, regle: Dictionary) -> int:
	return maxi(1, roundi(float(fiche.pv) * float(regle.force)))


static func _poste(fiche: Dictionary, index: int) -> String:
	return fiche.postes[mini(index >> 1, 1)]


## Temps d'un parcours complet du niveau actuel à forces constantes, hors repos.
## Chaque cible repart à pleine vie. Une victoire impossible est indiquée par -1.
func duree_parcours(forces: Dictionary) -> int:
	var fiche: Dictionary = niveaux[niveau - 1]
	var total := 0
	for i: int in etapes.size():
		var regle: Dictionary = etapes[i]
		var recolte: bool = regle.type == "ressource"
		var force: float = forces[_poste(fiche, i) if recolte else "combat"]
		var coups := ceili(float(_resistance(fiche, regle)) / maxi(1, roundi(force)))
		if not recolte and (coups - 1) * int(fiche.riposte) >= vie_max:
			return -1
		total += coups
	return total * secondes_par_coup


## Le choix d'une étape débloquée recommence au premier ennemi, même au dernier niveau.
func rejouer(numero: int) -> bool:
	if numero < 1 or numero > niveau_debloque:
		return false
	dernier_gain = {}
	repos = 0
	_commencer(numero, 0)
	return true


func aptitude() -> String:
	return str(cible.poste) if cible.type == "ressource" else COMBAT


## Les prises de combat restent distinctes des gisements. La richesse d'une carte
## est un multiplicateur par poste, neutre si la carte n'en définit pas.
func butin(index: int, force: float) -> int:
	var regle: Dictionary = etapes[index]
	if regle.type != "ressource":
		return int(regle.butin)
	var fiche: Dictionary = niveaux[niveau - 1]
	var richesse: float = fiche.get("richesse", {}).get(_poste(fiche, index), 1.0)
	var bonus := float(recolte.bonus_max) * force / (force + float(recolte.force_demi_bonus))
	return roundi(float(regle.butin) * richesse * (1.0 + bonus))


func prevoir_gains(forces: Dictionary) -> Array[Dictionary]:
	var gains: Array[Dictionary] = []
	for i: int in etapes.size():
		var poste := _poste(niveaux[niveau - 1], i)
		gains.append({"type": etapes[i].type, "poste": poste, "obtenu": butin(i, forces[poste])})
	return gains


## Appel à chaque seconde. Le dernier coup décide avant la riposte. Après un revers, l'équipe
## s'entraîne sur le palier précédent, puis retente naturellement le niveau perdu.
func avancer(force_equipe: float) -> Dictionary:
	if repos > 0:
		repos -= 1
		return {}
	secondes += 1
	if secondes < secondes_par_coup:
		return {}
	secondes = 0
	restant = maxi(0, restant - maxi(1, roundi(force_equipe)))
	if restant > 0 and cible.type != "ressource":
		vie = maxi(0, vie - int(cible.riposte))
	if restant > 0 and vie > 0:
		return {}
	var regle: Dictionary = etapes[etape]
	dernier_gain = {"type": cible.type, "espece": cible.espece, "id_rencontre": id_rencontre,
		"poste": cible.poste, "xp": int(regle.xp), "obtenu": butin(etape, force_equipe) if vie > 0 else 0,
		"quantite": 0, "credite": 0.0,
		"defaite": vie == 0, "capture": false}
	if vie == 0:
		dernier_gain.xp = 0
		_commencer(maxi(1, niveau - 1), 0)
		repos = secondes_par_coup * 3
	elif cible.type == "boss":
		dernier_gain.capture = not boss_vaincus.has(cible.espece)
		var suivant: int = mini(niveaux.size(), niveau + 1)
		niveau_debloque = maxi(niveau_debloque, suivant)
		_commencer(suivant, 0)
		repos = secondes_par_coup * 3
	else:
		_commencer(niveau, etape + 1)
	return dernier_gain


func vers_dict() -> Dictionary:
	return {"niveau": niveau, "niveau_debloque": niveau_debloque, "etape": etape,
		"id_rencontre": id_rencontre, "restant": restant, "vie": vie, "secondes": secondes,
		"boss_vaincus": boss_vaincus.duplicate(), "repos": repos, "dernier_gain": dernier_gain.duplicate()}


func depuis_dict(d: Dictionary) -> void:
	niveau_debloque = clampi(int(d.get("niveau_debloque", 1)), 1, niveaux.size())
	id_rencontre = maxi(0, int(d.get("id_rencontre", 1)) - 1)
	_commencer(clampi(int(d.get("niveau", 1)), 1, niveau_debloque), clampi(int(d.get("etape", 0)), 0, etapes.size() - 1))
	restant = clampi(int(d.get("restant", restant)), 1, restant)
	vie = clampi(int(d.get("vie", vie_max)), 1, vie_max)
	secondes = clampi(int(d.get("secondes", 0)), 0, secondes_par_coup - 1)
	boss_vaincus.clear()
	for espece: String in d.get("boss_vaincus", {}):
		boss_vaincus[espece] = int(d.boss_vaincus[espece])
	dernier_gain = d.get("dernier_gain", {}).duplicate()
	for cle: String in ["id_rencontre", "xp", "quantite", "obtenu"]:
		if dernier_gain.has(cle):
			dernier_gain[cle] = int(dernier_gain[cle])
	if dernier_gain.has("quantite"):
		dernier_gain.obtenu = dernier_gain.get("obtenu", dernier_gain.quantite)
		dernier_gain.credite = float(dernier_gain.get("credite", dernier_gain.quantite))
	repos = clampi(int(d.get("repos", 0)), 0, secondes_par_coup * 3)
