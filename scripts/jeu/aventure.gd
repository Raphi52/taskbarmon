## Une rencontre à la fois. La partie fournit les forces et applique les gains retournés une seule fois.
## L'horloge ne reçoit que des secondes de jeu ouvert, jamais l'heure Windows.
extends RefCounted

const Carnet := preload("res://scripts/jeu/carnet.gd")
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
## 0 = progression libre. Un repli change le niveau traversé, jamais cet objectif.
var carte_ciblee := 0
## En progression, le niveau joué peut être un repli ou un rejeu, même si d'autres sont ouverts.
var niveau_progression := 1
## Une seule rencontre en suspens par carte. Les récompenses et le repos restent globaux.
var _suspensions: Dictionary = {}
var _plafond_gisement := -1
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


func _init(regles: Dictionary, depart: int = 1) -> void:
	niveaux = regles.niveaux
	carnet = Carnet.new(niveaux, boss_vaincus)
	etapes = regles.etapes
	priorites = regles.priorites
	recolte = regles.recolte
	vie_max = int(regles.vie_equipe)
	secondes_par_coup = maxi(1, int(regles.secondes_par_coup))
	secondes_demo_par_coup = float(regles.secondes_demo_par_coup)
	for fiche: Dictionary in niveaux:
		specialites[fiche.boss] = float(fiche.bonus_metier)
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
		"plafond_gisement": _plafond_gisement}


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
	if cible.type == "ressource":
		_plafond_gisement = maxi(-1, int(position.get("plafond_gisement", -1)))
	_temps_parcours = 0
	_recolte_parcours = 0
	if _au_depart():
		return
	# Une sauvegarde ancienne ou incomplète garde le combat, sans chronométrer sa seule fin.
	_temps_parcours = -1
	if avec_carnet and _mesure_possible(numero, position.get("temps_parcours"), position.get("recolte_parcours"), etape):
		_temps_parcours = int(position.temps_parcours)
		_recolte_parcours = int(position.recolte_parcours)


func aptitude() -> String:
	return str(cible.poste) if cible.type == "ressource" else COMBAT


## Les prises de combat restent distinctes des gisements. La richesse d'une carte
## est un multiplicateur par poste, neutre si la carte n'en définit pas.
func butin(index: int, force: float) -> int:
	var regle: Dictionary = etapes[index]
	if regle.type != "ressource":
		return int(regle.butin)
	var bonus := float(recolte.bonus_max) * force / (force + float(recolte.force_demi_bonus))
	return _prise(niveaux[niveau - 1], index, bonus)


func _prise(fiche: Dictionary, index: int, bonus: float) -> int:
	var richesse: float = fiche.get("richesse", {}).get(_poste(fiche, index), 1.0)
	return roundi(float(etapes[index].butin) * richesse * (1.0 + bonus))


## Valide aussi bien les records terminés que la fraction déjà jouée d'une carte.
## Chaque étape terminée exige au moins un coup. Seuls ses gisements peuvent avoir payé.
func _mesure_possible(numero: int, temps: Variant, brut: Variant, index: int = -1) -> bool:
	if not _entier(temps) or not _entier(brut):
		return false
	var fiche: Dictionary = niveaux[numero - 1]
	var fin := etapes.size() if index < 0 else index
	var coups_min := fin
	var coups_max := 0
	var prise_min := 0
	var prise_max := 0
	var riposte := int(fiche.riposte)
	for i: int in fin:
		var limite := _resistance(fiche, etapes[i])
		if etapes[i].type == "ressource":
			prise_min += _prise(fiche, i, 0.0)
			prise_max += _prise(fiche, i, recolte.bonus_max)
		elif riposte > 0:
			# Le coup victorieux est le seul auquel l'adversaire ne répond pas.
			limite = mini(limite, ceili(float(vie_max) / riposte))
		coups_max += limite
	var duree := int(temps)
	if index >= 0:
		duree -= secondes
		var degats := int(cible.total) - restant
		if cible.type != "ressource" and riposte > 0:
			# En combat la vie restante donne le nombre exact de coups déjà portés.
			var coups := floori(float(vie_max - vie) / riposte)
			if coups * riposte != vie_max - vie or coups > degats or (coups == 0 and degats > 0):
				return false
			coups_min += coups
			coups_max += coups
		else:
			coups_min += int(degats > 0)
			coups_max += degats
		if cible.type == "ressource" and (secondes > 0 or restant < cible.total):
			if _plafond_gisement < _prise(fiche, index, 0.0) or _plafond_gisement > _prise(fiche, index, recolte.bonus_max):
				return false
	return duree % secondes_par_coup == 0 and duree >= coups_min * secondes_par_coup \
		and duree <= coups_max * secondes_par_coup and brut >= prise_min and brut <= prise_max


static func _entier(valeur: Variant) -> bool:
	return valeur is int or (valeur is float and is_finite(valeur) and valeur == int(valeur))


## Appel à chaque seconde. Le dernier coup décide avant la riposte. Après un revers, l'équipe
## s'entraîne sur le palier précédent, puis retente naturellement le niveau perdu.
func avancer(force_equipe: float) -> Dictionary:
	if repos > 0:
		repos -= 1
		return {}
	if _temps_parcours >= 0:
		_temps_parcours += 1
	# Un bonus (équipe, priorité, outil) doit être assuré sur tout le gisement.
	# Le renfort accélère déjà le travail mais n'enrichit pas les coups passés.
	if cible.type == "ressource":
		var prise := butin(etape, force_equipe)
		_plafond_gisement = prise if _plafond_gisement < 0 else mini(prise, _plafond_gisement)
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
	var obtenu := _plafond_gisement if cible.type == "ressource" else butin(etape, force_equipe)
	dernier_gain = {"type": cible.type, "espece": cible.espece, "id_rencontre": id_rencontre,
		"niveau": niveau, "etape": etape, "vie": vie, "restant": restant,
		"poste": cible.poste, "xp": int(regle.xp), "obtenu": obtenu if vie > 0 else 0,
		"quantite": 0, "credite": 0.0,
		"defaite": vie == 0, "capture": false}
	if vie == 0:
		dernier_gain.xp = 0
		var repli := maxi(1, niveau - 1)
		if niveau == niveau_progression:
			niveau_progression = repli
		_entrer(repli)
	elif cible.type == "boss":
		dernier_gain.capture = not boss_vaincus.has(cible.espece)
		dernier_gain.temps_parcours = maxi(0, _temps_parcours)
		dernier_gain.recolte_parcours = _recolte_parcours
		var suivant: int = mini(niveaux.size(), niveau + 1)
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
	return dernier_gain


func vers_dict() -> Dictionary:
	var etat := _position()
	etat.merge({"niveau": niveau, "niveau_debloque": niveau_debloque, "id_rencontre": id_rencontre,
		"carte_ciblee": carte_ciblee, "niveau_progression": niveau_progression,
		"suspensions": _suspensions.duplicate(true), "carnet": carnet.vers_dict(),
		"boss_vaincus": boss_vaincus.duplicate(), "repos": repos, "dernier_gain": dernier_gain.duplicate(true)})
	return etat


func depuis_dict(d: Dictionary, trouver: Callable = Callable()) -> void:
	niveau_debloque = clampi(int(d.get("niveau_debloque", 1)), 1, niveaux.size())
	id_rencontre = maxi(0, int(d.get("id_rencontre", 1)) - 1)
	var avec_carnet := d.get("carnet") is Dictionary
	_restaurer(clampi(int(d.get("niveau", 1)), 1, niveau_debloque), d, avec_carnet)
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
				var position := {}
				for champ: String in champs:
					if _entier(pauses[cle].get(champ)):
						position[champ] = int(pauses[cle][champ])
				_suspensions[cle] = position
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
	carnet.depuis_dict(d.get("carnet"), _mesure_possible)
	dernier_gain = d.get("dernier_gain", {}).duplicate(true)
	for cle: String in ["id_rencontre", "niveau", "etape", "vie", "restant", "xp", "quantite", "obtenu",
			"temps_parcours", "recolte_parcours"]:
		if dernier_gain.has(cle):
			dernier_gain[cle] = int(dernier_gain[cle])
	if dernier_gain.has("quantite"):
		dernier_gain.obtenu = dernier_gain.get("obtenu", dernier_gain.quantite)
		dernier_gain.credite = float(dernier_gain.get("credite", dernier_gain.quantite))
	repos = clampi(int(d.get("repos", 0)), 0, secondes_par_coup * 3)
