## Pancarte en bois pendue en haut de la page Aventure : une flèche vers le rail des onglets, à gauche. Elle annonce
## celui qui vient de s'ouvrir, avec son icône, se balance quelques secondes puis remonte seule. Un clic mène à la page ; rien ne l'exige.
extends Button

const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

## La pancarte a fini de se montrer, sans clic.
signal finie

## Entre les cartes du niveau et de l'adversaire, repère de la page (1200 × 602).
const CADRE := Rect2(478, 0, 314, 150)
const HAUT := 40.0
const BAS := 144.0
## La pointe à gauche, puis les coins de la planche.
const PLANCHE: Array[Vector2] = [Vector2(6, 92), Vector2(38, HAUT + 6), Vector2(46, HAUT), Vector2(300, HAUT), Vector2(308, HAUT + 8),
	Vector2(308, BAS - 8), Vector2(300, BAS), Vector2(46, BAS), Vector2(38, BAS - 6)]
const CORDES: Array[float] = [74.0, 272.0]
const ENTREE := 0.45
const TENUE := 7.0
const SORTIE := 0.35

## Onglets annoncés, dans leur ordre d'ouverture.
var noms: Array[String] = []
var titre: Label
var detail: Label
## Icônes des onglets annoncés, la première seule quand il y en a plusieurs.
var _icone: Texture2D
var _temps := 0.0
var _balancement := 0.0


func _init() -> void:
	name = "Pancarte"
	position = CADRE.position
	size = CADRE.size
	pivot_offset = Vector2(CADRE.size.x / 2, 0)
	# Comme les onglets : au clavier, c'est l'onglet lui-même qui s'atteint.
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	titre = Pose.texte(self, Rect2(), 30, Style.TRAIT)
	detail = Pose.texte(self, Rect2(), 16, Style.TRAIT)
	hide()


## Une nouvelle liste redescend la pancarte. La même liste, retraduite, ne la relance pas.
func annoncer(p_noms: Array[String]) -> void:
	if p_noms == noms:
		return
	noms = p_noms.duplicate()
	_icone = Style.icone(noms[0]) if not noms.is_empty() else null
	_temps = 0.0
	_balancement = 0.0
	_placer()


func ecrire(p_titre: String, p_detail: String) -> void:
	var plusieurs := noms.size() > 1
	titre.text = p_titre
	titre.position = Vector2(88, 46 if plusieurs else 52)
	titre.size = Vector2(212, 32 if plusieurs else 44)
	Pose.ajuster(titre, 24 if plusieurs else 30)
	detail.text = p_detail
	detail.position = Vector2(44 if plusieurs else 88, 82 if plusieurs else 96)
	detail.size = Vector2(256 if plusieurs else 212, 46 if plusieurs else 28)
	Pose.ajuster(detail, 15 if plusieurs else 16)
	queue_redraw()
	accessibility_name = p_titre + " · " + p_detail


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_balancement += delta
	# La souris dessus la retient, le temps de lire ou de cliquer.
	if _temps < ENTREE or not is_hovered():
		_temps += delta
	if _temps >= ENTREE + TENUE + SORTIE:
		finie.emit()
		return
	_placer()


func _placer() -> void:
	var descente := ease(minf(1.0, _temps / ENTREE), 0.3)
	var montee := clampf((_temps - ENTREE - TENUE) / SORTIE, 0.0, 1.0)
	position.y = CADRE.position.y - CADRE.size.y * (1.0 - descente + montee * montee)
	rotation = deg_to_rad(1.6 + 4.0 * exp(-1.6 * _balancement)) * sin(_balancement * TAU / 2.6)


func _draw() -> void:
	for x: float in CORDES:
		Lisse.ligne(self, Vector2(x, -10), Vector2(x, HAUT + 12), Style.TRAIT, 9)
		Lisse.ligne(self, Vector2(x, -10), Vector2(x, HAUT + 12), Style.CORDE, 4.5)
		for i: int in 5:
			Lisse.ligne(self, Vector2(x - 2, i * 9 - 2), Vector2(x + 2, i * 9 - 6), Style.BOIS_OMBRE, 1.6)
	var planche := PackedVector2Array(PLANCHE)
	Lisse.polygone(self, planche, Style.BOIS)
	# Une ombre au pied, un reflet en haut, deux veines : les mêmes gestes que sur les Mons.
	Lisse.polygone(self, PackedVector2Array([Vector2(30, 128), Vector2(308, 131), Vector2(308, BAS - 8), Vector2(300, BAS), Vector2(46, BAS),
		Vector2(38, BAS - 6)]), Style.BOIS_OMBRE)
	Lisse.ligne(self, Vector2(48, HAUT + 9), Vector2(236, HAUT + 9), Style.BOIS_REFLET, 5)
	Lisse.ligne(self, Vector2(252, HAUT + 9), Vector2(266, HAUT + 9), Style.BOIS_REFLET, 5)
	Lisse.polyligne(self, planche, Style.TRAIT, 5, true)
	for x: float in CORDES:
		Lisse.cercle(self, Vector2(x, HAUT + 11), 6, Style.TRAIT)
		Lisse.cercle(self, Vector2(x - 1, HAUT + 10), 2.5, Style.BOIS_REFLET)
	if _icone != null and noms.size() == 1:
		Lisse.cercle(self, Vector2(58, 92), 24, Style.TRAIT)
		Lisse.cercle(self, Vector2(58, 92), 20.5, Style.INFO)
		draw_texture_rect(_icone, Rect2(44, 78, 28, 28), false)
