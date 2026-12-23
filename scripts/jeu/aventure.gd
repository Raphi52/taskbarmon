## Une rencontre à la fois. La partie fournit les forces et applique les gains retournés une seule fois.
## L'horloge ne reçoit que des secondes de jeu ouvert, jamais l'heure Windows.
extends RefCounted

const Carnet := preload("res://scripts/jeu/carnet.gd")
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
## Une seule rencontre en suspens par carte. Les récompenses et le repos restent globaux.
var _suspensions: Dictionary = {}
var _plafond_gisement := -1
var _bonus_gisement := 0
var _attaques_gisement: Callable
var _coups_combat := 0
## Chaque Mon charge ses attaques sur les cibles compatibles, sur un tour de carte.
var _charges: Dictionary = {}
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
	niveaux = regles.niveaux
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
	etape = index
	id_rencontre += 1
	secondes = 0
	_plafond_gisement = -1
	_bonus_gisement = 0
	_coups_combat = 0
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
	# La résistance du boss ne change ni les gisements ni les records de récolte.
	if regle.type == "boss" and fiche.has("pv_boss"):
		return int(fiche.pv_boss)
	return maxi(1, roundi(float(fiche.pv) * float(regle.force)))


static func _poste(fiche: Dictionary, index: int) -> String:
	return fiche.postes[mini(index >> 1, 1)]


## Le raccourci historique rejoue une fois puis enchaîne sur le niveau suivant.
func rejouer(numero: int) -> bool:
	if numero < 1 or numero > niveau_debloque:
		return false
	carte_ciblee = 0
	_changer_carte(numero, true)
	return true


func choisir_carte(numero: int) -> bool:
	if numero < 1 or numero > niveau_debloque:
		return false
	if carte_ciblee != numero:
		carte_ciblee = numero
		_changer_carte(numero)
	return true


func reprendre_progression() -> void:
	if carte_ciblee != 0:
		carte_ciblee = 0
		if boss_vaincus.size() == niveaux.size() and carnet.total() == 3 * niveaux.size():
			niveau_progression = niveaux.size()
		_changer_carte(niveau_progression)


func _changer_carte(numero: int, recommencer: bool = false) -> void:
	if numero == niveau and not recommencer:
		return
	if numero != niveau and not _au_depart():
		_suspensions[str(niveau)] = _position()
	if recommencer:
		_suspensions.erase(str(numero))
	# Le repos et son bilan sont dus même en changeant de carte.
	if repos == 0:
		dernier_gain = {}
	_entrer(numero)


func _au_depart() -> bool:
	return etape == 0 and secondes == 0 and restant == cible.total


func _position() -> Dictionary:
	return {"etape": etape, "restant": restant, "vie": vie, "secondes": secondes,
		"temps_parcours": _temps_parcours, "recolte_parcours": _recolte_parcours,
		"plafond_gisement": _plafond_gisement, "bonus_gisement": _bonus_gisement,
		"coups_combat": _coups_combat, "charges": _charges.duplicate()}


func _entrer(numero: int) -> void:
	var position: Dictionary = _suspensions.get(str(numero), {})
	_suspensions.erase(str(numero))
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
		if _entier(bonus) and bonus > 0 and degats > 0 and bonus <= _bonus_possible(niveaux[numero - 1], etape, degats):
			_bonus_gisement = int(bonus)
	else:
		# Avant les compétences, chaque coup non décisif recevait exactement une riposte.
		var coups: Variant = position.get("coups_combat")
		if _entier(coups):
			_coups_combat = int(coups)
		elif cible.riposte > 0:
			# fix-ok: à 570 s dans 52c2b0a, les 70 PV perdus au Pic font cinq coups de 14, pas deux de 26.
			var ancienne := int(niveaux[numero - 1].get("riposte_avant_competences", cible.riposte))
			_coups_combat = floori(float(vie_max - vie) / ancienne) if (vie_max - vie) % ancienne == 0 else -1
	_temps_parcours = 0
	_recolte_parcours = 0
	if _au_depart() and not position.has("temps_parcours") and not position.has("recolte_parcours"):
		return
	# Une sauvegarde ancienne ou incomplète garde le combat, sans chronométrer sa seule fin.
	_temps_parcours = -1
	if avec_carnet and _mesure_possible(numero, position.get("temps_parcours"), position.get("recolte_parcours"), null, etape):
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
		return int(regle.butin)
	return _prise(niveaux[niveau - 1], index, force)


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
	var resultat := {"gain": {}, "speciales": []}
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
	base = clampi(base, mini(niveaux[0].riposte, cible.riposte), cible.riposte)
	var riposte := roundi(base * (1.0 - float(effets.get("riposte", 0)) / 100.0))
	for attaque: Dictionary in effets.get("attaques", []):
		if (attaque.effet == "gisement") != gisement:
			continue
		var cle := "%d:%s" % [attaque.uid, attaque.id]
		_charges[cle] = int(_charges.get(cle, 0)) + 1
		if _charges[cle] < attaque.periode:
			continue
		_charges.erase(cle)
		var jouee := attaque.duplicate()
		resultat.speciales.append(jouee)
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
	restant = maxi(0, restant - degats)
	if restant > 0:
		_coups_combat += 1
		if not gisement:
			vie = maxi(0, vie - riposte)
	if restant > 0 and vie > 0:
		return resultat
	# Les coups déjà portés suivent la rencontre suspendue, y compris au gisement.
	# En démo le village avance de plusieurs secondes de jeu entre deux coups.
	var coups_payes := clampi(_coups_combat + 1, 1, int(cible.total))
	var xp := snappedf(_xp_par_coup * coups_payes * secondes_par_coup / _secondes_chrono_par_coup, 0.1)
	var obtenu := _plafond_gisement + _bonus_gisement if gisement else butin(etape, force_equipe)
	dernier_gain = {"type": cible.type, "espece": cible.espece, "id_rencontre": id_rencontre,
		"niveau": niveau, "etape": etape, "vie": vie, "restant": restant,
		"poste": cible.poste, "xp": xp, "obtenu": obtenu if vie > 0 else 0,
		"quantite": 0, "credite": 0.0,
		"defaite": vie == 0, "capture": false}
	if vie == 0:
		dernier_gain.xp = 0.0
		var repli := maxi(1, niveau - 1)
		if niveau == niveau_progression:
			niveau_progression = repli
		_entrer(repli)
	elif cible.type == "boss":
		dernier_gain.capture = not boss_vaincus.has(cible.espece)
		# La victoire tombe sur un coup entier. Garder les fractions en secondes
		# de simulation jusque-là pour les suspensions et les reprises de carte.
		@warning_ignore("integer_division")
		var coups := maxi(0, _temps_parcours) / secondes_par_coup
		dernier_gain.temps_parcours = coups * _secondes_chrono_par_coup
		dernier_gain.recolte_parcours = _recolte_parcours
		var suivant: int = mini(niveaux.size(), niveau + 1)
		# Partie crédite cette victoire juste après avancer. Préparer la suite dès
		# la dixième prise, même si la boucle choisie retarde le départ. Lors d'un
		# repli en mode ciblé, continuer en revanche de remonter vers la cible.
		if (carte_ciblee == 0 or carte_ciblee == niveau) \
				and boss_vaincus.size() + int(dernier_gain.capture) == niveaux.size():
			suivant = carnet.suivante(dernier_gain)
		if niveau == niveau_progression or suivant > niveau_debloque:
			niveau_progression = suivant
		niveau_debloque = maxi(niveau_debloque, suivant)
		_entrer(niveau if carte_ciblee == niveau else suivant)
	else:
		if cible.type == "ressource" and _temps_parcours >= 0:
			_recolte_parcours += obtenu
		_commencer(niveau, etape + 1)
	if dernier_gain.defaite or dernier_gain.type == "boss":
		repos = secondes_par_coup * 3
	resultat.gain = dernier_gain
	return resultat


# --- Butin de biome (lié au compte, jamais sur le marché Steam) ------------------------------------------------

func biome(numero: int) -> String:
	return str(niveaux[clampi(numero, 1, niveaux.size()) - 1].get("biome", ""))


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
		qualite = _tirer_qualite(numero, hasard)
	return {"carte": numero, "biome": biome(numero), "type": gain.type, "essence": essence, "essences": quantite,
		"palier": palier_de_carte(numero), "qualite": qualite}


func _tirer_qualite(numero: int, hasard: RandomNumberGenerator) -> int:
	var lignes: Array = regles_butin.get("qualites_par_carte", [])
	if lignes.is_empty():
		return 0
	var parts: Array = lignes[clampi(numero, 1, lignes.size()) - 1]
	var total := 0
	for part: Variant in parts:
		total += int(part)
	var tirage := hasard.randi_range(1, maxi(1, total))
	for rang: int in parts.size():
		tirage -= int(parts[rang])
		if tirage <= 0:
			return rang
	return 0


func vers_dict() -> Dictionary:
	var etat := _position()
	etat.merge({"niveau": niveau, "niveau_debloque": niveau_debloque, "id_rencontre": id_rencontre,
		"carte_ciblee": carte_ciblee, "niveau_progression": niveau_progression,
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
	var active := clampi(int(d.get("niveau", 1)), 1, niveau_debloque)
	_restaurer(active, _relire_position(active, d, format_pv), avec_carnet)
	carte_ciblee = int(d.get("carte_ciblee", 0))
	if carte_ciblee < niveau or carte_ciblee > niveau_debloque:
		carte_ciblee = 0
	niveau_progression = niveau
	if carte_ciblee != 0:
		niveau_progression = clampi(int(d.get("niveau_progression", niveau_debloque)), 1, niveau_debloque)
	_suspensions.clear()
	var pauses: Variant = d.get("suspensions")
	if pauses is Dictionary:
		var champs := _position().keys()
		if not avec_carnet:
			champs.erase("temps_parcours")
			champs.erase("recolte_parcours")
		for numero: int in range(1, niveau_debloque + 1):
			var cle := str(numero)
			if numero != niveau and pauses.get(cle) is Dictionary:
				# JSON relit les entiers comme des flottants, même pour les cartes en attente.
				var source := _relire_position(numero, pauses[cle], format_pv)
				var position := {}
				if source.has("charges"):
					position.charges = _relire_charges(source)
				for champ: String in champs:
					if _entier(source.get(champ)):
						position[champ] = int(source[champ])
				_suspensions[cle] = position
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
	for cle: String in ["id_rencontre", "niveau", "etape", "vie", "restant", "quantite", "obtenu",
			"temps_parcours", "recolte_parcours"]:
		if dernier_gain.has(cle):
			dernier_gain[cle] = int(dernier_gain[cle])
	dernier_gain.obtenu = dernier_gain.get("obtenu", dernier_gain.quantite)
	dernier_gain.credite = float(dernier_gain.get("credite", dernier_gain.quantite))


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
