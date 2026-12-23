## Les accessoires décoratifs du compte Steam : casque de chantier, écharpe arc-en-ciel, couveuse dorée.
## Un dessin et rien d'autre : aucun calcul de force, de récolte, d'XP, de vitesse ou de duel ne lit ce fichier.
## Catalogue et ancrages dans donnees/cosmetiques.json (outils-art/accessoires.py), objets dans steam/itemdefs.json.
##
## Règle de la tête : sur le corps, une seule coiffe. Le casque décoratif prend la place de celle peinte par le code et
## la coiffe d'équipement reste dans sa case, où elle garde tout son bonus. L'outil de métier passe devant l'accessoire.
extends RefCounted

const CHEMIN := "res://donnees/cosmetiques.json"
const TETE := "tete"
const COU := "cou"
const COUVEUSE := "couveuse"
## Du dessous vers le dessus.
const PLACES := [COU, TETE]
## Milieu du col de l'écharpe, en part de la hauteur de son image (le pan pend dessous).
const PART_COL := 0.34
## Porteur de la couveuse dorée quand elle est posée. Les Mons ont un numéro positif, les apparences un négatif.
const VILLAGE := -(1 << 40)
const NOMS := {"casque_chantier": "COSM_CASQUE", "echarpe_arc_en_ciel": "COSM_ECHARPE", "couveuse_doree": "COSM_COUVEUSE"}

static var _donnees := {}

var _instances: Dictionary[String, Dictionary] = {}
var _compte := ""
var _fiable := false
## uid -> {place: nom}, seulement ce que Steam a confirmé pour le compte ouvert.
var _parures: Dictionary[int, Dictionary] = {}


static func donnees() -> Dictionary:
	if _donnees.is_empty():
		_donnees = JSON.parse_string(FileAccess.get_file_as_string(CHEMIN))
	return _donnees


static func objets() -> Dictionary:
	return donnees().objets


static func place(nom: String) -> String:
	return objets()[nom].place


static func de_place(voulue: String) -> String:
	for nom: String in objets():
		if place(nom) == voulue:
			return nom
	return ""


static func image(nom: String) -> Texture2D:
	return load(objets()[nom].image) as Texture2D


## [x, y, largeur, angle] : parts de l'image du Mon, degrés. Vide pour une espèce inconnue.
static func ancrage(espece: String, voulue: String, stade: int) -> Array:
	var fiche: Dictionary = donnees().ancrages.get(espece, {})
	return fiche[voulue][clampi(stade, 1, 2) - 1] if fiche.has(voulue) else []


## Cadre de l'accessoire autour de son point d'ancrage : le casque s'y pose, le col de l'écharpe s'y centre.
static func cadre(dessin: Texture2D, voulue: String, largeur: float) -> Rect2:
	var hauteur := largeur * dessin.get_height() / dessin.get_width()
	return Rect2(-largeur * 0.5, -hauteur * (1.0 if voulue == TETE else PART_COL), largeur, hauteur)


## Dans le fichier d'une équipe-fantôme : les numéros du catalogue Steam, courts et stables.
static func codes(parure: Dictionary) -> Array[int]:
	var liste: Array[int] = []
	for voulue: String in PLACES:
		if objets().has(parure.get(voulue)):
			liste.append(int(objets()[parure[voulue]].definition))
	return liste


## Relecture sans confiance : un numéro inconnu, en double ou d'une autre place est ignoré.
static func depuis_codes(liste: Variant) -> Dictionary:
	var parure := {}
	if liste is Array:
		for nom: String in objets():
			var definition: int = objets()[nom].definition
			if place(nom) in PLACES and liste.any(func(code: Variant) -> bool:
					return (code is int or code is float) and code == definition):
				parure[place(nom)] = nom
	return parure


func _confirme(c: Dictionary) -> bool:
	return _fiable and c.compte == _compte


func exemplaires(nom: String) -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		if c.nom == nom and _confirme(c):
			liste.append(c)
	return liste


func possede(nom: String) -> bool:
	return not exemplaires(nom).is_empty()


func parure(uid: int) -> Dictionary:
	return _parures.get(uid, {}) if uid > 0 else {}


func couveuse_posee() -> bool:
	return _parures.has(VILLAGE)


## Prend un exemplaire libre, sinon celui d'un autre Mon. Faux sans objet confirmé ou s'il est déjà porté ici.
func porter(nom: String, uid: int) -> bool:
	if uid == 0 or not objets().has(nom) or (place(nom) == COUVEUSE) != (uid == VILLAGE) \
			or _parures.get(uid, {}).get(place(nom)) == nom:
		return false
	var choisi := {}
	for c: Dictionary in exemplaires(nom):
		if choisi.is_empty() or c.porteur == 0:
			choisi = c
		if c.porteur == 0:
			break
	if choisi.is_empty():
		return false
	retirer(uid, place(nom))
	choisi.porteur = uid
	_relire_parures()
	return true


func retirer(uid: int, voulue: String) -> bool:
	if not _parures.get(uid, {}).has(voulue):
		return false
	for c: Dictionary in _instances.values():
		if c.porteur == uid and _confirme(c) and place(c.nom) == voulue:
			c.porteur = 0
	_relire_parures()
	return true


## Un Mon parti au combinateur rend ses accessoires, même ceux d'un autre compte.
func oublier_porteur(uid: int) -> void:
	for c: Dictionary in _instances.values():
		if c.porteur == uid:
			c.porteur = 0
	_relire_parures()


func _relire_parures() -> void:
	_parures.clear()
	for c: Dictionary in _instances.values():
		if c.porteur != 0 and _confirme(c):
			if not _parures.has(c.porteur):
				_parures[c.porteur] = {}
			_parures[c.porteur][place(c.nom)] = c.nom


## `recus` : les accessoires de la dernière lecture complète. Sans lecture confirmée, plus rien n'est porté, mais le
## choix attend le retour de Steam. Un objet vendu disparaît avec son choix. `existe` dit si un Mon est encore là.
func synchroniser(compte: String, fiable: bool, recus: Array, existe: Callable) -> bool:
	var avant := _parures.duplicate(true)
	var change := false
	_compte = compte
	_fiable = fiable
	if fiable:
		var presents := {}
		for item: Dictionary in recus:
			if objets().has(item.get("cosmetique")) and item.get("quantite", 1) > 0:
				presents[compte + "/" + item.objet] = item.cosmetique
		var pris := {}
		for cle: String in _instances.keys():
			var c := _instances[cle]
			if c.compte != compte:
				continue
			if presents.get(cle) != c.nom:
				_instances.erase(cle)
				change = true
				continue
			var occupe: String = "%d/%s" % [c.porteur, place(c.nom)]
			if c.porteur > 0 and (pris.has(occupe) or not existe.call(c.porteur)):
				c.porteur = 0
				change = true
			pris[occupe] = true
		for cle: String in presents:
			if not _instances.has(cle):
				# La couveuse n'a qu'une place : la première achetée s'y pose toute seule.
				var seule: bool = place(presents[cle]) == COUVEUSE and exemplaires(presents[cle]).is_empty()
				_instances[cle] = {"compte": compte, "objet": cle.get_slice("/", 1), "nom": presents[cle],
					"porteur": VILLAGE if seule else 0}
				change = true
	_relire_parures()
	return change or avant != _parures


func vers_dict() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for c: Dictionary in _instances.values():
		liste.append(c.duplicate())
	return liste


## Une sauvegarde rappelle un choix, jamais une propriété : rien n'est porté avant la lecture de Steam.
func depuis_dict(liste: Variant, identifiant: Callable) -> void:
	_instances.clear()
	_parures.clear()
	if not liste is Array:
		return
	for f: Variant in liste:
		if not f is Dictionary or not identifiant.call(f.get("compte")) or not identifiant.call(f.get("objet")) \
				or not f.get("nom") is String or not objets().has(f.nom) or not (f.get("porteur") is int or f.get("porteur") is float):
			continue
		var porteur := int(f.porteur)
		if (place(f.nom) == COUVEUSE and porteur != VILLAGE) or (place(f.nom) != COUVEUSE and porteur < 0):
			porteur = 0
		_instances[f.compte + "/" + f.objet] = {"compte": f.compte, "objet": f.objet, "nom": f.nom, "porteur": porteur}
