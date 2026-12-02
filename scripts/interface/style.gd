## Habit de l'interface (AGENTS.md, Style) : menus brillants, formes rondes, contour épais de la couleur des
## créatures, couleurs vives. Tout est vectoriel : boîtes StyleBoxFlat lissées (anti_aliasing), police Noto Sans SC
## (assets/polices, SIL OFL 1.1) qui couvre l'anglais, le chinois simplifié et le français.
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")

const CONTOUR := Color("3b2a3a")
const CREME := Color("fff7ea")
const ORANGE := Color("ff9f68")
const PECHE := Color("ffe7c2")
const PECHE_SURVOL := Color("ffd89a")
const ROSE := Color("f27c8c")
const OR := Color("ffc93c")
const VERT := Color("6cc24a")
const GRIS_DOUX := Color("8a7d8f")
const TAILLE_TEXTE := 14
const TAILLE_PETIT := 12

static var _theme: Theme = null


## Le thème commun du panneau et de l'infobulle (fait une fois).
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	var police: Font = load(Langues.CHEMIN_POLICE) as Font
	t.default_font = police
	t.default_font_size = TAILLE_TEXTE
	t.set_color("font_color", "Label", CONTOUR)
	for type: String in ["Button", "CheckButton"]:
		t.set_color("font_color", type, CONTOUR)
		t.set_color("font_hover_color", type, CONTOUR)
		t.set_color("font_focus_color", type, CONTOUR)
		t.set_color("font_hover_pressed_color", type, Color.WHITE if type == "Button" else CONTOUR)
		t.set_color("font_pressed_color", type, Color.WHITE if type == "Button" else CONTOUR)
		t.set_color("font_disabled_color", type, Color(CONTOUR, 0.45))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
	t.set_font("font", "Button", gras(police))
	t.set_stylebox("normal", "Button", boite(PECHE, CONTOUR, 2, 12, 10, 4))
	t.set_stylebox("hover", "Button", boite(PECHE_SURVOL, CONTOUR, 2, 12, 10, 4))
	t.set_stylebox("pressed", "Button", boite(ORANGE, CONTOUR, 2, 12, 10, 4))
	t.set_stylebox("hover_pressed", "Button", boite(ORANGE.lightened(0.1), CONTOUR, 2, 12, 10, 4))
	t.set_stylebox("disabled", "Button", boite(PECHE.darkened(0.05), Color(CONTOUR, 0.4), 2, 12, 10, 4))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(etat, "CheckButton", boite(Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), 0, 10, 6, 4))
	t.set_stylebox("hover", "CheckButton", boite(Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.0), 0, 10, 6, 4))
	t.set_stylebox("panel", "PanelContainer", boite(CREME, CONTOUR, 3, 16, 12, 10))
	# Infobulles des cartes de la collection : même habit, en petit.
	t.set_stylebox("panel", "TooltipPanel", boite(CREME, CONTOUR, 2, 10, 8, 5))
	t.set_color("font_color", "TooltipLabel", CONTOUR)
	t.set_font_size("font_size", "TooltipLabel", TAILLE_PETIT)
	# Barre de défilement ronde.
	var rail: StyleBoxFlat = boite(Color(CONTOUR, 0.08), Color(1, 1, 1, 0.0), 0, 4, 0, 0)
	var curseur: StyleBoxFlat = boite(Color(ORANGE, 0.85), Color(1, 1, 1, 0.0), 0, 4, 0, 0)
	t.set_stylebox("scroll", "VScrollBar", rail)
	t.set_stylebox("grabber", "VScrollBar", curseur)
	t.set_stylebox("grabber_highlight", "VScrollBar", curseur)
	t.set_stylebox("grabber_pressed", "VScrollBar", curseur)
	_theme = t
	return t


## Boîte aux coins ronds, bord lissé : `marge_x` / `marge_y` = place entre le bord et le contenu.
static func boite(fond: Color, bord: Color, epaisseur: int, rayon: int, marge_x: float, marge_y: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(epaisseur)
	s.set_corner_radius_all(rayon)
	s.corner_detail = 12
	s.anti_aliasing = true
	s.content_margin_left = marge_x
	s.content_margin_right = marge_x
	s.content_margin_top = marge_y
	s.content_margin_bottom = marge_y
	return s


## Gras fait par le moteur (épaississement) : un seul fichier de police pour tout.
static func gras(police: Font) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = police
	v.variation_embolden = 0.6
	return v
