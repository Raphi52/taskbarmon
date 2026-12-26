## Point d'entrée des effets d'attaque. La scène de combat appelle, ce fichier dessine : pour donner à un métier ou à un
## Mon ses propres effets, ajouter sa ligne à _tirs ou à _chocs (clé : l'identifiant de la compétence, sinon celui de
## l'espèce, sinon le métier) et sa fonction. Rien d'autre à toucher.
##
##   tir(coup, t)   l'attaque en route, t de 0 (elle part) à 1 (elle touche) ; seulement pour une spéciale.
##   choc(coup, t)  l'impact, t de 0 à 1 pendant DUREE_CHOC secondes ; coup normal compris.
##
## `coup` : id (compétence, "" pour un coup normal), espece, metier, effet, valeur, speciale, boss, variante,
## couleur, claire, de et vers (centres, repère 1200 × 602 de la page), hauteur (celle de la cible).
## `lumiere` s'ajoute à l'image (rayons, halos) ; `matiere` la recouvre (éclats, objets). Formes par Lisse seulement.
extends Node2D

const Lisse := preload("res://scripts/dessin_lisse.gd")
const Style := preload("res://scripts/interface/style.gd")
const Choregraphie := preload("res://scripts/interface/choregraphie.gd")
const DUREE_CHOC := 0.62
const ENCRE := Color("1b1238")

var lumiere := Node2D.new()
var matiere := Node2D.new()
## Force des halos : baissée quand le joueur coupe les flashs. Tout halo passe par `halo`.
var eclat := 1.0
var _coup := {}
var _t := INF
var _halo := GradientTexture2D.new()
var _tirs := {}
var _chocs := {"mine": _cristaux, "ferme": _feuilles, "atelier": _rouages, "cuisine": _flammes}


func _init() -> void:
	visible = false
	var ajout := CanvasItemMaterial.new()
	ajout.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lumiere.material = ajout
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	_halo.gradient.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.width = 128
	_halo.height = 128
	lumiere.draw.connect(_dessiner_lumiere)
	matiere.draw.connect(_dessiner_matiere)
	add_child(lumiere)
	add_child(matiere)


## `t` : secondes autour du contact. Un appel par image et par coup en cours ; `effacer` dès qu'il n'y en a plus.
func montrer(coup: Dictionary, t: float) -> void:
	var actif: bool = t < DUREE_CHOC and (t >= 0.0 or (coup.speciale and t > Choregraphie.DEPART))
	if not actif:
		effacer()
		return
	_coup = coup
	_t = t
	visible = true
	lumiere.queue_redraw()
	matiere.queue_redraw()


func effacer() -> void:
	visible = false


func _propre(table: Dictionary, defaut: Callable) -> Callable:
	for cle: String in [_coup.id, _coup.espece, _coup.metier]:
		if table.has(cle):
			return table[cle]
	return defaut


func _dessiner_lumiere() -> void:
	if _coup.speciale:
		_propre(_tirs, _rayon).call(_coup, _t / -Choregraphie.DEPART + 1.0)
	if _t >= 0.0:
		var u := _t / DUREE_CHOC
		var taille: float = _coup.hauteur * (1.05 if _coup.speciale else 0.7) * (0.6 + 0.6 * Choregraphie.sortie(u * 3.0))
		halo(_coup.vers, taille, Color(_coup.couleur, 0.9 * (1.0 - u)))
		halo(_coup.vers, taille * 0.55, Color(Color.WHITE, 1.0 - smoothstep(0.1, 0.6, u)))


func _dessiner_matiere() -> void:
	if _t < 0.0:
		return
	var u := _t / DUREE_CHOC
	_etoile_de_choc(u)
	if _coup.speciale:
		var onde := Choregraphie.sortie(u * 1.2)
		Lisse.arc(matiere, _coup.vers, _coup.hauteur * (0.3 + 0.75 * onde), 0, TAU, Color(_coup.claire, 1.0 - onde), 22.0 * (1.0 - onde) + 1.0, 64)
	_propre(_chocs, _cristaux).call(_coup, u)


func halo(centre: Vector2, rayon: float, couleur: Color) -> void:
	lumiere.draw_texture_rect(_halo, Rect2(centre - Vector2.ONE * rayon, Vector2.ONE * rayon * 2.0), false,
		Color(couleur, couleur.a * eclat))


## Le trait d'énergie commun : il file vers la cible, s'y tient un instant, puis s'amincit. t dépasse 1 après le contact.
func _rayon(coup: Dictionary, t: float) -> void:
	var fin := 1.0 - smoothstep(2.4, 4.2, t)
	if t <= 0.0 or fin <= 0.0:
		return
	var de: Vector2 = coup.de
	var pointe: Vector2 = de.lerp(coup.vers, Choregraphie.sortie(t))
	var tremble := 0.86 + 0.14 * sin(t * 17.0)
	for couche: Array in [[118.0, Color(coup.couleur, 0.26)], [74.0, Color(coup.couleur, 0.65)], [34.0, coup.claire]]:
		var large: float = couche[0] * fin * tremble
		Lisse.ligne(lumiere, de, pointe, couche[1], large)
		Lisse.cercle(lumiere, de, large * 0.5, couche[1])
		Lisse.cercle(lumiere, pointe, large * 0.62, couche[1])
	halo(de, 120.0 * fin, Color(coup.claire, 0.8))
	halo(pointe, 170.0 * fin, Color(coup.couleur, 0.9))


## L'étoile à contour noir du choc, comme dans une bande dessinée. Elle claque puis se referme.
func _etoile_de_choc(u: float) -> void:
	var ouverte := Choregraphie.sortie(u * 7.0) * (1.0 - smoothstep(0.2, 0.46, u))
	if ouverte <= 0.02:
		return
	var rayon: float = (88.0 if _coup.speciale else 80.0) * ouverte
	for couche: Array in [[1.13, ENCRE], [1.0, _coup.couleur], [0.74, _coup.claire], [0.46, Color.WHITE]]:
		matiere.draw_set_transform(_coup.vers, 0.25 + 0.3 * u, Vector2.ONE * rayon * float(couche[0]) / 100.0)
		Lisse.polygone(matiere, _pointes(9, 100.0, 52.0), couche[1])
	matiere.draw_set_transform(Vector2.ZERO)


static func _pointes(nombre: int, grand: float, petit: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in 2 * nombre:
		points.append(Vector2.UP.rotated(i * PI / nombre) * (grand if i % 2 == 0 else petit))
	return points


## Les éclats d'un choc : `forme` tient dans un cercle de rayon 10. Même tirage à chaque image, donc rien à retenir.
func eclats(coup: Dictionary, u: float, forme: PackedVector2Array, chute: float, teintes: Array) -> void:
	var nombre := 30 if coup.speciale else 11
	var portee := 1.0 if coup.speciale else 0.55
	var elan := Choregraphie.sortie(u * 0.9)
	for i: int in nombre:
		var a := fposmod(sin(i * 91.7 + coup.vers.x) * 43758.5, 1.0)
		var b := fposmod(sin(i * 47.3) * 24634.6, 1.0)
		var angle := TAU * (i + a) / nombre
		var loin: float = coup.hauteur * (0.35 + 0.95 * b) * portee * elan
		var ou: Vector2 = coup.vers + Vector2(cos(angle), sin(angle) * 0.8) * loin + Vector2(0, chute * u * u)
		var taille := (0.7 + 1.5 * a) * (1.0 - smoothstep(0.45, 1.0, u)) * (1.0 if coup.speciale else 0.75)
		if taille < 0.08:
			continue
		matiere.draw_set_transform(ou, angle + 7.0 * u * (b - 0.5), Vector2.ONE * taille * 1.32)
		Lisse.polygone(matiere, forme, ENCRE)
		matiere.draw_set_transform(ou, angle + 7.0 * u * (b - 0.5), Vector2.ONE * taille)
		Lisse.polygone(matiere, forme, teintes[i % teintes.size()])
	matiere.draw_set_transform(Vector2.ZERO)


func _cristaux(coup: Dictionary, u: float) -> void:
	eclats(coup, u, PackedVector2Array([Vector2(0, -10), Vector2(5, -2), Vector2(0, 10), Vector2(-5, -2)]), 60.0,
		[coup.couleur, coup.claire, coup.couleur.darkened(0.2)])


func _feuilles(coup: Dictionary, u: float) -> void:
	eclats(coup, u, PackedVector2Array([Vector2(0, -10), Vector2(5, -4), Vector2(5, 3), Vector2(0, 10), Vector2(-5, 3), Vector2(-5, -4)]),
		110.0, [Color("7fdb5a"), coup.couleur, Color("ffd93d")])


func _rouages(coup: Dictionary, u: float) -> void:
	eclats(coup, u, _pointes(7, 10.0, 6.4), 150.0, [Color("ffc04a"), coup.couleur, Color("dfe6f5")])


func _flammes(coup: Dictionary, u: float) -> void:
	eclats(coup, u, PackedVector2Array([Vector2(0, -10), Vector2(4.5, -2), Vector2(5.5, 4), Vector2(3, 8.5), Vector2(-3, 8.5),
		Vector2(-5.5, 4), Vector2(-3, 0)]), -120.0, [Color("ff7a2a"), Color("ffd257"), coup.couleur])
