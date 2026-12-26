## L'instant d'une naissance rare ou d'une première éclosion : l'œuf saute, le Mon surgit en grand devant ses rayons,
## dans la couleur de sa variante. Deux emplois : au-dessus de la bande, où il s'efface seul au bout de DUREE sans
## prendre ni clic ni focus (scripts/interface/interface.gd), et dans la page de la découverte, où il reste (`reste`).
extends Control

signal finie

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")

## Place prise à l'échelle 1.
const TAILLE := Vector2(420, 330)
const DUREE := 2.4
const FONDU := 0.35
## L'œuf tremble, puis tout part d'un coup.
const ECLOSION := 0.45
const CENTRE := Vector2(210, 150)
const PIED := 238.0
const HAUTEUR_MON := 172.0
const ETINCELLES := 16
## Première éclosion, puis variantes I, II et III.
const COULEURS: Array[Color] = [Color("ffa9cf"), Color("5fe8bd"), Color("c79bff"), Color("ffd93d")]

const RAYONS := preload("res://assets/caravane/eclat-rayons.png")
const ETOILE := preload("res://assets/caravane/eclat-etoile.png")
const COQUILLE_HAUT := preload("res://assets/caravane/eclat-coquille-haut.png")
const COQUILLE_BAS := preload("res://assets/caravane/eclat-coquille-bas.png")

var portrait := CreatureJeu.new()
var reste := false
var _couleur: Color
var _oeuf: bool
var _echelle: float
var _temps := 0.0
var _halo := GradientTexture2D.new()
var _devant := Control.new()
var _textes: Array[Label] = []


## `textes` : le titre, le nom, le détail. `oeuf` : la découverte sort d'un œuf.
func _init(fiche: Dictionary, variante: int, teinte: float, oeuf: bool, textes: PackedStringArray, echelle := 1.0) -> void:
	theme = Style.theme()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_filter = MOUSE_FILTER_IGNORE
	_couleur = COULEURS[variante]
	_oeuf = oeuf
	_echelle = echelle
	size = TAILLE * echelle
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(_couleur.lightened(0.45), 0.85), Color(_couleur, 0.0)])
	_halo.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.width = 128
	_halo.height = 128
	portrait.sauvage = true
	portrait.process_mode = Node.PROCESS_MODE_DISABLED
	# Les étincelles de la rareté sont celles de la scène, à sa taille.
	portrait.configurer(fiche, {"variante": variante, "stade": 1}, teinte, false)
	add_child(portrait)
	_devant.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_devant)
	_devant.draw.connect(_peindre_devant)
	_legende(textes[0], 2, 15, _couleur, Style.ENCRE)
	_legende(textes[1], 246, 24, Style.RAIL, Style.BLANC)
	_legende(textes[2], 292, 14, Style.BLANC, Style.ENCRE)
	_placer()


## Une étiquette pleine, centrée : elle se lit sur n'importe quel fond d'écran.
func _legende(texte: String, y: float, taille: int, fond: Color, encre: Color) -> void:
	var l := Label.new()
	l.text = texte
	l.mouse_filter = MOUSE_FILTER_IGNORE
	Style.pastille(l, fond, encre, roundi(taille * _echelle))
	var forme := Style.boite(fond, Color.TRANSPARENT, 0, roundi((taille * 0.5 + 5) * _echelle), roundi(14 * _echelle), roundi(2 * _echelle))
	l.add_theme_stylebox_override("normal", forme)
	add_child(l)
	l.position.y = roundf(y * _echelle)
	_textes.append(l)


func _process(delta: float) -> void:
	var avant := _temps
	_temps += delta
	if not reste and avant < DUREE and _temps >= DUREE:
		hide()
		finie.emit()
		return
	_placer()


## Tout est déjà en place : une image arrêtée ne montre ni l'œuf ni l'arrivée.
func passer_l_arrivee() -> void:
	reste = true
	_temps = DUREE


## Dépasse un peu la cible avant de s'y poser.
static func _rebond(t: float) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + 2.7 * u * u * u + 1.7 * u * u


## Temps écoulé depuis que le Mon surgit (négatif : l'œuf tremble encore).
func _depuis() -> float:
	return _temps - (ECLOSION if _oeuf else 0.0)


func _placer() -> void:
	var u := _depuis()
	var saut := 26.0 * sin(PI * clampf(u / 0.55, 0.0, 1.0)) + (3.0 * sin((u - 0.55) * 4.0) if u > 0.55 else 0.0)
	portrait.visible = u > 0.0
	portrait.scale = Vector2.ONE * maxf(0.01, _rebond(u / 0.4)) * HAUTEUR_MON * _echelle / CreatureJeu.HAUTEUR_IMAGE
	portrait.position = Vector2(CENTRE.x, PIED - saut) * _echelle
	for i: int in _textes.size():
		var t := (u - 0.12 * i) / 0.3
		_textes[i].visible = t > 0.0
		# Le texte n'a sa largeur qu'une fois dans la fenêtre.
		_textes[i].position.x = roundf((size.x - _textes[i].size.x) * 0.5)
		_textes[i].pivot_offset = _textes[i].size * 0.5
		_textes[i].scale = Vector2.ONE * maxf(0.01, _rebond(t))
	modulate.a = 1.0 if reste else clampf((DUREE - _temps) / FONDU, 0.0, 1.0)
	queue_redraw()
	_devant.queue_redraw()


func _image(cible: CanvasItem, dessin: Texture2D, centre: Vector2, largeur: float, angle: float, teinte := Color.WHITE) -> void:
	var taille := Vector2(largeur, largeur * dessin.get_height() / dessin.get_width())
	cible.draw_set_transform(centre * _echelle, angle, Vector2.ONE * _echelle)
	cible.draw_texture_rect(dessin, Rect2(-taille * 0.5, taille), false, teinte)
	cible.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var u := _depuis()
	if u <= 0.0:
		return
	var ouverture := _rebond(u / 0.35)
	_image(self, RAYONS, CENTRE, 300.0 * ouverture, -0.2 * _temps, Color(Color.WHITE, 0.6))
	_image(self, RAYONS, CENTRE, 330.0 * ouverture, 0.3 * _temps, _couleur)
	_image(self, _halo, CENTRE, 236.0 * ouverture, 0.0)
	# L'onde du départ.
	var onde := u / 0.5
	if onde < 1.0:
		Lisse.arc(self, CENTRE * _echelle, (50.0 + 105.0 * onde) * _echelle, 0.0, TAU, Color(Color.WHITE, 1.0 - onde), 9.0 * (1.0 - onde) * _echelle, 64)


func _peindre_devant() -> void:
	var u := _depuis()
	if _oeuf:
		_peindre_oeuf(u)
	if u <= 0.0:
		return
	var elan := 1.0 - pow(1.0 - clampf(u / 0.6, 0.0, 1.0), 3.0)
	for i: int in ETINCELLES:
		var angle := TAU * (i + 0.5) / ETINCELLES
		if absf(cos(angle)) < 0.2:
			continue # Sous les étiquettes, il n'en dépasserait qu'une pointe.
		var loin := (112.0 + (i * 37 % 5) * 11.0) * elan
		var ou := CENTRE + Vector2(cos(angle) * loin * 1.18, sin(angle) * loin * 0.86)
		var eclat := 0.62 + 0.38 * sin(i * 2.4 + _temps * 6.0)
		_image(_devant, ETOILE, ou, (42.0 if i % 3 == 0 else 27.0) * eclat, 0.35 * sin(i + _temps * 2.0),
			Color.WHITE if i % 4 == 1 else _couleur)


## L'œuf entier qui tremble, puis son chapeau qui vole pendant que le bas s'efface sous le Mon.
func _peindre_oeuf(u: float) -> void:
	const LARGE := 132.0
	const FELURE := 178.0
	var depart := maxf(0.0, u)
	if depart > 0.7:
		return
	var tremble := 0.09 * sin(_temps * 42.0) * clampf(_temps / 0.2, 0.0, 1.0) if u < 0.0 else 0.0
	var entree := clampf(_temps / 0.12, 0.0, 1.0)
	var disparu := Color(Color.WHITE, entree * (1.0 - clampf((depart - 0.4) / 0.3, 0.0, 1.0)))
	_image(_devant, COQUILLE_BAS, Vector2(CENTRE.x, FELURE + 28.0), LARGE, tremble, disparu)
	_image(_devant, COQUILLE_HAUT, Vector2(CENTRE.x + 210.0 * depart, FELURE - 28.0 - 330.0 * depart + 330.0 * depart * depart),
		LARGE, tremble + 5.0 * depart, disparu)
