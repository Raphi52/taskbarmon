## Boss de la semaine entre amis : une coopération sans serveur (donnees/croisement.json, section boss_semaine).
##
## Chaque semaine, du lundi 0 h UTC au lundi suivant, le même boss et les mêmes points de vie sur tous les PC : il
## tourne parmi les boss de l'aventure (donnees/aventure.json, niveaux[].boss). À chaque passage d'une équipe sur la
## bande (scripts/croisement/croisement.gd), l'équipe du joueur et l'équipe qui passe le frappent ensemble : ces coups
## forment la part du joueur. Elle part avec son équipe-fantôme (champ « boss » de scripts/croisement/equipe_fantome.gd),
## et la part de chaque ami revient de la même façon. Le total vaut la part du joueur plus celle de chaque ami pour la
## même semaine. Un rival (inconnu du classement mondial) frappe quand il passe, mais sa propre part ne compte pas.
## Sans serveur, rien ne prouve le fichier d'un ami : sa part compte au plus pour part_ami_max_pourcent des points de
## vie, si bien qu'un fichier forgé ne donne jamais tous les paliers à lui seul (AGENTS.md, Robots).
##
## Les paliers atteints par le total se créditent tout seuls (donner_paliers, aucun clic), une seule fois, dans la caisse
## du compte (Partie.crediter) : jamais un objet Steam. Les dégâts suivent Duel.combattant, qui ne regarde que le niveau
## et le stade : ni l'espèce ni la variante (rien de ce qui se vend ne rend plus fort). Aucun hasard.
## Ce qui vient d'un autre PC ou de la sauvegarde est relu sans confiance ; une donnée refusée n'est jamais une erreur.
extends RefCounted

## Un coup, la part d'un ami ou un palier crédité a changé ce que montre l'écran Duels : il se redessine aussitôt.
signal modifie

const Duel := preload("res://scripts/croisement/duel.gd")
const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")

const CHEMIN_REGLAGES := "res://donnees/croisement.json"
const SECONDES_SEMAINE := 604800
## Lundi 5 janvier 1970, 0 h UTC : le premier lundi de l'heure Unix (le 1er janvier 1970 était un jeudi).
const LUNDI_ORIGINE := 345600
## Un nom plus long est coupé (comme ServiceEnLigne.NOM_MAX).
const NOM_MAX := 16
## Une semaine sauvegardée au-delà (plus de 190 000 ans) est refusée : elle ne vient pas d'une vraie horloge.
const SEMAINE_MAX := 10000000
## Borne de toute quantité relue : bien au-delà du jeu, loin du débordement d'un entier.
const VALEUR_MAX := 1000000000
## Bornes du calcul d'un coup : un niveau ou un réglage absurde ne fait pas déborder un entier.
const NIVEAU_MAX := 1000
const COUPS_MAX := 1000
const DEFAUTS := {"pv": 20000, "coups_par_passage": 2, "parts_max": 30, "part_ami_max_pourcent": 40}
const PALIERS_PAR_DEFAUT := [
	{"pourcent": 10, "gains": {"minerai": 12, "recolte": 12}},
	{"pourcent": 25, "gains": {"minerai": 18, "recolte": 18, "outils": 10}},
	{"pourcent": 50, "gains": {"outils": 16, "plats": 12}},
	{"pourcent": 100, "gains": {"minerai": 30, "recolte": 30, "outils": 20}},
]

## Heure Unix (secondes). Les tests la remplacent pour choisir la semaine.
var horloge: Callable = Time.get_unix_time_from_system

## Réglages relus par configurer.
var pv_max: int = DEFAUTS.pv
var coups_par_passage: int = DEFAUTS.coups_par_passage
var parts_max: int = DEFAUTS.parts_max
## Part d'un seul ami comptée au plus, en pour cent des points de vie (1 à 100).
var part_ami_pourcent: int = DEFAUTS.part_ami_max_pourcent
## [{pourcent, gains: {ressource: quantité}}] triés par pourcentage, sans doublon.
var paliers: Array[Dictionary] = []
var boss_possibles: PackedStringArray = []

## État de la semaine. Semaine, part du joueur et paliers donnés sont sauvegardés (vers_dict, depuis_dict).
var semaine: int = -1
var ma_part: int = 0
## Parts des amis pour cette semaine : {nom: dégâts}. Une copie de leurs fichiers, jamais sauvegardée : elle revient à
## chaque lecture des équipes (au lancement, puis toutes les 15 minutes). Les paliers donnés, eux, restent donnés.
var parts: Dictionary = {}
## Pourcentages des paliers déjà crédités cette semaine.
var donnes: Array[int] = []


func _init() -> void:
	configurer(null, null)


## `regles` : la section boss_semaine de croisement.json ; `niveaux` : niveaux de aventure.json (leur « boss »).
## Section absente : valeurs par défaut. Points de vie ≤ 0 : 1. Paliers triés, ramenés à 1..100 %, doublons fusionnés.
func configurer(regles: Variant, niveaux: Variant) -> void:
	var r: Dictionary = regles if regles is Dictionary else {}
	pv_max = _borne(r.get("pv"), DEFAUTS.pv, 1)
	coups_par_passage = mini(_borne(r.get("coups_par_passage"), DEFAUTS.coups_par_passage, 1), COUPS_MAX)
	parts_max = _borne(r.get("parts_max"), DEFAUTS.parts_max, 1)
	part_ami_pourcent = mini(_borne(r.get("part_ami_max_pourcent"), DEFAUTS.part_ami_max_pourcent, 1), 100)
	paliers = _relire_paliers(r.get("paliers", PALIERS_PAR_DEFAUT))
	boss_possibles = PackedStringArray()
	if niveaux is Array:
		for niveau: Variant in niveaux:
			var espece: Variant = (niveau as Dictionary).get("boss") if niveau is Dictionary else null
			if espece is String and not (espece as String).is_empty() and not boss_possibles.has(espece):
				boss_possibles.append(espece)


## Numéro de la semaine (du lundi 0 h UTC au lundi suivant) d'une heure Unix.
static func semaine_de(heure: float) -> int:
	return floori((heure - LUNDI_ORIGINE) / float(SECONDES_SEMAINE))


## Passe à la semaine de l'horloge : nouveau boss, points de vie pleins, parts et paliers remis à zéro. Une horloge
## reculée d'une semaine au plus garde l'état, comme le rattrapage hors ligne ignore un temps négatif ; un état en
## avance de plus d'une semaine est refusé. Vrai si l'état a été remis à zéro.
func actualiser() -> bool:
	var maintenant: Variant = horloge.call() if horloge.is_valid() else null
	if not _est_nombre(maintenant):
		return false
	var courante := semaine_de(float(maintenant))
	if courante == semaine or (courante < semaine and semaine - courante <= 1):
		return false
	_vider(courante)
	return true


func semaine_courante() -> int:
	actualiser()
	return semaine


## Secondes avant le prochain lundi 0 h UTC (le boss suivant), 0 si l'horloge ne répond pas.
func secondes_restantes() -> int:
	var maintenant: Variant = horloge.call() if horloge.is_valid() else null
	if not _est_nombre(maintenant):
		return 0
	return maxi(0, (semaine + 1) * SECONDES_SEMAINE + LUNDI_ORIGINE - int(maintenant))


## Espèce du boss de la semaine (un boss de l'aventure, chacun son tour), "" sans boss connu.
func boss() -> String:
	if boss_possibles.is_empty():
		return ""
	return boss_possibles[posmod(semaine, boss_possibles.size())]


## Dégâts de la semaine : la part du joueur plus celle de chaque ami, jamais plus que les points de vie du boss.
func total() -> int:
	var somme := ma_part
	for nom: String in parts:
		somme += int(parts[nom])
	return mini(somme, pv_max)


func restants() -> int:
	return pv_max - total()


## Le plus qu'un seul ami peut apporter : part_ami_pourcent des points de vie, au moins 1.
func part_ami_max() -> int:
	return maxi(1, floori(pv_max * part_ami_pourcent / 100.0))


## Une équipe passe : elle frappe le boss avec celle du joueur. Coup = (attaque de chaque créature des deux équipes,
## Duel.combattant) × coups_par_passage, borné aux points de vie restants, ajouté à la part du joueur. Rend le coup.
## Un membre mal formé compte au niveau 1, comme dans le duel ; une équipe vide ne frappe pas.
func frapper(equipe_joueur: Variant, equipe_visiteur: Variant, regles_duel: Dictionary, niveau_evolution: int) -> int:
	actualiser()
	var force := 0
	for equipe: Variant in [equipe_joueur, equipe_visiteur]:
		if not equipe is Array:
			continue
		for membre: Variant in (equipe as Array).slice(0, EquipeFantome.TAILLE_EQUIPE):
			var niveau: Variant = (membre as Dictionary).get("niveau") if membre is Dictionary else null
			var lu: int = int(clampf(float(niveau), 1.0, NIVEAU_MAX)) if _est_nombre(niveau) else 1
			force += int(Duel.combattant({"niveau": lu}, regles_duel, niveau_evolution)["attaque"])
	var coup := clampi(force * coups_par_passage, 0, restants())
	ma_part += coup
	if coup > 0:
		modifie.emit()
	return coup


## Les équipes reçues des amis (ServiceEnLigne.fantomes_recus) : la part de chacun, prise dans son fichier pour cette
## semaine. Le fichier porte un total cumulé, donc la plus grande part reçue reste. Vrai si une part a grandi.
func recevoir(fantomes: Variant) -> bool:
	actualiser()
	if not fantomes is Array:
		return false
	var change := false
	for fantome: Variant in fantomes:
		if not fantome is Dictionary or (fantome as Dictionary).get("rival") == true:
			continue
		var nom := _nom((fantome as Dictionary).get("nom"))
		var degats := part_lue((fantome as Dictionary).get("boss"))
		if nom.is_empty() or degats <= int(parts.get(nom, 0)):
			continue
		parts[nom] = degats
		change = true
	_tailler()
	if change:
		modifie.emit()
	return change


## La part d'un ami, ou -1 si elle est refusée : {d: dégâts, s: semaine}, entiers positifs ou nuls, de cette semaine.
## Une part plus grande est ramenée à part_ami_max().
func part_lue(champ: Variant) -> int:
	if not champ is Dictionary:
		return -1
	var d: Variant = (champ as Dictionary).get("d")
	var s: Variant = (champ as Dictionary).get("s")
	if not _entier_positif(d) or not _entier_positif(s) or float(s) != float(semaine):
		return -1
	return int(minf(float(d), float(part_ami_max())))


## Crédite les paliers que le total vient d'atteindre, dans l'ordre, une seule fois chacun. `crediter(ressource,
## quantité)` rend ce qui est vraiment entré (Partie.crediter) : c'est ce qui est rendu, [{pourcent, gains}].
func donner_paliers(crediter: Callable) -> Array[Dictionary]:
	actualiser()
	var donnes_ici: Array[Dictionary] = []
	var atteint := total()
	for palier: Dictionary in paliers:
		var pourcent: int = palier.pourcent
		if donnes.has(pourcent) or atteint * 100 < pourcent * pv_max:
			continue
		donnes.append(pourcent)
		var recu := {}
		for ressource: String in palier.gains:
			recu[ressource] = float(crediter.call(ressource, float(palier.gains[ressource]))) if crediter.is_valid() else 0.0
		donnes_ici.append({"pourcent": pourcent, "gains": recu})
	if not donnes_ici.is_empty():
		modifie.emit()
	return donnes_ici


## Ce qui part avec l'équipe-fantôme : {d, s}, ou {} tant que le joueur n'a pas frappé cette semaine.
func publication() -> Dictionary:
	actualiser()
	return {} if ma_part <= 0 else {"d": ma_part, "s": semaine}


## Les participants, plus gros dégâts d'abord (à égalité par nom) : [{nom, degats, moi}], nom vide pour le joueur.
func classement() -> Array[Dictionary]:
	actualiser()
	var lignes: Array[Dictionary] = [{"nom": "", "degats": ma_part, "moi": true}]
	for nom: String in parts:
		lignes.append({"nom": nom, "degats": int(parts[nom]), "moi": false})
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.degats) != int(b.degats):
			return int(a.degats) > int(b.degats)
		return str(a.nom) < str(b.nom))
	return lignes


func vers_dict() -> Dictionary:
	return {"s": semaine, "moi": ma_part, "donnes": donnes.duplicate()}


## Sauvegarde relue : absente ou mal typée (semaine, part du joueur ou paliers qui ne sont pas du bon type) = état
## neuf. Une part négative vaut 0, une part énorme est bornée aux points de vie ; un palier inconnu ou répété est
## ignoré. Puis la semaine de l'horloge s'applique (actualiser).
func depuis_dict(donnees: Variant) -> void:
	_vider(-1)
	if donnees is Dictionary:
		_relire(donnees)
	actualiser()


func _relire(d: Dictionary) -> void:
	var paliers_donnes: Variant = d.get("donnes")
	if not _entier(d.get("s")) or float(d.s) > SEMAINE_MAX or not _est_nombre(d.get("moi")) \
			or not paliers_donnes is Array:
		return
	semaine = int(d.s)
	ma_part = int(clampf(float(d.moi), 0.0, float(pv_max)))
	var connus: Array[int] = []
	for palier: Dictionary in paliers:
		connus.append(int(palier.pourcent))
	for pourcent: Variant in paliers_donnes:
		if _entier(pourcent) and connus.has(int(pourcent)) and not donnes.has(int(pourcent)):
			donnes.append(int(pourcent))


func _vider(numero: int) -> void:
	semaine = numero
	ma_part = 0
	parts = {}
	donnes = []


## Au plus parts_max amis : les plus grosses parts restent (à égalité, l'ordre des noms).
func _tailler() -> void:
	if parts.size() <= parts_max:
		return
	var noms: Array = parts.keys()
	noms.sort_custom(func(a: String, b: String) -> bool:
		if int(parts[a]) != int(parts[b]):
			return int(parts[a]) > int(parts[b])
		return a < b)
	for nom: String in noms.slice(parts_max):
		parts.erase(nom)


static func _relire_paliers(liste: Variant) -> Array[Dictionary]:
	var fusion := {}
	if liste is Array:
		for palier: Variant in liste:
			if not palier is Dictionary or not _est_nombre((palier as Dictionary).get("pourcent")):
				continue
			var pourcent := clampi(roundi(float(palier.pourcent)), 1, 100)
			var gains: Dictionary = fusion.get(pourcent, {})
			var lus: Variant = (palier as Dictionary).get("gains")
			if lus is Dictionary:
				for ressource: Variant in lus:
					var quantite: Variant = (lus as Dictionary)[ressource]
					if ressource is String and _est_nombre(quantite) and float(quantite) > 0.0:
						gains[ressource] = minf(float(gains.get(ressource, 0.0)) + float(quantite), VALEUR_MAX)
			fusion[pourcent] = gains
	var tries: Array = fusion.keys()
	tries.sort()
	var relus: Array[Dictionary] = []
	for pourcent: int in tries:
		relus.append({"pourcent": pourcent, "gains": fusion[pourcent]})
	return relus


static func _borne(valeur: Variant, defaut: int, minimum: int) -> int:
	if not _est_nombre(valeur):
		return defaut
	return int(clampf(float(valeur), float(minimum), float(VALEUR_MAX)))


static func _nom(valeur: Variant) -> String:
	return (valeur as String).strip_edges().left(NOM_MAX) if valeur is String else ""


static func _est_nombre(valeur: Variant) -> bool:
	return (valeur is float or valeur is int) and is_finite(float(valeur))


## Un entier positif ou nul, même relu en flottant par le lecteur JSON.
static func _entier_positif(valeur: Variant) -> bool:
	return _est_nombre(valeur) and float(valeur) >= 0.0 and float(valeur) == floorf(float(valeur))


## Comme _entier_positif, sans dépasser VALEUR_MAX.
static func _entier(valeur: Variant) -> bool:
	return _entier_positif(valeur) and float(valeur) <= VALEUR_MAX
