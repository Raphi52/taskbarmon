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


## Une pièce reprise pendant une déconnexion ne doit plus figurer dans
## l'ancienne tenue, même si on sauvegarde avant le retour de son propriétaire.
func oublier_piece(emplacement: String, piece: int) -> void:
	for c: Dictionary in _instances.values():
		if c.has("a_reequiper") and c.a_reequiper[emplacement] == piece:
			c.a_reequiper[emplacement] = 0


## Un rare en attente de confirmation retrouvera cette pièce : elle paraît libre sans l'être tout à fait.
func reserve(piece: int) -> bool:
	for c: Dictionary in _instances.values():
		if c.get("a_reequiper", {}).values().has(piece):
			return true
	return false


func _inscrire(p: Partie, compte_id: String, item: Dictionary, uid: int) -> Dictionary:
	var c := {"uid": uid, "compte": compte_id, "objet_steam": item.objet, "espece": item.espece,
		"variante": int(item.variante), "niveau": 1, "xp": 0.0, "stade": 1, "boss": true,
		"priorite": p._priorite(item.espece),
		"consigne": Partie.Village.AUTO, "poste": "", "equipements": Partie.Atelier.TENUE_VIDE.duplicate(),
		"en_nurserie": false}
	c.potentiel = Caracteristiques.shiny(c.espece, c.variante, p.metier(c), p.reglages.rares.garanties)
	p.competences.automatique(c)
	_instances[compte_id + "/" + item.objet] = c
	_par_uid[uid] = c
	return c


## N'enregistrer que ce qui reste sur le poste. Jamais de preuve de propriété,
## de droit de vente, de réponse de tirage ou de potentiel importé.
func vers_dict(equipe: Array[int]) -> Dictionary:
	var suivi: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		suivi.append({"compte": c.compte, "objet": c.objet_steam, "uid": c.uid, "espece": c.espece,
			"auto_competences": c.auto_competences, "rangs": c.rangs.duplicate(),
			"variante": c.variante, "niveau": c.niveau, "xp": c.xp, "stade": c.stade, "consigne": c.consigne,
			"priorite": c.priorite,
			"equipements": c.get("a_reequiper", c.equipements).duplicate(), "rang": c.get("rang", equipe.find(c.uid))})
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
	var portes := p.porteurs()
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
		c.priorite = p._priorite(c.espece, f.get("priorite"))
		p.relire_progression(c, f)
		c.xp = clampf(float(f.get("xp", 0.0)), 0.0, p.xp_pour_niveau(c.niveau))
		# La sauvegarde seule ne prouve pas la propriété. Les pièces ne sont
		# reprises qu'après confirmation et seulement si elles sont encore libres.
		c.a_reequiper = p.atelier.relire_equipements(f, portes, "piece")
		c.rang = clampi(int(f.get("rang", -1)), -1, Partie.Aventure.MAX_AVENTURIERS - 1)
		var poste := str(f.get("consigne", ""))
		if p.village.niveaux.has(poste) or poste == Partie.Village.RESERVE:
			c.consigne = poste


func _suspendre(p: Partie, c: Dictionary) -> void:
	# Une panne sur le même compte laisse la tenue sur la fiche en attente.
	# Un changement de compte libère aussi les pièces d'un Mon déjà suspendu.
	if compte != c.compte and not c.has("a_reequiper"):
		c.a_reequiper = c.equipements
		c.equipements = Partie.Atelier.TENUE_VIDE.duplicate()
	if p.trouver(c.uid).is_empty():
		return
	c.rang = p.aventuriers.find(c.uid)
	p.creatures.erase(c)
	c.poste = ""
	c.en_nurserie = false


func _accueillir(p: Partie, c: Dictionary) -> void:
	p.creatures.append(c)
	if c.has("a_reequiper"):
		var tenue: Dictionary = c.a_reequiper
		c.erase("a_reequiper")
		for piece: int in tenue.values():
			if piece != 0:
				p.equiper(c.uid, piece)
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
	# Une vérification d'inventaire ne renvoie jamais un héros au village.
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
