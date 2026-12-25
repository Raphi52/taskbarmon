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
const COLONNES := 3
const CASE := Vector2(350, 80)
const PAS := Vector2(362, 88)
const ORIGINE := Vector2(112, 66)
## Coupe tracée autour de l'origine, dans un carré de 20.
const VASQUE := [Vector2(-6, -8), Vector2(6, -8), Vector2(5.4, -2.5), Vector2(2, 1.6), Vector2(1.4, 5),
	Vector2(4.5, 6), Vector2(4.5, 8.5), Vector2(-4.5, 8.5), Vector2(-4.5, 6), Vector2(-1.4, 5), Vector2(-2, 1.6), Vector2(-5.4, -2.5)]

## Le panneau donne à cette page sa surface entière.
var page_refaite := true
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
	Lisse.polygone(cible, PackedVector2Array(VASQUE), couleur)
	cible.draw_set_transform_matrix(Transform2D.IDENTITY)


## Tant que la page qui la porte est logée, réduite, à droite du rail, la vue se recale sur le panneau entier. Sans effet
## quand son parent l'occupe déjà.
static func occuper_panneau(vue: Control) -> void:
	var repere := Transform2D.IDENTITY
	var parent := vue.get_parent() as Control
	while parent != null and not parent.size.is_equal_approx(vue.size):
		repere = parent.get_transform() * repere
		parent = parent.get_parent() as Control
	if parent == null:
		return
	repere = repere.affine_inverse()
	vue.position = repere.origin
	vue.scale = repere.get_scale()


static func resume(p: Partie) -> Array:
	return [p.succes.acquis.size(), Succes.LISTE.size()]


func _init(p: Partie) -> void:
	_partie = p
	size = Vector2(1200, 602)
	_titre = Style.titre_page(self)
	_titre.size.x = 200
	_total = Pose.texte(self, Rect2(796, 14, 140, 36), 15, Style.ENCRE)
	_total.add_theme_stylebox_override("normal", Style.carte(18))
	_retour = Pose.bouton(self, Rect2(946, 14, 142, 36), retour.emit, 14)
	Style.bouton_secondaire(_retour, 14)
	var rang := 0
	for id: String in Succes.LISTE:
		_ajouter(id, ORIGINE + PAS * Vector2(rang % COLONNES, floori(rang / float(COLONNES))))
		rang += 1
	_regle = Pose.texte(self, Rect2(290, 16, 494, 34), 14, Style.ENCRE)
	visibility_changed.connect(_montree)
	ready.connect(func() -> void: occuper_panneau(self))


func _ajouter(id: String, coin: Vector2) -> void:
	var case := Panel.new()
	case.name = id
	case.position = coin
	case.size = CASE
	case.mouse_filter = MOUSE_FILTER_PASS
	add_child(case)
	var pose := {"case": case}
	pose.nom = Pose.texte(case, Rect2(68, 9, 188, 24), 15, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	pose.etat = Pose.texte(case, Rect2(258, 11, 80, 21), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	pose.aide = Pose.texte(case, Rect2(68, 34, 270, 20), 13, Style.SECONDAIRE, false, HORIZONTAL_ALIGNMENT_LEFT)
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
	Pose.ajuster(_total, 15)
	_retour.text = Langues.texte("CARNET_RETOUR")
	_regle.text = Langues.texte("SUCCES_DEMO" if _partie.sans_droit_aux_succes() else "SUCCES_REGLE")
	Pose.ajuster(_regle, 14)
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
		pose.etat.add_theme_color_override("font_color", Style.REUSSITE_TEXTE if gagne else Style.SECONDAIRE)
		pose.nom.add_theme_color_override("font_color", Style.ENCRE if gagne else Style.SECONDAIRE)
		Pose.ajuster(pose.nom, 15)
		Pose.ajuster(pose.aide, 13)
		Pose.ajuster(pose.etat, 13)
		pose.case.add_theme_stylebox_override("panel", Style.carte(18) if gagne
			else Style.boite(Color(Style.BLANC, 0.86), Color.TRANSPARENT, 0, 18, 0, 0))
		pose.case.queue_redraw()
	queue_redraw()


func _dessiner_case(id: String) -> void:
	var case: Panel = _cases[id].case
	var gagne: bool = _partie.succes.acquis.has(id)
	var centre := Vector2(36, 40)
	Lisse.cercle(case, centre, 23, Style.JAUNE if gagne else Style.RAIL_BARRE)
	coupe(case, centre, 1.55, Style.ENCRE if gagne else Style.TAMPON_VIDE)
	var but := Succes.but(_partie, id)
	if gagne or but <= 1:
		return
	Style.dessiner_barre(case, Rect2(68, 61, 270, 8), _partie.succes.avancement(_partie, id) / float(but), Style.VIE_EQUIPE)


func _draw() -> void:
	draw_style_box(Style.fond_panneau(), Rect2(Vector2.ZERO, size))