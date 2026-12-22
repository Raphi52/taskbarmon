## L'identifiant d'une pièce est réservé au paiement. Un seul exemplaire passe de la
## file au stock. Une tenue ne contient que les identifiants des pièces portées.
## Une pièce absente de `rangs` est de qualité commune, comme toutes celles d'avant.
## Une pièce absente de `affutages` n'est pas affûtée (rang 0). Pièces, Essences et affûtages
## restent liés au compte : rien ici ne passe par l'inventaire Steam.
extends RefCounted

const TENUE_VIDE := {"main": 0, "corps": 0, "tete": 0, "cou": 0, "dos": 0, "pieds": 0}

## Même précision que le travail et l'horloge de la partie. Les durées de la file
## sont des nombres entiers pour conserver le reliquat de chaque commande en JSON.
const UNITES_PAR_SECONDE := 3600 * 100000
## Un trio d'aventuriers ne porte jamais plus de trois exemplaires d'un même modèle.
const EXEMPLAIRES_UTILES := 3

var recettes: Dictionary
var capacite: int
var quantite_max: int
## Qualités de la plus simple à la plus belle. Leur rang dans la liste fait foi.
var qualites: Array
## Exemplaires identiques réunis par une fusion, celui qu'on garde compris.
var fusion: int
var facteur_fusion: float
var recyclage: float
## Niveau du bâtiment Atelier (1..10) : il choisit la colonne des chances.
var niveau: Callable = func() -> int: return 1
## Plus haute carte débloquée en aventure : elle conditionne les paliers de craft T1–T3.
var carte_debloquee: Callable = func() -> int: return 1
var hasard := RandomNumberGenerator.new()
var file: Array[Dictionary] = []
var pieces: Dictionary = {}
var rangs: Dictionary = {}
var verrous: Dictionary = {}
## Rang d'affûtage par pièce (1..affutage_max). Chaque rang rapporte au moins un point de bonus.
var affutages: Dictionary = {}
var affutage_max: int
var bonus_par_rang: float
var part_cout_affutage: float
var essence_par_rang: int
## Essence de biome payée à l'affûtage, par palier de recette.
var essences_paliers: Dictionary
var _prochain_id := 1
## Meilleurs rangs déjà réunis par recette, y compris dans des pièces fondues ou recyclées.
## Un record du carnet reste crédible après la disparition de l'outil qui l'a permis.
var _anciens: Dictionary = {}
## Meilleurs bonus (qualité et affûtage compris) déjà réunis par recette, pour la même raison.
var _anciens_bonus: Dictionary = {}


func _init(catalogue: Dictionary) -> void:
	recettes = catalogue.recettes
	capacite = int(catalogue.capacite)
	quantite_max = int(catalogue.quantite_max)
	qualites = catalogue.qualites
	fusion = int(catalogue.fusion)
	facteur_fusion = float(catalogue.get("cout_fusion", 0.5))
	recyclage = float(catalogue.recyclage)
	var affutage: Dictionary = catalogue.get("affutage", {})
	affutage_max = int(affutage.get("max", 0))
	bonus_par_rang = float(affutage.get("bonus_par_rang", 0.0))
	part_cout_affutage = float(affutage.get("part_cout", 0.0))
	essence_par_rang = int(affutage.get("essence_par_rang", 0))
	essences_paliers = affutage.get("essences", {})
	hasard.randomize()


# --- Fabriquer ----------------------------------------------------------------------------------------------------

func palier(recette: String) -> int:
	return int(recettes.get(recette, {}).get("palier", 1))


func carte_requise(recette: String) -> int:
	return int(recettes.get(recette, {}).get("carte_requise", 1))


func recette_debloquee(recette: String, niveau_debloque: int = -1) -> bool:
	if not recettes.has(recette):
		return false
	var carte := niveau_debloque if niveau_debloque >= 0 else int(carte_debloquee.call())
	return carte >= carte_requise(recette)


func disponible(recette: String) -> bool:
	return recettes.has(recette) and recette_debloquee(recette) and file.size() < capacite


func prix(recette: String, nombre := 1) -> Dictionary:
	var total := {}
	for ressource: String in recettes[recette].cout:
		total[ressource] = int(recettes[recette].cout[ressource]) * nombre
	return total


func commander(recette: String, payer: Callable, nombre := 1) -> bool:
	if not disponible(recette) or nombre < 1 or nombre > quantite_max or not payer.call(prix(recette, nombre)):
		return false
	file.append({"id": _prochain_id, "recette": recette, "reste": _duree(recette), "nombre": nombre})
	_prochain_id += nombre
	return true


## La pièce en cours fait partie de la commande : elle est rendue avec les suivantes.
func annuler(id: int, rembourser: Callable) -> bool:
	for i: int in file.size():
		if file[i].id == id:
			if not rembourser.call(prix(file[i].recette, file[i].nombre)):
				return false
			file.remove_at(i)
			return true
	return false


func _duree(recette: String) -> int:
	return int(recettes[recette].secondes) * UNITES_PAR_SECONDE


func avancer(secondes: float) -> void:
	var temps := roundi(secondes * UNITES_PAR_SECONDE)
	while temps > 0 and not file.is_empty():
		var tete: Dictionary = file[0]
		var ecoule := mini(temps, tete.reste)
		tete.reste -= ecoule
		temps -= ecoule
		if tete.reste == 0:
			_livrer(tete.id, tete.recette, _tirer_rang())
			if tete.nombre > 1:
				tete.id += 1
				tete.nombre -= 1
				tete.reste = _duree(tete.recette)
			else:
				file.pop_front()


## Une pièce gagnée hors de la file (butin de boss) : un numéro neuf, comme une fabrication.
func ajouter_piece(recette: String, rang_voulu: int) -> int:
	if not recettes.has(recette):
		return 0
	var id := _prochain_id
	_prochain_id += 1
	_livrer(id, recette, clampi(rang_voulu, 0, qualites.size() - 1))
	return id


func _livrer(id: int, recette: String, rang: int) -> void:
	pieces[id] = recette
	if rang > 0:
		rangs[id] = rang


func secondes_restantes() -> float:
	return 0.0 if file.is_empty() else float(file[0].reste) / UNITES_PAR_SECONDE


func secondes_commande(commande: Dictionary) -> float:
	return float(int(commande.reste) + (int(commande.nombre) - 1) * _duree(commande.recette)) / UNITES_PAR_SECONDE


# --- Qualité ------------------------------------------------------------------------------------------------------

## Pour cent par rang, au niveau demandé du bâtiment (0 = le niveau actuel).
func chances(palier := 0) -> Array[int]:
	var colonne := (palier if palier > 0 else int(niveau.call())) - 1
	var resultat: Array[int] = []
	for qualite: Dictionary in qualites:
		resultat.append(int(qualite.chances[clampi(colonne, 0, qualite.chances.size() - 1)]))
	return resultat


func _tirer_rang() -> int:
	var parts := chances()
	var total := 0
	for part: int in parts:
		total += part
	var tirage := hasard.randi_range(1, maxi(1, total))
	for rang: int in parts.size():
		tirage -= parts[rang]
		if tirage <= 0:
			return rang
	return 0


func rang(piece: int) -> int:
	return rangs.get(piece, 0)


## Le pour cent affiché est exactement celui qui est appliqué, affûtage compris.
func bonus(recette: String, rang_voulu: int, affutage_voulu := 0) -> float:
	var points := 100.0 * float(recettes[recette].bonus) * float(qualites[rang_voulu].facteur)
	# Même une petite pièce commune progresse à chaque rang malgré l'affichage en pourcents entiers.
	var par_rang := maxf(1.0, points * bonus_par_rang)
	return roundf(points + par_rang * affutage_voulu) / 100.0


func bonus_piece(piece: int) -> float:
	return bonus(pieces[piece], rang(piece), affutage(piece)) if pieces.has(piece) else 0.0


func emplacement(piece: int) -> String:
	if not pieces.has(piece):
		return ""
	return recettes[pieces[piece]].emplacement


func facteur(c: Dictionary, effet: String) -> float:
	var resultat := 1.0
	var tenue: Dictionary = c.get("equipements", TENUE_VIDE)
	for place: String in TENUE_VIDE:
		var id: int = tenue[place]
		if id == 0 or emplacement(id) != place:
			continue
		if recettes[pieces[id]].effet == effet:
			resultat += bonus_piece(id)
	return resultat


# --- Affûter --------------------------------------------------------------------------------------------------

func affutage(piece: int) -> int:
	return affutages.get(piece, 0)


func essence_du_palier(recette: String) -> String:
	return str(essences_paliers.get(str(palier(recette)), ""))


## Passer du rang a au rang a + 1 : part du coût de base × (a + 1), sans les Essences
## de la recette, plus l'Essence du palier × (a + 1). Vide au rang maximal.
func cout_affutage_modele(recette: String, depuis: int) -> Dictionary:
	if not recettes.has(recette) or depuis < 0 or depuis >= affutage_max:
		return {}
	var cout := {}
	for ressource: String in recettes[recette].cout:
		if not essences_paliers.values().has(ressource):
			cout[ressource] = maxi(1, ceili(float(recettes[recette].cout[ressource]) * part_cout_affutage * (depuis + 1)))
	var essence := essence_du_palier(recette)
	if essence != "" and essence_par_rang > 0:
		cout[essence] = int(cout.get(essence, 0)) + essence_par_rang * (depuis + 1)
	return cout


func cout_affutage(piece: int) -> Dictionary:
	return cout_affutage_modele(pieces[piece], affutage(piece)) if pieces.has(piece) else {}


## Total payé pour mener une pièce de 0 à son rang actuel.
func investi_affutage(recette: String, rang_affutage: int) -> Dictionary:
	var total := {}
	for a: int in rang_affutage:
		var cout := cout_affutage_modele(recette, a)
		for ressource: String in cout:
			total[ressource] = int(total.get(ressource, 0)) + int(cout[ressource])
	return total


## La pièce reste à sa place, même portée ou verrouillée.
func affuter(piece: int, payer: Callable = Callable()) -> bool:
	var cout := cout_affutage(piece)
	if cout.is_empty() or (payer.is_valid() and not payer.call(cout)):
		return false
	affutages[piece] = affutage(piece) + 1
	return true


# --- Fusionner et recycler ----------------------------------------------------------------------------------------

func identiques(a: int, b: int) -> bool:
	return pieces.has(a) and pieces.has(b) and pieces[a] == pieces[b] and rang(a) == rang(b)


## Coût en ressources d'une fusion 3→1 depuis ce rang (50 % du coût de base × (rang + 1), arrondi au supérieur ≥ 1).
func cout_fusion_modele(recette: String, rang_voulu: int) -> Dictionary:
	if not recettes.has(recette) or rang_voulu < 0 or rang_voulu >= qualites.size() - 1:
		return {}
	var cout := {}
	for ressource: String in recettes[recette].cout:
		cout[ressource] = maxi(1, ceili(float(recettes[recette].cout[ressource]) * facteur_fusion * (rang_voulu + 1)))
	return cout


func cout_fusion(piece: int) -> Dictionary:
	if not pieces.has(piece):
		return {}
	return cout_fusion_modele(pieces[piece], rang(piece))


## La pièce gardée conserve son numéro, donc sa place sur son porteur et son cadenas.
func fusionner(piece: int, matieres: Array[int], payer: Callable = Callable()) -> bool:
	if not pieces.has(piece) or rang(piece) >= qualites.size() - 1 or matieres.size() != fusion - 1:
		return false
	for i: int in matieres.size():
		if matieres[i] == piece or matieres.find(matieres[i]) != i or not identiques(piece, matieres[i]):
			return false
	if payer.is_valid() and not payer.call(cout_fusion(piece)):
		return false
	_memoriser(pieces[piece])
	var affute := affutage(piece)
	for id: int in matieres:
		affute = maxi(affute, affutage(id))
		_oublier(id)
	rangs[piece] = rang(piece) + 1
	if affute > 0:
		affutages[piece] = affute
	return true


## Une belle pièce rend davantage, sans jamais rembourser ce qu'elle coûte en moyenne à fabriquer.
func valeur(recette: String, rang_voulu: int, nombre := 1) -> Dictionary:
	var rendu := {}
	for ressource: String in recettes[recette].cout:
		rendu[ressource] = nombre * maxi(1, floori(float(recettes[recette].cout[ressource]) * recyclage * (1 + rang_voulu)))
	return rendu


## Ce que l'affûtage a coûté, rendu à la même part que la pièce : jamais plus que l'investi.
func valeur_affutage(recette: String, rang_affutage: int) -> Dictionary:
	var rendu := {}
	var investi := investi_affutage(recette, rang_affutage)
	for ressource: String in investi:
		var part := floori(float(investi[ressource]) * recyclage)
		if part > 0:
			rendu[ressource] = part
	return rendu


## Le lot entier doit tenir dans les stocks avant de retirer la première pièce.
func recycler(lot: Dictionary, rembourser: Callable) -> int:
	var rendu := {}
	var modeles := {}
	for piece: int in lot:
		if not pieces.has(piece):
			return 0
		modeles[pieces[piece]] = true
		var gain := valeur(pieces[piece], rang(piece))
		var affute := valeur_affutage(pieces[piece], affutage(piece))
		for ressource: String in affute:
			gain[ressource] = int(gain.get(ressource, 0)) + affute[ressource]
		for ressource: String in gain:
			rendu[ressource] = rendu.get(ressource, 0) + gain[ressource]
	if lot.is_empty() or not rembourser.call(rendu):
		return 0
	for recette: String in modeles:
		_memoriser(recette)
	for piece: int in lot:
		_oublier(piece)
	return lot.size()


func _oublier(piece: int) -> void:
	pieces.erase(piece)
	rangs.erase(piece)
	affutages.erase(piece)
	verrous.erase(piece)


func _memoriser(recette: String) -> void:
	_anciens[recette] = meilleurs_rangs(recette)
	_anciens_bonus[recette] = meilleurs_bonus(recette)


## Au plus trois bonus (qualité et affûtage), du meilleur au moins bon, parmi les pièces présentes
## ou disparues. Borne haute des records du carnet : jamais inférieure aux rangs seuls.
func meilleurs_bonus(recette: String) -> Array[float]:
	var presents: Array[float] = []
	for id: int in pieces:
		if pieces[id] == recette:
			presents.append(bonus_piece(id))
	presents.sort()
	presents.reverse()
	presents.resize(mini(presents.size(), EXEMPLAIRES_UTILES))
	var anciens: Array[float] = []
	for rang_ancien: int in _anciens.get(recette, []):
		anciens.append(bonus(recette, rang_ancien))
	var affutes: Array = _anciens_bonus.get(recette, [])
	for i: int in affutes.size():
		if i < anciens.size():
			anciens[i] = maxf(anciens[i], affutes[i])
		else:
			anciens.append(affutes[i])
	for i: int in anciens.size():
		if i < presents.size():
			presents[i] = maxf(presents[i], anciens[i])
		else:
			presents.append(anciens[i])
	return presents


## Au plus trois rangs, du meilleur au moins bon, parmi les pièces présentes ou disparues.
func meilleurs_rangs(recette: String) -> Array[int]:
	var presents: Array[int] = []
	for id: int in pieces:
		if pieces[id] == recette:
			presents.append(rang(id))
	presents.sort()
	presents.reverse()
	presents.resize(mini(presents.size(), EXEMPLAIRES_UTILES))
	var anciens: Array = _anciens.get(recette, [])
	for i: int in anciens.size():
		if i < presents.size():
			presents[i] = maxi(presents[i], anciens[i])
		else:
			presents.append(anciens[i])
	return presents


# --- Sauvegarde ---------------------------------------------------------------------------------------------------

## Les anciennes fiches ne contenaient qu'un identifiant. Seule sa recette
## détermine sa place. Une commande en cours n'est pas encore une pièce.
func relire_equipements(fiche: Dictionary, portes: Dictionary, ancien_champ := "equipement") -> Dictionary:
	var tenue := TENUE_VIDE.duplicate()
	var sauvegarde: Variant = fiche.get("equipements", {})
	if not sauvegarde is Dictionary:
		return tenue
	for place: String in tenue:
		var id: Variant = sauvegarde.get(place, 0) if fiche.has("equipements") else fiche.get(ancien_champ, 0)
		if not (id is int or (id is float and is_finite(id) and id == int(id))):
			continue
		var piece := int(id)
		if emplacement(piece) == place and not portes.has(piece):
			tenue[place] = piece
			portes[piece] = true
	return tenue


func vers_dict() -> Dictionary:
	var objets: Array[Dictionary] = []
	for id: int in pieces:
		var objet := {"id": id, "recette": pieces[id]}
		if rang(id) > 0:
			objet.qualite = rang(id)
		if affutage(id) > 0:
			objet.affutage = affutage(id)
		if verrous.has(id):
			objet.verrou = true
		objets.append(objet)
	return {"pieces": objets, "file": file.duplicate(true), "prochain_id": _prochain_id,
		"anciens": _anciens.duplicate(true), "anciens_bonus": _anciens_bonus.duplicate(true)}


func depuis_dict(donnees: Dictionary) -> void:
	pieces.clear()
	rangs.clear()
	verrous.clear()
	affutages.clear()
	file.clear()
	_anciens.clear()
	_anciens_bonus.clear()
	_prochain_id = maxi(1, int(donnees.get("prochain_id", 1)))
	var vus := {}
	for groupe: String in ["pieces", "file"]:
		for objet: Dictionary in donnees.get(groupe, []):
			var id := int(objet.get("id", 0))
			var recette := str(objet.get("recette", ""))
			var nombre := clampi(int(objet.get("nombre", 1)), 1, quantite_max) if groupe == "file" else 1
			var numeros := range(id, id + nombre)
			if id <= 0 or not recettes.has(recette) or numeros.any(func(numero: int) -> bool: return vus.has(numero)):
				continue
			if groupe == "pieces":
				_livrer(id, recette, clampi(int(objet.get("qualite", 0)), 0, qualites.size() - 1))
				if objet.get("verrou") is bool and objet.verrou:
					verrous[id] = true
				var affute := clampi(int(objet.get("affutage", 0)), 0, affutage_max)
				if affute > 0:
					affutages[id] = affute
			else:
				var reste := int(objet.get("reste", 0))
				if reste <= 0:
					continue
				file.append({"id": id, "recette": recette, "reste": reste, "nombre": nombre})
			for numero: int in numeros:
				vus[numero] = true
			_prochain_id = maxi(_prochain_id, id + nombre)
	var anciens: Variant = donnees.get("anciens", {})
	if anciens is Dictionary:
		for recette: Variant in anciens:
			if recettes.has(recette) and anciens[recette] is Array:
				var suite: Array[int] = []
				for valeur_lue: Variant in anciens[recette].slice(0, EXEMPLAIRES_UTILES):
					if (valeur_lue is int or valeur_lue is float) and is_finite(valeur_lue):
						suite.append(clampi(int(valeur_lue), 0, qualites.size() - 1))
				suite.sort()
				suite.reverse()
				_anciens[recette] = suite
	var anciens_bonus: Variant = donnees.get("anciens_bonus", {})
	if anciens_bonus is Dictionary:
		for recette: Variant in anciens_bonus:
			if recettes.has(recette) and anciens_bonus[recette] is Array:
				# Jamais au-delà de la meilleure qualité au rang d'affûtage maximal.
				var plafond := bonus(recette, qualites.size() - 1, affutage_max)
				var suite: Array[float] = []
				for valeur_lue: Variant in anciens_bonus[recette].slice(0, EXEMPLAIRES_UTILES):
					if (valeur_lue is int or valeur_lue is float) and is_finite(valeur_lue):
						suite.append(clampf(float(valeur_lue), 0.0, plafond))
				suite.sort()
				suite.reverse()
				_anciens_bonus[recette] = suite
