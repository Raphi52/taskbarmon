## Boutons, textes et images posés à une place fixe, comme sur la planche d'un jeu. Les pages Inventaire et
## Fabrication gardent ainsi leurs cibles au même endroit dans les trois langues.
extends RefCounted

const Style := preload("res://scripts/interface/style.gd")
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")


## Le stock continue d'évoluer pendant le survol. Mettre à jour aussi la bulle déjà ouverte.
class BoutonSuivi extends Button:
	var _bulle: Label

	func _make_custom_tooltip(texte: String) -> Object:
		_bulle = Label.new()
		_bulle.theme_type_variation = "TooltipLabel"
		_bulle.text = texte
		return _bulle

	func informer(texte: String) -> void:
		tooltip_text = texte
		if is_instance_valid(_bulle):
			_bulle.text = texte


static func bouton(parent: Control, cadre: Rect2, rappel: Callable, taille := 14, fond := Style.BLANC,
		b: Button = Button.new()) -> Button:
	b.position = cadre.position
	b.size = cadre.size
	Carnet.rendre_accessible(b)
	b.add_theme_font_size_override("font_size", taille)
	b.add_theme_constant_override("line_spacing", 0)
	b.add_theme_stylebox_override("normal", Style.boite(fond, Style.LISERE, 1, 14, 4, 1))
	b.add_theme_stylebox_override("hover", Style.boite(fond.lerp(Style.LISERE, 0.4), Style.LISERE, 1, 14, 4, 1))
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, Style.boite(Style.JAUNE, Color.TRANSPARENT, 0, 14, 4, 1))
	b.add_theme_stylebox_override("disabled", Style.boite(Style.INACTIF, Color.TRANSPARENT, 0, 14, 4, 1))
	b.pressed.connect(rappel)
	parent.add_child(b)
	return b


static func texte(parent: Control, cadre: Rect2, taille: int, couleur: Color, gras := true,
		alignement := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = cadre.position
	l.horizontal_alignment = alignement
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if gras:
		l.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_constant_override("line_spacing", 0)
	l.add_theme_color_override("font_color", couleur)
	parent.add_child(l)
	l.size = cadre.size
	# Hors de l'arbre, Godot mesure l'étiquette avec la police par défaut (23 px de haut) : sa hauteur se repose à l'entrée.
	l.ready.connect(func() -> void: l.size.y = cadre.size.y, CONNECT_ONE_SHOT)
	return l


## Le libellé le plus long dans la langue du joueur garde sa place en réduisant la police, jamais en débordant.
static func ajuster(l: Label, taille: int) -> void:
	var largeur := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	l.add_theme_font_size_override("font_size", mini(taille, floori(taille * l.size.x / maxf(1.0, largeur))))


## Un petit nom peut être plus large que tous ceux des espèces : à 11 px, il finit par « … ».
static func ajuster_nom(l: Label, taille: int) -> void:
	Style.couper(l)
	ajuster(l, taille)
	l.add_theme_font_size_override("font_size", maxi(11, l.get_theme_font_size("font_size")))


static func ajuster_bouton(b: Button, taille: int) -> void:
	var largeur := b.get_theme_font("font").get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var place := b.size.x - maxf(14.0, b.get_theme_stylebox("normal").get_minimum_size().x)
	b.add_theme_font_size_override("font_size", mini(taille, floori(taille * place / maxf(1.0, largeur))))


static func image(parent: Control, cadre: Rect2, dessin: Texture2D = null) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = cadre.position
	t.size = cadre.size
	t.texture = dessin
	parent.add_child(t)
	return t
