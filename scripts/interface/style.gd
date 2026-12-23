## Caravane. Sur le verger, cuir fauve et texte ivoire. Sur les feuilles de
## détail du village et d'Expédition, encre sombre et boutons clairs.
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")

const CONTOUR := Color("39221c")
const FAUVE := Color("8a4224")
const CREME := Color("fff5d4")
const ORANGE := Color("ffbf4a")
const PECHE := Color("ffe7b2")
const PECHE_SURVOL := Color("ffdb88")
const ROSE := Color("d55554")
const OR := Color("ffdc89")
const VERT := Color("41c68f")
const GRIS_DOUX := Color("786155")
const NUIT := Color("0a132a")
const TAILLE_TEXTE := 14
const TAILLE_PETIT := 12
const VERGER := preload("res://assets/caravane/verger.png")

static var _theme: WeakRef
static var _cuir: StyleBoxTexture
static var _or: StyleBoxTexture
static var _capsule: StyleBoxTexture
static var _bois: StyleBoxTexture


## Le moteur partage chaque image tant qu’une vue la garde. Les pages fermées et les
## bâtiments hors champ ne réservent donc rien au démarrage de la bande.
static func illustration(id: String) -> Texture2D:
	return load("res://assets/caravane/%s.png" % id) as Texture2D


static func police(famille := "Georgia", poids := 700, italique := false) -> Font:
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray([famille])
	fonte.font_weight = poids
	fonte.font_italic = italique
	fonte.fallbacks = [preload(Langues.CHEMIN_POLICE)]
	return fonte


## Neuf zones extensibles. Les angles, les deux filets et le reflet gardent
## leur épaisseur quelle que soit la largeur ou la hauteur du texte.
static func _degrade(haut: Color, bas: Color, rayon: int, bord: int) -> StyleBoxTexture:
	var cote := 96 if bord > 0 and rayon <= 12 else rayon * 2 + 6
	var image := Image.create_empty(cote, cote, false, Image.FORMAT_RGBA8)
	for y: int in cote:
		var teinte := haut.lerp(bas, float(y) / (cote - 1))
		for x: int in cote:
			var coin := Vector2(mini(x, cote - 1 - x), mini(y, cote - 1 - y)) + Vector2.ONE * 0.5
			var distance := rayon - (Vector2.ONE * rayon - coin).max(Vector2.ZERO).length()
			var couleur := teinte
			if bord > 0:
				if y < bord * 2 + 3:
					couleur = couleur.lightened(0.17)
				couleur = OR.lerp(couleur, clampf(distance - bord * 2 + 0.5, 0, 1))
				couleur = CONTOUR.lerp(couleur, clampf(distance - bord + 0.5, 0, 1))
			couleur.a *= clampf(distance + 0.5, 0, 1)
			image.set_pixel(x, y, couleur)
	var boite_texture := StyleBoxTexture.new()
	boite_texture.texture = ImageTexture.create_from_image(image)
	boite_texture.set_texture_margin_all(rayon)
	boite_texture.set_content_margin_all(0)
	return boite_texture


static func cuir() -> StyleBoxTexture:
	if not _cuir:
		_cuir = _degrade(FAUVE, CONTOUR, 12, 3)
	return _cuir


static func dore() -> StyleBoxTexture:
	if not _or:
		_or = _degrade(Color("fff0b3"), ORANGE, 16, 0)
	return _or


static func capsule() -> StyleBoxTexture:
	if not _capsule:
		_capsule = _degrade(FAUVE, CONTOUR, 21, 3)
	return _capsule


## Planche de la pancarte. Le cadre sombre se dessine dessous.
static func bois() -> StyleBoxTexture:
	if not _bois:
		_bois = _degrade(Color("e9b26b"), Color("c07c3b"), 8, 0)
	return _bois


## Tab et les flèches sautent les actions indisponibles. Le dernier clic peut
## désactiver sa propre action sans perdre la position du clavier dans la page.
static func desactiver(bouton: Button, inactif: bool) -> void:
	bouton.disabled = inactif
	bouton.focus_mode = Control.FOCUS_CLICK if inactif else Control.FOCUS_ALL


static func onglet(bouton: Button) -> void:
	bouton.toggle_mode = true
	bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bouton.add_theme_font_size_override("font_size", 17)
	bouton.add_theme_color_override("font_color", CREME)
	bouton.add_theme_stylebox_override("normal", boite(FAUVE, OR, 1, 7, 6, 2))
	bouton.add_theme_stylebox_override("hover", boite(PECHE, OR, 1, 7, 6, 2))
	for etat: String in ["pressed", "hover_pressed"]:
		bouton.add_theme_stylebox_override(etat, dore())


## Le verger est plus large que le cadre. On recoupe les deux côtés à parts égales (même calcul que
## TextureRect.STRETCH_KEEP_ASPECT_COVERED). Le parent le peint lui-même, sans nœud à lui : un décor vide et visible
## en premier enfant du conteneur des pages faisait perdre au lecteur d'écran tout le contenu du panneau après un
## changement de langue (Godot 4.7.2, AccessKit ; mesuré au lot 7, conv-2552, tests/interface/test_arbre_competences.gd).
static func verger(parent: Control) -> void:
	parent.draw.connect(_peindre_verger.bind(parent))
	parent.resized.connect(parent.queue_redraw)


static func _peindre_verger(parent: Control) -> void:
	var cadre := parent.size
	if cadre.x <= 0.0 or cadre.y <= 0.0:
		return
	var image := VERGER.get_size()
	var echelle := maxf(cadre.x / image.x, cadre.y / image.y)
	var source := Rect2((image * echelle - cadre).abs() / echelle / 2.0, cadre / echelle)
	parent.draw_texture_rect_region(VERGER, Rect2(Vector2.ZERO, cadre), source)


static func _interrupteur(t: Theme) -> void:
	t.set_font_size("font_size", "CheckButton", 20)
	for propriete: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(propriete, "CheckButton", CREME)
	t.set_color("font_disabled_color", "CheckButton", Color("e6c6ab"))
	for etat: String in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		var actif := etat.begins_with("checked")
		var fond := Color("1fc89b") if actif else Color("8e8d92")
		var centre := Vector2(46 if actif else 14, 14)
		var image := Image.create_empty(60, 28, false, Image.FORMAT_RGBA8)
		for x: int in 60:
			for y: int in 28:
				var p := Vector2(x, y) + Vector2.ONE * 0.5
				var axe := Vector2(clampf(p.x, 14, 46), 14)
				var teinte := fond.lerp(Color.WHITE, clampf(11.5 - p.distance_to(centre), 0, 1))
				teinte.a = clampf(14.5 - p.distance_to(axe), 0, 1) * (0.6 if etat.ends_with("disabled") else 1.0)
				image.set_pixel(x, y, teinte)
		t.set_icon(etat, "CheckButton", ImageTexture.create_from_image(image))


static func theme() -> Theme:
	# Partager les polices entre fenêtres sans les retenir après la dernière fermeture.
	var t := _theme.get_ref() as Theme if _theme != null else null
	if t != null:
		return t
	t = Theme.new()
	t.default_font = police("Georgia", 400)
	t.default_font_size = TAILLE_TEXTE
	t.set_color("font_color", "Label", CONTOUR)
	t.set_font("font", "Button", police())
	t.set_font("font", "CheckButton", t.get_font("font", "Button"))
	t.set_stylebox("focus", "Button", boite(Color.TRANSPARENT, Color("19768a"), 3, 8, 0, 0))
	t.set_stylebox("focus", "CheckButton", boite(Color.TRANSPARENT, OR, 2, 6, 0, 0))
	for propriete: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		t.set_color(propriete, "Button", CONTOUR)
	t.set_color("font_disabled_color", "Button", GRIS_DOUX)
	_interrupteur(t)
	t.set_stylebox("normal", "Button", boite(CREME, FAUVE, 2, 8, 8, 4))
	t.set_stylebox("hover", "Button", boite(PECHE_SURVOL, FAUVE, 2, 8, 8, 4))
	for etat: String in ["pressed", "hover_pressed"]:
		t.set_stylebox(etat, "Button", boite(ORANGE, CONTOUR, 2, 8, 8, 4))
	t.set_stylebox("disabled", "Button", boite(Color("ebdfcb"), GRIS_DOUX, 1, 8, 8, 4))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fond := Color(CREME, 0.12) if etat.contains("hover") else Color.TRANSPARENT
		t.set_stylebox(etat, "CheckButton", boite(fond, Color.TRANSPARENT, 0, 6, 0, 2))
	t.set_stylebox("panel", "PanelContainer", boite(CREME, CONTOUR, 3, 12, 12, 10))
	t.set_stylebox("panel", "TooltipPanel", boite(CONTOUR, OR, 2, 8, 10, 6))
	t.set_color("font_color", "TooltipLabel", CREME)
	t.set_font_size("font_size", "TooltipLabel", TAILLE_PETIT)
	# Les marges du rail fixent sa largeur, celles du curseur sa taille minimale.
	t.set_stylebox("scroll", "VScrollBar", boite(Color(CONTOUR, 0.12), Color.TRANSPARENT, 0, 5, 5, 0))
	var curseur := boite(FAUVE, Color.TRANSPARENT, 0, 5, 0, 10)
	for etat: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(etat, "VScrollBar", curseur)
	_theme = weakref(t)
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
