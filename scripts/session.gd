## Une seule session du jeu à la fois par joueur : deux écriraient la même partie chacune à son tour.
## Le verrou est un fichier gardé ouvert. Windows refuse d'effacer un fichier ouvert et le libère de lui-même quand le
## processus s'arrête, même sur un plantage : un verrou oublié sur le disque ne bloque donc jamais le lancement suivant.
extends RefCounted

const VERROU := "user://session.verrou"
## Posé par une deuxième ouverture, effacé par la session en cours quand elle y répond.
const APPEL := "user://session.appel"

static var _verrou: FileAccess


## Le chemin fourni par le jeu ou le banc reste celui du mode local. L'ancien fichier
## peut mêler les progrès de plusieurs joueurs, même s'il ne cite qu'un seul compte.
## Le dossier sépare aussi collection.json, les secours et les fichiers temporaires.
static func chemin_profil(local: String, compte_verifie: String) -> String:
	if compte_verifie.is_empty():
		return local
	return (local + ".profils").path_join(compte_verifie.sha256_text()).path_join(local.get_file())


## Vrai si cette session est la seule. Sans dossier accessible en écriture, le jeu s'ouvre quand même : il préviendra
## lui-même qu'il ne peut pas enregistrer.
static func prendre() -> bool:
	if FileAccess.file_exists(VERROU) and DirAccess.remove_absolute(VERROU) != OK:
		return false
	_verrou = FileAccess.open(VERROU, FileAccess.WRITE)
	repondre()
	return true


## Libère le verrou avant une relance contrôlée : la nouvelle session prend la main sans attendre.
static func liberer() -> void:
	if _verrou != null:
		_verrou.close()
		_verrou = null
	if FileAccess.file_exists(VERROU):
		DirAccess.remove_absolute(VERROU)


static func appeler() -> void:
	FileAccess.open(APPEL, FileAccess.WRITE)


static func appel_en_attente() -> bool:
	return FileAccess.file_exists(APPEL)


## Vrai une seule fois par appel, et seulement pour la session qui tient le verrou : la démo ne répond pas à sa place.
static func repondre() -> bool:
	return _verrou != null and appel_en_attente() and DirAccess.remove_absolute(APPEL) == OK
