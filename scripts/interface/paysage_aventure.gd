## Décor d'une carte : son image (assets/paysages, faites par outils-art/paysages.py), de petits nuages dans ses coins de
## ciel et quelques motifs vivants. Rien n'avance seul : la page Aventure appelle `animer`, donc rien ne bouge ni ne se
## redessine panneau fermé.
extends Control

const Lisse := preload("res://scripts/dessin_lisse.gd")
const Style := preload("res://scripts/interface/style.gd")
const CADRE := Vector2(1200, 602)
const NUAGE := preload("res://assets/paysages/nuage.png")
## Largeur des petits nuages et durée de leur traversée, en secondes.
const NUAGE_LARGE := 92.0
const NUAGE_DUREE := 70.0
## image : le fichier. ciel : trajets des nuages (départ, arrivée, hauteur), là où le dessin ne montre que du ciel ; le
## nuage naît et se dissipe aux deux bouts, il ne passe donc jamais devant le lieu. vie : le motif animé et ses teintes.
## fumees : d'où sort la vapeur (x, y, largeur) et sa teinte. eclats : ce qui scintille.
const LIEUX := {
	"CARTE_MINE_MIEL": {"image": "mine_miel", "ciel": [Vector3(90, 270, 128), Vector3(910, 1110, 120)], "vie": "abeilles"},
	"CARTE_FORGE_LUCIOLES": {"image": "forge_lucioles", "vie": "lucioles"},
	"CARTE_BAIE_BRIOCHES": {"image": "baie_brioches", "ciel": [Vector3(240, 410, 126), Vector3(880, 975, 122)], "vie": "reflets"},
	"CARTE_PRES_MOCHI": {"image": "pres_mochi", "ciel": [Vector3(290, 420, 122), Vector3(780, 920, 120)], "teinte_ciel": "fff0f6",
		"vie": "chute", "teintes": ["ff9cc4", "ffc4dc"]},
	"CARTE_CAVERNE_SUCRE": {"image": "caverne_sucre", "vie": "", "eclats": [Vector2(152, 200), Vector2(196, 246), Vector2(262, 262),
		Vector2(601, 178), Vector2(690, 130), Vector2(962, 238), Vector2(1043, 204), Vector2(1140, 330), Vector2(40, 330)]},
	"CARTE_VERGERS_SUSPENDUS": {"image": "vergers_suspendus", "ciel": [Vector3(250, 330, 128), Vector3(850, 925, 126)],
		"vie": "chute", "teintes": ["3fae3a", "8bd13c"]},
	"CARTE_MARMITE_NUAGES": {"image": "marmite_nuages", "vie": "",
		"fumees": [[Vector3(600, 70, 120), "fff1f0"], [Vector3(896, 186, 54), "fff1f0"], [Vector3(313, 100, 54), "fff1f0"]]},
	"CARTE_MOULIN_ROUAGES": {"image": "moulin_rouages", "ciel": [Vector3(840, 965, 120)], "teinte_ciel": "fff6e2",
		"vie": "chute", "teintes": ["e8502e", "ffab2e"]},
	"CARTE_VOLCAN_FONDUE": {"image": "volcan_fondue", "vie": "bulles",
		"fumees": [[Vector3(560, 62, 100), "b98ad6"], [Vector3(650, 58, 84), "c79ae0"]]},
	"CARTE_PIC_ETOILES": {"image": "pic_etoiles", "vie": "neige", "teintes": ["ffffff", "ffffff"],
		"eclats": [Vector2(604, 78), Vector2(93, 329), Vector2(266, 321), Vector2(1071, 327), Vector2(500, 130), Vector2(740, 150)]},
}

var lieu := ""
## Arrondi des angles. À zéro le décor reste un rectangle, coupé par le cadre qui le porte.
var rayon := 0:
	set(valeur):
		rayon = valeur
		_fenetre.clip_children = CLIP_CHILDREN_ONLY if rayon > 0 else CLIP_CHILDREN_DISABLED
		_fenetre.add_theme_stylebox_override("panel", Style.boite(Style.BLANC, Color.TRANSPARENT, 0, rayon, 0, 0) if rayon > 0
			else StyleBoxEmpty.new())
var _t := 0.0
var _fenetre := Panel.new()
var _scene := Control.new()
var _decor := TextureRect.new()
## Le même décor en miroir, de part et d'autre : si la scène glisse, le bord se prolonge sans raccord.
var _voisins: Array[TextureRect] = [TextureRect.new(), TextureRect.new()]
var _vie := Node2D.new()
## Décalage du décor pendant un choc, en pixels de la page. Un zoom léger garde ses bords cachés.
var secousse := Vector2.ZERO:
	set(valeur):
		if secousse != valeur:
			secousse = valeur
			_adapter()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_fenetre.mouse_filter = MOUSE_FILTER_IGNORE
	_fenetre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rayon = 0
	add_child(_fenetre)
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	_scene.size = CADRE
	_fenetre.add_child(_scene)
	_poser(_decor, Rect2(Vector2.ZERO, CADRE))
	for i: int in 2:
		_voisins[i].flip_h = true
		_poser(_voisins[i], Rect2(Vector2(CADRE.x * (2 * i - 1), 0), CADRE))
	_scene.add_child(_vie)
	_vie.draw.connect(_dessiner_vie)
	resized.connect(_adapter)
	# Une taille donnée avant l'entrée dans l'arbre n'est pas signalée.
	ready.connect(_adapter)


func _poser(image: TextureRect, cadre: Rect2) -> void:
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = cadre.position
	image.size = cadre.size
	_scene.add_child(image)


## Le décor couvre toujours son cadre sans se déformer ; ce qui dépasse en hauteur se perd au sol, le lieu garde sa cime.
func _adapter() -> void:
	var echelle := maxf(size.x / CADRE.x, size.y / CADRE.y)
	_scene.position = (size - CADRE * echelle) * Vector2(0.5, 0.1)
	var zoom := 2.0 * maxf(absf(secousse.x) / CADRE.x, absf(secousse.y) / CADRE.y)
	_scene.scale = Vector2.ONE * (echelle + zoom)
	_scene.position += secousse - CADRE * zoom * 0.5


func ouvrir(cle: String) -> void:
	lieu = cle
	var fiche: Dictionary = LIEUX[cle]
	_decor.texture = load("res://assets/paysages/%s.png" % fiche.image)
	for voisin: TextureRect in _voisins:
		voisin.texture = _decor.texture
	animer(_t)


func animer(temps: float) -> void:
	_t = temps
	_vie.queue_redraw()


func _dessiner_vie() -> void:
	if lieu == "":
		return
	var fiche: Dictionary = LIEUX[lieu]
	var trajets: Array = fiche.get("ciel", [])
	for i: int in trajets.size():
		var avance := fposmod(_t / NUAGE_DUREE + 0.35 + 0.4 * i, 1.0)
		_volute(Vector2(lerpf(trajets[i].x, trajets[i].y, avance), trajets[i].z), NUAGE_LARGE,
			Color(Color(fiche.get("teinte_ciel", "ffffff")), 0.9 * smoothstep(0, 0.2, avance) * smoothstep(1, 0.8, avance)))
	for fumee: Array in fiche.get("fumees", []):
		var source: Vector3 = fumee[0]
		for i: int in 3:
			var monte := fposmod(_t * 0.07 + i / 3.0 + source.x * 0.013, 1.0)
			_volute(Vector2(source.x + 10 * sin(_t * 0.5 + i * 2), source.y - 62 * monte), source.z * (0.45 + 0.55 * monte),
				Color(Color(fumee[1]), 0.75 * sin(PI * monte)))
	var eclats: Array = fiche.get("eclats", [])
	for i: int in eclats.size():
		_eclat(eclats[i], 10 * maxf(0, sin(_t * 0.9 + i * 1.9)))
	match fiche.vie:
		"abeilles":
			for i: int in 3:
				var tour := _t * (0.34 + 0.07 * i) + i * 2.1
				var centre: Vector2 = [Vector2(150, 236), Vector2(1080, 232), Vector2(880, 270)][i]
				_abeille(centre + Vector2(46 * sin(tour), 20 * sin(tour * 2.0)), signf(cos(tour)))
		"lucioles":
			for i: int in 14:
				var p := Vector2(120 + 78 * i + 26 * sin(_t * 0.31 + i), 210 + 47 * (i * 5 % 7) + 14 * sin(_t * 0.53 + i * 2))
				var force := 0.55 + 0.45 * sin(_t * 1.6 + i * 1.3)
				Lisse.cercle(_vie, p, 11, Color("ffe066", 0.28 * force))
				Lisse.cercle(_vie, p, 4, Color("fff2b0", 0.45 + 0.55 * force))
		"reflets":
			for i: int in 7:
				var large := 15 + 8 * sin(_t * 0.9 + i * 1.4)
				var p: Vector2 = [Vector2(212, 262), Vector2(300, 284), Vector2(392, 258), Vector2(360, 306), Vector2(250, 308),
					Vector2(866, 280), Vector2(850, 306)][i]
				Lisse.ligne(_vie, p - Vector2(large, 0), p + Vector2(large, 0), Color("eafffb", 0.75), 3)
		"chute", "neige":
			for i: int in 14:
				var chute := fposmod(_t * (13 + i % 4 * 3) + i * 97, 460) + 90
				var p := Vector2(fposmod(110 + i * 83 + 30 * sin(_t * 0.6 + i) + _t * 5, 1200), chute)
				var teinte := Color(fiche.teintes[i % 2], minf(1, (560 - chute) / 60))
				if fiche.vie == "neige":
					Lisse.cercle(_vie, p, 3 + i % 3, teinte)
				else:
					Lisse.polygone(_vie, Transform2D(_t * 0.8 + i, p) * Lisse.points_ellipse(Vector2.ZERO, Vector2(7, 4), 12), teinte)
		"bulles":
			for i: int in 7:
				var gonfle := fposmod(_t * (0.16 + 0.02 * (i % 3)) + i * 0.29, 1.0)
				var p: Vector2 = [Vector2(300, 300), Vector2(400, 318), Vector2(500, 306), Vector2(735, 318), Vector2(820, 304),
					Vector2(890, 316), Vector2(640, 322)][i]
				var r := (5 + i % 3 * 2) * sin(PI * gonfle)
				Lisse.cercle(_vie, p - Vector2(0, 8 * gonfle), r + 1, Color("d98a12", 0.9 * sin(PI * gonfle)))
				Lisse.cercle(_vie, p - Vector2(0, 8 * gonfle), r, Color("ffdc4a", sin(PI * gonfle)))
				Lisse.cercle(_vie, p - Vector2(r * 0.35, 8 * gonfle + r * 0.35), r * 0.28, Color("fffbe0", sin(PI * gonfle)))


func _volute(centre: Vector2, large: float, teinte: Color) -> void:
	var cotes := Vector2(large, large * NUAGE.get_height() / NUAGE.get_width())
	_vie.draw_texture_rect(NUAGE, Rect2(centre - cotes / 2, cotes), false, teinte)


func _eclat(centre: Vector2, taille: float) -> void:
	if taille < 1:
		return
	var pointes := PackedVector2Array()
	for i: int in 8:
		pointes.append(centre + Vector2.UP.rotated(i * PI / 4) * taille * (1.0 if i % 2 == 0 else 0.3))
	Lisse.polygone(_vie, pointes, Style.BLANC)


func _abeille(c: Vector2, sens: float) -> void:
	var aile := 5 + 2 * sin(_t * 24)
	for cote: int in [-1, 1]:
		Lisse.ellipse(_vie, c + Vector2(cote * 5, -11), Vector2(5, aile), Style.TRAIT)
		Lisse.ellipse(_vie, c + Vector2(cote * 5, -11), Vector2(3.2, aile - 1.8), Color("dff3ff"))
	Lisse.ellipse(_vie, c, Vector2(13, 10), Style.TRAIT)
	Lisse.ellipse(_vie, c, Vector2(10.6, 7.6), Color("ffc93c"))
	for x: int in [-3, 3]:
		Lisse.ligne(_vie, c + Vector2(x - 2 * sens, -6), c + Vector2(x - 2 * sens, 6), Style.TRAIT, 2.6)
	Lisse.cercle(_vie, c + Vector2(8 * sens, -1), 1.7, Style.TRAIT)
