## Les bâtiments, les ouvriers et la couveuse posés sur le village dessiné (art/sources/cartoon/objets/village.svg, peint
## par fiche_mon.gd sur tout le panneau). Panneau ouvert seulement : l'eau, la fumée et les papillons bougent un peu.
extends Control

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
## Taille de cette zone et son coin dans le panneau : les seuils et le ruisseau tombent sur le dessin.
const FORMAT := Vector2(844, 322)
const COIN := Vector2(342, 80)
# Centre au sol et largeur de l'illustration.
const SOL := {"mine": Vector2(306, 140), "ferme": Vector2(544, 148),
	"atelier": Vector2(103, 226), "cuisine": Vector2(744, 222)}
const LARGEUR := {"mine": 140, "ferme": 150, "atelier": 165, "cuisine": 160}
const DEMI := 100
const ENSEIGNE := 48
const PUCE := 28
## Bas à gauche du premier socle de la couveuse, dans la prairie sous le puits, et largeur d'un socle.
const COUVEUSE := Vector2(214, 316)
const SOCLE := 66
## Le trait commun à tous les dessins (art/direction-artistique.md).
const TRAIT := Color("2b2033")
## Reflets qui descendent le ruisseau : du haut au bas de la page, dans le repère du dessin.
const RUISSEAU: Array[Vector2] = [Vector2(1006, 210), Vector2(1000, 240), Vector2(1008, 285), Vector2(985, 335),
	Vector2(950, 385), Vector2(938, 440)]
const CHEMINEE := Vector2(33, -127)

var _cibles := {}
var _equipes := {}
var couveuse := Button.new()
var marche := Button.new()
var _oeufs: Array[float] = []
var _socle: Texture2D
var _coquille := Style.illustration("oeuf")
var _doree := false
var _plaque := Panel.new()
## Le dessous porte l'eau et la marque au sol, le dessus la fumée, les papillons et la flèche de la destination.
var _dessous := Control.new()
var _dessus := Control.new()
var _temps := 0.0
var _destination := ""
var _refusee := false
## Un Mon est tenu à la souris : chaque bâtiment montre où le lâcher.
var depot := false:
	set(valeur):
		depot = valeur
		_dessous.queue_redraw()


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
			Lisse.ellipse(self, Vector2.ZERO, Vector2(20, 5), TRAIT)
			Lisse.ellipse(self, Vector2.ZERO, Vector2(18.5, 3.7), Style.JAUNE)
		super._draw()
		if choisi:
			var fleche := PackedVector2Array([Vector2(-6, -48), Vector2(6, -48), Vector2(0, -41)])
			Lisse.polygone(self, fleche, Style.JAUNE)
			Lisse.polyligne(self, fleche, TRAIT, 1.6, true)


func _init() -> void:
	custom_minimum_size = FORMAT
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_placer)
	visibility_changed.connect(_animer)
	set_process(false)
	for couche: Control in [_dessous, _dessus]:
		couche.mouse_filter = MOUSE_FILTER_IGNORE
		couche.size = FORMAT
	_dessous.draw.connect(_peindre_dessous)
	_dessus.draw.connect(_peindre_dessus)
	_dessus.z_index = 1
	add_child(_dessous)
	couveuse.name = "Couveuse"
	Style.bouton_secondaire(couveuse, 12)
	couveuse.alignment = HORIZONTAL_ALIGNMENT_LEFT
	couveuse.add_theme_constant_override("line_spacing", -2)
	var vide := StyleBoxEmpty.new()
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		couveuse.add_theme_stylebox_override(etat, vide)
	_plaque.show_behind_parent = true
	_plaque.mouse_filter = MOUSE_FILTER_IGNORE
	_plaque.add_theme_stylebox_override("panel", Style.carte(12))
	couveuse.add_child(_plaque)
	couveuse.draw.connect(_peindre_couveuse)
	add_child(couveuse)
	marche.name = "MarcheCouveuse"
	Style.bouton_secondaire(marche, 12)
	marche.hide()
	add_child(marche)
	add_child(_dessus)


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
	var socles := _pas_couveuse() * maxi(1, _oeufs.size()) + 6
	var vide := couveuse.get_theme_stylebox("normal") as StyleBoxEmpty
	vide.content_margin_left = socles + 12
	vide.content_margin_right = 12
	couveuse.size = Vector2(couveuse.get_combined_minimum_size().x, SOCLE)
	couveuse.position = COUVEUSE - Vector2(0, SOCLE)
	# Les caractères chinois sont plus hauts : la plaque suit son texte.
	var hauteur := maxf(34, couveuse.get_combined_minimum_size().y + 12)
	_plaque.position = Vector2(socles, (SOCLE - hauteur) * 0.5).round()
	_plaque.size = Vector2(couveuse.size.x - socles, hauteur)
	marche.reset_size()
	marche.position = couveuse.position + Vector2(couveuse.size.x + 6, (SOCLE - marche.size.y) * 0.5).round()


func _pas_couveuse() -> float:
	return SOCLE * 0.94


func _peindre_couveuse() -> void:
	for i: int in _oeufs.size():
		var pied := Vector2((i + 0.5) * _pas_couveuse(), SOCLE)
		var haut := float(SOCLE) * _socle.get_height() / _socle.get_width()
		couveuse.draw_texture_rect(_socle, Rect2(pied - Vector2(SOCLE * 0.5, haut), Vector2(SOCLE, haut)), false)
		if _oeufs[i] >= 0.0:
			var oeuf := SOCLE * 0.62
			couveuse.draw_texture_rect(_coquille, Rect2(pied - Vector2(oeuf * 0.5, oeuf + haut * 0.42), Vector2.ONE * oeuf), false)


func _animer() -> void:
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_temps += delta
	for equipe: Node2D in _equipes.values():
		for mon: Ouvrier in equipe.get_children():
			mon.travailler(delta)
	_dessous.queue_redraw()
	_dessus.queue_redraw()


func ajouter(id: String, bouton: Button, taux: Label, equipe: Node2D) -> void:
	_cibles[id] = bouton
	_equipes[id] = equipe
	add_child(bouton)
	move_child(bouton, couveuse.get_index())
	Style.bouton_secondaire(bouton, 16)
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	var puce := Style.Puce.new(id, PUCE)
	puce.position = Vector2(10, (ENSEIGNE - PUCE) * 0.5)
	plaque.add_child(puce)
	taux.mouse_filter = MOUSE_FILTER_IGNORE
	taux.add_theme_font_size_override("font_size", 13)
	taux.add_theme_font_override("font", Style.fonte(800))
	bouton.add_child(taux)
	taux.set_anchors_preset(PRESET_BOTTOM_WIDE)
	taux.offset_top = -26


func souligner(id: String, selection: bool, survole: bool, taux: Label) -> void:
	var bouton: Button = _cibles[id]
	var plaque := bouton.get_node("Enseigne") as Panel
	var texte := bouton.get_theme_font("font").get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var gauche := PUCE + 18
	var largeur := ceilf(maxf(116, maxf(texte, taux.get_combined_minimum_size().x) + gauche + 14))
	plaque.position = Vector2(roundf(DEMI - largeur / 2), bouton.size.y - ENSEIGNE)
	plaque.size = Vector2(largeur, ENSEIGNE)
	# Le bâtiment choisi porte l'anneau jaune des cartes choisies, dans sa plaque pour rester sur sa cible.
	plaque.add_theme_stylebox_override("panel", Style.boite(Style.BLANC, Style.JAUNE if selection else Style.BLANC, 4, 16, 0, 0))
	var vide := bouton.get_theme_stylebox("normal") as StyleBoxEmpty
	vide.content_margin_left = plaque.position.x + gauche
	vide.content_margin_right = 0
	taux.offset_left = vide.content_margin_left
	taux.offset_right = 0
	var image := bouton.get_node("Facade") as TextureRect
	image.self_modulate = Color(1.12, 1.12, 1.12) if survole else Color.WHITE


## La destination visée par la souris ou le clavier, marquée au sol et par une flèche ; `refus` : le Mon n'y entrera pas.
func viser(id: String, refus: bool) -> void:
	_destination = id if _cibles.has(id) else ""
	_refusee = refus
	_dessous.queue_redraw()
	_dessus.queue_redraw()


func _placer() -> void:
	for id: String in _cibles:
		var cible: Button = _cibles[id]
		var sol: Vector2 = SOL[id]
		var cote: int = LARGEUR[id]
		var haut := maxf(0, sol.y - cote)
		var hauteur := sol.y - haut + 20 + ENSEIGNE
		cible.position = Vector2(sol.x - DEMI, haut)
		var vide := cible.get_theme_stylebox("normal") as StyleBoxEmpty
		vide.content_margin_top = hauteur - ENSEIGNE + 2
		cible.size = Vector2(DEMI * 2, hauteur)
		var image := cible.get_node("Facade") as TextureRect
		image.size = Vector2.ONE * cote
		image.position = Vector2(DEMI - cote * 0.5, sol.y - haut - cote * 0.93).round()
		var plaque := cible.get_node("Enseigne") as Panel
		plaque.position.y = hauteur - ENSEIGNE
		var equipe: Node2D = _equipes[id]
		equipe.position = Vector2(DEMI, sol.y - haut + 18)
		placer_ouvriers(id)
	_placer_couveuse()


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


func _peindre_dessous() -> void:
	# Les reflets glissent le long du courant et s'effacent aux deux bouts.
	for i: int in 5:
		var avance := fposmod(_temps * 0.09 + i / 5.0, 1.0) * (RUISSEAU.size() - 1)
		var rang := int(avance)
		var point := RUISSEAU[rang].lerp(RUISSEAU[rang + 1], avance - rang) - COIN
		var force := sin(avance / (RUISSEAU.size() - 1) * PI)
		Lisse.ellipse(_dessous, point, Vector2(6, 1.8), Color("c9f0ff", 0.9 * force))
	for id: String in _cibles:
		if id != _destination and not depot:
			continue
		var vise := id == _destination
		var couleur := Style.JAUNE if not vise or not _refusee else Style.DANGER
		var rayons := Vector2(LARGEUR[id] * 0.6, 26)
		var centre: Vector2 = SOL[id] + Vector2(0, 2)
		if vise:
			var disque := Lisse.points_ellipse(centre, rayons, 72)
			Lisse.polygone(_dessous, disque, couleur)
			Lisse.polyligne(_dessous, disque, TRAIT, 3, true)
			continue
		# En attente : un cercle de pastilles, plein seulement sous la souris.
		for point: Vector2 in Lisse.points_ellipse(centre, rayons, 20):
			Lisse.cercle(_dessous, point, 5.5, TRAIT)
			Lisse.cercle(_dessous, point, 3.5, Style.BLANC)


func _peindre_dessus() -> void:
	var cheminee: Vector2 = SOL.cuisine + CHEMINEE
	for i: int in 3:
		var avance := fposmod(_temps * 0.22 + i / 3.0, 1.0)
		var bouffee := cheminee + Vector2(sin(avance * 5 + i) * 4 + avance * 8, -avance * 34)
		Lisse.cercle(_dessus, bouffee, 3 + avance * 6, Color(Style.BLANC, 0.85 * (1 - avance)))
	for i: int in 2:
		var t := _temps * 0.35 + i * 2.6
		var vol := Vector2(560 + i * 110 + sin(t) * 28, 240 + i * 8 + sin(t * 2.3) * 12)
		var ouverture := 0.35 + 0.65 * absf(sin(_temps * 5 + i))
		for sens: int in [-1, 1]:
			var aile := vol + Vector2(sens * 4 * ouverture, -1)
			Lisse.ellipse(_dessus, aile, Vector2(4.6 * ouverture + 1, 5.4), TRAIT)
			Lisse.ellipse(_dessus, aile, Vector2(4.6 * ouverture, 4.2), Color("ff9dc0") if i else Style.JAUNE)
		Lisse.ligne(_dessus, vol - Vector2(0, 4), vol + Vector2(0, 4), TRAIT, 2)
	if _destination.is_empty():
		return
	var cote: int = LARGEUR[_destination]
	var pointe: Vector2 = SOL[_destination] - Vector2(0, cote * 0.58 + 3 * sin(_temps * 5))
	Lisse.cercle(_dessus, pointe - Vector2(0, 15), 17, TRAIT)
	Lisse.cercle(_dessus, pointe - Vector2(0, 15), 14, Style.DANGER if _refusee else Style.JAUNE)
	var signe := [Vector2(0, -23), Vector2(0, -8), Vector2(-6, -14), Vector2(6, -14)]
	if _refusee:
		signe = [Vector2(-5, -20), Vector2(5, -10), Vector2(5, -20), Vector2(-5, -10)]
		Lisse.ligne(_dessus, pointe + signe[0], pointe + signe[1], Style.BLANC, 4)
		Lisse.ligne(_dessus, pointe + signe[2], pointe + signe[3], Style.BLANC, 4)
	else:
		Lisse.ligne(_dessus, pointe + signe[0], pointe + signe[1], TRAIT, 3.5)
		Lisse.polyligne(_dessus, PackedVector2Array([pointe + signe[2], pointe + signe[1], pointe + signe[3]]), TRAIT, 3.5)
