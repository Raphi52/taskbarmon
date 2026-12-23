## La page Succès, ouverte depuis le carnet de voyage : tout voir d'un coup, gagné, à gagner et avancement.
## Elle ne donne rien et ne modifie pas la partie. L'ouvrir éteint seulement la coupe posée sur la patte.
extends Control

signal retour

const Partie := preload("res://scripts/jeu/partie.gd")
const Succes := preload("res://scripts/jeu/succes.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const PAPIER := Color("fff7dd")
const PETROLE := Color("154955")
const TERNE := Color("b9a88c")
const COLONNES := 3
const CASE := Vector2(367, 66)
const PAS := Vector2(377, 72)
const ORIGINE := Vector2(20, 92)
## Coupe tracée autour de l'origine, dans un carré de 20.
const _VASQUE := [Vector2(-6, -8), Vector2(6, -8), Vector2(5.4, -2.5), Vector2(2, 1.6), Vector2(1.4, 5),
	Vector2(4.5, 6), Vector2(4.5, 8.5), Vector2(-4.5, 8.5), Vector2(-4.5, 6), Vector2(-1.4, 5), Vector2(-2, 1.6), Vector2(-5.4, -2.5)]

var _partie: Partie
var _nouveaux: Array[String] = []
var _cases: Dictionary[String, Dictionary] = {}
var _titre: Label
var _total: Label
var _regle: Label
var _retour: Button


## La même coupe sur la patte, sur la bande, dans le carnet et ici.
static func coupe(cible: CanvasItem, centre: Vector2, echelle: float, couleur: Color) -> void:
	cible.draw_set_transform(centre, 0, Vector2.ONE * echelle)
	for sens: int in [-1, 1]:
		Lisse.arc(cible, Vector2(5.6 * sens, -4.6), 3, 0, TAU, couleur, 1.5)
	Lisse.polygone(cible, PackedVector2Array(_VASQUE), couleur)
	cible.draw_set_transform_matrix(Transform2D.IDENTITY)


static func resume(p: Partie) -> Array:
	return [p.succes.acquis.size(), Succes.LISTE.size()]


func _init(p: Partie) -> void:
	_partie = p
	position = Vector2(-160, 0)
	size = Vector2(1160, 540)
	_titre = Pose.texte(self, Rect2(84, 24, 214, 50), 26, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_LEFT)
	_total = Pose.texte(self, Rect2(760, 28, 200, 42), 18, PAPIER)
	_retour = Pose.bouton(self, Rect2(976, 28, 160, 42), retour.emit, 16)
	var rang := 0
	for id: String in Succes.LISTE:
		_ajouter(id, ORIGINE + PAS * Vector2(rang % COLONNES, floori(rang / float(COLONNES))))
		rang += 1
	_regle = Pose.texte(self, Rect2(300, 32, 448, 36), 13, Style.GRIS_DOUX, false)
	visibility_changed.connect(_montree)


func _ajouter(id: String, coin: Vector2) -> void:
	var case := Panel.new()
	case.name = id
	case.position = coin
	case.size = CASE
	case.mouse_filter = MOUSE_FILTER_PASS
	add_child(case)
	var pose := {"case": case}
	pose.nom = Pose.texte(case, Rect2(62, 5, 208, 23), 15, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_LEFT)
	pose.etat = Pose.texte(case, Rect2(272, 6, 86, 21), 13, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_RIGHT)
	pose.aide = Pose.texte(case, Rect2(62, 28, 296, 20), 13, Style.GRIS_DOUX, false, HORIZONTAL_ALIGNMENT_LEFT)
	case.draw.connect(_dessiner_case.bind(id))
	_cases[id] = pose


func _montree() -> void:
	if is_visible_in_tree():
		_nouveaux = _partie.succes.a_lire.duplicate()
		_partie.succes.lus()
		actualiser()
		_retour.grab_focus()


func _unhandled_key_input(evt: InputEvent) -> void:
	if is_visible_in_tree() and (evt.is_action_pressed("ui_cancel") or evt.is_action_pressed("ui_text_backspace")):
		get_viewport().set_input_as_handled()
		retour.emit()


func actualiser() -> void:
	_titre.text = Langues.texte("SUCCES_TITRE")
	_total.text = Langues.texte("SUCCES_TOTAL", resume(_partie))
	Pose.ajuster(_total, 18)
	_retour.text = Langues.texte("CARNET_RETOUR")
	_regle.text = Langues.texte("SUCCES_DEMO" if _partie.sans_droit_aux_succes() else "SUCCES_REGLE")
	Pose.ajuster(_regle, 13)
	for id: String in _cases:
		var pose := _cases[id]
		var gagne: bool = _partie.succes.acquis.has(id)
		var but := Succes.but(_partie, id)
		pose.nom.text = Langues.texte(id)
		pose.aide.text = Langues.texte(Succes.LISTE[id].aide)
		var etat := "SUCCES_A_GAGNER"
		if gagne:
			etat = "SUCCES_NOUVEAU" if _nouveaux.has(id) else "SUCCES_GAGNE"
		pose.etat.text = Langues.texte(etat)
		if not gagne and but > 1:
			pose.etat.text = "%d/%d" % [_partie.succes.avancement(_partie, id), but]
		pose.etat.add_theme_color_override("font_color", PETROLE if gagne else Style.GRIS_DOUX)
		pose.nom.add_theme_color_override("font_color", Style.CONTOUR if gagne else Style.GRIS_DOUX)
		Pose.ajuster(pose.nom, 15)
		Pose.ajuster(pose.aide, 13)
		Pose.ajuster(pose.etat, 13)
		pose.case.add_theme_stylebox_override("panel", Style.boite(Style.PECHE if gagne else Color("fffdf2"),
			Style.FAUVE if gagne else Color("d9b786"), 2, 10, 0, 0))
		pose.case.queue_redraw()
	queue_redraw()


func _dessiner_case(id: String) -> void:
	var case: Panel = _cases[id].case
	var gagne: bool = _partie.succes.acquis.has(id)
	var centre := Vector2(32, 33)
	Lisse.cercle(case, centre, 23, Style.FAUVE if gagne else TERNE)
	Lisse.cercle(case, centre, 20.5, Style.OR if gagne else PAPIER)
	coupe(case, centre, 1.55, Style.FAUVE if gagne else TERNE)
	var but := Succes.but(_partie, id)
	if gagne or but <= 1:
		return
	var jauge := Rect2(62, 51, 296, 8)
	Lisse.rect(case, jauge, Color("e3d3b8"), 4)
	jauge.size.x *= _partie.succes.avancement(_partie, id) / float(but)
	if jauge.size.x >= 1:
		Lisse.rect(case, jauge, Style.VERT, minf(4, jauge.size.x / 2))


func _draw() -> void:
	draw_style_box(Style.cuir(), Rect2(Vector2.ZERO, size))
	var page := Rect2(11, 10, 1138, 516)
	Lisse.rect(self, page.grow_individual(0, 0, 0, 5), Color("d9b786"), 13)
	Lisse.rect(self, page, PAPIER, 13)
	Lisse.cercle(self, Vector2(52, 49), 25, Style.FAUVE)
	Lisse.cercle(self, Vector2(52, 49), 22, Style.OR)
	coupe(self, Vector2(52, 49), 1.7, Style.FAUVE)
	Lisse.rect(self, Rect2(760, 30, 200, 38), PETROLE, 18)
