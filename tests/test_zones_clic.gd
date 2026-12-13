## Zones de la bande qui gardent les clics (passthrough de la souris, scripts/bande.gd).
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")


## Vrai si le point est dans le polygone, en pair-impair (la règle de remplissage de Windows pour cette région).
func _dedans(polygone: PackedVector2Array, point: Vector2) -> bool:
	var dedans: bool = false
	var j: int = polygone.size() - 1
	for i: int in polygone.size():
		var a: Vector2 = polygone[i]
		var b: Vector2 = polygone[j]
		if (a.y > point.y) != (b.y > point.y) and point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x:
			dedans = not dedans
		j = i
	return dedans


func test_les_creatures_gardent_les_clics_et_le_reste_les_laisse_passer() -> void:
	var intervalles: Array[Vector2] = [Vector2(100, 152), Vector2(500, 552), Vector2(900, 952)]
	var p: PackedVector2Array = Bande.polygone_clics(intervalles, 1920, 64, 8)
	for x: float in [126.0, 526.0, 926.0]:
		verifier(_dedans(p, Vector2(x, 32.5)), "créature en x = %s garde le clic" % x)
	for x: float in [20.0, 300.0, 700.0, 1500.0]:
		verifier(not _dedans(p, Vector2(x, 32.5)), "vide en x = %s laisse passer le clic" % x)
	verifier(not _dedans(p, Vector2(300.0, 63.5)), "le bas de la bande entre deux créatures laisse passer")


func test_deux_creatures_qui_se_croisent_ne_font_pas_de_trou() -> void:
	# Recouvrement non fusionné = trou en pair-impair : la créature redeviendrait « transparente ».
	var intervalles: Array[Vector2] = [Vector2(100, 152), Vector2(130, 182)]
	var p: PackedVector2Array = Bande.polygone_clics(intervalles, 1920, 64, 8)
	verifier(_dedans(p, Vector2(140.5, 32.5)), "zone commune aux deux créatures")
	verifier_egal(p.size(), 4, "une seule bande après fusion")


func test_zones_alignees_sur_la_grille_et_dans_la_fenetre() -> void:
	var intervalles: Array[Vector2] = [Vector2(-10, 30), Vector2(1900, 1950)]
	var p: PackedVector2Array = Bande.polygone_clics(intervalles, 1920, 64, 8)
	verifier_egal(p, PackedVector2Array([Vector2(0, 64), Vector2(0, 0), Vector2(32, 0), Vector2(32, 64),
		Vector2(1896, 64), Vector2(1896, 0), Vector2(1920, 0), Vector2(1920, 64)]), "bandes élargies à la grille, bornées")


func test_sans_creature_presque_tout_laisse_passer() -> void:
	var aucune: Array[Vector2] = []
	var p: PackedVector2Array = Bande.polygone_clics(aucune, 1920, 64, 8)
	verifier(not p.is_empty(), "jamais de polygone vide (Godot garderait alors tous les clics)")
	verifier(not _dedans(p, Vector2(960.5, 32.5)), "milieu de la bande laisse passer")


func test_grand_format_cache_les_vides_et_les_trous_des_dessins() -> void:
	var image := Image.create_empty(46, 12, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var vide := Bande.contour_image(image)
	verifier(not vide.is_empty() and not _dedans(vide, Vector2(0.5, 0.5)), "aucun pixel invisible")
	image.fill_rect(Rect2i(0, 0, 12, 12), Color.WHITE)
	image.fill_rect(Rect2i(3, 3, 4, 5), Color.TRANSPARENT)
	image.fill_rect(Rect2i(42, 0, 4, 8), Color(1, 1, 1, 0.5))
	image.set_pixel(45, 11, Color.WHITE)
	var contour := Bande.contour_image(image)
	for y: int in image.get_height():
		for x: int in image.get_width():
			verifier_egal(_dedans(contour, Vector2(x + 0.5, y + 0.5)), image.get_pixel(x, y).a > 0,
				"transparence en (%d, %d)" % [x, y])
