## Les onglets du panneau s'ouvrent quand ils servent (AGENTS.md, Onglets). Au départ : Aventure, Mon équipe et
## Réglages. Chaque étape de la partie en ouvre un autre, sans clic. Ce fichier ne garde que l'état ; le panneau
## (scripts/interface/panneau.gd) cache les fermés et annonce les nouveaux sur une pancarte.
##
## Rien de fermé = tout est ouvert : c'est l'état d'une sauvegarde d'avant cette règle, donc d'un joueur qui connaît
## déjà tous ses onglets. Seul le jeu ferme quelque chose, en commençant une partie neuve (scripts/jeu/jeu.gd).
extends RefCounted

## Un onglet s'est ouvert, ou vient d'être visité.
signal change

## Dans l'ordre où une partie sans clic les ouvre. La valeur est le nombre de boss capturés qui l'ouvre de toute
## façon, si son étape (Partie.relever_onglets) n'est pas encore arrivée.
const AU_PLUS_TARD := {"village": 1, "talents": 2, "collection": 3, "expedition": 3, "atelier": 3, "ressources": 4,
	"inventaire": 4}

var fermes: Array[String] = []
## Ouverts par le jeu, pas encore visités : ils gardent leur repère vert.
var nouveaux: Array[String] = []
## Déjà passés sur la pancarte. Vaut pour la session : après une relance, un onglet encore jamais visité se rappelle.
var annonces: Array[String] = []


func debuter() -> void:
	fermes.assign(AU_PLUS_TARD.keys())
	nouveaux.clear()
	annonces.clear()


## `etapes` : onglet → son étape est arrivée.
func relever(boss: int, etapes: Dictionary) -> void:
	var ouverts: Array[String] = []
	for nom: String in fermes:
		if boss >= int(AU_PLUS_TARD[nom]) or etapes.get(nom, false):
			ouverts.append(nom)
	if ouverts.is_empty():
		return
	for nom: String in ouverts:
		fermes.erase(nom)
	nouveaux.append_array(ouverts)
	change.emit()


## Le joueur est allé sur la page. Un raccourci peut l'y mener avant l'heure : l'onglet reste alors ouvert.
func visiter(nom: String) -> void:
	if nom in fermes or nom in nouveaux:
		fermes.erase(nom)
		nouveaux.erase(nom)
		change.emit()


func tout_ouvrir() -> void:
	fermes.clear()
	nouveaux.clear()
	change.emit()


func a_annoncer() -> Array[String]:
	return nouveaux.filter(func(nom: String) -> bool: return nom not in annonces)


## Vide une fois la découverte finie, comme dans une sauvegarde d'avant cette règle.
func vers_dict() -> Dictionary:
	return {} if fermes.is_empty() and nouveaux.is_empty() else {"fermes": fermes.duplicate(), "nouveaux": nouveaux.duplicate()}


func depuis_dict(donnees: Variant) -> void:
	annonces.clear()
	var lu: Dictionary = donnees if donnees is Dictionary else {}
	fermes.assign(_connus(lu.get("fermes")))
	nouveaux.assign(_connus(lu.get("nouveaux")).filter(func(nom: String) -> bool: return nom not in fermes))


## Les noms connus, une fois chacun, dans l'ordre enregistré : la pancarte les cite dans leur ordre d'arrivée.
static func _connus(liste: Variant) -> Array[String]:
	var connus: Array[String] = []
	if liste is Array:
		for nom: Variant in liste:
			if nom is String and AU_PLUS_TARD.has(nom) and nom not in connus:
				connus.append(nom)
	return connus
