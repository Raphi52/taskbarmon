## Créature provisoire, dessinée par le code (formes simples) en attendant les images du lot 2.
##
## Elle marche le long de la bande, s'arrête pour « travailler » (son outil frappe), puis repart.
## Toutes les animations sont calculées : rebond et étirement à la marche, outil qui se lève et frappe,
## écrasement à chaque coup. Le nœud est posé sur le sol : son origine est entre ses pieds.
extends Node2D

enum Forme { ROND, CARRE, GOUTTE }
enum Outil { PIOCHE, MARTEAU, ARROSOIR }
enum Etat { MARCHE, TRAVAIL }

## Demi-largeur de la zone qui reçoit les clics, outil compris (pixels).
const DEMI_LARGEUR := 26.0
const TAILLE := 15.0
const HAUTEUR_REBOND := 5.0
const PAS_PAR_SECONDE := 2.2
const COUPS_PAR_SECONDE := 1.3
const CONTOUR := Color("3b2a3a")
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")

@export var forme: Forme = Forme.ROND
@export var outil: Outil = Outil.PIOCHE
@export var couleur: Color = Color("f4a7b9")
## Vitesse de marche (pixels par seconde).
@export var vitesse: float = 26.0
## Graine du hasard : chaque créature a son propre rythme, reproductible.
@export var graine: int = 1

## Bornes de la marche sur la bande (posées par la bande avec borner).
var x_min: float = 0.0
var x_max: float = 0.0

## Faux sur le socle lumineux du panneau, que l'ombre au sol recouvrirait de gris.
var avec_ombre: bool = true

var _etat: Etat = Etat.MARCHE
var _cible_x: float = 0.0
var _direction: float = 1.0
var _phase: float = 0.0
var _reste_travail: float = 0.0
var _joie: float = 0.0
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()
# Pose du moment, recalculée à chaque image puis dessinée par _draw.
var _saut: float = 0.0
var _etirement: Vector2 = Vector2.ONE
var _angle_outil: float = 0.0
## Bord droit, dans le repère du parent, au-delà duquel rien n'est dessiné :
## une cible qui arrive sort de derrière les cartels. INF = créature entière.
## Le dessin découpé dépend de la position : il se refait tant que la coupe dure.
var coupe_droite: float = INF:
	set(valeur):
		if valeur != coupe_droite or valeur != INF:
			queue_redraw()
		coupe_droite = valeur


func _ready() -> void:
	_hasard.seed = graine
	_phase = _hasard.randf() * TAU


## Pose la créature sur le sol de la bande et borne sa marche ; elle part vers un nouveau but.
func borner(gauche: float, droite: float, sol: float) -> void:
	x_min = gauche
	x_max = droite
	position = Vector2(clampf(position.x, x_min, x_max), sol)
	_etat = Etat.MARCHE
	_choisir_cible()


func _process(delta: float) -> void:
	_joie = maxf(0.0, _joie - delta)
	if _etat == Etat.MARCHE:
		_marcher(delta)
	else:
		_travailler(delta)
	if _joie > 0.0:
		# Coup de pouce (clic) : un grand saut de joie par-dessus l'animation en cours.
		_saut += sin(_joie / 0.6 * PI) * 10.0
	queue_redraw()


## Zone qui reçoit les clics, en coordonnées de la bande : [gauche, droite].
func intervalle_clic() -> Vector2:
	return Vector2(position.x - DEMI_LARGEUR, position.x + DEMI_LARGEUR)


func contient(point: Vector2) -> bool:
	var zone: Vector2 = intervalle_clic()
	return point.x >= zone.x and point.x <= zone.y


## Petit coup de pouce donné par un clic (aucun clic n'est obligatoire).
func coup_de_pouce() -> void:
	_joie = 0.6


func _marcher(delta: float) -> void:
	var ecart: float = _cible_x - position.x
	_direction = signf(ecart) if ecart != 0.0 else _direction
	position.x += clampf(ecart, -vitesse * delta, vitesse * delta)
	_phase += delta * PAS_PAR_SECONDE * PI
	var appui: float = absf(sin(_phase))
	_saut = appui * HAUTEUR_REBOND
	# Étirée en l'air, écrasée au contact du sol.
	_etirement = Vector2(1.0 + 0.12 * (1.0 - appui), 0.88 + 0.2 * appui)
	_angle_outil = -0.35 + sin(_phase * 2.0) * 0.15
	if absf(_cible_x - position.x) < 0.5:
		_etat = Etat.TRAVAIL
		_reste_travail = _hasard.randf_range(3.0, 6.0)
		_phase = 0.0


func _travailler(delta: float) -> void:
	_reste_travail -= delta
	_phase = fmod(_phase + delta * COUPS_PAR_SECONDE, 1.0)
	# Lever lent (70 % du cycle), frappe rapide (30 %), puis écrasement qui retombe.
	var frappe: float
	if _phase < 0.7:
		frappe = _phase / 0.7
		_angle_outil = lerpf(0.5, -1.5, ease(frappe, 0.6))
		_etirement = Vector2(1.0 - 0.06 * frappe, 1.0 + 0.08 * frappe)
	else:
		frappe = (_phase - 0.7) / 0.3
		_angle_outil = lerpf(-1.5, 0.5, frappe * frappe)
		var choc: float = maxf(0.0, frappe - 0.6) / 0.4
		_etirement = Vector2(1.0 + 0.16 * choc, 1.0 - 0.14 * choc)
	_saut = 0.0
	if _reste_travail <= 0.0:
		_etat = Etat.MARCHE
		_choisir_cible()


func _choisir_cible() -> void:
	if x_max <= x_min:
		_cible_x = position.x
		return
	_cible_x = _hasard.randf_range(x_min, x_max)


func _draw() -> void:
	# Ombre au sol : ne suit pas le saut, rétrécit quand la créature monte.
	# Une créature encore à demi cachée n'a pas d'ombre : elle déborderait sur les cartels.
	var ombre: float = 1.0 - _saut / 24.0
	if avec_ombre and coupe_droite == INF:
		Lisse.ellipse(self, Vector2(0.0, -1.0), Vector2(TAILLE * ombre, TAILLE * 0.28), Color(0.0, 0.0, 0.0, 0.25))
	# Corps : étirement autour des pieds, regard dans le sens de la marche.
	draw_set_transform(Vector2(0.0, -_saut), 0.0, Vector2(_etirement.x * _direction, _etirement.y))
	_dessiner_corps()
	_dessiner_visage()
	# fix-ok: l'outil était dessiné avant le corps, donc caché — mesuré sur les images du moteur du 2026-12-01.
	_dessiner_outil()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _dessiner_corps() -> void:
	var centre := Vector2(0.0, -TAILLE)
	match forme:
		Forme.ROND:
			Lisse.cercle(self, centre, TAILLE + 1.5, CONTOUR)
			Lisse.cercle(self, centre, TAILLE, couleur)
		Forme.CARRE:
			# Un carré aux coins ronds : formes rondes de la fiche de style.
			var cadre := Rect2(-TAILLE, -TAILLE * 2.0, TAILLE * 2.0, TAILLE * 2.0)
			Lisse.rect(self, cadre.grow(1.5), CONTOUR, 7.5)
			Lisse.rect(self, cadre, couleur, 6.0)
		Forme.GOUTTE:
			Lisse.polygone(self, _goutte(TAILLE + 1.5, centre), CONTOUR)
			Lisse.polygone(self, _goutte(TAILLE, centre), couleur)
	# Joues roses : mignon.
	Lisse.cercle(self, centre + Vector2(9.0, 4.0), 2.5, Color(1.0, 0.45, 0.5, 0.55))


func _dessiner_visage() -> void:
	var regard := Vector2(3.0, -TAILLE - 3.0)
	for decalage: float in [-4.0, 4.0]:
		Lisse.cercle(self, regard + Vector2(decalage, 0.0), 3.6, Color.WHITE)
		Lisse.cercle(self, regard + Vector2(decalage + 0.8, 0.4), 2.0, CONTOUR)
		Lisse.cercle(self, regard + Vector2(decalage + 1.4, -0.6), 0.7, Color.WHITE)


func _dessiner_outil() -> void:
	# L'outil tourne autour de la main, devant la créature.
	var main := Vector2(TAILLE * 0.9, -TAILLE * 0.8)
	var axe := Vector2.UP.rotated(_angle_outil + 0.6)
	var bout: Vector2 = main + axe * 15.0
	Lisse.ligne(self, main, bout, Color("8a5a3c"), 3.0)
	var travers: Vector2 = axe.orthogonal()
	match outil:
		Outil.PIOCHE:
			Lisse.ligne(self, bout - travers * 7.0 - axe * 2.0, bout + travers * 7.0 - axe * 2.0, Color("9aa7b5"), 3.0)
		Outil.MARTEAU:
			var tete := PackedVector2Array([
				bout - travers * 5.0 - axe * 3.0, bout + travers * 5.0 - axe * 3.0,
				bout + travers * 5.0 + axe * 3.0, bout - travers * 5.0 + axe * 3.0])
			Lisse.polygone(self, tete, Color("6d7b8a"))
		Outil.ARROSOIR:
			Lisse.cercle(self, bout, 5.0, Color("5fa8d3"))
			Lisse.ligne(self, bout, bout + travers * 8.0 + axe * 3.0, Color("5fa8d3"), 2.0)


static func _goutte(rayon: float, centre: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	# 32 points : à 4× de zoom, un contour de 16 côtés se voit en facettes.
	for i: int in 32:
		var a: float = TAU * float(i) / 32.0
		var p := Vector2(cos(a), sin(a)) * rayon
		if p.y < 0.0:
			# Le haut s'effile en pointe.
			p.x *= 1.0 + p.y / rayon * 0.6
			p.y *= 1.35
		points.append(centre + p)
	return points
