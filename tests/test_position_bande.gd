## Position de la bande calculée à partir de la zone utile de l'écran (scripts/bande.gd).
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")


func test_barre_en_bas_la_bande_se_pose_juste_au_dessus() -> void:
	# 1920 x 1080, barre des tâches de 48 px en bas : zone utile 1920 x 1032.
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 0, 1920, 1032), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(0, 968, 1920, 64), "bande collée au-dessus de la barre, toute la largeur")
	verifier_egal(rect.end.y, 1032, "le bas de la bande touche le haut de la barre")


func test_barre_en_haut_la_bande_se_pose_juste_en_dessous() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 48, 1920, 1032), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(0, 48, 1920, 64), "bande collée sous la barre du haut")


func test_barre_a_gauche_la_bande_suit_la_zone_utile_en_bas() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(62, 0, 1858, 1080), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(62, 1016, 1858, 64), "bande en bas, sur la largeur de la zone utile seulement")


func test_barre_masquee_la_bande_va_au_bas_de_l_ecran() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 0, 1920, 1080), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(0, 1016, 1920, 64), "bande au bas de l'écran")


func test_ecran_principal_decale_dans_le_bureau_virtuel() -> void:
	# Écran principal à droite d'un autre écran : Godot le place en x = 2560.
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(2560, 0, 3840, 2088), Rect2i(2560, 0, 3840, 2160), 64)
	verifier_egal(rect, Rect2i(2560, 2024, 3840, 64), "bande sur l'écran principal, pas à l'origine")


func test_zone_utile_plus_basse_que_la_bande() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 0, 800, 40), Rect2i(0, 0, 800, 88), 64)
	verifier_egal(rect, Rect2i(0, 0, 800, 40), "la bande ne déborde pas de la zone utile")
