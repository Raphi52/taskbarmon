## Décor de la page Adventure. La peinture du panneau reste le plan lointain.
## La géographie est dessinée au changement de carte, seuls les motifs mobiles
## sont retracés sous les socles. Pas d'horloge ni de particules autonomes.
extends Control

const Lisse := preload("res://scripts/dessin_lisse.gd")
const Style := preload("res://scripts/interface/style.gd")
const CADRE := Vector2(1000, 460)
const OR := Color("ffcd55")
const LUMIERE := Color("fff7bc")
const BRONZE := Color("874323")
const MOYEU := Vector2(535, 61)

var ilot := Style.illustration("socle")
var _batiment: Texture2D
var lieu := ""
var _t := 0.0
var _mobile := Node2D.new()
var _brume := GradientTexture2D.new()
var _horizon := GradientTexture2D.new()
var _lueur := GradientTexture2D.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_mobile)
	_mobile.draw.connect(_mouvement)
	_brume.gradient = Gradient.new()
	_brume.fill_to = Vector2.DOWN
	_brume.gradient.offsets = PackedFloat32Array([0.0, 0.47, 1.0])
	_horizon.gradient = Gradient.new()
	_horizon.gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	_horizon.fill_to = Vector2.DOWN
	_lueur.gradient = Gradient.new()
	_lueur.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	_lueur.fill = GradientTexture2D.FILL_RADIAL
	_lueur.fill_from = Vector2(0.5, 0.5)
	_lueur.fill_to = Vector2(0.5, 1)
	resized.connect(_adapter)


func _adapter() -> void:
	_mobile.scale = size / CADRE
	queue_redraw()


func ouvrir(cle: String) -> void:
	lieu = cle
	queue_redraw()
	_mobile.queue_redraw()


func animer(temps: float) -> void:
	_t = temps
	_mobile.queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / CADRE)
	match lieu:
		"CARTE_MINE_MIEL":
			_atmosphere("ff9f3590", "ffd37034", "ce6d0030")
			_alveoles()
			_ile("mine")
		"CARTE_FORGE_LUCIOLES":
			_atmosphere("10163efa", "241648ba", "5924539f")
			for x: int in [30, 421, 633, 970]:
				_lanterne(x, 155 if x < 100 or x > 900 else 57)
			_ile("atelier")
		"CARTE_BAIE_BRIOCHES":
			_atmosphere("329eecf0", "b6faff9d", "57bdbb7a")
			_baie()
		"CARTE_PRES_MOCHI":
			_atmosphere("fc97c4a0", "fff0e960", "a7d95a54")
			_pres()
		"CARTE_CAVERNE_SUCRE":
			_atmosphere("24123cff", "4d2779de", "140d40db")
			_grotte()
		"CARTE_VERGERS_SUSPENDUS":
			# Fenêtre ouverte sur la peinture d'origine, paniers au bout des branches.
			for x: int in [27, 432, 975]:
				_panier(x, 83 if x == 432 else 152)
		"CARTE_MARMITE_NUAGES":
			_atmosphere("576ecbcb", "ffebe5a1", "98abf3d9")
			_nuages()
			_ile("cuisine")
		"CARTE_MOULIN_ROUAGES":
			_atmosphere("d486479b", "fee59d44", "ad582769")
			_ile("ferme")
		"CARTE_VOLCAN_FONDUE":
			_atmosphere("701339f2", "ff9258b8", "691838b9")
			_sommets(true)
		"CARTE_PIC_ETOILES":
			_atmosphere("111746ff", "324fa5ce", "2c3265d7")
			_sommets(false)


func _atmosphere(ciel: String, horizon: String, sol: String) -> void:
	_brume.gradient.colors = PackedColorArray([Color(ciel), Color(horizon), Color(sol)])
	draw_texture_rect(_brume, Rect2(Vector2.ZERO, CADRE), false)


func _halo(plan: CanvasItem, centre: Vector2, rayon: float, couleur: Color) -> void:
	plan.draw_texture_rect(_lueur, Rect2(centre - Vector2.ONE * rayon, Vector2.ONE * rayon * 2), false, couleur)


func _ile(poste: String) -> void:
	_halo(self, MOYEU, 143, Color("fff194ec"))
	draw_texture_rect(ilot, Rect2(448, 79, 174, 45), false)
	_batiment = Style.illustration(poste)
	draw_texture_rect(_batiment, Rect2(478, 0, 114, 114), false)


func _alveoles() -> void:
	# Bords en cire, cellules translucides, perles de miel.
	for bord: int in [0, 1000]:
		var sens := 1 if bord == 0 else -1
		for i: int in 10:
			var x := bord + sens * i * 44
			var y := 25 * maxi(0, 6 - i) + 10 * (i % 2)
			for j: int in 1 + (y / 50):
				var c := Vector2(x, y - 51 * j)
				var forme := Lisse.points_ellipse(c, Vector2.ONE * 29, 6)
				Lisse.polygone(self, forme, Color("ba5413e6"))
				Lisse.polyligne(self, forme, OR, 4, true)
				Lisse.polygone(self, Lisse.points_ellipse(c + Vector2.DOWN * 3, Vector2.ONE * 22, 6), Color("ffaf1aad"))
				Lisse.arc(self, c, 16, 3.8, 4.7, LUMIERE, 2.5)
			if i in [0, 1, 9]:
				var goutte := Vector2(x, y + 44)
				Lisse.rect(self, Rect2(x - 5, y + 23, 10, 23), OR, 4)
				Lisse.cercle(self, goutte, 7, OR)
				Lisse.cercle(self, goutte + Vector2(-2, 1), 2, LUMIERE)


func _lanterne(x: int, y: int) -> void:
	var c := Vector2(x, y)
	Lisse.ligne(self, Vector2(x, 0), c, Color("321f3b"), 5)
	for h: int in range(0, y - 18, 12):
		Lisse.arc(self, Vector2(x, h), 4, 0, TAU, Color("bd7747"), 2)
	_halo(self, c, 90, Color("ff9429a8"))
	Lisse.rect(self, Rect2(c - Vector2(13, 22), Vector2(26, 44)), Color("452232"), 6)
	Lisse.rect(self, Rect2(c - Vector2(10, 15), Vector2(20, 30)), OR, 5)
	Lisse.ellipse(self, c, Vector2(6, 12), LUMIERE)
	for dy: int in [-18, 18]:
		Lisse.ligne(self, c + Vector2(-15, dy), c + Vector2(15, dy), Color("d88135"), 4)


func _baie() -> void:
	# Îles lointaines, hauts-fonds et écume à l'approche du rivage.
	for i: int in 16:
		var c := Vector2(i * 68, 109)
		Lisse.ellipse(self, c, Vector2(67, 20 + 17 * sin(1.7 * i)), Color("458ecaa0"))
	_horizon.gradient.colors = PackedColorArray([Color("ffefbd"), Color("3294c3ed"), Color("4de1d6e0"), Color("fff2ca00")])
	draw_texture_rect(_horizon, Rect2(0, 105, 1000, 232), false)
	for i: int in 90:
		var c := Vector2((i * 181) % 991, 111 + (i * 61) % 177)
		Lisse.ellipse(self, c, Vector2(25 + 19 * sin(i), 1.4), Color("e9ffff68"))
	for i: int in 3:
		var vague := PackedVector2Array()
		for x: int in range(0, 1010, 10):
			vague.append(Vector2(x, 256 + i * 18 + sin(x * 0.034 + i) * 6 + sin(x * 0.012) * 12))
		Lisse.polyligne(self, vague, Color("fff8e83f"), 13)
		Lisse.polyligne(self, vague, Color("fffffed2"), 2.5)
	# Phare rayé de la baie.
	var tour := PackedVector2Array([Vector2(594, 128), Vector2(606, 48), Vector2(631, 48), Vector2(643, 128)])
	Lisse.polygone(self, tour, Color("fff1c8"))
	for i: int in 3:
		var h := 54 + 26 * i
		var d := 13 + 4 * i
		Lisse.polygone(self, PackedVector2Array([Vector2(619 - d, h), Vector2(619 + d, h),
			Vector2(621 + d, h + 13), Vector2(617 - d, h + 13)]), Color("ce5744"))
		Lisse.rect(self, Rect2(613, h + 5, 6, 10), Color("50324b"), 3)
	Lisse.polygone(self, PackedVector2Array([tour[3], tour[2], Vector2(622, 48), Vector2(626, 128)]), Color("53234565"))
	Lisse.polyligne(self, tour, Color("814533"), 2)
	Lisse.rect(self, Rect2(601, 25, 35, 25), Color("433045"), 4)
	Lisse.rect(self, Rect2(606, 29, 25, 16), LUMIERE, 3)
	Lisse.polygone(self, PackedVector2Array([Vector2(596, 26), Vector2(619, 8), Vector2(642, 26)]), Color("bd4535"))
	Lisse.ligne(self, Vector2(595, 48), Vector2(642, 48), Color("553548"), 5)
	Lisse.cercle(self, Vector2(619, 9), 4, OR)
	draw_texture_rect(ilot, Rect2(570, 116, 95, 29), false)


func _pres() -> void:
	# Petites collines de mochi, oreilles de lapin en pâte de riz.
	draw_texture_rect(ilot, Rect2(398, 84, 276, 60), false)
	for i: int in 3:
		var c := MOYEU + Vector2((i - 1) * 62, 31 if i != 1 else 9)
		var pate: Color = [Color("cbe27e"), Color("fff8e6"), Color("ffbfc2")][i]
		for cote: int in [-1, 1]:
			var oreille := c + Vector2(cote * 14, -34)
			Lisse.ellipse(self, oreille, Vector2(9, 23), pate.darkened(0.08))
			Lisse.ellipse(self, oreille, Vector2(5, 16), Color("f29798"))
		Lisse.ellipse(self, c, Vector2(46, 38), pate.darkened(0.18))
		Lisse.ellipse(self, c + Vector2(0, -4), Vector2(45, 34), pate)
		_halo(self, c + Vector2(-14, -17), 32, Color("ffffffa6"))
		Lisse.ellipse(self, c + Vector2(-18, -23), Vector2(7, 3), Color("ffffffc8"))
		for cote: int in [-1, 1]:
			Lisse.cercle(self, c + Vector2(cote * 14, 0), 3.5, BRONZE)
			Lisse.ellipse(self, c + Vector2(cote * 24, 6), Vector2(7, 4), Color("fa9294"))
		Lisse.arc(self, c, 6, 0.3, PI - 0.3, BRONZE, 2)
	for x: int in range(425, 660, 21):
		_fleur(Vector2(x, 115 - 6 * sin(x)), 5)


func _fleur(c: Vector2, r: float) -> void:
	for i: int in 5:
		Lisse.cercle(self, c + Vector2.UP.rotated(i * TAU / 5.0) * r, r * 0.81, Color("fff3f1"))
	Lisse.cercle(self, c, r * 0.7, OR)


func _grotte() -> void:
	for i: int in 21:
		var couleur: Color = [Color("9273ef"), Color("62dbfa"), Color("f194f4")][i % 3]
		_cristal(Vector2(i * 50, -9), 65 + 44 * sin(i * 1.68), couleur)
		if i < 3 or i > 16:
			_cristal(Vector2(i * 50, 468), -87 - 53 * cos(i * 1.68), couleur)


func _cristal(c: Vector2, hauteur: float, couleur: Color) -> void:
	var pointe := c + Vector2(hauteur * 0.12, hauteur)
	var g := pointe + Vector2(-33, -hauteur * 0.35)
	var d := g + Vector2(56, 0)
	var arete := g + Vector2(21, hauteur * 0.1)
	_halo(self, pointe, 80, Color(couleur, 0.55))
	Lisse.polygone(self, PackedVector2Array([c + Vector2(-28, 0), g, pointe, d, c + Vector2(28, 0)]), couleur.darkened(0.48))
	Lisse.polygone(self, PackedVector2Array([c + Vector2(-28, 0), g, arete, c + Vector2(-5, 0)]), couleur)
	Lisse.polygone(self, PackedVector2Array([g, arete, pointe]), couleur.lightened(0.5))
	Lisse.polygone(self, PackedVector2Array([arete, d, pointe]), couleur.darkened(0.15))
	Lisse.polyligne(self, PackedVector2Array([c + Vector2(-5, 0), arete, pointe]), Color("ffffffcc"), 2)


func _panier(x: int, y: int) -> void:
	var c := Vector2(x, y)
	for signe: int in [-1, 1]:
		var bord := c + Vector2(signe * 24, 0)
		Lisse.ligne(self, Vector2(x, -10), bord, BRONZE, 4)
		Lisse.ligne(self, Vector2(x, -10), bord, OR, 1.3)
	for i: int in 4:
		_fruit(self, c + Vector2(12 * i - 18, -5 - (i % 2) * 8))
	for i: int in 4:
		Lisse.rect(self, Rect2(x - 29 + i * 2, y + i * 6, 58 - 4 * i, 7), BRONZE, 3)
		Lisse.rect(self, Rect2(x - 28 + i * 2, y + i * 6, 56 - 4 * i, 4), Color("e79542"), 2)


func _fruit(plan: CanvasItem, c: Vector2) -> void:
	Lisse.cercle(plan, c, 8, Color("af2320"))
	Lisse.cercle(plan, c + Vector2(-1, -2), 6, Color("f45125"))
	Lisse.cercle(plan, c + Vector2(-3, -4), 2, LUMIERE)
	Lisse.ellipse(plan, c + Vector2(4, -8), Vector2(6, 3), Color("92c846"))


func _nuages() -> void:
	for i: int in 2:
		var y := 112 + i * 350
		for x: int in range(-30, 1080, 51):
			var c := Vector2(x, y + 15 * sin(x))
			var r := 45 + 12 * sin(x * 0.3)
			Lisse.cercle(self, c, r, Color("c9c8ee9a"))
			Lisse.cercle(self, c + Vector2(2, -8), r - 2, Color("fff3f0ba"))
			_halo(self, c + Vector2(0, -13), r * 1.4, Color.WHITE)


func _sommets(chaud: bool) -> void:
	var soleil := Vector2(495, 63)
	_halo(self, soleil, 164, Color("ffbf64") if chaud else Color("7699ff"))
	Lisse.cercle(self, soleil, 43, Color("ffd069") if chaud else Color("ffeeb1"))
	if not chaud:
		Lisse.cercle(self, soleil + Vector2(-14, -9), 39, Color("313578"))
	# Deux chaînes en perspective. Les arêtes disparaissent dans la brume
	# au fond de la vallée, avant de rejoindre la prairie peinte.
	var roche := Color("8c384d") if chaud else Color("454390")
	for i: int in 10:
		var sommet := Vector2(108 * i, 113 + 40 * sin(i * 2.45))
		_pic(sommet, roche.lightened(0.28), 0.68, false, not chaud)
	for x: int in [5, 219, 381, 768, 922]:
		_pic(Vector2(x, 125 + 55 * sin(x)), roche, 0.94, false, not chaud)
	_pic(Vector2(568, 63 if chaud else 24), roche.darkened(0.16), 1.23, chaud, not chaud)
	var brume := Color("f39958") if chaud else Color("8ea4e3")
	_horizon.gradient.colors = PackedColorArray([Color(brume, 0), Color(brume, 0.62), brume, Color(brume, 0)])
	draw_texture_rect(_horizon, Rect2(0, 142, 1000, 217), false)
	for i: int in 24:
		_halo(self, Vector2(i * 44, 278 + 14 * sin(i)), 73, Color(brume, 0.57))


func _pic(c: Vector2, couleur: Color, taille: float, cratere: bool, glace: bool) -> void:
	var pied := 296 - c.y
	var face := Vector2(-152 * taille, pied)
	var dos := Vector2(187 * taille, pied)
	var crete := Vector2(-26 if cratere else -1, 0)
	var haut := Vector2(-crete.x, 0)
	var pli := Vector2(-26, pied * 0.54)
	draw_set_transform(c * (size / CADRE), 0, size / CADRE)
	Lisse.polygone(self, PackedVector2Array([face, crete, haut, dos]), Color(couleur, 0.89))
	Lisse.polygone(self, PackedVector2Array([Vector2.ZERO, haut, dos, Vector2(24, pied), pli]), couleur.darkened(0.21))
	Lisse.polygone(self, PackedVector2Array([face, crete, pli * 0.59, face * 0.78]), Color("ffebce35"))
	Lisse.polygone(self, PackedVector2Array([haut, dos * 0.84, dos * 0.48 - Vector2(24, 0)]), Color("17184744"))
	Lisse.polygone(self, PackedVector2Array([pli, Vector2(24, pied), Vector2(-74, pied)]), Color("19103547"))
	if glace or cratere:
		var bord := Color("ffb735") if cratere else Color("aedaff")
		var g := crete.lerp(face, 0.32)
		var d := haut.lerp(dos, 0.25)
		# Les découpes suivent les deux pentes, même pour les pics étroits
		# à l'horizon. Un contour croisé ne peut pas être triangulé.
		var dent := Vector2(-5, pied * 0.30)
		Lisse.polygone(self, PackedVector2Array([g, crete, haut, d, Vector2(d.x * 0.32, d.y * 0.66),
			dent, Vector2(g.x * 0.35, g.y * 0.59)]), bord)
		Lisse.polygone(self, PackedVector2Array([g, crete, haut, dent * 0.39]), Color("fff7dca8"))
	if cratere:
		for j: int in 5:
			var p := Vector2(-34 + 17 * j, 15)
			var q := p + Vector2(0, 46 + cos(j * 3.7) * 31)
			Lisse.ligne(self, p, q, Color("ffb735"), 13)
			Lisse.cercle(self, q, 6.5, Color("ffb735"))
			Lisse.ligne(self, p, q - Vector2(0, 2), LUMIERE, 2)
		_halo(self, Vector2.ZERO, 84, Color("ff9735"))
		Lisse.ellipse(self, Vector2.ZERO, Vector2(27, 7), LUMIERE)
	draw_set_transform(Vector2.ZERO, 0, size / CADRE)


func _mouvement() -> void:
	match lieu:
		"CARTE_MINE_MIEL":
			for i: int in 6:
				var x := fposmod(_t * (26 + i * 6) + 171 * i, 1060) - 30
				_abeille(Vector2(x, 95 + sin(i * 2.0) * 46 + sin(_t * 2.6 + i) * 14), 0.6 + (i % 3) * 0.28)
		"CARTE_FORGE_LUCIOLES", "CARTE_CAVERNE_SUCRE", "CARTE_PIC_ETOILES":
			_lumieres()
		"CARTE_BAIE_BRIOCHES":
			_voilier()
		"CARTE_PRES_MOCHI", "CARTE_VERGERS_SUSPENDUS":
			for i: int in 17:
				var y := fposmod(i * 91 + _t * (17 + i % 4 * 5), 500) - 20
				var c := Vector2(fposmod(67 * i + y * 0.55 + 12 * sin(y * 0.06), 1000), y)
				if lieu == "CARTE_VERGERS_SUSPENDUS" and i % 5 == 0:
					_fruit(_mobile, c)
				else:
					var petale := Color("ffbfd6") if lieu == "CARTE_PRES_MOCHI" else Color("ffba2f")
					Lisse.ellipse(_mobile, c, Vector2(6 + 2 * cos(_t + i), 3 + 2 * sin(_t * 3 + i)), petale)
		"CARTE_MARMITE_NUAGES", "CARTE_VOLCAN_FONDUE":
			_vapeur()
		"CARTE_MOULIN_ROUAGES":
			_moulin()


func _abeille(c: Vector2, echelle: float) -> void:
	_mobile.draw_set_transform(c, 0.15 * sin(_t * 4 + c.x * 0.02), Vector2.ONE * echelle)
	Lisse.ellipse(_mobile, Vector2.ZERO, Vector2(12, 9), Color("622e1c"))
	Lisse.ellipse(_mobile, Vector2(2, 0), Vector2(9, 7), OR)
	Lisse.ellipse(_mobile, Vector2(-4, 0), Vector2(2.5, 7), BRONZE)
	Lisse.cercle(_mobile, Vector2(6, -1), 1.8, Style.CONTOUR)
	for s: int in [-1, 1]:
		Lisse.ellipse(_mobile, Vector2(5 * s - 2, -8), Vector2(5, 7 + sin(_t * 20) * 3), Color("efffffda"))
	_mobile.draw_set_transform(Vector2.ZERO)


func _lumieres() -> void:
	var forge := lieu == "CARTE_FORGE_LUCIOLES"
	var nuit := lieu == "CARTE_PIC_ETOILES"
	var teinte := Color("dcff67") if forge else Color("b4fcff")
	for i: int in 42:
		var t := _t * (0.7 + 0.26 * (i % 6)) + i * 2.3
		var c := Vector2((i * 131) % 991, (i * 73) % (154 if nuit else 440))
		if forge:
			c += Vector2(sin(t), cos(t * 0.5)) * 18
		var r := 1.6 + 1.4 * sin(t)
		_halo(_mobile, c, 6 * r, Color(teinte, 0.56))
		Lisse.cercle(_mobile, c, r, LUMIERE)
		if not forge and i % 3 == 0:
			Lisse.ligne(_mobile, c - Vector2.UP * r * 3, c + Vector2.UP * r * 3, Color.WHITE, 1.4)
			Lisse.ligne(_mobile, c - Vector2.RIGHT * r * 2, c + Vector2.RIGHT * r * 2, Color.WHITE, 1.4)
	if nuit:
		var passage := fposmod(_t * 0.23 + 0.37, 1.0)
		var pointe := Vector2(820 - 600 * passage, -36 + 207 * passage)
		Lisse.ligne(_mobile, pointe, pointe + Vector2(76, -26), Color("fffddb99"), 2)
		_halo(_mobile, pointe, 17, LUMIERE)


func _voilier() -> void:
	_halo(_mobile, Vector2(618, 37), 39 + 15 * cos(_t * 1.4), Color("fff7bcac"))
	var c := Vector2(480 + sin(0.44 * _t) * 34, 121 + 3 * sin(_t * 2))
	_mobile.draw_set_transform(c, 0.06 * sin(_t * 2.0))
	Lisse.ligne(_mobile, Vector2.ZERO, Vector2(0, -89), BRONZE, 4)
	Lisse.polygone(_mobile, PackedVector2Array([Vector2(0, -89), Vector2(27, -86), Vector2(0, -78)]), Color("e8544a"))
	Lisse.polygone(_mobile, PackedVector2Array([Vector2(-56, -10), Vector2(-8, -79), Vector2(-8, -16)]), LUMIERE)
	Lisse.polygone(_mobile, PackedVector2Array([Vector2(7, -15), Vector2(7, -66), Vector2(45, -15)]), Color("ff8b54"))
	Lisse.polygone(_mobile, PackedVector2Array([Vector2(-62, -6), Vector2(58, -6),
		Vector2(41, 12), Vector2(-43, 12)]), BRONZE)
	Lisse.ligne(_mobile, Vector2(-61, -5), Vector2(58, -5), OR, 4)
	for x: int in range(-36, 44, 15):
		Lisse.cercle(_mobile, Vector2(x, 3), 2.5, OR)
	_mobile.draw_set_transform(Vector2.ZERO)
	for i: int in 30:
		var x := i * 89 % 985 + sin(_t + i) * 9
		var y := 123 + i * 61 % 164
		Lisse.ellipse(_mobile, Vector2(x, y), Vector2(13 + 6 * cos(_t + i), 1.8), Color("fffbd299"))


func _vapeur() -> void:
	var chaud := lieu == "CARTE_VOLCAN_FONDUE"
	for i: int in 16:
		var t := fposmod(0.46 * _t + i * 0.29, 1)
		var x := (568 if chaud else 535) + sin(i * 1.9) * (15 + 44 * t)
		var c := Vector2(x, 57 - 69 * t)
		var r := 4 + 12 * t
		var couleur := OR if chaud else Color.WHITE
		Lisse.cercle(_mobile, c, r, Color(couleur, (1 - t) * 0.73))
		Lisse.arc(_mobile, c, r, 3.2, 4.7, Color(Color.WHITE, 1 - t), 2)
	if not chaud:
		for i: int in 12:
			var x := fposmod(i * 267 + _t * (12 + 6 * (i % 2)), 1160) - 80
			var y := 114 + 271 * (i % 2) + sin(i + _t) * 14
			Lisse.ellipse(_mobile, Vector2(x, y), Vector2(82, 19), Color("fffdf05e"))


func _moulin() -> void:
	for i: int in 4:
		_mobile.draw_set_transform(MOYEU, i * PI * 0.5 + _t * 0.72, Vector2.ONE * 0.74)
		Lisse.rect(_mobile, Rect2(6, -2, 72, 5), BRONZE, 2)
		Lisse.rect(_mobile, Rect2(21, -19, 57, 19), Color("884433"), 3)
		Lisse.rect(_mobile, Rect2(23, -17, 53, 15), LUMIERE, 2)
		for j: int in 4:
			Lisse.ligne(_mobile, Vector2(32 + j * 12, -16), Vector2(32 + j * 12, -3), Color("d99047"), 2)
	for c: Vector2 in [Vector2(35, 136), Vector2(964, 129), MOYEU]:
		var cote := 0.38 if c == MOYEU else 1.0
		_mobile.draw_set_transform(c, -0.5 * _t, Vector2.ONE * cote)
		for i: int in 12:
			var axe := Vector2.RIGHT.rotated(i * PI / 6.0)
			Lisse.ligne(_mobile, axe * 25, axe * 43, BRONZE, 13)
			Lisse.ligne(_mobile, axe * 25, axe * 41, OR, 9)
		Lisse.cercle(_mobile, Vector2.ZERO, 34, BRONZE)
		Lisse.arc(_mobile, Vector2.ZERO, 25, 0, TAU, OR, 9, 40)
		Lisse.cercle(_mobile, Vector2.ZERO, 10, OR)
