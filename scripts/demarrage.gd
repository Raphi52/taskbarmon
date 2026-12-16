## Première scène : laisse passer le jeu, ou rend la main à celui qui tourne déjà (scripts/session.gd).
## Si l'autre session est en train de se fermer, elle ne répond plus : attendre qu'elle ait écrit la partie, puis jouer.
extends Node

const Session := preload("res://scripts/session.gd")
const JEU := "res://scenes/bande.tscn"
## La session en cours répond en une seconde (scripts/bande.gd, PERIODE_SURVEILLANCE).
const PATIENCE := 10.0
const PAS := 0.1


func _ready() -> void:
	# La démo n'écrit rien : elle peut tourner à côté de la partie.
	if OS.get_cmdline_user_args().has("--demo") or Session.prendre():
		_jouer.call_deferred()
		return
	Session.appeler()
	var reste := PATIENCE
	while reste > 0.0 and Session.appel_en_attente():
		await get_tree().create_timer(PAS).timeout
		reste -= PAS
		if Session.prendre():
			_jouer()
			return
	get_tree().quit()


func _jouer() -> void:
	get_tree().change_scene_to_file(JEU)
