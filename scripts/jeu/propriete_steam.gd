## Deux espaces distincts. La progression locale suit (compte, instance) même après
## redémarrage. Seule la dernière lecture complète du compte courant ouvre les rôles.
extends RefCounted

const Partie := preload("res://scripts/jeu/partie.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Caracteristiques := preload("res://scripts/jeu/caracteristiques.gd")

var compte := ""
var fiable := false
var _instances: Dictionary[String, Dictionary] = {}
var _par_uid: Dictionary[int, Dictionary] = {}
var _victoires := {}
var _remplacant := 0
var _pieces_reservees: Dictionary[int, int] = {}


## Un échec de lecture n'est pas une vente. Seuls les porteurs réellement
## observés dans cette session peuvent réserver une pièce pendant le contrôle.
func porteur_en_attente(piece: int) -> int:
	return _pieces_reservees.get(piece, 0)


func remplacement_en_cours(equipe: Array) -> bool:
	return _remplacant > 0 and equipe.size() == 1 and int(equipe[0]) == _remplacant


func confirmee(uid: int) -> bool:
	return fiable and _par_uid.has(uid) and _par_uid[uid].compte == compte


func liee(uid: int) -> bool:
	return _par_uid.has(uid)


## Une fiche en attente est consultable sur le même compte mais ne participe
## ni aux combats, ni à l'élevage, ni au travail, ni au classement.
func fiche(uid: int) -> Dictionary:
	var c: Dictionary = _par_uid.get(uid, {})
	return c if not c.is_empty() and c.compte == compte else {}


func fiches() -> Array[Dictionary]:
	var resultat: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		if c.compte == compte:
			resultat.append(c)
	return resultat


func _inscrire(p: Partie, compte_id: String, item: Dictionary, uid: int) -> Dictionary:
	var c := {"uid": uid, "compte": compte_id, "objet_steam": item.objet, "espece": item.espece,
		"variante": int(item.variante), "niveau": 1, "xp": 0.0, "stade": 1, "boss": true,
		"consigne": Partie.Village.AUTO, "poste": "", "equipement": 0, "en_nurserie": false}
	c.potentiel = Caracteristiques.shiny(c.espece, c.variante, p.metier(c), p.reglages.rares.garanties)
	_instances[compte_id + "/" + item.objet] = c
	_par_uid[uid] = c
	return c


## N'enregistrer que ce qui reste sur le poste. Jamais de preuve de propriété,
## de droit de vente, de réponse de tirage ou de potentiel importé.
func vers_dict(equipe: Array[int]) -> Dictionary:
	var suivi: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		suivi.append({"compte": c.compte, "objet": c.objet_steam, "uid": c.uid, "espece": c.espece,
			"variante": c.variante, "niveau": c.niveau, "xp": c.xp, "stade": c.stade, "consigne": c.consigne,
			"piece": c.get("piece", c.equipement), "rang": c.get("rang", equipe.find(c.uid))})
	return {"suivi": suivi, "victoires": _victoires.duplicate(true),
		"remplacant": _remplacant if remplacement_en_cours(equipe) else 0}


func depuis_dict(p: Partie, donnees: Dictionary) -> void:
	_remplacant = int(donnees.get("remplacant", 0))
	var victoires: Variant = donnees.get("victoires")
	if victoires is Dictionary:
		for id: Variant in victoires:
			if id is String and id.is_valid_int() and victoires[id] is Array:
				_victoires[id] = victoires[id].filter(func(nom: Variant) -> bool: return p.aventure.boss_vaincus.has(nom))
	if not donnees.get("suivi") is Array:
		return
	for f: Variant in donnees.suivi:
		if not f is Dictionary or not f.get("compte") is String or not f.get("objet") is String \
				or not f.compte.is_valid_int() or not f.objet.is_valid_int() or not p.especes.has(f.get("espece")) \
				or int(f.get("variante", 0)) not in [1, 2, 3] or _instances.has(f.compte + "/" + f.objet):
			continue
		var uid := int(f.get("uid", 0))
		if uid <= 0 or _par_uid.has(uid) or not p.trouver(uid).is_empty():
			continue
		p.prochain_uid = maxi(p.prochain_uid, uid + 1)
		var c := _inscrire(p, f.compte, f, uid)
		c.niveau = clampi(int(f.get("niveau", 1)), 1, int(p.reglages.niveaux.niveau_max))
		c.stade = clampi(int(f.get("stade", 1)), 1, 2)
		c.xp = clampf(float(f.get("xp", 0.0)), 0.0, p.xp_pour_niveau(c.niveau))
		c.piece = int(f.get("piece", 0))
		c.rang = clampi(int(f.get("rang", -1)), -1, Partie.Aventure.MAX_AVENTURIERS - 1)
		var poste := str(f.get("consigne", ""))
		if p.village.niveaux.has(poste) or poste == Partie.Village.RESERVE:
			c.consigne = poste


func _suspendre(p: Partie, c: Dictionary) -> void:
	if p.trouver(c.uid).is_empty():
		return
	c.rang = p.aventuriers.find(c.uid)
	c.piece = c.equipement
	if not fiable and compte == c.compte and c.equipement != 0:
		_pieces_reservees[c.equipement] = c.uid
	else:
		p.retirer(c.uid)
	p.creatures.erase(c)
	c.poste = ""
	c.en_nurserie = false


func _accueillir(p: Partie, c: Dictionary) -> void:
	p.creatures.append(c)
	if c.get("piece", 0) > 0:
		p.equiper(c.uid, c.piece)
	c.erase("piece")
	if c.get("rang", -1) >= 0 and not p.reproduction.reserve(c.uid):
		if remplacement_en_cours(p.aventuriers):
			p.aventuriers.clear()
		_remplacant = 0
		if p.aventuriers.size() < Partie.Aventure.MAX_AVENTURIERS:
			p.aventuriers.insert(mini(c.rang, p.aventuriers.size()), c.uid)
	c.erase("rang")


func _roles(p: Partie) -> void:
	for uid: int in p.aventuriers.duplicate():
		if p.trouver(uid).is_empty():
			p.aventuriers.erase(uid)
	# Préserver les consignes des autres Mons. Libérer un seul remplaçant
	# si le dernier travailleur ou le dernier aventurier est parti.
	if not p._a_un_travailleur(p.village.repartir(p.creatures, p.reproduction.absents(p.aventuriers))):
		for c: Dictionary in p.creatures:
			if not p.reproduction.reserve(c.uid):
				c.consigne = Partie.Village.AUTO
				p.aventuriers.erase(c.uid)
				break
	if p.aventuriers.is_empty():
		remplacer_aventurier(p)
	p.affecter(true)


func remplacer_aventurier(p: Partie) -> void:
	_remplacant = 0
	for c: Dictionary in p.creatures:
		if p.choisir_aventuriers([c.uid], true):
			_remplacant = c.uid
			return
	p.affecter()


## Les victoires d'une ancienne sauvegarde reviennent au premier compte.
## Un deuxième compte devra battre ses propres boss, même sur le même PC.
func victoire(p: Partie, espece: String, joueur: String) -> void:
	if _victoires.has(joueur) and not _victoires[joueur].has(espece):
		_victoires[joueur].append(espece)
		if fiable and compte == joueur:
			_actualiser(p)


func _actualiser(p: Partie) -> void:
	var retours: Array[Dictionary] = []
	for c: Dictionary in fiches():
		if fiable and _victoires[compte].has(c.espece) and p.trouver(c.uid).is_empty():
			retours.append(c)
	# L'ordre d'un inventaire Steam n'est pas l'ordre de l'équipe.
	retours.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("rang", -1) < b.get("rang", -1))
	for c: Dictionary in retours:
		_accueillir(p, c)
	_roles(p)
	p.propriete_changee.emit(self)


func synchroniser(p: Partie, service: Service) -> bool:
	var etat := service.etat_inventaire()
	var courant: String = etat.compte if etat.etat == "jeu" else ""
	var lecture: bool = courant != "" and etat.charge and etat.fiable
	var recus := {}
	if lecture:
		for item: Dictionary in etat.rares:
			if not p.especes.has(item.espece) or item.variante not in [1, 2, 3]:
				lecture = false
				break
			recus[courant + "/" + item.objet] = item
	var change := compte != courant or fiable != lecture
	if lecture or compte != courant:
		# La réservation n'a de sens que pendant l'attente de ce compte.
		# _accueillir rééquipe exactement les porteurs retrouvés.
		for uid: int in _pieces_reservees.values():
			_par_uid[uid].equipement = 0
		_pieces_reservees.clear()
	compte = courant
	fiable = lecture
	if compte != "" and not _victoires.has(compte):
		_victoires[compte] = p.aventure.boss_vaincus.keys() if _victoires.is_empty() else []
	for cle: String in _instances.keys():
		var c: Dictionary = _instances[cle]
		if not fiable or c.compte != compte:
			_suspendre(p, c)
			continue
		var item: Dictionary = recus.get(cle, {})
		if not item.is_empty() and item.espece == c.espece and item.variante == c.variante:
			continue
		_suspendre(p, c)
		_instances.erase(cle)
		_par_uid.erase(c.uid)
		change = true
	if fiable:
		for cle: String in recus:
			if not _instances.has(cle):
				_inscrire(p, compte, recus[cle], p.prochain_uid)
				p.prochain_uid += 1
				change = true
	if change:
		_actualiser(p)
	return change
