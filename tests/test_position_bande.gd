## Position de la bande calculée à partir de la zone utile de l'écran (scripts/bande.gd).
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")

const ECRAN := Rect2i(0, 0, 1920, 1080)
const UTILE := Rect2i(0, 0, 1920, 1032)
const BARRE := {"hauteur": 48, "dpi": 96, "occupes": [[550, 1600], [0, 150], [1610, 1920]]}


func test_compacte_dans_le_vide_mesure_ou_au_dessus() -> void:
	var r := preload("res://scripts/interface/reglages.gd").new()
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(154, 1032, 365, 48), "entre widgets et Démarrer")
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, {}, r, 96), Rect2i(0, 984, 365, 48), "sans Explorer")
	r.largeur = 445
	r.decalage = 1870
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(1475, 984, 445, 48), "pas de place, bord droit")
	r.vue = "deux"
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96).size, Vector2i(445, 96), "deux rangées")
	r.largeur = 365
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(181, 984, 365, 96), "aventure sur la barre et village au-dessus")
	r.vue = "village"
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(181, 1032, 365, 48), "calé avant Démarrer")
	r.au_dessus = true
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96).end.y, UTILE.end.y, "ancrage forcé")


func test_changement_ecran_barre_ou_dpi() -> void:
	var r := preload("res://scripts/interface/reglages.gd").new()
	r.decalage = 2500
	var barre := {"dpi": 96, "hauteur": 40, "largeur": 1920, "occupes": [[0, 130], [575, 1920]]}
	verifier_egal(Bande.position_compacte(Rect2i(0, 0, 1920, 1040), ECRAN, barre, r, 96),
		Rect2i(206, 1040, 365, 40), "barre de 40 px")
	for dpi: int in [96, 120, 144, 192]:
		var ecran := Rect2i(2560, 0, 1280, 720)
		var hauteur := dpi >> 1
		var utile := Rect2i(2560, 0, 1280, 720 - hauteur)
		barre = {"dpi": dpi, "hauteur": hauteur, "occupes": [[0, 225], [700, 1280]]}
		var rect := Bande.position_compacte(utile, ecran, barre, r, dpi)
		verifier(ecran.encloses(rect) and rect.end.x < 3260 and rect.position.x > 2785, "dans la portion libre à %d" % dpi)
		verifier_egal(rect.end.y, 720, "bas sur la barre")
		verifier(utile.encloses(Bande.position_compacte(utile, ecran, barre, r, 96 + dpi)), "mesures périmées")
	for utile: Rect2i in [Rect2i(0, 48, 1920, 1032), Rect2i(52, 0, 1868, 1080), ECRAN, Rect2i(0, 0, 290, 40)]:
		verifier(utile.encloses(Bande.position_compacte(utile, ECRAN, BARRE, r, 96)), "repli dans %s" % utile)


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
