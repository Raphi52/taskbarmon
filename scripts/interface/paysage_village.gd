## Le sol, les boutons et les ouvriers partagent le même repère. Seuls les
## portraits bougent : le verger et les chemins restent dans le dessin statique.
extends Control

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
const FORMAT := Vector2(920, 282)
const PLACE := Vector2(455, 193)
# Centre au sol, largeur de l'illustration. La porte de la cuisine est à gauche.
const SOL := {"mine": Vector2(300, 115), "ferme": Vector2(590, 134),
	"atelier": Vector2(105, 206), "cuisine": Vector2(805, 187)}
const LARGEUR := {"mine": 124, "ferme": 141, "atelier": 173, "cuisine": 166}
const PORTES := {"mine": 7, "ferme": 0, "atelier": 7, "cuisine": -22}
const ENSEIGNE := 48
## Les places de la couveuse dans la prairie, sous la mine : bas à gauche du premier socle, largeur d'un socle.
const COUVEUSE := Vector2(180, 276)
const SOCLE := 62
const FEUILLE := Color("628b39")
const OMBRE := Color("485733")
const SABLE := Color("f6ce83")
const BOIS := Color("743d27")

var _cibles := {}
var _equipes := {}
var couveuse := Button.new()
var marche := Button.new()
var _oeufs: Array[float] = []
var _socle: Texture2D
var _coquille := Style.illustration("oeuf")
var _doree := false
var _plaque := Panel.new()


class Ouvrier extends Portrait:
	var choisi := false

	func _ready() -> void:
		super._ready()
		_reste_travail = INF
		process_mode = PROCESS_MODE_DISABLED

	func travailler(delta: float) -> void:
		_travailler(delta * 0.55)
		queue_redraw()

	func _draw() -> void:
		if choisi:
			Lisse.ellipse(self, Vector2.ZERO, Vector2(19, 4), Style.CONTOUR)
			Lisse.ellipse(self, Vector2.ZERO, Vector2(18, 3), Style.ORANGE)
		super._draw()
		if choisi:
			var fleche := PackedVector2Array([Vector2(-6, -48), Vector2(6, -48), Vector2(0, -41)])
			Lisse.polygone(self, fleche, Style.ORANGE)
			Lisse.polyligne(self, fleche, Style.CONTOUR, 1.4, true)


func _init() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(840, 248)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_placer)
	visibility_changed.connect(_animer)
	set_process(false)
	couveuse.name = "Couveuse"
	couveuse.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	couveuse.add_theme_font_size_override("font_size", 12)
	couveuse.add_theme_constant_override("line_spacing", -2)
	for couleur: String in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		couveuse.add_theme_color_override(couleur, Style.CREME)
	couveuse.add_theme_color_override("font_hover_color", Style.OR)
	var vide := StyleBoxEmpty.new()
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		couveuse.add_theme_stylebox_override(etat, vide)
	_plaque.show_behind_parent = true
	_plaque.mouse_filter = MOUSE_FILTER_IGNORE
	_plaque.add_theme_stylebox_override("panel", Style.cuir())
	couveuse.add_child(_plaque)
	couveuse.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.ORANGE, 3, 9, 0, 0))
	couveuse.draw.connect(_peindre_couveuse)
	add_child(couveuse)
	marche.name = "MarcheCouveuse"
	marche.add_theme_font_size_override("font_size", 12)
	marche.hide()
	add_child(marche)


## Une valeur par place, -1 pour une place vide. Le même décor habille toutes les places.
func montrer_couveuse(oeufs: Array[float], doree: bool, legende: String) -> void:
	if _socle == null or doree != _doree:
		_doree = doree
		_socle = Cosmetiques.image(Cosmetiques.de_place(Cosmetiques.COUVEUSE)) if doree else Style.illustration("socle")
	_oeufs = oeufs
	couveuse.text = legende
	_placer_couveuse()
	couveuse.queue_redraw()


func _placer_couveuse() -> void:
	var echelle := size / FORMAT
	var cote := roundf(SOCLE * echelle.y)
	var socles := _pas_couveuse() * maxi(1, _oeufs.size()) + 6
	var vide := couveuse.get_theme_stylebox("normal") as StyleBoxEmpty
	vide.content_margin_left = socles + 12
	vide.content_margin_right = 12
	couveuse.size = Vector2(couveuse.get_combined_minimum_size().x, cote)
	couveuse.position = (COUVEUSE * echelle - Vector2(0, cote)).round()
	# Les caractères chinois sont plus hauts : la plaque suit son texte.
	var hauteur := maxf(38, couveuse.get_combined_minimum_size().y + 12)
	_plaque.position = Vector2(socles, (cote - hauteur) * 0.5).round()
	_plaque.size = Vector2(couveuse.size.x - socles, hauteur)
	marche.reset_size()
	marche.position = couveuse.position + Vector2(couveuse.size.x + 4, cote * 0.5 - marche.size.y * 0.5).round()


func _pas_couveuse() -> float:
	return SOCLE * size.y / FORMAT.y * 0.94


func _peindre_couveuse() -> void:
	var cote := SOCLE * size.y / FORMAT.y
	for i: int in _oeufs.size():
		var pied := Vector2((i + 0.5) * _pas_couveuse(), cote)
		var haut := cote * _socle.get_height() / _socle.get_width()
		# Une ombre franche détache le socle de la prairie, dont il partage les couleurs.
		Lisse.ellipse(couveuse, pied - Vector2(0, haut * 0.3), Vector2(cote * 0.54, haut * 0.42), Color("3b2a1c99"))
		couveuse.draw_texture_rect(_socle, Rect2(pied - Vector2(cote * 0.5, haut), Vector2(cote, haut)), false)
		if _oeufs[i] >= 0.0:
			var oeuf := cote * 0.56
			couveuse.draw_texture_rect(_coquille, Rect2(pied - Vector2(oeuf * 0.5, oeuf + haut * 0.42), Vector2.ONE * oeuf), false)


func _animer() -> void:
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	for equipe: Node2D in _equipes.values():
		for mon: Ouvrier in equipe.get_children():
			mon.travailler(delta)


func ajouter(id: String, bouton: Button, taux: Label, equipe: Node2D) -> void:
	_cibles[id] = bouton
	_equipes[id] = equipe
	add_child(bouton)
	bouton.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	bouton.add_theme_font_size_override("font_size", 16)
	var vide := StyleBoxEmpty.new()
	vide.content_margin_bottom = 21
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		bouton.add_theme_stylebox_override(etat, vide)
	var image := TextureRect.new()
	image.name = "Facade"
	image.texture = Style.illustration(id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	bouton.add_child(image)
	bouton.add_child(equipe)
	var plaque := Panel.new()
	plaque.name = "Enseigne"
	plaque.show_behind_parent = true
	plaque.mouse_filter = MOUSE_FILTER_IGNORE
	bouton.add_child(plaque)
	plaque.add_theme_stylebox_override("panel", Style.cuir())
	taux.mouse_filter = MOUSE_FILTER_IGNORE
	taux.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taux.add_theme_font_size_override("font_size", 13)
	taux.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	bouton.add_child(taux)
	taux.set_anchors_preset(PRESET_BOTTOM_WIDE)
	taux.offset_top = -26


func souligner(id: String, selection: bool, survole: bool, taux: Label) -> void:
	var bouton: Button = _cibles[id]
	var plaque := bouton.get_node("Enseigne") as Panel
	var largeur := maxf(116, taux.get_combined_minimum_size().x + 24)
	plaque.position = Vector2((bouton.size.x - largeur) / 2, bouton.size.y - ENSEIGNE).round()
	plaque.size = Vector2(largeur, ENSEIGNE)
	plaque.add_theme_stylebox_override("panel", Style.dore() if selection else Style.cuir())
	for etat: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		bouton.add_theme_color_override(etat, Style.CONTOUR if selection else Style.CREME)
	var image := bouton.get_node("Facade") as TextureRect
	image.self_modulate = Color(1.2, 1.16, 1.04) if survole else Color.WHITE


func _placer() -> void:
	var echelle := size / FORMAT
	for id: String in _cibles:
		var cible: Button = _cibles[id]
		var sol: Vector2 = (SOL[id] * echelle).round()
		var cote := roundf(LARGEUR[id] * echelle.y)
		var demi := floorf(94 * echelle.x)
		var haut := maxf(0, sol.y - cote)
		var hauteur := sol.y - haut + 20 + ENSEIGNE
		cible.position = Vector2(sol.x - demi, haut)
		var vide := cible.get_theme_stylebox("normal") as StyleBoxEmpty
		vide.content_margin_top = hauteur - ENSEIGNE + 2
		cible.size = Vector2(demi * 2, hauteur)
		var image := cible.get_node("Facade") as TextureRect
		image.size = Vector2.ONE * cote
		image.position = Vector2(demi - cote * 0.5, sol.y - haut - cote * 0.93).round()
		var plaque := cible.get_node("Enseigne") as Panel
		plaque.position = Vector2(demi - plaque.size.x / 2, hauteur - ENSEIGNE).round()
		var equipe: Node2D = _equipes[id]
		equipe.position = Vector2(demi, sol.y - haut + 18)
		placer_ouvriers(id)
	_placer_couveuse()
	queue_redraw()


func placer_ouvriers(id: String) -> void:
	var equipe: Node2D = _equipes[id]
	var nombre := equipe.get_child_count()
	var taille := minf(0.43 * LARGEUR[id], (_cibles[id].size.x - 6) / maxf(1, 0.84 * nombre + 0.16))
	for i: int in nombre:
		var mon: Portrait = equipe.get_child(i)
		var x := (i - (nombre - 1) / 2.0) * taille * 0.84
		if nombre == 1:
			x = LARGEUR[id] * (-0.32 if id == "mine" or id == "atelier" else 0.32)
		mon.position = Vector2(roundf(x), -3 if i % 2 else 0)
		mon.scale = Vector2.ONE * taille / Portrait.HAUTEUR_IMAGE


func _draw() -> void:
	if not size.x or not size.y:
		return
	draw_set_transform(Vector2.ZERO, 0, size / FORMAT)
	# Prolonger la prairie peinte du verger sur tout le premier plan.
	for i: int in 16:
		draw_texture_rect_region(Style.VERGER, Rect2(0, 60 + i * 2, 920, 2), Rect2(0, 187 + i, 832, 1),
			Color(1, 1, 1, (i + 1) / 16.0))
	draw_texture_rect_region(Style.VERGER, Rect2(0, 92, 920, 190), Rect2(0, 203, 832, 106))
	for pied: Vector2 in [Vector2(36, 102), Vector2(399, 98), Vector2(490, 97), Vector2(697, 98), Vector2(882, 100)]:
		_buisson(pied, 10)
	_relief()
	_champ()
	_chemins()
	for id: String in SOL:
		Lisse.ellipse(self, SOL[id] + Vector2(2, 1), Vector2(LARGEUR[id] * 0.53, 12), Color("56392372"))
	_puits()
	for pied: Vector2 in [Vector2(45, 231), Vector2(198, 203), Vector2(257, 276), Vector2(359, 265),
			Vector2(531, 268), Vector2(675, 180), Vector2(723, 270), Vector2(885, 224)]:
		_buisson(pied, 16)
	for point: Vector2 in [Vector2(228, 192), Vector2(344, 257), Vector2(538, 252), Vector2(714, 244)]:
		_fleurs(point)


func _chemins() -> void:
	# La tangente de chaque courbe suit son seuil avant de tourner vers la place.
	var virages := {
		"mine": [Vector2(355, 117), Vector2(405, 111)],
		"ferme": [Vector2(515, 129), Vector2(481, 123)],
		"atelier": [Vector2(243, 249), Vector2(287, 155)],
		"cuisine": [Vector2(654, 251), Vector2(586, 174)]}
	var chemins: Array[PackedVector2Array] = []
	for id: String in virages:
		var seuil: Vector2 = SOL[id] + Vector2(PORTES[id], -4)
		var points := PackedVector2Array()
		for i: int in 33:
			points.append(seuil.bezier_interpolate(virages[id][0], virages[id][1], PLACE, i / 32.0))
		chemins.append(points)
	var sortie := PackedVector2Array()
	for i: int in 25:
		sortie.append(PLACE.bezier_interpolate(Vector2(537, 229), Vector2(421, 229), Vector2(447, FORMAT.y + 6), i / 24.0))
	chemins.append(sortie)
	for couche: int in 3:
		var couleur: Color = [Color("ad753f"), Color("e6ad58"), SABLE][couche]
		for i: int in chemins.size():
			var largeur := 18 if i < 2 else 27
			Lisse.polyligne(self, chemins[i], couleur, largeur - 4 * couche)
		Lisse.ellipse(self, PLACE, Vector2(80, 34) - Vector2.ONE * couche * 3, couleur)
	for chemin: PackedVector2Array in chemins:
		for i: int in range(6, chemin.size(), 5):
			var ici := chemin[i] + Vector2(0, 3 * sin(i))
			Lisse.ellipse(self, ici, Vector2(5, 2), Color("d69953"))
			Lisse.ellipse(self, ici + Vector2.UP, Vector2(4, 1.5), Color("ffe6aa"))


func _relief() -> void:
	# Gradins de roche violette sous le gazon de la mine.
	for bloc: Vector3 in [Vector3(144, 105, 35), Vector3(196, 89, 46), Vector3(241, 75, 58),
			Vector3(288, 68, 44), Vector3(335, 84, 36), Vector3(364, 99, 22)]:
		var p := Vector2(bloc.x, bloc.y)
		var r := bloc.z
		var roche := PackedVector2Array()
		for sommet: Vector2 in [Vector2(-1, 0), Vector2(-0.54, -0.75), Vector2(0.55, -0.65),
				Vector2(0.94, 0.1), Vector2(0.62, 0.73), Vector2(-0.46, 0.82), Vector2(-0.89, 0.53)]:
			roche.append(p + r * sommet)
		Lisse.polygone(self, roche, Color("927882"))
		Lisse.polygone(self, PackedVector2Array([roche[0], roche[1], roche[2], p,
			roche[5], roche[6]]), Color("c2a295"))
		Lisse.polygone(self, PackedVector2Array([roche[0], roche[1], p, roche[6]]), Color("e2be94"))
		Lisse.polyligne(self, roche, Color("503347"), 2, true)
		_buisson(p - Vector2(0, r * 0.5), r * 0.46)
		_buisson(p + Vector2(-0.6, 0.64) * r, r * 0.21)
	_fleurs(Vector2(214, 37))


func _buisson(p: Vector2, r: float) -> void:
	Lisse.ellipse(self, p, Vector2(r * 1.67, r * 0.4), Color("54612396"))
	for i: int in 7:
		var x := (i - 3) * 0.41
		var centre := p + Vector2(x, -0.98 + x * x * 0.4 + sin(p.x + i * 4) * 0.15) * r
		var rayon := r * (0.55 + 0.1 * cos(p.y + i))
		Lisse.cercle(self, centre, rayon, OMBRE)
		Lisse.cercle(self, centre - Vector2(0, 1), rayon - 1, FEUILLE)
		for j: int in 3:
			var feuille := centre + Vector2(j * 0.42 - 0.5, -0.5 + 0.2 * cos(i + j)) * rayon
			Lisse.ellipse(self, feuille, Vector2(0.47, 0.37) * rayon, Color("a6bf38"))
			Lisse.ellipse(self, feuille - Vector2.ONE * 0.13 * rayon, Vector2(0.25, 0.16) * rayon, Color("e3e353"))


func _fleurs(p: Vector2) -> void:
	for i: int in 3:
		var centre := p + Vector2(12 * i, -8 * (i % 2))
		for j: int in 5:
			Lisse.cercle(self, centre + Vector2.from_angle(j * TAU / 5) * 3, 2.5, Style.CREME)
		Lisse.cercle(self, centre, 2.5, Style.ORANGE)


func _champ() -> void:
	for j: int in 3:
		var depart := Vector2(633 + j * 6, 105 + j * 15)
		Lisse.ellipse(self, depart + Vector2(48, 0), Vector2(57, 8), Color("915031"))
		for i: int in 6:
			var p := depart + Vector2(i * 17 + 3, 2 * sin(i + j))
			var fruit := Color("fb9232") if (i + j) % 2 else Color("da4634")
			Lisse.ellipse(self, p, Vector2(8, 6), BOIS)
			Lisse.ellipse(self, p, Vector2(7, 5), fruit)
			Lisse.ellipse(self, p - Vector2(2, 1), Vector2(3, 4), fruit.lightened(0.25))
			Lisse.cercle(self, p - Vector2(3, 2), 1.4, Style.PECHE)
			for sens: int in [-1, 1]:
				var feuille := p + Vector2(sens * 3, -6)
				Lisse.ellipse(self, feuille, Vector2(4, 3), OMBRE)
				Lisse.ellipse(self, feuille - Vector2(1, 1), Vector2(3, 2), Color("98af33"))
	for i: int in 4:
		var pied := Vector2(657 + i * 24, 166)
		if i < 3:
			Lisse.ligne(self, pied + Vector2(0, -11), pied + Vector2(24, -11), BOIS, 8)
			Lisse.ligne(self, pied + Vector2(0, -12), pied + Vector2(24, -12), Color("e29951"), 4)
		Lisse.rect(self, Rect2(pied - Vector2(5, 20), Vector2(10, 21)), BOIS, 3)
		Lisse.rect(self, Rect2(pied - Vector2(3, 19), Vector2(6, 15)), Color("ffbf64"), 2)


func _puits() -> void:
	Lisse.ellipse(self, PLACE + Vector2(4, 5), Vector2(34, 9), Color("9b643e80"))
	for i: int in 3:
		var centre := PLACE - Vector2(0, i * 5)
		Lisse.ellipse(self, centre, Vector2(25, 9), BOIS)
		Lisse.ellipse(self, centre, Vector2(23, 7.5), Color("d69975") if i < 2 else Style.PECHE)
		for x: int in range(-18 + i % 2 * 5, 23, 10):
			var joint := centre + Vector2(x, 8 - x * x * 0.009)
			Lisse.ligne(self, joint, joint + Vector2.UP * 4, BOIS, 1.5)
	Lisse.ellipse(self, PLACE - Vector2(0, 11), Vector2(19, 6), Color("456888"))
	Lisse.ellipse(self, PLACE - Vector2(0, 9), Vector2(17, 4), Color("52c7cf"))
	Lisse.ellipse(self, PLACE - Vector2(6, 8), Vector2(5, 1), Style.CREME)
	for sens: int in [-1, 1]:
		var base := PLACE + Vector2(sens * 19, -10)
		Lisse.ligne(self, base, base + Vector2.UP * 30, BOIS, 7)
		Lisse.ligne(self, base, base + Vector2.UP * 30, Style.ORANGE, 3)
	Lisse.ligne(self, PLACE - Vector2(22, 24), PLACE + Vector2(23, -24), BOIS, 4)
	Lisse.ligne(self, PLACE - Vector2(0, 24), PLACE - Vector2(0, 9), BOIS, 2)
	Lisse.rect(self, Rect2(PLACE - Vector2(6, 27), Vector2(12, 6)), Style.ORANGE, 2)
	var toit := PackedVector2Array([PLACE + Vector2(-32, -34), PLACE - Vector2(0, 55),
		PLACE + Vector2(32, -34), PLACE + Vector2(0, -31)])
	Lisse.polygone(self, toit, Color("e35b32"))
	Lisse.polygone(self, PackedVector2Array([toit[1], toit[2], toit[3]]), Color("a53223"))
	for i: int in range(1, 5):
		Lisse.ligne(self, toit[1], toit[0].lerp(toit[3], i * 0.2), Color("ff9c36"), 1.5)
	Lisse.polyligne(self, toit, BOIS, 3, true)
	Lisse.ligne(self, toit[0] + Vector2(5, -2), toit[1] + Vector2.DOWN * 3, Style.ORANGE, 3)
