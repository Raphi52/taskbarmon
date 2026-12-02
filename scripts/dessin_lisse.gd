## Dessin lissé : la seule porte des formes dessinées par le code (AGENTS.md, Style : zéro pixel art).
##
## Le rendu Compatibility n'a pas de MSAA 2D (docs Godot, « Overview of renderers ») : sans demande explicite, un
## cercle ou un polygone sort en escalier. Ici, cercles, traits et arcs demandent le lissage au moteur ; un polygone
## (que le moteur ne lisse pas, CanvasItem.draw_colored_polygon n'a pas d'option) reçoit une frange : un liseré de
## FRANGE pixel, de sa couleur, qui s'efface vers l'extérieur, posé comme celui des cercles lissés du moteur
## (servers/rendering/renderer_canvas_cull.cpp : FEATHER_SIZE = 1,25, plein retiré d'un quart). tests/test_dessin_lisse.gd
## refuse toute forme dessinée ailleurs qu'ici.
##
## `cible` : le CanvasItem qui dessine, dans son _draw (ou un faux qui a les mêmes méthodes draw_*, dans les tests).
extends RefCounted

## Largeur de la frange qui adoucit le bord d'un polygone (pixels de la forme). Elle commence FRANGE_DEDANS en deçà du
## bord et finit FRANGE_DEHORS au-delà : plus d'un pixel en tout, sinon un bord posé pile entre deux rangées de pixels
## sort plein d'un côté, transparent de l'autre — une marche (mesuré sur la marmite de la cuisine, y = 49,5).
const FRANGE := 1.25  # fix-ok: une frange de 1 px partant du bord laissait une marche à y = 49,5 (marmite), mesuré sur les images du moteur
const FRANGE_DEDANS := FRANGE * 0.25
const FRANGE_DEHORS := FRANGE * 0.75
## Une pointe fine pousserait sa frange loin du bord : l'onglet est borné à ce multiple de la distance voulue.
const ONGLET_MAX := 2.5
## Au-delà de ce nombre de contours retenus, la mémoire des formes repart de zéro (une forme qui bouge en ajoute une
## à chaque image).
const FORMES_GARDEES := 512

## Formes frangées déjà calculées, par contour : un décor ou un corps immobile (dans son repère) ne refait pas sa frange
## à chaque image — mesuré : 15 à 22 µs par polygone en GDScript, une soixantaine de polygones par image.
static var _formes_faites: Dictionary = {}


static func cercle(cible: Variant, centre: Vector2, rayon: float, couleur: Color) -> void:
	cible.draw_circle(centre, rayon, couleur, true, -1.0, true)


static func ligne(cible: Variant, de: Vector2, a: Vector2, couleur: Color, largeur: float) -> void:
	cible.draw_line(de, a, couleur, largeur, true)


## Trait qui suit `points` ; `ferme` le referme sur son premier point (contour d'un polygone).
static func polyligne(cible: Variant, points: PackedVector2Array, couleur: Color, largeur: float, ferme: bool = false) -> void:
	if ferme and points.size() > 2 and points[0] != points[points.size() - 1]:
		points = points + PackedVector2Array([points[0]])
	cible.draw_polyline(points, couleur, largeur, true)


static func arc(cible: Variant, centre: Vector2, rayon: float, debut: float, fin: float, couleur: Color, largeur: float,
		nombre_points: int = 24) -> void:
	cible.draw_arc(centre, rayon, debut, fin, nombre_points, couleur, largeur, true)


## Polygone plein, bord adouci par sa frange. Un polygone qui se recoupe (que le moteur ne sait pas trianguler)
## n'est pas dessiné, comme avec draw_colored_polygon.
static func polygone(cible: CanvasItem, points: PackedVector2Array, couleur: Color) -> void:
	var forme: Dictionary = _formes_faites.get(points, {})
	if forme.is_empty():
		forme = _frangee(points)
		if _formes_faites.size() >= FORMES_GARDEES:
			_formes_faites.clear()
		_formes_faites[points] = forme
	if int(forme["n"]) == 0:
		return
	RenderingServer.canvas_item_add_triangle_array(cible.get_canvas_item(), forme["indices"], forme["points"],
		_couleurs(int(forme["n"]), couleur))


static func ellipse(cible: CanvasItem, centre: Vector2, rayons: Vector2, couleur: Color) -> void:
	polygone(cible, points_ellipse(centre, rayons), couleur)


## Rectangle plein, coins arrondis de `rayon` pixels (0 : coins droits), bord adouci.
static func rect(cible: CanvasItem, cadre: Rect2, couleur: Color, rayon: float = 0.0) -> void:
	polygone(cible, points_rect(cadre, rayon), couleur)


## Contour d'un rectangle (coins arrondis de `rayon` pixels), trait lissé.
static func cadre(cible: Variant, contour: Rect2, couleur: Color, largeur: float, rayon: float = 0.0) -> void:
	polyligne(cible, points_rect(contour, rayon), couleur, largeur, true)


## Triangles d'un polygone frangé : {points, couleurs, indices} pour RenderingServer.canvas_item_add_triangle_array.
## Les n premiers points sont ceux du polygone retirés de FRANGE_DEDANS (sa couleur), les n suivants la frange,
## poussée de FRANGE_DEHORS vers l'extérieur quel que soit le sens des points (couleur transparente). Vide si le
## polygone ne se triangule pas.
static func geometrie_polygone(points: PackedVector2Array, couleur: Color) -> Dictionary:
	var forme: Dictionary = _frangee(points)
	if int(forme["n"]) == 0:
		return {}
	return {"points": forme["points"], "couleurs": _couleurs(int(forme["n"]), couleur), "indices": forme["indices"]}


## Nombre de contours retenus par polygone() (tests : la mémoire des formes reste bornée).
static func formes_retenues() -> int:
	return _formes_faites.size()


## {n, points, indices} d'un contour frangé (sans couleur) ; n = 0 s'il ne se triangule pas.
static func _frangee(points: PackedVector2Array) -> Dictionary:
	var forme := PackedVector2Array()
	for p: Vector2 in points:
		if forme.is_empty() or not p.is_equal_approx(forme[forme.size() - 1]):
			forme.append(p)
	if forme.size() > 1 and forme[0].is_equal_approx(forme[forme.size() - 1]):
		forme.remove_at(forme.size() - 1)
	var n: int = forme.size()
	if n < 3:
		return {"n": 0}
	var remplissage: PackedInt32Array = Geometry2D.triangulate_polygon(forme)
	if remplissage.is_empty():
		return {"n": 0}
	# Normale extérieure d'un côté : son sens dépend du sens de parcours (horaire ou non, à l'écran).
	var exterieur: float = 1.0 if _aire_signee(forme) > 0.0 else -1.0
	var normales := PackedVector2Array()
	normales.resize(n)
	for i: int in n:
		var cote: Vector2 = forme[(i + 1) % n] - forme[i]
		normales[i] = Vector2(cote.y, -cote.x).normalized() * exterieur
	var tous := PackedVector2Array()
	tous.resize(2 * n)
	for i: int in n:
		var avant: Vector2 = normales[(i - 1 + n) % n]
		var apres: Vector2 = normales[i]
		var bissectrice: Vector2 = (avant + apres).normalized()
		if bissectrice == Vector2.ZERO:
			bissectrice = apres
		# Onglet : la même distance de chacun des deux côtés, bornée pour les pointes fines. Le retrait du plein est
		# assez petit pour garder les triangles du polygone d'origine.
		var onglet: Vector2 = bissectrice / maxf(bissectrice.dot(apres), 1.0 / ONGLET_MAX)
		tous[i] = forme[i] - onglet * FRANGE_DEDANS
		tous[n + i] = forme[i] + onglet * FRANGE_DEHORS
	var indices := PackedInt32Array(remplissage)
	for i: int in n:
		var j: int = (i + 1) % n
		indices.append_array(PackedInt32Array([i, j, n + j, i, n + j, n + i]))
	return {"n": n, "points": tous, "indices": indices}


## Couleurs d'un contour frangé de n sommets : le plein à la couleur, la frange de même teinte, transparente.
static func _couleurs(n: int, couleur: Color) -> PackedColorArray:
	var couleurs := PackedColorArray()
	couleurs.resize(n)
	couleurs.fill(couleur)
	var frange := PackedColorArray()
	frange.resize(n)
	frange.fill(Color(couleur, 0.0))
	couleurs.append_array(frange)
	return couleurs


## Contour d'un rectangle, coins arrondis de `rayon` pixels (borné à la moitié du petit côté).
static func points_rect(contour: Rect2, rayon: float) -> PackedVector2Array:
	var r: float = clampf(rayon, 0.0, minf(contour.size.x, contour.size.y) / 2.0)
	if r <= 0.0:
		return PackedVector2Array([contour.position, Vector2(contour.end.x, contour.position.y), contour.end,
			Vector2(contour.position.x, contour.end.y)])
	var points := PackedVector2Array()
	var centres: Array[Vector2] = [Vector2(contour.end.x - r, contour.position.y + r), Vector2(contour.end.x - r, contour.end.y - r),
		Vector2(contour.position.x + r, contour.end.y - r), Vector2(contour.position.x + r, contour.position.y + r)]
	var pas: int = 4
	for coin: int in 4:
		var depart: float = -PI / 2.0 + PI / 2.0 * coin
		for k: int in pas + 1:
			var a: float = depart + PI / 2.0 * float(k) / float(pas)
			var p: Vector2 = centres[coin] + Vector2(cos(a), sin(a)) * r
			# Rayon égal au demi-côté : deux arcs se touchent, leur point commun n'est gardé qu'une fois.
			if points.is_empty() or not p.is_equal_approx(points[points.size() - 1]):
				points.append(p)
	if points.size() > 1 and points[0].is_equal_approx(points[points.size() - 1]):
		points.remove_at(points.size() - 1)
	return points


static func points_ellipse(centre: Vector2, rayons: Vector2, nombre: int = 24) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in nombre:
		var a: float = TAU * float(i) / float(nombre)
		points.append(centre + Vector2(cos(a) * rayons.x, sin(a) * rayons.y))
	return points


static func _aire_signee(points: PackedVector2Array) -> float:
	var aire: float = 0.0
	for i: int in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		aire += a.x * b.y - b.x * a.y
	return aire / 2.0
