## Tout ce qui est en ligne passe par ici (autoload ServiceEnLigne, project.godot) : le jeu n'appelle jamais Steam.
##
## Tirage des rares (AGENTS.md, Steam) : le jeu ne tire JAMAIS une rare lui-même. Il appelle demander_tirage_rare()
## quand une naissance a lieu jeu ouvert ; la réponse arrive, peut-être plus tard, par le signal rare_obtenue.
## Le jeu ne doit donc rien supposer de l'instant de la réponse : elle peut venir pendant l'appel, ou bien après.
##
## Aujourd'hui : un FAUX service local (pas encore de Steam derrière), qui tire avec une petite chance
## (donnees/equilibrage.json, rares.chance_faux_local). Le lot 4 branche Steam derrière la même méthode et le
## même signal ; le faux local reste le repli quand Steam est absent.
extends Node

## Une créature rare est obtenue : espèce de donnees/especes.json, variante 1..3 (0 = normale, jamais émise ici).
signal rare_obtenue(espece_id: String, variante: int)

const CHEMIN_ESPECES := "res://donnees/especes.json"
const CHEMIN_EQUILIBRAGE := "res://donnees/equilibrage.json"
const NOMBRE_VARIANTES := 3

## Chance qu'un tirage du faux local donne une rare (0..1).
var chance_faux_local: float = 0.05
## Nombre de tirages demandés depuis le lancement (journal et tests).
var tirages_demandes: int = 0

var _especes: PackedStringArray = PackedStringArray()
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_hasard.randomize()
	var especes: Variant = _lire_json(CHEMIN_ESPECES)
	if especes is Dictionary:
		for espece: Variant in (especes as Dictionary).get("especes", []):
			if espece is Dictionary:
				_especes.append(str((espece as Dictionary).get("id", "")))
	var equilibrage: Variant = _lire_json(CHEMIN_EQUILIBRAGE)
	if equilibrage is Dictionary:
		var rares: Dictionary = (equilibrage as Dictionary).get("rares", {})
		chance_faux_local = float(rares.get("chance_faux_local", chance_faux_local))


## Demande un tirage de rare. Réponse éventuelle : le signal rare_obtenue. Jamais appelé hors ligne.
func demander_tirage_rare() -> void:
	tirages_demandes += 1
	if _especes.is_empty() or _hasard.randf() >= chance_faux_local:
		return
	var espece: String = _especes[_hasard.randi_range(0, _especes.size() - 1)]
	rare_obtenue.emit(espece, _hasard.randi_range(1, NOMBRE_VARIANTES))


## Tests et mode démo : un hasard reproductible.
func regler_graine(graine: int) -> void:
	_hasard.seed = graine


static func _lire_json(chemin: String) -> Variant:
	if not FileAccess.file_exists(chemin):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))
