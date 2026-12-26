## Une rencontre à la fois. La partie fournit les forces et applique les gains retournés une seule fois.
## L'horloge ne reçoit que des secondes de jeu ouvert, jamais l'heure Windows.
extends RefCounted

const Carnet := preload("res://scripts/jeu/carnet.gd")
const Ascension := preload("res://scripts/jeu/ascension.gd")
const MAX_AVENTURIERS := 3
const COMBAT := "combat"
const RECOLTE := "recolte"
enum Resistances { INCONNUES, ANCIENNES, ACTUELLES }

var niveaux: Array
var etapes: Array
var priorites: Dictionary
var recolte: Dictionary
var vie_max: int
## La cadence de la démo ralentit les coups dans le temps accéléré du village.
## Le carnet mesure chaque coup dans l'unité de temps du jeu normal.
var secondes_par_coup: int
var _xp_par_coup: float
var _secondes_chrono_par_coup: int
var secondes_demo_par_coup: float
var niveau := 1
var niveau_debloque := 1
## 0 = progression libre. Un repli change le niveau traversé, jamais cet objectif.
var carte_ciblee := 0
## En progression, le niveau joué peut être un repli ou un rejeu, même si d'autres sont ouverts.
var niveau_progression := 1
## Palier joué. Les niveaux ci-dessus restent ceux du palier 1, où se gagnent tampons et records.
var ascension := 1
var ascension_max := 1
## Cartes ouvertes au palier le plus haut. Les paliers inférieurs sont déjà parcourus.
var carte_ascension := 1
var ascension_ciblee := 1
var ascension_progression := 1
var paliers: Ascension
var _regles: Dictionary
var _cartes: Array
## Défaites sans avoir repris la carte perdue, puis victoires dues avant de retenter.
var _revers := 0
var _perdue := [1, 1]
var _attente := 0
## Un essai joue une seule carte : il s'arrête au bilan, sans choisir la suite.
var _essai := false
var _depuis_tirage := -1
## Une seule rencontre en suspens par carte. Les récompenses et le repos restent globaux.
var _suspensions: Dictionary = {}
var _plafond_gisement := -1
var _bonus_gisement := 0
var _attaques_gisement: Callable
var _coups_combat := 0
## Chaque Mon charge ses attaques sur les cibles compatibles, sur un tour de carte.
var _charges: Dictionary = {}
## Tour de parole : numéro du dernier coup porté par chaque Mon. Purement affiché, donc jamais sauvegardé.
var _tours: Dictionary = {}
var _tour := 0
var etape := 0
var id_rencontre := 0
var boss_vaincus: Dictionary = {}
var carnet: Carnet
## -1 si ce tour a commencé avant la mesure. L'absence et le repos ne passent pas par ce compteur.
var _temps_parcours := 0
var _recolte_parcours := 0
var cible: Dictionary
var restant: int
var vie: int
var secondes := 0
var dernier_gain: Dictionary = {}
var repos := 0
var specialites: Dictionary = {}
## Biome par identifiant : son Essence et son palier d'équipement (aventure.json, biomes).
var biomes: Dictionary = {}
var regles_butin: Dictionary = {}


func _init(regles: Dictionary, depart: int = 1, attaques_gisement: Callable = Callable()) -> void:
	_attaques_gisement = attaques_gisement
	_regles = regles
	niveaux = regles.niveaux
	paliers = Ascension.new(regles.get("ascension", {}), niveaux)
	_cartes = niveaux
	carnet = Carnet.new(niveaux, boss_vaincus)
	etapes = regles.etapes
	priorites = regles.priorites
	recolte = regles.recolte
	vie_max = int(regles.vie_equipe)
	_secondes_chrono_par_coup = maxi(1, int(regles.secondes_par_coup))
	secondes_par_coup = _secondes_chrono_par_coup
	_xp_par_coup = float(regles.xp_par_coup)
	secondes_demo_par_coup = float(regles.secondes_demo_par_coup)
	for fiche: Dictionary in niveaux:
		specialites[fiche.boss] = float(fiche.bonus_metier)
	for fiche: Dictionary in regles.get("biomes", []):
		biomes[str(fiche.id)] = fiche
	regles_butin = regles.get("butin", {})
	niveau_debloque = depart
	_commencer(depart, 0)


func _commencer(numero: int, index: int) -> void:
	niveau = numero
	if carte_ciblee == 0:
		niveau_progression = numero
		ascension_progression = ascension
	etape = index
	id_rencontre += 1
	secondes = 0
	_plafond_gisement = -1
	_bonus_gisement = 0
	_coups_combat = 0
	vie = vie_max
	var fiche: Dictionary = _cartes[niveau - 1]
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
	# La résistance du boss ne change ni les gisements ni les records de récolte.
	if regle.type == "boss" and fiche.has("pv_boss"):
		return int(fiche.pv_boss)
	return maxi(1, roundi(float(fiche.pv) * float(regle.force)))


static func _poste(fiche: Dictionary, index: int) -> String:
	return fiche.postes[mini(index >> 1, 1)]


func _choisir_palier(palier: int) -> void:
	ascension = palier
	_cartes = paliers.cartes(palier)


func cartes_ouvertes(palier: int) -> int:
	if palier == 1:
		return niveau_debloque
	if palier < 1 or palier > ascension_max:
		return 0
	return carte_ascension if palier == ascension_max else niveaux.size()


func carnet_complet() -> bool:
	return boss_vaincus.size() == niveaux.size() and carnet.total() == 3 * niveaux.size()


## Vrai tant que l'équipe s'entraîne ailleurs que sur la carte choisie par le joueur.
func en_entrainement() -> bool:
	return carte_ciblee != 0 and [ascension, niveau] != [ascension_ciblee, carte_ciblee]


## Le raccourci historique rejoue une fois puis enchaîne sur le niveau suivant.
func rejouer(numero: int) -> bool:
	if numero < 1 or numero > cartes_ouvertes(ascension):
		return false
	carte_ciblee = 0
	_changer_carte(numero, true)
	return true


func choisir_carte(numero: int, palier := 1) -> bool:
	if numero < 1 or numero > cartes_ouvertes(palier):
		return false
	if carte_ciblee != numero or ascension_ciblee != palier:
		carte_ciblee = numero
		ascension_ciblee = palier
		_revers = 0
		_attente = 0
		_changer_carte(numero, false, palier)
	return true


func reprendre_progression() -> void:
	if carte_ciblee != 0:
		carte_ciblee = 0
		if ascension_progression == 1 and carnet_complet():
			niveau_progression = niveaux.size()
		_changer_carte(niveau_progression, false, ascension_progression)


func _changer_carte(numero: int, recommencer: bool = false, palier := ascension) -> void:
	var ailleurs := numero != niveau or palier != ascension
	if not ailleurs and not recommencer:
		return
	if ailleurs and not _au_depart():
		_suspensions[_cle(niveau, ascension)] = _position()
	if recommencer:
		_suspensions.erase(_cle(numero, palier))
	# Le repos et son bilan sont dus même en changeant de carte.
	if repos == 0:
		dernier_gain = {}
	_entrer(numero, palier)


## Les cartes du palier 1 gardent la clé des anciennes sauvegardes.
static func _cle(numero: int, palier: int) -> String:
	return str(numero) if palier == 1 else "%d:%d" % [palier, numero]


func _au_depart() -> bool:
	return etape == 0 and secondes == 0 and restant == cible.total


func _position() -> Dictionary:
	return {"etape": etape, "restant": restant, "vie": vie, "secondes": secondes,
		"temps_parcours": _temps_parcours, "recolte_parcours": _recolte_parcours,
		"plafond_gisement": _plafond_gisement, "bonus_gisement": _bonus_gisement,
		"coups_combat": _coups_combat, "charges": _charges.duplicate()}


func _entrer(numero: int, palier := ascension) -> void:
	_choisir_palier(palier)
	var position: Dictionary = _suspensions.get(_cle(numero, palier), {})
	_suspensions.erase(_cle(numero, palier))
	_restaurer(numero, position)


func _restaurer(numero: int, position: Dictionary, avec_carnet: bool = true) -> void:
	# Ne jamais restaurer un ancien identifiant par-dessus une victoire plus récente.
	_commencer(numero, clampi(int(position.get("etape", 0)), 0, etapes.size() - 1))
	restant = clampi(int(position.get("restant", restant)), 1, restant)
	vie = clampi(int(position.get("vie", vie_max)), 1, vie_max)
	secondes = clampi(int(position.get("secondes", 0)), 0, secondes_par_coup - 1)
	_charges = _relire_charges(position)
	if cible.type == "ressource":
		_plafond_gisement = maxi(-1, int(position.get("plafond_gisement", -1)))
		var bonus: Variant = position.get("bonus_gisement")
		var degats := int(cible.total) - restant
		_coups_combat = clampi(int(position.get("coups_combat", 0)), 0, degats)
		if _entier(bonus) and bonus > 0 and degats > 0 and bonus <= _bonus_possible(_cartes[numero - 1], etape, degats):
			_bonus_gisement = int(bonus)
	else:
		# Avant les compétences, chaque coup non décisif recevait exactement une riposte.
		var coups: Variant = position.get("coups_combat")
		if _entier(coups):
			_coups_combat = int(coups)
		elif cible.riposte > 0:
			# fix-ok: à 570 s dans 52c2b0a, les 70 PV perdus au Pic font cinq coups de 14, pas deux de 26.
			var ancienne := int(_cartes[numero - 1].get("riposte_avant_competences", cible.riposte))
			_coups_combat = floori(float(vie_max - vie) / ancienne) if (vie_max - vie) % ancienne == 0 else -1
	_temps_parcours = 0
	_recolte_parcours = 0
	if _au_depart() and not position.has("temps_parcours") and not position.has("recolte_parcours"):
		return
	# Une sauvegarde ancienne ou incomplète garde le combat, sans chronométrer sa seule fin.
	_temps_parcours = -1
	# Le carnet ne mesure que le palier 1.
	if avec_carnet and ascension == 1 and _mesure_possible(numero, position.get("temps_parcours"), position.get("recolte_parcours"), null, etape):
		_temps_parcours = int(position.temps_parcours)
		_recolte_parcours = int(position.recolte_parcours)


## Ce qu'il reste d'une force selon le rôle : un récolteur frappe moins fort, un combattant récolte moins.
func part_du_role(role: String, cle: String) -> float:
	if (role == COMBAT) == (cle == COMBAT):
		return 1.0
	return float(priorites.attaque_recolteur if cle == COMBAT else priorites.recolte_combattant)


func aptitude() -> String:
	return str(cible.poste) if cible.type == "ressource" else COMBAT


static func _relire_charges(position: Dictionary) -> Dictionary:
	var charges := {}
	if position.get("charges") is Dictionary:
		for cle: Variant in position.charges:
			var n: Variant = position.charges[cle]
			if cle is String and _entier(n) and n > 0:
				charges[cle] = int(n)
	return charges


## Les prises de combat restent distinctes des gisements. La richesse d'une carte
## est un multiplicateur par poste, neutre si la carte n'en définit pas.
func butin(index: int, force: float) -> int:
	var regle: Dictionary = etapes[index]
	if regle.type != "ressource":
		return roundi(float(regle.butin) * paliers.facteur("recolte", ascension))
	return _prise(_cartes[niveau - 1], index, force)


func _prise(fiche: Dictionary, index: int, force: float = INF) -> int:
	var bonus := float(recolte.bonus_max)
	if is_finite(force):
		bonus = bonus * force / (force + float(recolte.force_demi_bonus))
	var richesse: float = fiche.get("richesse", {}).get(_poste(fiche, index), 1.0)
	return roundi(float(etapes[index].butin) * richesse * (1.0 + bonus))


## Avant le dernier coup, les Mons se partagent les PV du gisement. Au dernier,
## chacun peut frapper une fois, même s'il ne reste qu'un PV. Les charges se
## cumulent entre filons mais jamais entre deux Mons.
func _bonus_possible(fiche: Dictionary, fin: int, degats: int = 0) -> int:
	if not _attaques_gisement.is_valid():
		return 0
	var equipe: Dictionary = _attaques_gisement.call()
	if equipe.attaques.is_empty():
		return 0
	var minimum: int = equipe.minimum
	var coups := floori(float(degats) / minimum)
	var finaux := 0
	for i: int in fin:
		if etapes[i].type == "ressource":
			coups += floori(float(_resistance(fiche, etapes[i]) - 1) / minimum)
			finaux += 1
	return _bonus_par_coups(equipe.attaques, finaux, coups)[coups]


func _bonus_par_coups(attaques: Array, finaux: int, coups: int) -> PackedInt32Array:
	# Meilleur bonus pour n aventuriers et c coups partagés. Parcourir les
	# effectifs à rebours pour ne jamais sélectionner deux fois le même Mon.
	var maximum: Array[PackedInt32Array] = []
	for n: int in range(MAX_AVENTURIERS + 1):
		var ligne := PackedInt32Array()
		ligne.resize(coups + 1)
		maximum.append(ligne)
	for attaque: Dictionary in attaques:
		for n: int in range(MAX_AVENTURIERS, 0, -1):
			for c: int in range(coups + 1):
				var gain := 0
				for charges: int in range(attaque.periode, c + finaux + 1, attaque.periode):
					gain += attaque.valeur
					var reste := c - maxi(0, charges - finaux)
					maximum[n][c] = maxi(maximum[n][c], maximum[n - 1][reste] + gain)
	return maximum[MAX_AVENTURIERS]


## Les facteurs sont déjà triés par tenue décroissante. Les attribuer une
## seule fois après avoir choisi les participants, même pour trois attaques.
static func force_equipee(forces: Array, facteurs: Array) -> float:
	forces.sort()
	var total := 0.0
	for i: int in mini(forces.size(), facteurs.size()):
		total += forces[-1 - i] * facteurs[i]
	return total


## Un seul coup par filon : pour déclencher son attaque, le même Mon doit
## participer aux deux. Les places sans attaque peuvent changer de titulaire.
func _deux_coups(fiche: Dictionary, filons: Array[int], equipe: Dictionary, bonus_max: int) -> int:
	var a := _poste(fiche, filons[0])
	var b := _poste(fiche, filons[1])
	var maximum := 0
	var profils: Array = equipe.profils
	# Un profil peut revenir trois fois : jamais au-delà du meilleur trio réel.
	var trio_a: float = equipe.trio_max[a]
	var trio_b: float = equipe.trio_max[b]
	for i: int in profils.size():
		var x: Dictionary = profils[i]
		for j: int in range(i, profils.size()):
			var y: Dictionary = profils[j]
			for k: int in range(j, profils.size()):
				var z: Dictionary = profils[k]
				var force_a := force_equipee([x[a], y[a], z[a]], equipe.facteurs[a])
				var force_b := force_equipee([x[b], y[b], z[b]], equipe.facteurs[b])
				var prise := _prise(fiche, filons[0], minf(trio_a, force_a))
				prise += _prise(fiche, filons[1], minf(trio_b, force_b))
				maximum = maxi(maximum, prise + mini(bonus_max, x.valeur + y.valeur + z.valeur))
	return maximum


## Chaque case donne le rendement maximal pour un nombre de charges. Au
## dernier coup, chaque place qui charge exige un Mon capable de le faire.
func _prises_par_charges(fiche: Dictionary, index: int, equipe: Dictionary, places: int) -> PackedInt32Array:
	var pv := _resistance(fiche, etapes[index]) - 1
	var poste := _poste(fiche, index)
	var trio: float = equipe.trio_max[poste]
	var prises := PackedInt32Array([_prise(fiche, index, trio)])
	if places == 0:
		return prises
	var forces: Array[float] = []
	forces.resize(MAX_AVENTURIERS)
	forces.fill(equipe.forces_nues[poste])
	for n: int in places:
		forces[n] = equipe.avec_attaque[poste]
		var force := force_equipee(forces, equipe.facteurs[poste])
		prises.append(_prise(fiche, index, minf(trio, force)))
	# Avant le dernier coup, c participations exigent au moins ceil(c / places)
	# coups de dégâts cumulés <= PV - 1. Le plus faible fixe le rendement.
	for c: int in range(1, floori(float(pv) / equipe.minimum) + 1):
		var coups := ceili(float(c) / places)
		# Les dégâts sont arrondis à l'entier le plus proche, le butin utilise la force brute.
		var plafond := floorf(float(pv) / coups)
		if coups > 1:
			# Au moins un coup réunit ceil(c / coups) participants. Ces dégâts sont
			# indisponibles pour les autres coups, dont le plus faible borne la prise.
			# Avec davantage de coups, la moyenne baisse au moins à pv / (coups + 1).
			var groupe := ceili(float(c) / coups) * int(equipe.minimum)
			var autres := floorf(float(pv - groupe) / (coups - 1))
			plafond = minf(plafond, maxf(autres, floorf(float(pv) / (coups + 1))))
		var force := plafond + 0.5
		prises.append(_prise(fiche, index, minf(trio, force)))
	return prises


func _recolte_max(fiche: Dictionary, filons: Array[int], equipe: Dictionary, coups_en_plus: int) -> int:
	if filons.is_empty():
		return 0
	if equipe.is_empty():
		# Une aventure autonome n'a ni collection ni attaques de gisement.
		var plafond := 0
		for index: int in filons:
			plafond += _prise(fiche, index)
		return plafond
	if not equipe.trio_max.has(_poste(fiche, filons[0])):
		return 0
	var places := mini(MAX_AVENTURIERS, equipe.attaques.size())
	var premier := _prises_par_charges(fiche, filons[0], equipe, places)
	var second := _prises_par_charges(fiche, filons[1], equipe, places) if filons.size() == 2 else PackedInt32Array([0])
	var total := premier.size() + second.size() - 2
	# Respecter à la fois le nombre total de charges et la limite d'une charge
	# par Mon sur chaque coup final. Le meilleur trio peut changer entre les deux.
	var par_total := _bonus_par_coups(equipe.attaques, 0, total)
	var par_mon := _bonus_par_coups(equipe.attaques, filons.size(), total - places * filons.size())
	var maximum := _deux_coups(fiche, filons, equipe, par_mon[0]) if filons.size() == 2 else premier[0]
	for i: int in premier.size():
		for j: int in second.size():
			var avant := maxi(0, i - places) + maxi(0, j - places)
			# Chaque coup supplémentaire peut charger au plus une fois par place.
			if avant > 0 and avant <= coups_en_plus * places:
				var bonus := mini(par_total[i + j], par_mon[avant])
				maximum = maxi(maximum, premier[i] + second[j] + bonus)
	return maximum


## Valide aussi bien les records terminés que la fraction déjà jouée d'une carte.
## Chaque étape terminée exige au moins un coup. Seuls ses gisements peuvent avoir payé.
func _mesure_possible(numero: int, temps: Variant, brut: Variant, temps_recolte: Variant,
		index: int = -1, equipe: Dictionary = {}) -> bool:
	if not _entier(temps) or not _entier(brut):
		return false
	var fiche: Dictionary = niveaux[numero - 1]
	var fin := etapes.size() if index < 0 else index
	var coups_min := fin
	var coups_max := 0
	var prise_min := 0
	var filons: Array[int] = []
	# Les soins et étourdissements empêchent de déduire la durée de la seule vie.
	# Le plus faible Mon a 10 points de base dans Caracteristiques.stats, avant priorité.
	var minimum_combat := maxi(1, roundi(10.0 * float(priorites.attaque_recolteur)))
	var minimum_recolte := maxi(1, roundi(10.0 * float(priorites.recolte_combattant)))
	for i: int in fin:
		var resistance := _resistance(fiche, etapes[i])
		if etapes[i].type == "ressource":
			coups_max += ceili(float(resistance) / minimum_recolte)
			prise_min += _prise(fiche, i, 0.0)
			filons.append(i)
		else:
			coups_max += ceili(float(resistance) / minimum_combat)
	# Le meilleur temps et la meilleure prise peuvent venir de tours distincts.
	if equipe.is_empty() and _attaques_gisement.is_valid():
		equipe = _attaques_gisement.call()
	var coups_en_plus := coups_max - fin
	if temps_recolte != null:
		if not _entier(temps_recolte) or temps_recolte < temps or int(temps_recolte) % _secondes_chrono_par_coup != 0:
			return false
		@warning_ignore("integer_division")
		var coups := int(temps_recolte) / _secondes_chrono_par_coup
		if coups < fin or coups > coups_max:
			return false
		coups_en_plus = coups - fin
	var prise_max := _recolte_max(fiche, filons, equipe, coups_en_plus)
	var duree := int(temps)
	if index >= 0:
		duree -= secondes
		var degats := int(cible.total) - restant
		if cible.type != "ressource" and cible.riposte > 0:
			if _coups_combat < 0 or _coups_combat > floori(float(degats) / minimum_combat) \
					or (_coups_combat == 0 and degats > 0) or _coups_combat * maxi(cible.riposte, fiche.get("riposte_precedente", 0)) < vie_max - vie:
				return false
			coups_min += _coups_combat
			coups_max += _coups_combat
		else:
			coups_min += int(degats > 0)
			coups_max += floori(float(degats) / minimum_recolte)
		if cible.type == "ressource" and (secondes > 0 or restant < cible.total):
			var force_max := INF if equipe.is_empty() else float(equipe.trio_max.get(_poste(fiche, index), 0.0))
			if _plafond_gisement < _prise(fiche, index, 0.0) or _plafond_gisement > _prise(fiche, index, force_max):
				return false
	return duree % secondes_par_coup == 0 and duree >= coups_min * secondes_par_coup \
		and duree <= coups_max * secondes_par_coup and brut >= prise_min and brut <= prise_max


static func _entier(valeur: Variant) -> bool:
	return valeur is int or (valeur is float and is_finite(valeur) and valeur == int(valeur))


## Appel à chaque seconde. Le dernier coup décide avant la riposte. Après un revers, l'équipe
## s'entraîne sur le palier précédent, puis retente naturellement le niveau perdu.
func avancer(force_equipe: float, effets: Dictionary = {}) -> Dictionary:
	var resultat := {"gain": {}, "speciales": [], "coup": {}}
	if _depuis_tirage >= 0:
		_depuis_tirage += 1
	if repos > 0:
		repos -= 1
		return resultat
	if _temps_parcours >= 0:
		_temps_parcours += 1
	# Un bonus (équipe, priorité, outil) doit être assuré sur tout le gisement.
	# Le renfort accélère déjà le travail mais n'enrichit pas les coups passés.
	if cible.type == "ressource":
		var prise := butin(etape, force_equipe)
		_plafond_gisement = prise if _plafond_gisement < 0 else mini(prise, _plafond_gisement)
	secondes += 1
	if secondes < secondes_par_coup:
		return resultat
	secondes = 0
	var degats := maxi(1, roundi(force_equipe))
	# Répartir la riposte sur les places occupées, avec la première carte comme
	# plancher. Un aventurier seul (sauvegarde v1) échange bien plus de coups.
	var effectif := int(effets.get("effectif", MAX_AVENTURIERS))
	var gisement: bool = cible.type == "ressource"
	var renforts := maxi(0, int(effets.get("recolteurs", 0)) - 1)
	var base := floori(float(cible.riposte) * effectif / MAX_AVENTURIERS)
	if renforts > 0 and not gisement:
		# Avant que tous aient leur deuxième attaque, chaque carte répartit
		# l'appui des récolteurs entre dégâts et protection contre la riposte.
		var appui: Dictionary = effets.get("appui", niveaux[niveau - 1].get("appui", priorites.appui_normal))
		degats += renforts * int(appui.attaque)
		base -= renforts * int(appui.protection)
	base = clampi(base, mini(_cartes[0].riposte, cible.riposte), cible.riposte)
	var riposte := roundi(base * (1.0 - float(effets.get("riposte", 0)) / 100.0))
	for jouee: Dictionary in _attaques_pretes(effets, gisement, _charges):
		resultat.speciales.append(jouee)
		var attaque := jouee
		match attaque.effet:
			"degats":
				degats += attaque.valeur
			"soin":
				# Le signal annonce les PV rendus, plafonnés par ceux qui manquent.
				jouee.valeur = mini(vie_max - vie, attaque.valeur)
				vie += jouee.valeur
			"etourdissement":
				degats += attaque.valeur
				riposte = 0
			"gisement":
				_bonus_gisement += attaque.valeur
	var inflige := mini(restant, degats)
	restant -= inflige
	if effets.has("membres"):
		resultat.coup = _designer(effets.membres, resultat.speciales, _tours, _tour)
		_tour += 1
		resultat.coup.merge({"id_rencontre": id_rencontre, "type": cible.type, "degats": inflige, "speciales": resultat.speciales,
			"riposte": riposte if restant > 0 and not gisement else 0, "fatal": restant == 0})
	if restant > 0:
		_coups_combat += 1
		if not gisement:
			vie = maxi(0, vie - riposte)
	if restant > 0 and vie > 0:
		return resultat
	# Les coups déjà portés suivent la rencontre suspendue, y compris au gisement.
	# En démo le village avance de plusieurs secondes de jeu entre deux coups.
	var coups_payes := clampi(_coups_combat + 1, 1, int(cible.total))
	var xp := snappedf(_xp_par_coup * coups_payes * secondes_par_coup / _secondes_chrono_par_coup \
		* paliers.facteur("xp", ascension), 0.1)
	var obtenu := _plafond_gisement + _bonus_gisement if gisement else butin(etape, force_equipe)
	dernier_gain = {"type": cible.type, "espece": cible.espece, "id_rencontre": id_rencontre,
		"niveau": niveau, "ascension": ascension, "etape": etape, "vie": vie, "restant": restant,
		"poste": cible.poste, "xp": xp, "obtenu": obtenu if vie > 0 else 0,
		"quantite": 0, "credite": 0.0,
		"defaite": vie == 0, "capture": false}
	if vie == 0:
		dernier_gain.xp = 0.0
		if not _essai:
			_replier(effets)
	elif cible.type == "boss":
		dernier_gain.capture = not boss_vaincus.has(cible.espece)
		# La victoire tombe sur un coup entier. Garder les fractions en secondes
		# de simulation jusque-là pour les suspensions et les reprises de carte.
		@warning_ignore("integer_division")
		var coups := maxi(0, _temps_parcours) / secondes_par_coup
		dernier_gain.temps_parcours = coups * _secondes_chrono_par_coup
		dernier_gain.recolte_parcours = _recolte_parcours
		if not _essai:
			_poursuivre(effets)
	else:
		if cible.type == "ressource" and _temps_parcours >= 0:
			_recolte_parcours += obtenu
		_commencer(niveau, etape + 1)
	if dernier_gain.defaite or dernier_gain.type == "boss":
		repos = secondes_par_coup * 3
	resultat.gain = dernier_gain
	return resultat


## Les attaques qui partent à ce coup. `charges` avance d'un coup : passer une copie pour regarder plus loin.
static func _attaques_pretes(effets: Dictionary, gisement: bool, charges: Dictionary) -> Array[Dictionary]:
	var pretes: Array[Dictionary] = []
	for attaque: Dictionary in effets.get("attaques", []):
		if (attaque.effet == "gisement") != gisement:
			continue
		var cle := "%d:%s" % [attaque.uid, attaque.id]
		charges[cle] = int(charges.get(cle, 0)) + 1
		if charges[cle] >= attaque.periode:
			charges.erase(cle)
			pretes.append(attaque.duplicate())
	return pretes


## Un seul Mon porte le coup de l'équipe : celui qui attend depuis le plus longtemps. Celui dont l'attaque spéciale part
## prend la parole, sauf si un autre a déjà laissé passer deux tours complets. Rien ici ne touche aux forces.
static func _designer(membres: Array, speciales: Array, tours: Dictionary, tour: int) -> Dictionary:
	if membres.is_empty():
		return {"porteur": 0, "speciale": {}}
	var attente := func(liste: Array) -> int:
		var premier: int = liste[0]
		for uid: int in liste:
			if tours.get(uid, -1) < tours.get(premier, -1):
				premier = uid
		return premier
	var porteur: int = attente.call(membres)
	var prets := speciales.map(func(a: Dictionary) -> int: return a.uid).filter(func(uid: int) -> bool: return uid in membres)
	if not prets.is_empty() and tour - tours.get(porteur, -1) <= 2 * membres.size():
		porteur = attente.call(prets)
	tours[porteur] = tour
	var speciale := {}
	for attaque: Dictionary in speciales:
		if attaque.uid == porteur:
			speciale = attaque
	return {"porteur": porteur, "speciale": speciale}


## Les prochains tours de cette rencontre, tels qu'ils seront joués : {porteur, speciale}. Ne change rien.
func prochains_tours(effets: Dictionary, nombre: int) -> Array[Dictionary]:
	var charges := _charges.duplicate()
	var tours := _tours.duplicate()
	var liste: Array[Dictionary] = []
	for i: int in nombre:
		var pretes := _attaques_pretes(effets, cible.type == "ressource", charges)
		liste.append(_designer(effets.get("membres", []), pretes, tours, _tour + i))
	return liste


## Part de la prochaine attaque spéciale de ce Mon déjà chargée, de 0 à 1. -1 s'il n'en a pas pour cette cible.
func charge_speciale(effets: Dictionary, uid: int) -> float:
	var part := -1.0
	for attaque: Dictionary in effets.get("attaques", []):
		if attaque.uid == uid and (attaque.effet == "gisement") == (cible.type == "ressource"):
			part = maxf(part, (float(_charges.get("%d:%s" % [uid, attaque.id], 0)) + 1.0) / attaque.periode)
	return part


## Durée réelle d'un coup pour qui regarde : la démonstration accélère le village, pas les combats.
func duree_du_coup() -> float:
	return float(secondes_par_coup) if secondes_par_coup == _secondes_chrono_par_coup else secondes_demo_par_coup


## La carte seule, jouée par la vraie simulation avec les forces données.
static func essai(regles: Dictionary, numero: int, palier: int, cadence: int) -> RefCounted:
	var a := new(regles)
	a._essai = true
	a.secondes_par_coup = cadence
	a._choisir_palier(palier)
	a._commencer(numero, 0)
	return a


## Le combat n'a aucun hasard : mêmes forces, même issue. Sans les aptitudes de l'équipe, ne rien promettre.
func gagnable(numero: int, palier: int, forces: Dictionary) -> bool:
	var a := essai(_regles, numero, palier, 1)
	while a.repos == 0:
		if not forces.has(a.aptitude()):
			return false
		a.avancer(forces[a.aptitude()], forces)
	return not a.dernier_gain.defaite and a.dernier_gain.vie >= paliers.regle("vie_min")


func _aller(numero: int, palier: int) -> void:
	if carte_ciblee != 0 and [ascension, niveau] == [ascension_progression, niveau_progression]:
		niveau_progression = numero
		ascension_progression = palier
	_entrer(numero, palier)


func _replier(forces: Dictionary) -> void:
	if ascension == 1:
		_aller(maxi(1, niveau - 1), 1)
		return
	if _revers == 0:
		_perdue = [ascension, niveau]
	_revers += 1
	if _revers < paliers.regle("revers"):
		_aller(maxi(1, niveau - 1), ascension)
		return
	_revers = 0
	_attente = paliers.regle("victoires_avant_retour")
	var refuge := _refuge(forces)
	_aller(refuge[1], refuge[0])


## La plus haute carte sûre sous le palier perdu, pour s'y renforcer.
func _refuge(forces: Dictionary) -> Array:
	for palier: int in range(ascension - 1, 0, -1):
		# La première carte est la plus facile : si elle résiste, tout le palier résiste.
		if not gagnable(1, palier, forces):
			continue
		for numero: int in range(cartes_ouvertes(palier), 0, -1):
			if gagnable(numero, palier, forces):
				return [palier, numero]
	return [1, 1]


func _poursuivre(forces: Dictionary) -> void:
	var complet := carnet_complet()
	if niveau == niveaux.size() and ascension == ascension_max:
		ascension_max += 1
		carte_ascension = 1
		dernier_gain.palier_debloque = ascension_max
	elif ascension > 1 and ascension == ascension_max:
		carte_ascension = maxi(carte_ascension, niveau + 1)
	# Tant que des tampons manquent, et pour toute boucle du palier 1, rien ne change.
	if ascension == 1 and (ascension_ciblee == 1 if carte_ciblee != 0 else not complet or niveau < niveaux.size()):
		_poursuivre_carnet()
		return
	if ascension > _perdue[0] or (ascension == _perdue[0] and niveau >= _perdue[1]):
		_revers = 0
	_attente = maxi(0, _attente - 1)
	var suite := _suite(forces)
	_aller(suite[1], suite[0])


func _poursuivre_carnet() -> void:
	var suivant: int = mini(niveaux.size(), niveau + 1)
	# Partie crédite cette victoire juste après avancer. Préparer la suite dès
	# la dixième prise, même si la boucle choisie retarde le départ. Lors d'un
	# repli en mode ciblé, continuer en revanche de remonter vers la cible.
	if (carte_ciblee == 0 or carte_ciblee == niveau) \
			and boss_vaincus.size() + int(dernier_gain.capture) == niveaux.size():
		suivant = carnet.suivante(dernier_gain)
	if ascension_progression == 1 and (niveau == niveau_progression or suivant > niveau_debloque):
		niveau_progression = suivant
	niveau_debloque = maxi(niveau_debloque, suivant)
	_entrer(niveau if carte_ciblee == niveau else suivant)


## Rend [palier, carte]. La carte qui vient d'être gagnée reste le repli sûr de tous les cas.
func _suite(forces: Dictionary) -> Array:
	var ici := [ascension, niveau]
	if carte_ciblee == 0 and not carnet_complet():
		return [1, carnet.prochain().get("numero", niveaux.size())]
	if _attente > 0:
		return ici
	var but := [ascension_ciblee, carte_ciblee] if carte_ciblee != 0 else [ascension_max, carte_ascension]
	if ici == but:
		return ici
	var pas := [ascension, niveau + 1] if niveau < niveaux.size() else [ascension + 1, 1]
	for choix: Array in [but, pas]:
		if choix[1] <= cartes_ouvertes(choix[0]) and gagnable(choix[1], choix[0], forces):
			return choix
	return ici


## Steam garde son rythme : une carte courte d'un palier élevé ne demande pas plus de
## tirages que le meilleur tour du sommet, répété sans fin avant l'Ascension.
func tirage_rare_permis(gain: Dictionary) -> bool:
	if int(gain.get("ascension", 1)) > 1:
		var sommet := carnet.carte(niveaux.size())
		var tour: int = (sommet.record_secondes if sommet.record_secondes > 0 else sommet.seuil_secondes) \
			+ 3 * _secondes_chrono_par_coup
		if _depuis_tirage >= 0 and _depuis_tirage < tour:
			return false
	_depuis_tirage = 0
	return true


# --- Butin de biome (lié au compte, jamais sur le marché Steam) ------------------------------------------------

func biome(numero: int) -> String:
	return str(niveaux[clampi(numero, 1, niveaux.size()) - 1].get("biome", ""))


func cartes_du_biome(id: String) -> Array:
	return range(1, niveaux.size() + 1).filter(func(numero: int) -> bool: return biome(numero) == id)


func essence_de_carte(numero: int) -> String:
	return str(biomes.get(biome(numero), {}).get("essence", ""))


func palier_de_carte(numero: int) -> int:
	return int(biomes.get(biome(numero), {}).get("palier", 1))


func essences() -> Array[String]:
	var liste: Array[String] = []
	for fiche: Dictionary in biomes.values():
		liste.append(str(fiche.essence))
	return liste


## Tirage des récompenses d'une victoire. Le hasard vient de la partie : la projection ne tire jamais.
## Rend {} sur une défaite, une récolte ou un biome inconnu ; sinon l'Essence, sa quantité (0 possible)
## et la qualité d'une pièce à donner (-1 : aucune). Le choix de la pièce revient à l'atelier.
func tirer_butin(gain: Dictionary, hasard: RandomNumberGenerator) -> Dictionary:
	if gain.is_empty() or gain.get("defaite", true) or gain.get("type") not in ["ennemi", "boss"]:
		return {}
	var numero := int(gain.niveau)
	var essence := essence_de_carte(numero)
	if essence == "":
		return {}
	var boss: bool = gain.type == "boss"
	var quantite := 0
	if boss:
		quantite = int(regles_butin.get("essence_boss", 0)) + int(regles_butin.get("essence_boss_par_carte", 0)) * (numero - 1)
	elif hasard.randf() < float(regles_butin.get("chance_essence_ennemi", 0.0)):
		quantite = int(regles_butin.get("essence_ennemi", 0))
	var qualite := -1
	if hasard.randf() < float(regles_butin.get("chance_piece_boss" if boss else "chance_piece_ennemi", 0.0)):
		qualite = _tirer_qualite(numero, hasard, int(gain.get("ascension", 1)))
	return {"carte": numero, "biome": biome(numero), "type": gain.type, "essence": essence, "essences": quantite,
		"palier": palier_de_carte(numero), "qualite": qualite}


func _tirer_qualite(numero: int, hasard: RandomNumberGenerator, palier := 1) -> int:
	var lignes: Array = regles_butin.get("qualites_par_carte", [])
	if lignes.is_empty():
		return 0
	var parts: Array = lignes[clampi(numero, 1, lignes.size()) - 1]
	if palier > 1:
		parts = paliers.chances(parts, palier)
	var total := 0
	for part: Variant in parts:
		total += int(part)
	var tirage := hasard.randi_range(1, maxi(1, total))
	for rang: int in parts.size():
		tirage -= int(parts[rang])
		if tirage <= 0:
			return rang
	return 0


## Part des pièces trouvées sur cette carte qui sont épiques ou légendaires, de 0 à 1.
func chance_belle_piece(numero: int, palier: int) -> float:
	var parts := paliers.chances(regles_butin.qualites_par_carte[numero - 1], palier)
	var total := 0
	for part: int in parts:
		total += part
	return float(parts[-1] + parts[-2]) / total


func vers_dict() -> Dictionary:
	var etat := _position()
	etat.merge({"niveau": niveau, "niveau_debloque": niveau_debloque, "id_rencontre": id_rencontre,
		"carte_ciblee": carte_ciblee, "niveau_progression": niveau_progression,
		"ascension": ascension, "ascension_max": ascension_max, "carte_ascension": carte_ascension,
		"ascension_ciblee": ascension_ciblee, "ascension_progression": ascension_progression,
		"revers": _revers, "perdue": _perdue.duplicate(), "attente": _attente,
		"suspensions": _suspensions.duplicate(true), "carnet": carnet.vers_dict(),
		"boss_vaincus": boss_vaincus.duplicate(), "repos": repos, "dernier_gain": dernier_gain.duplicate(true)})
	return etat


func depuis_dict(d: Dictionary, trouver: Callable = Callable()) -> void:
	relire_boss(d, trouver)
	relire_parcours(d)


func relire_boss(d: Dictionary, trouver: Callable) -> void:
	boss_vaincus.clear()
	if d.get("boss_vaincus") is Dictionary:
		for espece: String in specialites:
			var uid: Variant = d.boss_vaincus.get(espece)
			if not _entier(uid) or uid <= 0:
				continue
			if trouver.is_valid():
				var capture: Dictionary = trouver.call(int(uid))
				if capture.is_empty() or not capture.boss or capture.espece != espece or capture.variante != 0:
					continue
			boss_vaincus[espece] = int(uid)


## 7113eda sauvait les PV restants, sans le total. Convertir les dégâts une
## seule fois, y compris si on sauvegarde de nouveau avant de sortir de pause.
func _relire_position(numero: int, source: Dictionary, format_pv: Resistances) -> Dictionary:
	var fiche: Dictionary = niveaux[numero - 1]
	if not source.has("coups_combat"):
		return source
	var position := source.duplicate()
	for cle: String in ["etape", "restant", "secondes", "vie", "coups_combat"]:
		if not _entier(source.get(cle)):
			position.temps_parcours = -1
			return position
	var index := int(source.etape)
	if index < 0 or index >= etapes.size() or source.secondes < 0 or source.secondes >= secondes_par_coup \
			or source.vie < 1 or source.vie > vie_max or source.coups_combat < 0:
		position.temps_parcours = -1
		return position
	var regle: Dictionary = etapes[index]
	var total := _resistance(fiche, regle)
	var ancienne: Dictionary = fiche.get("avant_reequilibrage", {})
	var origine := total
	if not ancienne.is_empty():
		var ancien := _resistance(ancienne, regle)
		# Une carte lue seule n'a pas l'en-tête de Partie. Seul un ennemi
		# sans coup au total exact d'époque est alors identifiable sans ambiguïté.
		# fix-ok: une position refusée à 61 PV devenait un départ à 82 PV à la deuxième lecture.
		var intact: bool = regle.type != "ressource" and source.coups_combat == 0 and source.restant == ancien \
			and source.vie == vie_max and _entier(source.get("temps_parcours")) and source.temps_parcours >= 0
		if format_pv == Resistances.ANCIENNES or (format_pv == Resistances.INCONNUES and intact):
			origine = ancien
			if vie_max - source.vie > source.coups_combat * ancienne.riposte:
				position.temps_parcours = -1
	if source.restant < 1 or source.restant > origine:
		position.temps_parcours = -1
		return position
	position.restant = total - (origine - int(source.restant))
	return position


func relire_parcours(d: Dictionary, format_pv: Resistances = Resistances.INCONNUES) -> void:
	niveau_debloque = clampi(int(d.get("niveau_debloque", 1)), 1, niveaux.size())
	id_rencontre = maxi(0, int(d.get("id_rencontre", 1)) - 1)
	var avec_carnet := d.get("carnet") is Dictionary
	_relire_paliers(d)
	var palier := _lire_palier(d, "ascension")
	var source_active := d
	if palier == 1 and _lire(d, "ascension", 1) != 1:
		# Un palier refusé ne prête pas sa position à une carte du palier 1.
		source_active = {}
	_choisir_palier(palier)
	var active := clampi(int(d.get("niveau", 1)), 1, cartes_ouvertes(palier))
	_restaurer(active, _relire_position(active, source_active, format_pv) if palier == 1 else source_active, avec_carnet)
	carte_ciblee = int(d.get("carte_ciblee", 0))
	ascension_ciblee = _lire_palier(d, "ascension_ciblee")
	if carte_ciblee < 1 or carte_ciblee > cartes_ouvertes(ascension_ciblee) or ascension_ciblee < ascension \
			or (ascension_ciblee == ascension and carte_ciblee < niveau):
		carte_ciblee = 0
		ascension_ciblee = 1
	niveau_progression = niveau
	ascension_progression = ascension
	if carte_ciblee != 0:
		ascension_progression = _lire_palier(d, "ascension_progression")
		var ouvertes := cartes_ouvertes(ascension_progression)
		niveau_progression = clampi(int(d.get("niveau_progression", ouvertes)), 1, ouvertes)
	_suspensions.clear()
	var pauses: Variant = d.get("suspensions")
	if pauses is Dictionary:
		var champs := _position().keys()
		if not avec_carnet:
			champs.erase("temps_parcours")
			champs.erase("recolte_parcours")
		for numero: int in range(1, niveau_debloque + 1):
			var cle := str(numero)
			if (numero != niveau or ascension != 1) and pauses.get(cle) is Dictionary:
				# JSON relit les entiers comme des flottants, même pour les cartes en attente.
				var source := _relire_position(numero, pauses[cle], format_pv)
				var position := {}
				if source.has("charges"):
					position.charges = _relire_charges(source)
				for champ: String in champs:
					if _entier(source.get(champ)):
						position[champ] = int(source[champ])
				_suspensions[cle] = position
		_relire_pauses_des_paliers(pauses, champs)
	# Les dix records relus ensemble disposent de la même collection.
	var verifier := _mesure_possible
	if avec_carnet and not d.carnet.is_empty() and _attaques_gisement.is_valid():
		verifier = verifier.bind(-1, _attaques_gisement.call())
	carnet.depuis_dict(d.get("carnet"), verifier)
	dernier_gain = d.get("dernier_gain", {}).duplicate(true)
	repos = clampi(int(d.get("repos", 0)), 0, secondes_par_coup * 3)
	# Le butin est déjà dans le stock. Un reçu incomplet ne doit ni refaire
	# la rencontre ni envoyer l'affichage sur une cible qui n'existe pas.
	if not _recu_affichable(dernier_gain):
		dernier_gain = {}
		repos = 0
		return
	dernier_gain.ascension = _lire_palier(dernier_gain, "ascension")
	if dernier_gain.has("palier_debloque") and _lire(dernier_gain, "palier_debloque", 0) != dernier_gain.ascension + 1:
		dernier_gain.erase("palier_debloque")
	for cle: String in ["id_rencontre", "niveau", "etape", "vie", "restant", "quantite", "obtenu",
			"temps_parcours", "recolte_parcours", "palier_debloque"]:
		if dernier_gain.has(cle):
			dernier_gain[cle] = int(dernier_gain[cle])
	dernier_gain.obtenu = dernier_gain.get("obtenu", dernier_gain.quantite)
	dernier_gain.credite = float(dernier_gain.get("credite", dernier_gain.quantite))


## JSON rend des flottants. Au-delà de 2^53 ils ne comptent plus à l'unité : refusés comme le reste.
static func _lire(d: Dictionary, cle: String, defaut: int) -> int:
	var valeur: Variant = d.get(cle)
	return int(valeur) if _entier(valeur) and absf(valeur) < 9007199254740992.0 else defaut


func _lire_palier(d: Dictionary, cle: String) -> int:
	var palier := _lire(d, cle, 1)
	return palier if cartes_ouvertes(palier) > 0 else 1


## Sans plafond, mais jamais plus haut que les rencontres jouées ne le permettent :
## un palier demande au moins dix cartes entières.
func _relire_paliers(d: Dictionary) -> void:
	ascension_max = 2 if boss_vaincus.has(niveaux[-1].boss) else 1
	carte_ascension = 1
	var palier := _lire(d, "ascension_max", 1)
	@warning_ignore("integer_division")
	var possible := 2 + _lire(d, "id_rencontre", 0) / (niveaux.size() * etapes.size())
	if ascension_max == 2 and palier >= 2 and palier <= possible:
		ascension_max = palier
		carte_ascension = clampi(_lire(d, "carte_ascension", 1), 1, niveaux.size())
	_revers = clampi(_lire(d, "revers", 0), 0, paliers.regle("revers"))
	_attente = clampi(_lire(d, "attente", 0), 0, paliers.regle("victoires_avant_retour"))
	_perdue = [1, 1]
	var perdue: Variant = d.get("perdue")
	if perdue is Array and perdue.size() == 2 and perdue.all(_entier):
		_perdue = [int(perdue[0]), int(perdue[1])]


func _relire_pauses_des_paliers(pauses: Dictionary, champs: Array) -> void:
	for cle: Variant in pauses:
		var morceaux := str(cle).split(":")
		if morceaux.size() != 2 or not pauses[cle] is Dictionary:
			continue
		var palier := int(morceaux[0])
		var numero := int(morceaux[1])
		if palier < 2 or numero < 1 or numero > cartes_ouvertes(palier) or _cle(numero, palier) != cle \
				or [palier, numero] == [ascension, niveau]:
			continue
		var position := {"charges": _relire_charges(pauses[cle])}
		for champ: String in champs:
			if _entier(pauses[cle].get(champ)):
				position[champ] = int(pauses[cle][champ])
		_suspensions[cle] = position


func _recu_affichable(gain: Dictionary) -> bool:
	if not gain.get("defaite") is bool or not gain.get("capture") is bool \
			or not (gain.get("xp") is float or gain.get("xp") is int) or not is_finite(gain.xp) or gain.xp < 0 \
			or not _entier(gain.get("quantite")) \
			or not gain.get("poste") is String or gain.get("type") not in ["boss", "ennemi", "ressource"]:
		return false
	# Les premiers reçus de récolte n'avaient pas encore de vie ni de numéro de carte.
	if repos == 0:
		return true
	for cle: String in ["niveau", "etape", "vie", "restant", "id_rencontre"]:
		if not _entier(gain.get(cle)):
			return false
	if gain.niveau < 1 or gain.niveau > niveaux.size() or gain.etape < 0 or gain.etape >= etapes.size():
		return false
	var carte: Dictionary = niveaux[int(gain.niveau) - 1]
	var index := int(gain.etape)
	if gain.type != etapes[index].type or gain.poste != _poste(carte, index):
		return false
	if gain.type == "boss":
		return gain.get("espece") == carte.boss
	return gain.type == "ennemi" and gain.get("espece") == carte.ennemis[index >> 1]
