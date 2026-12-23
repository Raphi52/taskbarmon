## Historique des découvertes. Les étoiles restent après une vente, sans conférer aucun droit.
##
## Vue : une sauvage de cette espèce a traversé la bande, ou le joueur l'a eue. Obtenue : elle est (ou a été) dans
## l'équipe — départ, éclosion, capture ou rare. Rares : couples espèce / variante 1..3 obtenus.
## Elle suit les signaux de la partie (scripts/jeu/partie.gd) et s'écrit dans collection.json, à côté de la partie ;
## chemin vide (mode démo) : rien n'est écrit.
extends RefCounted

const Partie := preload("res://scripts/jeu/partie.gd")

const FICHIER := "collection.json"
const NOMBRE_VARIANTES := 3

## La collection a changé (le panneau se redessine).
signal changee
signal etat_sauvegarde_change

## Ids d'espèce → true.
var vues: Dictionary = {}
var obtenues: Dictionary = {}
## "espece:variante" → true.
var rares: Dictionary = {}
var chemin: String = ""
var en_attente := false

var _partie: Partie
var _especes: Dictionary:
	get:
		return _partie.especes if _partie != null else {}


## Suit une partie : l'équipe déjà là compte comme obtenue (une partie d'avant la collection), puis chaque arrivée
## et chaque sauvage qui passe. Une apparence ne vaut pas capture de son espèce.
func suivre(partie: Partie) -> void:
	_partie = partie
	for creature: Dictionary in partie.creatures:
		_noter_decouverte(str(creature["espece"]), int(creature["variante"]))
	_relever_inventaire(partie.steam)
	partie.propriete_changee.connect(_inventaire_change)
	partie.creature_ajoutee.connect(_sur_creature_ajoutee)
	partie.evolution.connect(changee.emit.unbind(1))
	partie.sauvage_apparue.connect(_sur_sauvage_apparue)
	enregistrer()


func _relever_inventaire(steam: Partie.ProprieteSteam) -> bool:
	var nouveaux := false
	for c: Dictionary in steam.fiches():
		if steam.confirmee(c.uid) and _noter_decouverte(c.espece, c.variante, false):
			nouveaux = true
	return nouveaux


func _inventaire_change(steam: Partie.ProprieteSteam) -> void:
	if _relever_inventaire(steam):
		enregistrer()
	# Le nombre d'exemplaires et la fiche accessible peuvent changer sans découverte.
	changee.emit()


func noter_vue(espece_id: String) -> void:
	if _especes.has(espece_id) and not vues.has(espece_id):
		vues[espece_id] = true
		changee.emit()
		enregistrer()


func est_vue(espece_id: String) -> bool:
	return vues.has(espece_id)


func est_obtenue(espece_id: String) -> bool:
	return obtenues.has(espece_id)


func a_la_rare(espece_id: String, variante: int) -> bool:
	return rares.has("%s:%d" % [espece_id, variante])


## Ids des espèces du jeu, dans l'ordre de donnees/especes.json.
func ids() -> Array[String]:
	var liste: Array[String] = []
	for id: Variant in _especes:
		liste.append(str(id))
	return liste


## Le portrait reflète l'équipe actuelle, les étoiles restent l'historique. À rareté égale,
## préférer le stade le plus avancé, puis conserver le premier exemplaire.
func fiche(espece_id: String) -> Dictionary:
	var espece: Dictionary = _especes.get(espece_id, {})
	if espece.is_empty() or not est_obtenue(espece_id):
		return espece
	var choix: Dictionary = {}
	for c: Dictionary in _partie.creatures:
		if c.espece != espece_id:
			continue
		c = _partie.steam.portrait(c)
		if choix.is_empty() or (c.variante > 0 and choix.variante == 0) \
				or ((c.variante > 0) == (choix.variante > 0) and c.stade > choix.stade):
			choix = c
	return espece if choix.is_empty() else fiche_exemplaire(choix)


func fiche_exemplaire(choix: Dictionary) -> Dictionary:
	choix = _partie.steam.portrait(choix)
	var espece: Dictionary = _especes[choix.espece]
	var resultat := espece.duplicate()
	resultat.portrait = {"uid": choix.uid, "stade": choix.stade, "variante": choix.variante,
		"decalage_teinte": _partie.decalage_teinte(espece, choix.variante)}
	if choix.has("accessoires"):
		resultat.portrait.accessoires = choix.accessoires
	return resultat


func nombre_especes() -> int:
	return _especes.size()


func nombre_rares_possibles() -> int:
	return _especes.size() * NOMBRE_VARIANTES


func relire(chemin_fichier: String) -> void:
	chemin = chemin_fichier
	if chemin == "":
		return
	# Une étoile reste acquise après une vente. Un fichier lisible mais incomplet
	# ne doit donc pas effacer l'historique déjà présent dans l'autre copie.
	_fusionner(_lire_historique(chemin))
	_fusionner(_lire_historique(chemin + ".bak"))


static func _lire_historique(fichier: String) -> Dictionary:
	var donnees := Partie.lire_json(fichier)
	for cle: String in ["vues", "obtenues", "rares"]:
		if not donnees.get(cle, []) is Array:
			return {}
		for valeur: Variant in donnees.get(cle, []):
			if not valeur is String:
				return {}
	return donnees if donnees.has("obtenues") else {}


func _fusionner(donnees: Dictionary) -> void:
	for id: Variant in donnees.get("vues", []):
		vues[str(id)] = true
	for id: Variant in donnees.get("obtenues", []):
		obtenues[str(id)] = true
		vues[str(id)] = true
	for rare: Variant in donnees.get("rares", []):
		rares[str(rare)] = true


func enregistrer() -> bool:
	if chemin == "":
		return false
	# Les découvertes sont cumulatives, y compris celles d'une autre fenêtre.
	var actuel := _lire_historique(chemin)
	_fusionner(actuel)
	var historique := {"vues": vues.keys(), "obtenues": obtenues.keys(), "rares": rares.keys()}
	var ok := actuel == historique or Partie.ecrire_json(chemin, historique, actuel.has_all(historique.keys()))
	if en_attente != (not ok):
		en_attente = not ok
		etat_sauvegarde_change.emit()
	return ok


func _noter_decouverte(espece_id: String, variante: int, mon := true) -> bool:
	if not _especes.has(espece_id):
		return false
	var nouveau: bool = not vues.has(espece_id) or (mon and not obtenues.has(espece_id))
	if mon:
		obtenues[espece_id] = true
	vues[espece_id] = true
	if variante > 0:
		var cle: String = "%s:%d" % [espece_id, variante]
		nouveau = nouveau or not rares.has(cle)
		rares[cle] = true
	return nouveau


func _sur_creature_ajoutee(creature: Dictionary, _origine: String) -> void:
	if _noter_decouverte(creature.espece, creature.variante):
		enregistrer()
	# Même sans nouvelle découverte, la taille de la pile a changé.
	changee.emit()


func _sur_sauvage_apparue(sauvage: Dictionary) -> void:
	noter_vue(str(sauvage["espece"]))
