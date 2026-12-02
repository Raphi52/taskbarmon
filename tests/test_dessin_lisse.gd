## Lissage obligatoire (décision du plan, AGENTS.md Style : zéro pixel art) : tout ce que le code dessine a des bords
## lissés, jamais en escalier. Le rendu Compatibility n'a pas de MSAA 2D (docs Godot, « Overview of renderers ») : le
## lissage est demandé forme par forme, et toutes passent par scripts/dessin_lisse.gd.
extends "res://tests/cas_de_test.gd"

const Lisse := preload("res://scripts/dessin_lisse.gd")

## Appels de dessin de formes du moteur : ailleurs que dans scripts/dessin_lisse.gd, ils dessinent en escalier.
const FORMES_DU_MOTEUR := "\\b(draw_(circle|line|polyline|polyline_colors|arc|colored_polygon|polygon|rect|ellipse|multiline|multiline_colors|primitive|dashed_line)|canvas_item_add_(circle|line|polyline|polygon|rect|primitive|triangle_array|multiline))\\s*\\("
## Seule exception, lue ligne par ligne : le calque de mise au point de la bande (option --zones), un rectangle
## plein posé sur toute la fenêtre — il n'a aucun bord à l'intérieur de l'image.
const EXCEPTIONS := {
	"res://scripts/bande.gd": ["draw_rect(Rect2(Vector2.ZERO, Vector2(_rect_bande.size)), Color(1.0, 0.85, 0.2, 0.35))"],
}


## Un faux CanvasItem qui note ce que le dessin lisse lui demande.
class Enregistreur:
	extends RefCounted
	var appels: Array[Dictionary] = []

	func draw_circle(_centre: Vector2, _rayon: float, _couleur: Color, plein: bool = true, largeur: float = -1.0, lisse: bool = false) -> void:
		appels.append({"nom": "draw_circle", "plein": plein, "largeur": largeur, "lisse": lisse})

	func draw_line(_de: Vector2, _a: Vector2, _couleur: Color, largeur: float = -1.0, lisse: bool = false) -> void:
		appels.append({"nom": "draw_line", "largeur": largeur, "lisse": lisse})

	func draw_polyline(_points: PackedVector2Array, _couleur: Color, largeur: float = -1.0, lisse: bool = false) -> void:
		appels.append({"nom": "draw_polyline", "largeur": largeur, "lisse": lisse})

	func draw_arc(_centre: Vector2, _rayon: float, _debut: float, _fin: float, _nombre: int, _couleur: Color, largeur: float = -1.0, lisse: bool = false) -> void:
		appels.append({"nom": "draw_arc", "largeur": largeur, "lisse": lisse})


func test_aucune_forme_n_est_dessinee_sans_passer_par_le_dessin_lisse() -> void:
	var motif := RegEx.create_from_string(FORMES_DU_MOTEUR)
	var fichiers: Array[String] = []
	_scripts("res://scripts", fichiers)
	verifier(fichiers.size() >= 5, "scripts du jeu trouvés (%d)" % fichiers.size())
	verifier(fichiers.has("res://scripts/jeu/jeu.gd"), "jeu.gd est lu")
	for chemin: String in fichiers:
		if chemin == "res://scripts/dessin_lisse.gd":
			continue
		var permises: Array = EXCEPTIONS.get(chemin, [])
		var lignes: PackedStringArray = FileAccess.get_file_as_string(chemin).split("\n")
		for i: int in lignes.size():
			var ligne: String = lignes[i].strip_edges()
			if ligne.begins_with("#") or motif.search(ligne) == null or permises.has(ligne):
				continue
			verifier(false, "%s:%d dessine sans lissage : %s" % [chemin, i + 1, ligne])


func test_cercles_traits_et_arcs_demandent_le_lissage_au_moteur() -> void:
	var toile := Enregistreur.new()
	Lisse.cercle(toile, Vector2(10, 10), 5.0, Color.RED)
	Lisse.ligne(toile, Vector2.ZERO, Vector2(10, 4), Color.RED, 2.0)
	Lisse.polyligne(toile, PackedVector2Array([Vector2.ZERO, Vector2(5, 5), Vector2(9, 0)]), Color.RED, 1.5)
	Lisse.polyligne(toile, PackedVector2Array([Vector2.ZERO, Vector2(5, 5), Vector2(9, 0)]), Color.RED, 1.5, true)
	Lisse.arc(toile, Vector2(20, 20), 8.0, 0.0, PI, Color.RED, 3.0)
	Lisse.cadre(toile, Rect2(0, 0, 20, 10), Color.BLACK, 1.5, 3.0)
	verifier_egal(toile.appels.size(), 6, "un appel au moteur par forme")
	for appel: Dictionary in toile.appels:
		verifier(appel["lisse"] == true, "%s demandé avec le lissage" % appel["nom"])
		# Le moteur ne lisse un trait que s'il a une largeur positive (docs Godot, CanvasItem.draw_polyline).
		if appel["nom"] != "draw_circle":
			verifier(float(appel["largeur"]) > 0.0, "%s : largeur positive, sinon le moteur ne lisse pas" % appel["nom"])


## Entrée qui ferait échouer une frange fausse : le même carré donné dans les deux sens. Une frange calculée pour un
## seul sens partirait vers l'INTÉRIEUR pour l'autre (forme rognée, bord toujours en escalier).
func test_un_polygone_recoit_une_frange_degradee_vers_l_exterieur_dans_les_deux_sens() -> void:
	var carre := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)])
	var inverse := carre.duplicate()
	inverse.reverse()
	for forme: PackedVector2Array in [carre, inverse]:
		var geo: Dictionary = Lisse.geometrie_polygone(forme, Color(0.2, 0.6, 1.0, 0.8))
		var points: PackedVector2Array = geo["points"]
		var couleurs: PackedColorArray = geo["couleurs"]
		var indices: PackedInt32Array = geo["indices"]
		verifier_egal(points.size(), 8, "4 sommets pleins + 4 sommets de frange")
		verifier_egal(indices.size(), 3 * (2 + 8), "2 triangles de remplissage + 2 par côté pour la frange")
		for i: int in 4:
			verifier_egal(couleurs[i], Color(0.2, 0.6, 1.0, 0.8), "sommet plein à la couleur demandée")
			var dehors: Vector2 = points[4 + i]
			verifier(not Geometry2D.is_point_in_polygon(dehors, forme), "frange hors de la forme : %s" % dehors)
			verifier(is_equal_approx(couleurs[4 + i].a, 0.0), "frange transparente au bord extérieur")
			verifier(is_equal_approx(couleurs[4 + i].r, 0.2), "frange de la même teinte (pas de liseré noir)")
			# Coin d'un carré : la frange finit à FRANGE_DEHORS de chacun des deux côtés, le plein s'arrête à
			# FRANGE_DEDANS en deçà (comme les cercles lissés du moteur).
			var ecart: Vector2 = (dehors - forme[i]).abs()
			verifier(is_equal_approx(ecart.x, Lisse.FRANGE_DEHORS) and is_equal_approx(ecart.y, Lisse.FRANGE_DEHORS),
				"frange à %s px dehors (obtenu %s)" % [Lisse.FRANGE_DEHORS, ecart])
			verifier(Geometry2D.is_point_in_polygon(points[i], forme), "plein en deçà du bord : %s" % points[i])
			var retrait: Vector2 = (points[i] - forme[i]).abs()
			verifier(is_equal_approx(retrait.x, Lisse.FRANGE_DEDANS) and is_equal_approx(retrait.y, Lisse.FRANGE_DEDANS),
				"plein à %s px en deçà (obtenu %s)" % [Lisse.FRANGE_DEDANS, retrait])


## Entrée qui a montré une frange trop courte sur les images du moteur : le bas de la marmite de la cuisine, posé à
## y = 49,5, pile entre deux rangées de pixels. Avec une frange de 1 px partant du bord, la rangée 49 sortait pleine et
## la rangée 50 transparente — une marche. Le bord est essayé ici à vingt positions entre deux pixels.
## fix-ok: marche mesurée sur l'image 291 du film du moteur, rangées 49/50, x 1239-1265 (frange de 1 px partant du bord).
func test_un_bord_pose_entre_deux_pixels_ne_saute_jamais_d_opaque_a_transparent() -> void:
	for cran: int in 21:
		var bas: float = 49.0 + float(cran) / 20.0
		var marmite: PackedVector2Array = Lisse.points_rect(Rect2(10.0, 26.5, 39.0, bas - 26.5), 0.0)
		var geo: Dictionary = Lisse.geometrie_polygone(marmite, Color.WHITE)
		var points: PackedVector2Array = geo["points"]
		# Sommet bas-droit : plein (indice 2) puis frange (indice 4 + 2).
		var plein_y: float = points[2].y
		var frange_y: float = points[6].y
		verifier(frange_y > plein_y, "la frange est sous le plein (bord à %s)" % bas)
		for rangee: int in range(46, 53):
			var haut: float = _alpha_au_centre(float(rangee) + 0.5, plein_y, frange_y)
			var dessous: float = _alpha_au_centre(float(rangee) + 1.5, plein_y, frange_y)
			verifier(not (haut >= 1.0 and dessous <= 0.0),
				"bord à y = %s : rangée %d pleine, rangée %d transparente (marche)" % [bas, rangee, rangee + 1])


## Alpha d'un pixel dont le centre est à `y`, sous un bord horizontal plein jusqu'à `plein_y`, transparent dès `frange_y`.
func _alpha_au_centre(y: float, plein_y: float, frange_y: float) -> float:
	return clampf((frange_y - y) / (frange_y - plein_y), 0.0, 1.0)


func test_une_forme_concave_ou_pointue_garde_sa_frange_dehors_et_pres_du_bord() -> void:
	# Enclume de l'atelier (concave) et étincelle d'une rare (pointes fines).
	var enclume := PackedVector2Array([Vector2(24, 42), Vector2(60, 42), Vector2(54, 48), Vector2(48, 48), Vector2(50, 58),
		Vector2(32, 58), Vector2(34, 48), Vector2(28, 48)])
	var r := 5.5
	var etoile := PackedVector2Array([Vector2(0, -r), Vector2(r * 0.3, -r * 0.3), Vector2(r, 0), Vector2(r * 0.3, r * 0.3),
		Vector2(0, r), Vector2(-r * 0.3, r * 0.3), Vector2(-r, 0), Vector2(-r * 0.3, -r * 0.3)])
	for forme: PackedVector2Array in [enclume, etoile]:
		var geo: Dictionary = Lisse.geometrie_polygone(forme, Color.WHITE)
		var points: PackedVector2Array = geo["points"]
		var n: int = forme.size()
		verifier_egal(points.size(), 2 * n, "un sommet de frange par sommet")
		for i: int in n:
			verifier(not Geometry2D.is_point_in_polygon(points[n + i], forme), "frange hors de la forme au sommet %d" % i)
			verifier(points[n + i].distance_to(forme[i]) <= Lisse.FRANGE * 3.0, "frange collée au bord au sommet %d" % i)


func test_un_rectangle_arrondi_n_a_plus_de_coin_vif() -> void:
	var cadre := Rect2(10, 2, 40, 15)
	var points: PackedVector2Array = Lisse.points_rect(cadre, 4.0)
	verifier(points.size() > 4, "coins découpés en arcs")
	for p: Vector2 in points:
		verifier(cadre.grow(0.001).has_point(p), "point dans le cadre : %s" % p)
		verifier(p.distance_to(cadre.position) > 1.0, "pas de coin vif en haut à gauche")
		verifier(p.distance_to(cadre.end) > 1.0, "pas de coin vif en bas à droite")
	verifier_egal(Lisse.points_rect(cadre, 0.0).size(), 4, "rayon nul : un rectangle simple")


## Les formes frangées sont retenues pour ne pas être recalculées à chaque image : un même contour une seule fois,
## quelle que soit sa couleur, et jamais plus de FORMES_GARDEES (mémoire < 150 Mo, AGENTS.md).
func test_la_memoire_des_formes_frangees_est_partagee_et_bornee() -> void:
	var toile := Node2D.new()
	var goutte := PackedVector2Array([Vector2(0.5, 0.25), Vector2(7, 1), Vector2(3, 9)])
	Lisse.polygone(toile, goutte, Color.RED)
	var apres_un: int = Lisse.formes_retenues()
	Lisse.polygone(toile, goutte, Color(0.1, 0.9, 0.2, 0.4))
	verifier_egal(Lisse.formes_retenues(), apres_un, "même contour, autre couleur : rien de plus retenu")
	var plus_grand: int = 0
	for i: int in Lisse.FORMES_GARDEES + 100:
		Lisse.polygone(toile, PackedVector2Array([Vector2(i, 0), Vector2(i + 5, 0), Vector2(i, 5)]), Color.WHITE)
		plus_grand = maxi(plus_grand, Lisse.formes_retenues())
	verifier(plus_grand <= Lisse.FORMES_GARDEES, "jamais plus de %d formes retenues (obtenu %d)" % [Lisse.FORMES_GARDEES, plus_grand])
	toile.free()


func _scripts(dossier: String, fichiers: Array[String]) -> void:
	for sous_dossier: String in DirAccess.get_directories_at(dossier):
		_scripts(dossier.path_join(sous_dossier), fichiers)
	for fichier: String in DirAccess.get_files_at(dossier):
		if fichier.ends_with(".gd"):
			fichiers.append(dossier.path_join(fichier))
