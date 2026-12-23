## Une instance Steam est une apparence, jamais un membre de partie.creatures.
## Les numéros négatifs servent uniquement aux écrans. Les numéros des captures
## déterminent leur potentiel et ne doivent jamais dépendre d'un inventaire.
extends RefCounted

const Partie := preload("res://scripts/jeu/partie.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")

var compte := ""
var fiable := false
## Accessoires décoratifs du même compte. Ils passent par la même lecture confirmée.
var cosmetiques := Cosmetiques.new()
var _instances: Dictionary[String, Dictionary] = {}
var _par_uid: Dictionary[int, Dictionary] = {}
var _portees: Dictionary[int, Dictionary] = {}
var _prochain := -1
## Historique antérieur aux apparences, uniquement pour relire les records du carnet.
var victoires := {}
var anciens: Array[Dictionary] = []


func confirmee(uid: int) -> bool:
	return fiable and _par_uid.has(uid) and _par_uid[uid].compte == compte


func liee(uid: int) -> bool:
	return _par_uid.has(uid)


func fiche(uid: int) -> Dictionary:
	var c: Dictionary = _par_uid.get(uid, {})
	return c if not c.is_empty() and c.compte == compte else {}


func fiches() -> Array[Dictionary]:
	var resultat: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		if c.compte == compte:
			resultat.append(c)
	return resultat


func portee(uid: int) -> Dictionary:
	return _portees.get(uid, {})


## La copie ne sert qu'au dessin. Le village, les parents et la sauvegarde
## continuent de lire la variante de naissance, y compris les anciennes rares locales.
## Un écran qui fait essayer un accessoire donne lui-même « accessoires » : ce choix n'entre jamais dans la partie.
func portrait(mon: Dictionary) -> Dictionary:
	var uid: int = mon.get("uid", 0)
	var aspect := portee(uid)
	var habille: bool = not aspect.is_empty() and aspect.espece == mon.get("espece")
	var parure: Dictionary = mon.get("accessoires", cosmetiques.parure(uid))
	if not habille and parure.is_empty():
		return mon
	var dessin := mon.duplicate()
	if habille:
		dessin.variante = aspect.variante
	dessin.accessoires = parure.duplicate()
	return dessin


## Les Mons à publier pour les amis, avec leurs accessoires confirmés. Le reste de la fiche ne change pas.
func parees(mons: Array) -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for mon: Dictionary in mons:
		var parure := cosmetiques.parure(mon.uid)
		var copie := mon
		if not parure.is_empty():
			copie = mon.duplicate()
			copie.accessoires = parure.duplicate()
		liste.append(copie)
	return liste


func accessoiriser(p: Partie, nom: String, uid: int) -> bool:
	if p.trouver(uid).is_empty() or not cosmetiques.porter(nom, uid):
		return false
	p.propriete_changee.emit(self)
	return true


func ranger(p: Partie, nom: String, uid: int) -> bool:
	if not cosmetiques.retirer(uid, Cosmetiques.place(nom)):
		return false
	p.propriete_changee.emit(self)
	return true


## La même couveuse dorée habille les deux places de la couveuse.
func dorer_couveuse(p: Partie, posee: bool) -> bool:
	var nom := Cosmetiques.de_place(Cosmetiques.COUVEUSE)
	if not posee:
		return ranger(p, nom, Cosmetiques.VILLAGE)
	if not cosmetiques.porter(nom, Cosmetiques.VILLAGE):
		return false
	p.propriete_changee.emit(self)
	return true


func porter(p: Partie, apparence: int, uid: int) -> bool:
	var mon := p.trouver(uid)
	if not confirmee(apparence) or mon.is_empty() or mon.espece != _par_uid[apparence].espece:
		return false
	var c := _par_uid[apparence]
	if c.porteur == uid:
		return false
	_detacher(c)
	_detacher(portee(uid))
	_portees[uid] = c
	c.porteur = uid
	p.propriete_changee.emit(self)
	return true


## Seule l'instance du tirage peut habiller ce nouveau-né. Ne jamais déplacer
## une tenue choisie entre-temps ni retrouver une autre capture par son espèce.
func habiller_naissance(p: Partie, mon: Dictionary, gain: Dictionary) -> bool:
	if not fiable or not is_same(p.trouver(mon.uid), mon) or gain.get("quantite") != 1 \
			or gain.get("espece") != mon.espece or not portee(mon.uid).is_empty():
		return false
	var c: Dictionary = _instances.get(compte + "/" + gain.objet, {})
	return not c.is_empty() and c.porteur == 0 and c.variante == gain.variante and porter(p, c.uid, mon.uid)


func retirer(p: Partie, uid: int) -> bool:
	if not _portees.has(uid):
		return false
	_detacher(_portees[uid])
	p.propriete_changee.emit(self)
	return true


func _detacher(c: Dictionary) -> void:
	if not c.is_empty() and c.porteur != 0:
		_portees.erase(c.porteur)
		c.porteur = 0


## Même suspendue, une préférence ne suit pas le résultat d'une combinaison.
func oublier_porteur(uid: int) -> void:
	cosmetiques.oublier_porteur(uid)
	for c: Dictionary in _instances.values():
		if c.porteur == uid:
			_detacher(c)


func _inscrire(joueur: String, item: Dictionary, porteur := 0) -> void:
	var c := {"uid": _prochain, "compte": joueur, "objet_steam": item.objet, "espece": item.espece,
		"variante": int(item.variante), "stade": 1, "porteur": porteur}
	_instances[joueur + "/" + item.objet] = c
	_par_uid[_prochain] = c
	_prochain -= 1


func vers_dict() -> Dictionary:
	var suivi: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		suivi.append({"compte": c.compte, "objet": c.objet_steam, "espece": c.espece,
			"variante": c.variante, "porteur": c.porteur})
	return {"suivi": suivi, "victoires": victoires.duplicate(true), "anciens": anciens.duplicate(true),
		"cosmetiques": cosmetiques.vers_dict()}


## Jamais de conversion en float ou en entier signé des identifiants Steam.
static func _identifiant(valeur: Variant) -> bool:
	return valeur is String and valeur.length() > 0 and valeur.length() <= 20 \
		and valeur[0] >= "1" and valeur[0] <= "9" and valeur.is_valid_int() \
		and (valeur.length() < 20 or valeur < "18446744073709551615")


func depuis_dict(p: Partie, donnees: Dictionary) -> void:
	cosmetiques.depuis_dict(donnees.get("cosmetiques"), _identifiant)
	var historique: Variant = donnees.get("victoires")
	if historique is Dictionary:
		for id: Variant in historique:
			if _identifiant(id) and historique[id] is Array:
				victoires[id] = historique[id].filter(func(nom: Variant) -> bool: return p.aventure.boss_vaincus.has(nom))
	var vus := {}
	for groupe: String in ["anciens", "suivi"]:
		if not donnees.get(groupe) is Array:
			continue
		for f: Variant in donnees[groupe]:
			if not f is Dictionary or not p.especes.has(f.get("espece")) or int(f.get("variante", 0)) not in [1, 2, 3]:
				continue
			if groupe == "suivi":
				if not _identifiant(f.get("compte")) or not _identifiant(f.get("objet")) or _instances.has(f.compte + "/" + f.objet):
					continue
				_inscrire(f.compte, f, int(f.get("porteur", 0)))
			# Les anciennes tenues se libèrent dans le stock existant. Ne pas
			# recopier d'XP, de rang ou de potentiel sur une capture du joueur.
			var uid := int(f.get("uid", 0))
			if uid <= 0 or uid >= p.prochain_uid or vus.has(uid) or not p.trouver(uid).is_empty():
				continue
			vus[uid] = true
			var trace := {"uid": uid, "espece": f.espece, "variante": int(f.variante)}
			p.relire_progression(trace, f)
			trace.xp = clampf(float(f.get("xp", 0.0)), 0.0, p.xp_pour_niveau(trace.niveau))
			anciens.append(trace)


## Une notification ou une sauvegarde ne vaut jamais preuve de propriété.
## Une pile reste une instance même lorsque sa quantité change.
func synchroniser(p: Partie, service: Service) -> bool:
	var etat := service.etat_inventaire()
	var courant: String = etat.compte if etat.etat == "jeu" and _identifiant(etat.compte) else ""
	var lecture: bool = courant != "" and etat.charge and etat.fiable
	var recus := {}
	if lecture:
		for item: Dictionary in etat.rares:
			if not _identifiant(item.get("objet")) or not p.especes.has(item.espece) or item.variante not in [1, 2, 3]:
				lecture = false
				break
			var cle: String = courant + "/" + item.objet
			if recus.has(cle):
				lecture = false
				break
			if item.get("quantite", 1) > 0:
				recus[cle] = item
	var change := compte != courant or fiable != lecture
	compte = courant
	fiable = lecture
	if cosmetiques.synchroniser(compte, fiable, etat.get("cosmetiques", []), func(uid: int) -> bool: return not p.trouver(uid).is_empty()):
		change = true
	_portees.clear()
	if fiable:
		for c: Dictionary in fiches():
			var cle: String = compte + "/" + c.objet_steam
			var item: Dictionary = recus.get(cle, {})
			if item.get("espece") != c.espece or item.get("variante") != c.variante:
				_instances.erase(cle)
				_par_uid.erase(c.uid)
				change = true
			elif c.porteur != 0:
				var mon := p.trouver(c.porteur)
				if mon.get("espece") == c.espece and not _portees.has(c.porteur):
					_portees[c.porteur] = c
				else:
					c.porteur = 0
					change = true
		for cle: String in recus:
			if not _instances.has(cle):
				_inscrire(compte, recus[cle])
				change = true
	if change:
		p.propriete_changee.emit(self)
	return change
