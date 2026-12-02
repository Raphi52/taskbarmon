## Duel automatique entre l'équipe du joueur et une équipe-fantôme (AGENTS.md, Combat : jamais de clic exigé).
##
## Règles simples, sans hasard : même entrée -> même résultat, sur tous les PC.
## - Chaque créature a des points de vie et une attaque qui viennent de son niveau ; au stade 2 (niveau d'évolution
##   atteint), les deux sont multipliés. L'espèce et la variante ne comptent pas : une rare (qui se vend) n'est pas
##   plus forte (AGENTS.md, Modèle).
## - Les équipes se rangent du plus haut niveau au plus bas. À chaque manche, la première de chaque équipe frappe
##   l'autre EN MÊME TEMPS : le duel est symétrique, aucun côté ne frappe d'abord.
## - Une créature à 0 point de vie sort ; la suivante prend sa place à la manche d'après.
## - L'équipe qui garde une créature gagne ; si les deux tombent ensemble, égalité.
## Nombres : donnees/croisement.json, section « duel ».
extends RefCounted

const VAINQUEUR_JOUEUR := "joueur"
const VAINQUEUR_FANTOME := "fantome"
const EGALITE := "egalite"
## Garde-fou : un duel ne dépasse jamais ce nombre de manches (égalité au-delà).
const MANCHES_MAX := 200


## Points de vie et attaque d'une créature {niveau} (entiers).
static func combattant(membre: Dictionary, regles: Dictionary, niveau_evolution: int) -> Dictionary:
	var niveau: int = maxi(1, int(membre.get("niveau", 1)))
	var multiplicateur: float = float(regles.get("multiplicateur_stade2", 1.5)) if niveau >= niveau_evolution else 1.0
	return {
		"pv": maxi(1, roundi((float(regles.get("pv_base", 10)) + float(regles.get("pv_par_niveau", 2)) * niveau) * multiplicateur)),
		"attaque": maxi(1, roundi((float(regles.get("attaque_base", 2)) + float(regles.get("attaque_par_niveau", 1)) * niveau) * multiplicateur)),
	}


## Joue le duel. `joueur` et `fantome` : [{espece, variante, niveau}] (scripts/croisement/equipe_fantome.gd).
## Rend {vainqueur, manches: [{joueur, fantome, degats_au_joueur, degats_au_fantome, pv_joueur, pv_fantome}],
## pv_max_joueur, pv_max_fantome, restants_joueur, restants_fantome}. Dans chaque manche, `joueur` et `fantome` sont
## les indices (dans le tableau reçu) des deux créatures qui se battent ; pv_* = points de vie restants de l'équipe.
static func jouer(joueur: Array, fantome: Array, regles: Dictionary, niveau_evolution: int) -> Dictionary:
	var a: Array[Dictionary] = _ranger(joueur, regles, niveau_evolution)
	var b: Array[Dictionary] = _ranger(fantome, regles, niveau_evolution)
	var resultat: Dictionary = {"manches": [], "pv_max_joueur": _total(a), "pv_max_fantome": _total(b)}
	var i: int = 0
	var j: int = 0
	while i < a.size() and j < b.size() and (resultat["manches"] as Array).size() < MANCHES_MAX:
		var degats_a: int = mini(int(b[j]["attaque"]), int(a[i]["pv"]))
		var degats_b: int = mini(int(a[i]["attaque"]), int(b[j]["pv"]))
		a[i]["pv"] = int(a[i]["pv"]) - degats_a
		b[j]["pv"] = int(b[j]["pv"]) - degats_b
		(resultat["manches"] as Array).append({"joueur": int(a[i]["indice"]), "fantome": int(b[j]["indice"]),
			"degats_au_joueur": degats_a, "degats_au_fantome": degats_b, "pv_joueur": _total(a),
			"pv_fantome": _total(b)})
		if int(a[i]["pv"]) <= 0:
			i += 1
		if int(b[j]["pv"]) <= 0:
			j += 1
	resultat["restants_joueur"] = a.size() - i
	resultat["restants_fantome"] = b.size() - j
	if i < a.size() and j >= b.size():
		resultat["vainqueur"] = VAINQUEUR_JOUEUR
	elif j < b.size() and i >= a.size():
		resultat["vainqueur"] = VAINQUEUR_FANTOME
	else:
		resultat["vainqueur"] = EGALITE
	return resultat


## La petite récompense du duel (ressources de la partie), selon son issue : donnees/croisement.json, « recompenses ».
static func recompense(vainqueur: String, recompenses: Dictionary) -> Dictionary:
	var gains: Dictionary = {}
	var table: Variant = recompenses.get(vainqueur, {})
	if table is Dictionary:
		for ressource: Variant in table:
			if float(table[ressource]) > 0.0:
				gains[str(ressource)] = float(table[ressource])
	return gains


## L'équipe rangée du plus haut niveau au plus bas (à égalité, l'ordre reçu) : [{indice, pv, attaque}].
static func _ranger(equipe: Array, regles: Dictionary, niveau_evolution: int) -> Array[Dictionary]:
	var membres: Array[Dictionary] = []
	for membre: Variant in equipe:
		if membre is Dictionary:
			membres.append(membre as Dictionary)
	var ordre: Array = range(membres.size())
	ordre.sort_custom(func(x: int, y: int) -> bool:
		var nx: int = int(membres[x].get("niveau", 1))
		var ny: int = int(membres[y].get("niveau", 1))
		return nx > ny if nx != ny else x < y)
	var rangee: Array[Dictionary] = []
	for indice: int in ordre:
		var force: Dictionary = combattant(membres[indice], regles, niveau_evolution)
		force["indice"] = indice
		rangee.append(force)
	return rangee


static func _total(rangee: Array[Dictionary]) -> int:
	var total: int = 0
	for membre: Dictionary in rangee:
		total += maxi(0, int(membre["pv"]))
	return total
