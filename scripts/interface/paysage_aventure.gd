## Décor d'une carte : son ciel, les nuages qui dérivent, puis le lieu (assets/paysages, dessinés en SVG et rendus par
## outils-art/paysages.py) et quelques motifs vivants au premier plan. Rien n'avance seul : la page Aventure
## appelle `animer`, donc rien ne bouge ni ne se redessine panneau fermé.
extends Control

const Lisse := preload("res://scripts/dessin_lisse.gd")
const Style := preload("res://scripts/interface/style.gd")
const CADRE := Vector2(1200, 602)
const NUAGE := preload("res://assets/paysages/nuage.png")
## Départ, largeur et vitesse (px par seconde) de chaque nuage.
const NUAGES: Array[Vector4] = [Vector4(222, 98, 170, 5), Vector4(619, 55, 125, 3.5), Vector4(934, 174, 158, 4.2)]
const TOUFFES: Array[Vector2] = [Vector2(140, 488), Vector2(330, 540), Vector2(470, 560), Vector2(720, 560),
	Vector2(862, 512), Vector2(1160, 478)]
## image : le fichier ; nuage : sa teinte, vide sous terre ; herbe : ses brins ; vie : le motif animé et ses teintes.
const LIEUX := {
	"CARTE_MINE_MIEL": {"image": "mine_miel", "nuage": "ffffff", "herbe": "46a94c", "vie": "abeilles"},
	"CARTE_FORGE_LUCIOLES": {"image": "forge_lucioles", "nuage": "", "herbe": "8fe3d0", "vie": "lucioles"},
	"CARTE_BAIE_BRIOCHES": {"image": "baie_brioches", "nuage": "ffffff", "herbe": "", "vie": "reflets"},
	"CARTE_PRES_MOCHI": {"image": "pres_mochi", "nuage": "fff4f8", "herbe": "46a94c", "vie": "chute", "teintes": ["ffb7d2", "ffd3e4"]},
	"CARTE_CAVERNE_SUCRE": {"image": "caverne_sucre", "nuage": "", "herbe": "", "vie": "eclats"},
	"CARTE_VERGERS_SUSPENDUS": {"image": "vergers_suspendus", "nuage": "ffffff", "herbe": "3da455", "vie": "chute", "teintes": ["4fc46c", "ffd93d"]},
	"CARTE_MARMITE_NUAGES": {"image": "marmite_nuages", "nuage": "fff0f2", "herbe": "", "vie": "vapeur", "teintes": ["ffffff", "fff0f2"]},
	"CARTE_MOULIN_ROUAGES": {"image": "moulin_rouages", "nuage": "fffaf0", "herbe": "c98a2a", "vie": "chute", "teintes": ["ffc93c", "e79a1c"]},
	"CARTE_VOLCAN_FONDUE": {"image": "volcan_fondue", "nuage": "ffd9cc", "herbe": "", "vie": "vapeur", "teintes": ["ffc93c", "ff8a2e"]},
	"CARTE_PIC_ETOILES": {"image": "pic_etoiles", "nuage": "b9b4f0", "herbe": "", "vie": "neige", "teintes": ["ffffff", "ffffff"]},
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
var _ciel := TextureRect.new()
var _decor := TextureRect.new()
var _nuages: Array[TextureRect] = []
var _vie := Node2D.new()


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
	_poser(_ciel, Rect2(Vector2.ZERO, CADRE))
	for n: Vector4 in NUAGES:
		var nuage := TextureRect.new()
		_poser(nuage, Rect2(n.x, n.y, n.z, n.z * NUAGE.get_height() / NUAGE.get_width()))
		nuage.texture = NUAGE
		_nuages.append(nuage)
	_poser(_decor, Rect2(Vector2.ZERO, CADRE))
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


## Le décor couvre toujours son cadre sans se déformer ; ce qui dépasse en hauteur se perd surtout au sol.
func _adapter() -> void:
	var echelle := maxf(size.x / CADRE.x, size.y / CADRE.y)
	_scene.scale = Vector2.ONE * echelle
	_scene.position = (size - CADRE * echelle) * Vector2(0.5, 0.35)


func ouvrir(cle: String) -> void:
	lieu = cle
	var fiche: Dictionary = LIEUX[cle]
	_ciel.texture = load("res://assets/paysages/%s-ciel.png" % fiche.image)
	_decor.texture = load("res://assets/paysages/%s.png" % fiche.image)
	for nuage: TextureRect in _nuages:
		nuage.visible = fiche.nuage != ""
		if nuage.visible:
			nuage.modulate = Color(fiche.nuage)
	animer(_t)


func animer(temps: float) -> void:
	_t = temps
	for i: int in _nuages.size():
		var n := NUAGES[i]
		_nuages[i].position.x = fposmod(n.x + n.w * _t + n.z, CADRE.x + n.z) - n.z
	_vie.queue_redraw()


func _dessiner_vie() -> void:
	if lieu == "":
		return
	var fiche: Dictionary = LIEUX[lieu]
	if fiche.herbe != "":
		var couleur := Color(fiche.herbe)
		for i: int in TOUFFES.size():
			var vent := 2.4 * sin(_t * 1.3 + i * 1.7)
			for brin: int in [-1, 0, 1]:
				var pied := TOUFFES[i] + Vector2(9 * brin, 0)
				Lisse.ligne(_vie, pied, pied + Vector2(7 * brin + vent, -12 if brin != 0 else -17), couleur, 4)
	match fiche.vie:
		"abeilles":
			for i: int in 3:
				var tour := _t * (0.34 + 0.07 * i) + i * 2.1
				var centre: Vector2 = [Vector2(210, 300), Vector2(1050, 300), Vector2(560, 330)][i]
				_abeille(centre + Vector2(46 * sin(tour), 20 * sin(tour * 2.0)), signf(cos(tour)))
		"lucioles":
			for i: int in 14:
				var p := Vector2(120 + 78 * i + 26 * sin(_t * 0.31 + i), 210 + 47 * (i * 5 % 7) + 14 * sin(_t * 0.53 + i * 2))
				var force := 0.55 + 0.45 * sin(_t * 1.6 + i * 1.3)
				Lisse.cercle(_vie, p, 11, Color("ffe066", 0.28 * force))
				Lisse.cercle(_vie, p, 4, Color("fff2b0", 0.45 + 0.55 * force))
		"reflets":
			for i: int in 7:
				var large := 26 + 12 * sin(_t * 0.9 + i * 1.4)
				var p := Vector2(150 + 150 * i, 286 + 24 * (i * 3 % 5))
				Lisse.ligne(_vie, p - Vector2(large, 0), p + Vector2(large, 0), Color("dcfffa", 0.8), 4)
		"eclats":
			for i: int in 9:
				_eclat([Vector2(300, 250), Vector2(420, 330), Vector2(505, 268), Vector2(690, 240), Vector2(960, 190), Vector2(1035, 250),
					Vector2(1150, 330), Vector2(130, 420), Vector2(850, 300)][i], 9 * maxf(0, sin(_t * 0.9 + i * 1.9)))
		"chute", "neige":
			for i: int in 14:
				var chute := fposmod(_t * (13 + i % 4 * 3) + i * 97, 460) + 90
				var p := Vector2(fposmod(110 + i * 83 + 30 * sin(_t * 0.6 + i) + _t * 5, 1200), chute)
				var teinte := Color(fiche.teintes[i % 2], minf(1, (560 - chute) / 60))
				if fiche.vie == "neige":
					Lisse.cercle(_vie, p, 3 + i % 3, teinte)
				else:
					Lisse.polygone(_vie, Transform2D(_t * 0.8 + i, p) * Lisse.points_ellipse(Vector2.ZERO, Vector2(7, 4), 12), teinte)
		"vapeur":
			for i: int in 6:
				var monte := fposmod(_t * 0.09 + i / 6.0, 1.0)
				var p := Vector2(800 + 46 * sin(i * 2.2) + 14 * sin(_t * 0.8 + i), 178 - 130 * monte)
				Lisse.cercle(_vie, p, (5 + i % 3 * 2) * sin(PI * monte) + 1, Color(fiche.teintes[i % 2], 0.95 * sin(PI * monte)))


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
