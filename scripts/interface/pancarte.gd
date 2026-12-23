## Pancarte en bois pendue sous la barre du panneau, sur la page Aventure : elle annonce l'onglet qui vient de
## s'ouvrir, se balance quelques secondes puis remonte seule. Un clic mène à la page ; rien ne l'exige.
extends Button

const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

## La pancarte a fini de se montrer, sans clic.
signal finie

## Entre les cadres de la carte et de l'adversaire, repère de la page (1176 × 541).
const CADRE := Rect2(466, 0, 310, 136)
const BOIS := Rect2(0, 31, 310, 104)
const CORDES := [50.0, 260.0]
const ENTREE := 0.45
const TENUE := 7.0
const SORTIE := 0.35

## Onglets annoncés, dans leur ordre d'ouverture.
var noms: Array[String] = []
var titre: Label
var detail: Label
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
	titre = Pose.texte(self, Rect2(), 37, Style.CONTOUR)
	detail = Pose.texte(self, Rect2(), 17, Style.CONTOUR)
	hide()


## Une nouvelle liste redescend la pancarte. La même liste, retraduite, ne la relance pas.
func annoncer(p_noms: Array[String]) -> void:
	if p_noms == noms:
		return
	noms = p_noms.duplicate()
	_temps = 0.0
	_balancement = 0.0
	_placer()


func ecrire(p_titre: String, p_detail: String) -> void:
	var plusieurs := noms.size() > 1
	titre.text = p_titre
	titre.position = Vector2(12, 50 if plusieurs else 43)
	titre.size = Vector2(286, 32 if plusieurs else 46)
	Pose.ajuster(titre, 27 if plusieurs else 37)
	detail.text = p_detail
	detail.position = Vector2(12, 82 if plusieurs else 91)
	detail.size = Vector2(286, 46 if plusieurs else 28)
	Pose.ajuster(detail, 15 if plusieurs else 17)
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
		Lisse.ligne(self, Vector2(x, -8), Vector2(x, 48), Color("a9793f"), 5)
		for i: int in 10:
			Lisse.ligne(self, Vector2(x - 2, i * 6 - 6), Vector2(x + 2, i * 6 - 10), Color("e6c48c"), 2.4)
	draw_style_box(Style.bois(), BOIS.grow(-3))
	# Penchée, l'image de la planche a un bord en marches : le trait lissé passe par-dessus.
	Lisse.cadre(self, BOIS.grow(-2), Style.CONTOUR, 4, 10)
	for i: int in 6:
		var y := BOIS.position.y + 17.0 + i * 14.0
		Lisse.ligne(self, Vector2(9, y), Vector2(BOIS.size.x - 9, y + 3), Color("5a2d0f", 0.18), 1.6)
	for x: float in CORDES:
		Lisse.cercle(self, Vector2(x, BOIS.position.y + 13), 4.5, Style.CONTOUR)
