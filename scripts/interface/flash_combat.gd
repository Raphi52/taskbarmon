## Le grand flash d'une attaque spéciale : une bande oblique aux couleurs du Mon, des lignes de vitesse, le Mon en très
## grand qui déborde, son nom et celui de l'attaque. Celui d'un boss vient de la droite ; une rare a rayons et étoiles.
## Ne connaît ni la partie ni l'horloge : `preparer` puis `montrer(t)`. Il montre le dessin déjà chargé pour la scène.
extends Panel

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Choregraphie := preload("res://scripts/interface/choregraphie.gd")
const Silhouette := preload("res://scripts/interface/silhouette.gd")
const Apparition := preload("res://scripts/interface/apparition.gd")

const CADRE := Vector2(1200, 602)
const NUIT := Color("1b1238")
const MILIEU := 312.0
const DEMI_BANDE := 190.0
## La bande monte vers la droite.
const PENTE := -0.057
const LIGNES := 44
const HAUTEUR_MON := 570.0
const LARGEUR_MON := 640.0

var _scene := Control.new()
var _bande := Node2D.new()
var _textes := Node2D.new()
var _mon := CreatureJeu.new()
var _halo := Silhouette.new(_mon, true)
var _fond := GradientTexture2D.new()
var _titres := Style.fonte(900)
var _t := 0.0
var _nom := ""
var _attaque := ""
var _couleur := Color.WHITE
var _claire := Color.WHITE
var _boss := false
var _variante := 0
var _contenu := Rect2(0, 0, 1, 1)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Même arrondi que le paysage qu'il recouvre.
	clip_children = CLIP_CHILDREN_ONLY
	add_theme_stylebox_override("panel", Style.boite(Style.BLANC, Color.TRANSPARENT, 0, 26, 0, 0))
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_scene)
	_fond.gradient = Gradient.new()
	_fond.width = 256
	_fond.height = 4
	_bande.draw.connect(_dessiner_bande)
	_textes.draw.connect(_dessiner_textes)
	_mon.process_mode = PROCESS_MODE_DISABLED
	_mon.avec_ombre = false
	for couche: Node in [_bande, _mon, _textes]:
		_scene.add_child(couche)
	resized.connect(func() -> void: _scene.scale = size / CADRE)


## `source` : le Mon de la scène, dont le dessin, la teinte et les accessoires sont repris tels quels.
func preparer(source: CreatureJeu, contenu: Rect2, nom: String, attaque: String, couleur: Color, boss: bool) -> void:
	_nom = nom.to_upper()
	_attaque = attaque
	_couleur = couleur
	_claire = couleur.lightened(0.78)
	_boss = boss
	_variante = source.variante
	_contenu = contenu
	_mon.texture = source.texture
	_mon.material = source.material
	_mon._parures = source._parures
	_mon.queue_redraw()
	var bord := NUIT.lerp(couleur.darkened(0.6), 0.45)
	_fond.gradient.offsets = PackedFloat32Array([0.0, 0.36 if not boss else 0.64, 1.0])
	_fond.gradient.colors = PackedColorArray([bord, couleur, bord])


## `t` : secondes depuis le début du flash. Hors de sa durée, plus rien n'est ni visible ni dessiné.
func montrer(t: float) -> void:
	var actif := t > 0.0 and t < Choregraphie.FLASH
	if visible != actif:
		visible = actif
	if not actif:
		return
	_t = t
	var entree := Choregraphie.sortie(t / 0.24)
	var depart := smoothstep(Choregraphie.FLASH - 0.15, Choregraphie.FLASH, t)
	var sens := -1.0 if _boss else 1.0
	modulate.a = clampf(t / 0.06, 0.0, 1.0) * (1.0 - 0.6 * depart)
	var cote := minf(HAUTEUR_MON / _contenu.size.y, LARGEUR_MON / _contenu.size.x)
	# Il arrive trop grand, se pose, puis avance encore un peu jusqu'à bondir hors de l'écran.
	cote *= 1.16 - 0.16 * entree + 0.035 * t
	var x := (780.0 if _boss else 420.0) + sens * (-760.0 * (1.0 - entree) + 26.0 * t + 1000.0 * depart * depart)
	var pied := MILIEU - 10.0 + _contenu.size.y * cote * 0.5
	_mon.scale = Vector2(sens, 1.0) * cote / CreatureJeu.HAUTEUR_IMAGE
	_mon.position = Vector2(x, pied + (1.0 - _contenu.end.y) * cote)
	_mon.rotation = -sens * 0.05 * (1.0 - entree)
	_mon.skew = -sens * 0.10 * (1.0 - entree)
	_halo.montrer(Color(_couleur.lightened(0.35), 0.95))
	_bande.queue_redraw()
	_textes.queue_redraw()


static func _hasard(i: int) -> float:
	return fposmod(sin(i * 127.1) * 43758.5, 1.0)


func _dessiner_bande() -> void:
	var sens := -1.0 if _boss else 1.0
	var ouverture := Choregraphie.sortie(_t / 0.2) * (1.0 - 0.9 * smoothstep(Choregraphie.FLASH - 0.14, Choregraphie.FLASH, _t))
	var demi := DEMI_BANDE * ouverture
	# Un parallélogramme : seules les abscisses montent, les bords restent parallèles.
	_bande.draw_set_transform_matrix(Transform2D(Vector2(1, PENTE), Vector2.DOWN, Vector2(0, MILIEU - PENTE * CADRE.x * 0.5)))
	# L'encre de la bande, qui la détache du décor assombri.
	Lisse.rect(_bande, Rect2(-30, -demi - 13, CADRE.x + 60, 2 * demi + 26), Color(NUIT, 0.9))
	_bande.draw_texture_rect(_fond, Rect2(-30, -demi, CADRE.x + 60, 2 * demi), false)
	if _variante > 0:
		_bande.draw_set_transform(Vector2(420 if not _boss else 780, MILIEU), 0.5 * _t)
		_bande.draw_texture_rect(Apparition.RAYONS, Rect2(-430, -430, 860, 860).grow(-430 * (1.0 - ouverture)), false,
			Color(_claire, 0.75))
		_bande.draw_set_transform_matrix(Transform2D(Vector2(1, PENTE), Vector2.DOWN, Vector2(0, MILIEU - PENTE * CADRE.x * 0.5)))
	for i: int in LIGNES:
		var longueur := 150.0 + _hasard(i) * 430.0
		var vitesse := 1500.0 + _hasard(i + 7) * 1900.0
		var x := fposmod(_hasard(i + 3) * 2400.0 + _t * vitesse, 2000.0) - 500.0
		if _boss:
			x = CADRE.x - x
		var y := (_hasard(i + 20) * 2.0 - 1.0) * maxf(0.0, demi - 8.0)
		var teinte := Color(Color.WHITE, 0.62) if i % 4 == 0 else Color(_claire, 0.30)
		Lisse.ligne(_bande, Vector2(x - longueur * 0.5, y), Vector2(x + longueur * 0.5, y), teinte, 2.0 + 6.0 * _hasard(i + 4))
	for bord: float in [-1.0, 1.0]:
		Lisse.ligne(_bande, Vector2(-30, bord * demi), Vector2(CADRE.x + 30, bord * demi), Color.WHITE, 6)
		if _variante > 0:
			Lisse.ligne(_bande, Vector2(-30, bord * (demi + 14)), Vector2(CADRE.x + 30, bord * (demi + 14)), Style.JAUNE, 5)
	_bande.draw_set_transform(Vector2.ZERO)


func _dessiner_textes() -> void:
	var sens := -1.0 if _boss else 1.0
	if _variante > 0:
		_etoiles()
	for rang: int in 2:
		# Le nom, puis l'attaque : chacun tombe d'un coup, plus grand que sa place.
		var u := (_t - 0.18 - 0.09 * rang) / 0.17
		if u <= 0.0:
			continue
		var pose := Choregraphie.sortie(u)
		var corps := 34 if rang == 0 else 84
		var texte := _nom if rang == 0 else _attaque
		var large := _titres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		corps = mini(corps, floori(corps * 640.0 / maxf(640.0, large)))
		large = _titres.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		var grossi := 1.0 + 0.9 * (1.0 - pose)
		var bord := Vector2(1146 if not _boss else 54, 362 if rang == 0 else 446)
		var lieu := bord + Vector2(sens * 120.0 * (1.0 - pose) - sens * 9.0 * _t, 0)
		# Penché en avant, dans la pente de la bande.
		var repere := Transform2D(Vector2(1, PENTE) * grossi, Vector2(-0.16, 1) * grossi, lieu)
		_textes.draw_set_transform_matrix(repere)
		var x := 0.0 if _boss else -large
		var encre := Color(NUIT, minf(1.0, u * 2.0))
		var plein := Color(Color.WHITE if rang == 1 else (Style.JAUNE if _variante > 0 else _claire), minf(1.0, u * 2.0))
		_textes.draw_string_outline(_titres, Vector2(x + 3, 6), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 22 if rang == 1 else 13, encre)
		_textes.draw_string_outline(_titres, Vector2(x, 0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, 18 if rang == 1 else 11, encre)
		_textes.draw_string(_titres, Vector2(x, 0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, plein)
	_textes.draw_set_transform(Vector2.ZERO)


## Les étoiles d'une rare jaillissent de derrière elle et tournent.
func _etoiles() -> void:
	var centre := Vector2(780 if _boss else 420, MILIEU)
	var elan := Choregraphie.sortie(_t / 0.6)
	for i: int in 14:
		var angle := TAU * (i + 0.5) / 14.0
		var loin := (250.0 + 150.0 * _hasard(i)) * elan
		var cote := (30.0 + 46.0 * _hasard(i + 11)) * (0.7 + 0.3 * sin(_t * 9.0 + i))
		_textes.draw_set_transform(centre + Vector2(cos(angle) * loin * 1.3, sin(angle) * loin * 0.8), _t * 2.0 + i)
		_textes.draw_texture_rect(Apparition.ETOILE, Rect2(-cote * 0.5, -cote * 0.5, cote, cote), false,
			Color.WHITE if i % 3 == 0 else Style.JAUNE.lerp(_claire, 0.4))
	_textes.draw_set_transform(Vector2.ZERO)
