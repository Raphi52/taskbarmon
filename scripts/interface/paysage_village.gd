## La ville illustrée (assets/village/, faite par outils-art/village.py) : bâtiments, ouvriers et couveuse posés sur le
## fond que fiche_mon.gd peint sur tout le panneau. Chaque bâtiment change d'apparence aux niveaux 4 et 8.
## Panneau ouvert seulement : ailes, roue, fumée, eau, lumières et Mons en chemin. Les images se relâchent page cachée.
extends Control

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Decoration := preload("res://scripts/jeu/decoration_village.gd")
const Lueur := preload("res://scripts/interface/lueur.gd")
## Taille de cette zone et son coin dans le panneau : les places pavées et la rivière tombent sur le fond.
const FORMAT := Vector2(844, 322)
const COIN := Vector2(342, 80)
# Milieu du bord avant de chaque place pavée, et côté du carré qui porte le bâtiment.
const PIED := {"mine": Vector2(289, 187), "ferme": Vector2(495, 193),
	"atelier": Vector2(96, 268), "cuisine": Vector2(722, 268)}
const COTE := {"mine": 186, "ferme": 190, "atelier": 190, "cuisine": 190}
const DEMI := 96
const ENSEIGNE := 46
const PUCE := 28
const HAUTEUR_OUVRIER := 56.0
## Milieu du bord avant de la place de la couveuse, et largeur d'un nid.
const COUVEUSE := Vector2(297, 316)
const NID := 76
## Le trait commun à tous les dessins (art/direction-artistique.md).
const TRAIT := Style.TRAIT
## Les dessins ne changent pas plus souvent que cela, même quand le panneau tourne plus vite.
const CADENCE := 1.0 / 30.0
const DUREE_FETE := 1.2

## Deux coulées, de part et d'autre du pont : du haut vers le bas.
const COURANTS: Array = [
	[Vector2(636, 128), Vector2(632, 170), Vector2(622, 192), Vector2(604, 208)],
	[Vector2(574, 252), Vector2(560, 282), Vector2(532, 306), Vector2(512, 340)]]
const CASCADE := Vector2(632, 172)
## Les réverbères peints sur le fond.
const REVERBERES: Array[Vector2] = [Vector2(214, 129), Vector2(363, 129), Vector2(431, 136), Vector2(566, 139),
	Vector2(12, 200), Vector2(184, 203), Vector2(531, 213), Vector2(610, 216), Vector2(637, 206), Vector2(804, 207),
	Vector2(233, 272), Vector2(365, 276)]
## Où chaque ouvrier porte sa récolte, sans jamais passer derrière une pancarte : ceux du fond descendent au carrefour
## entre les deux leurs, ceux de devant s'arrêtent au bord du pont ou de la place.
const TRAJETS := {"mine": [Vector2(391, 186), Vector2(391, 244)], "ferme": [Vector2(391, 190), Vector2(391, 252)],
	"atelier": [Vector2(188, 250)], "cuisine": [Vector2(626, 246), Vector2(602, 238)]}
const VITESSE := 34.0
const HALTE := 1.6
## Toutes les tournées durent autant : parties décalées, la mine et la ferme ne se croisent jamais au carrefour. À
## l'ouverture de la page, chacun est à son poste.
const TOURNEE := 30.0
const DEPARTS := {"mine": 10.0, "ferme": -5.0, "atelier": 5.0, "cuisine": 0.0}

## Ce qui vit sur chaque apparence, en part du carré : axe et taille des pièces qui tournent, sorties de fumée, lueurs
## (centre puis rayon). Repères lus sur les images de assets/village/.
const VIE := {
	"mine": [
		{"lueurs": [Vector3(0.286, 0.75, 0.07)]},
		{"lueurs": [Vector3(0.508, 0.54, 0.09), Vector3(0.583, 0.22, 0.12)]},
		{"lueurs": [Vector3(0.5, 0.53, 0.08), Vector3(0.592, 0.14, 0.14), Vector3(0.14, 0.7, 0.1), Vector3(0.75, 0.68, 0.09)]}],
	"ferme": [
		{"ailes": Vector3(0.5, 0.644, 0.5), "lueurs": [Vector3(0.647, 0.756, 0.06)]},
		{"ailes": Vector3(0.561, 0.406, 0.54), "lueurs": [Vector3(0.556, 0.514, 0.07), Vector3(0.314, 0.685, 0.07)]},
		{"ailes": Vector3(0.5, 0.392, 0.56), "lueurs": [Vector3(0.5, 0.503, 0.07), Vector3(0.275, 0.685, 0.07), Vector3(0.725, 0.685, 0.07)]}],
	"atelier": [
		{"roue": Vector3(0.342, 0.644, 0.2), "fumee": Vector2(0.639, 0.40), "lueurs": [Vector3(0.63, 0.764, 0.13)]},
		{"roue": Vector3(0.317, 0.736, 0.27), "fumee": Vector2(0.689, 0.311), "lueurs": [Vector3(0.672, 0.75, 0.14)]},
		{"roue": Vector3(0.386, 0.444, 0.3), "fumee": Vector2(0.647, 0.085), "lueurs": [Vector3(0.583, 0.7, 0.15), Vector3(0.28, 0.67, 0.08), Vector3(0.83, 0.36, 0.05)]}],
	"cuisine": [
		{"fumee": Vector2(0.494, 0.66), "lueurs": [Vector3(0.494, 0.84, 0.1)]},
		{"fumee": Vector2(0.503, 0.32), "lueurs": [Vector3(0.60, 0.71, 0.08)]},
		{"fumee": Vector2(0.508, 0.34), "lueurs": [Vector3(0.5, 0.69, 0.1), Vector3(0.28, 0.68, 0.06), Vector3(0.73, 0.68, 0.06)]}]}

var _cibles := {}
var _equipes := {}
var _paliers := {}
var couveuse := Button.new()
var marche := Button.new()
var _oeufs: Array[float] = []
var _nid: Texture2D
var _coquille: Texture2D
var _ailes: Texture2D
var _roue: Texture2D
var _lueur: Texture2D
var _doree := false
var _plaque := Panel.new()
## Le dessous porte l'eau, les réverbères et la marque au sol, le dessus la fumée, la fête et la flèche de la destination.
var _dessous := Control.new()
var _dessus := Control.new()
var _temps := 0.0
var _retard := 0.0
var _destination := ""
var _refusee := false
## Bâtiment qui vient d'être amélioré, et depuis combien de secondes.
var _fete := ""
var _age_fete := 0.0
## Secondes écoulées dans la tournée de chaque poste, et rang de l'ouvrier dehors.
var _tournees := {}
## Le Mon dont le menu est ouvert : il s'arrête où il est. 0 : aucun.
var attendu := 0
## Un Mon est tenu à la souris : chaque bâtiment montre où le lâcher.
var depot := false:
	set(valeur):
		depot = valeur
		_dessous.queue_redraw()

static var _liseret: WeakRef


class Ouvrier extends Portrait:
	var choisi := false
	var prise := Prise.new()
	var _lueur := Lueur.new()

	func _init() -> void:
		super._init()
		add_child(_lueur)
		prise.mouse_entered.connect(eclairer)
		prise.mouse_exited.connect(eclairer)
		add_child(prise)

	func _ready() -> void:
		super._ready()
		_reste_travail = INF
		process_mode = PROCESS_MODE_DISABLED

	func travailler(delta: float) -> void:
		_direction = 1.0
		_travailler(delta * 0.55)
		_redessiner(delta)

	## Le Mon choisi garde son contour jaune, celui sous la souris l'essaie en blanc.
	func eclairer() -> void:
		_lueur.visible = texture != null and (choisi or prise.is_hovered())
		_lueur.vive = choisi

	## En chemin : le pas du Mon de la bande, tourné vers là où il va. `sens` nul, il souffle.
	func cheminer(delta: float, sens: float) -> void:
		if sens != 0.0:
			_direction = signf(sens)
			_phase += delta * PAS_PAR_SECONDE * PI
		var appui := absf(sin(_phase)) if sens != 0.0 else 0.0
		_saut = appui * HAUTEUR_REBOND
		_etirement = Vector2(1.0 + 0.06 * (1.0 - appui), 0.94 + 0.1 * appui)
		_redessiner(delta)

	func _redessiner(delta: float) -> void:
		queue_redraw()
		if _lueur.visible:
			_lueur.suivre(self, delta)

	func _draw() -> void:
		if choisi:
			Lisse.ellipse(self, Vector2.ZERO, Vector2(20, 5), TRAIT)
			Lisse.ellipse(self, Vector2.ZERO, Vector2(18.5, 3.7), Style.JAUNE)
		super._draw()
		if choisi:
			var fleche := PackedVector2Array([Vector2(-6, -48), Vector2(6, -48), Vector2(0, -41)])
			Lisse.polygone(self, fleche, Style.JAUNE)
			Lisse.polyligne(self, fleche, TRAIT, 1.6, true)


## La surface d'un ouvrier sous la souris : elle passe devant son bâtiment, qui garde le reste de la façade.
class Prise extends Control:
	signal choisie

	var _dessous := false

	func _init() -> void:
		# Le portrait est figé par le moteur ; sans cela, sa surface ne recevrait aucun clic.
		process_mode = PROCESS_MODE_PAUSABLE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		size = Vector2(Portrait.HAUTEUR_IMAGE * 0.84, Portrait.HAUTEUR_IMAGE + 4)
		position = Vector2(-size.x * 0.5, -Portrait.HAUTEUR_IMAGE)
		mouse_entered.connect(func() -> void: _dessous = true)
		mouse_exited.connect(func() -> void: _dessous = false)

	func is_hovered() -> bool:
		return _dessous

	## Au relâchement : un appui qui part en glissade déplace le Mon au lieu d'ouvrir son menu.
	func _gui_input(evt: InputEvent) -> void:
		var clic := evt as InputEventMouseButton
		if clic != null and clic.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if not clic.pressed and Rect2(Vector2.ZERO, size).has_point(clic.position):
				choisie.emit()


## Pancarte de bois cerclée de noir. Choisie, sa planche passe au jaune.
class Pancarte extends Panel:
	var choisie := false:
		set(valeur):
			choisie = valeur
			queue_redraw()
	var survolee := false:
		set(valeur):
			survolee = valeur
			queue_redraw()

	func _init() -> void:
		show_behind_parent = true
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	func _draw() -> void:
		var cadre := Rect2(Vector2.ZERO, size)
		Lisse.rect(self, cadre, TRAIT, 13)
		Lisse.rect(self, cadre.grow(-2), Style.BOIS_OMBRE if not choisie else Color("d99a00"), 11)
		Lisse.rect(self, Rect2(cadre.position + Vector2(2, 2), cadre.size - Vector2(4, 6)), Style.JAUNE if choisie else Style.BOIS, 11)
		Lisse.rect(self, cadre.grow(-5.5), Style.BLANC if survolee or choisie else Color("fff6e3"), 8)


## Le contour plein d'un dessin, un peu plus grand que lui : bâtiment choisi ou survolé.
static func _materiau_liseret() -> ShaderMaterial:
	var garde: ShaderMaterial = _liseret.get_ref() if _liseret != null else null
	if garde == null:
		garde = ShaderMaterial.new()
		garde.shader = Shader.new()
		garde.shader.code = """
shader_type canvas_item;
const float MARGE = 1.08;
uniform float largeur = 0.021;
varying vec4 teinte;
void vertex() { teinte = COLOR; }
void fragment() {
	vec2 centre = (UV - 0.5) * MARGE + 0.5;
	float bord = 0.0;
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * 0.3926991;
		vec2 p = centre + vec2(cos(angle), sin(angle)) * largeur;
		vec2 dedans = step(vec2(0.0), p) * step(p, vec2(1.0));
		bord = max(bord, textureLod(TEXTURE, p, 1.0).a * dedans.x * dedans.y);
	}
	COLOR = vec4(teinte.rgb, bord);
}
"""
		_liseret = weakref(garde)
	return garde


static func _creer_lueur() -> Texture2D:
	var halo := GradientTexture2D.new()
	halo.width = 64
	halo.height = 64
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	return halo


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
	_doree = doree
	_oeufs = oeufs
	couveuse.text = legende
	_charger()
	_placer_couveuse()
	couveuse.queue_redraw()


## Les images ne restent en mémoire que page affichée.
func _charger() -> void:
	if not is_visible_in_tree():
		_nid = null
		_coquille = null
		_ailes = null
		_roue = null
		_lueur = null
		for id: String in _cibles:
			_facade(id).texture = null
			(_facade(id).get_node("Liseret") as TextureRect).texture = null
		return
	_nid = Decoration.image("couveuse-doree" if _doree else "couveuse")
	_coquille = Style.illustration("oeuf")
	_ailes = Decoration.image("ailes")
	_roue = Decoration.image("roue")
	if _lueur == null:
		_lueur = _creer_lueur()
	for id: String in _cibles:
		var vue := Decoration.batiment(id, _paliers[id])
		_facade(id).texture = vue
		(_facade(id).get_node("Liseret") as TextureRect).texture = vue


func _facade(id: String) -> TextureRect:
	return _cibles[id].get_node("Facade") as TextureRect


func _placer_couveuse() -> void:
	var nids := NID * maxi(1, _oeufs.size())
	var haut := NID * 0.765
	var vide := couveuse.get_theme_stylebox("normal") as StyleBoxEmpty
	vide.content_margin_left = nids + 14
	vide.content_margin_right = 12
	couveuse.size = Vector2(couveuse.get_combined_minimum_size().x, haut)
	couveuse.position = COUVEUSE - Vector2(nids * 0.5, haut)
	# Les caractères chinois sont plus hauts : la plaque suit son texte.
	var hauteur := maxf(34, couveuse.get_combined_minimum_size().y + 12)
	_plaque.position = Vector2(nids + 2, (haut - hauteur) * 0.5).round()
	_plaque.size = Vector2(couveuse.size.x - nids - 2, hauteur)
	marche.reset_size()
	marche.position = couveuse.position + Vector2(couveuse.size.x + 6, (haut - marche.size.y) * 0.5).round()


func _peindre_couveuse() -> void:
	if _nid == null:
		return
	var eclat := Color(1.13, 1.13, 1.13) if couveuse.is_hovered() or couveuse.has_focus() else Color.WHITE
	var taille := _nid.get_size()
	var haut := NID * taille.y / taille.x
	# Le bord avant du nid repasse devant la coquille.
	var bord := 0.4
	for i: int in _oeufs.size():
		var cadre := Rect2(i * NID, couveuse.size.y - haut, NID, haut)
		couveuse.draw_texture_rect(_nid, cadre, false, eclat)
		if _oeufs[i] < 0.0:
			continue
		var oeuf := NID * 0.56
		# La coquille s'agite à l'approche de l'éclosion.
		var penche := sin(_temps * 14.0 + i) * maxf(0.0, _oeufs[i] - 0.75) * 0.3
		couveuse.draw_set_transform(cadre.position + Vector2(NID * 0.5, haut * 0.56), penche)
		couveuse.draw_texture_rect(_coquille, Rect2(-oeuf * 0.5, -oeuf, oeuf, oeuf), false, eclat)
		couveuse.draw_set_transform_matrix(Transform2D.IDENTITY)
		couveuse.draw_texture_rect_region(_nid, Rect2(cadre.position + Vector2(0, haut * bord), Vector2(NID, haut * (1 - bord))),
			Rect2(0, taille.y * bord, taille.x, taille.y * (1 - bord)), eclat)


func _animer() -> void:
	var visible_ici := is_visible_in_tree()
	set_process(visible_ici)
	if not visible_ici:
		_fete = ""
	_charger()


func _process(delta: float) -> void:
	_retard += delta
	if _retard < CADENCE:
		return
	delta = _retard
	_retard = 0.0
	_temps += delta
	for id: String in _equipes:
		_faire_tourner(id, delta)
		_vie(id).queue_redraw()
	if _fete != "":
		_age_fete += delta
		_rebondir()
	if _oeufs.any(func(avance: float) -> bool: return avance > 0.75):
		couveuse.queue_redraw()
	_dessous.queue_redraw()
	_dessus.queue_redraw()


## À tour de rôle, un ouvrier porte sa récolte au bout de son chemin puis revient ; les autres restent à leur poste.
func _faire_tourner(id: String, delta: float) -> void:
	var mons := (_equipes[id] as Node2D).get_children()
	if mons.is_empty():
		return
	var tournee: Dictionary = _tournees[id]
	var trajet := _trajet(id, tournee.rang % mons.size())
	var longueur := 0.0
	for i: int in trajet.size() - 1:
		longueur += trajet[i].distance_to(trajet[i + 1])
	var aller := longueur / VITESSE
	var repos := TOURNEE - 2 * aller - HALTE
	var attend: bool = (mons[tournee.rang % mons.size()] as Ouvrier).uid == attendu and tournee.age + delta > repos
	if not attend:
		tournee.age += delta
	if tournee.age >= TOURNEE:
		tournee.age -= TOURNEE
		tournee.rang = (tournee.rang + 1) % mons.size()
	for i: int in mons.size():
		var mon := mons[i] as Ouvrier
		if i != tournee.rang % mons.size() or tournee.age <= repos:
			mon.position = _place(id, i)
			mon.travailler(delta)
			continue
		var t: float = tournee.age - repos
		var pose := t > aller and t < aller + HALTE
		var parcouru := minf(t, aller) if t < aller + HALTE else maxf(0.0, 2 * aller + HALTE - t)
		var point := _sur(trajet, parcouru * VITESSE)
		var suite := _sur(trajet, parcouru * VITESSE + (1.0 if t < aller else -1.0))
		mon.position = point - (_equipes[id] as Node2D).position - _cibles[id].position
		mon.cheminer(delta, 0.0 if pose or attend else suite.x - point.x)


## Dans le repère de la scène : la place de l'ouvrier, puis les dalles.
func _trajet(id: String, rang: int) -> Array[Vector2]:
	var points: Array[Vector2] = [_place(id, rang) + (_equipes[id] as Node2D).position + _cibles[id].position]
	for point: Vector2 in TRAJETS[id]:
		points.append(point)
	return points


static func _sur(trajet: Array[Vector2], distance: float) -> Vector2:
	for i: int in trajet.size() - 1:
		var pas := trajet[i].distance_to(trajet[i + 1])
		if distance <= pas:
			return trajet[i].lerp(trajet[i + 1], distance / maxf(pas, 0.01))
		distance -= pas
	return trajet[-1]


func ajouter(id: String, bouton: Button, taux: Label, equipe: Node2D) -> void:
	_cibles[id] = bouton
	_equipes[id] = equipe
	_paliers[id] = 1
	_tournees[id] = {"age": DEPARTS[id], "rang": 0}
	add_child(bouton)
	# Les deux bâtiments du fond après ceux de devant : leurs Mons au carrefour passent devant.
	move_child(bouton, couveuse.get_index() if id in ["mine", "ferme"] else _dessous.get_index() + 1)
	Style.bouton_secondaire(bouton, 16)
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var vide := StyleBoxEmpty.new()
	vide.content_margin_bottom = 21
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		bouton.add_theme_stylebox_override(etat, vide)
	var vue := TextureRect.new()
	vue.name = "Facade"
	# Le bouton n'écrit que son nom : ses dessins passent dessous, dans l'ordre bâtiment, ouvriers, pancarte.
	vue.show_behind_parent = true
	bouton.add_child(vue)
	var liseret := TextureRect.new()
	liseret.name = "Liseret"
	liseret.show_behind_parent = true
	liseret.material = _materiau_liseret()
	liseret.hide()
	vue.add_child(liseret)
	for dessin: TextureRect in [vue, liseret]:
		dessin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dessin.stretch_mode = TextureRect.STRETCH_SCALE
		dessin.mouse_filter = MOUSE_FILTER_IGNORE
	var vie := Control.new()
	vie.name = "Vie"
	vie.mouse_filter = MOUSE_FILTER_IGNORE
	vie.draw.connect(_peindre_vie.bind(id))
	vue.add_child(vie)
	equipe.show_behind_parent = true
	bouton.add_child(equipe)
	var plaque := Pancarte.new()
	plaque.name = "Enseigne"
	bouton.add_child(plaque)
	var puce := Style.Puce.new(id, PUCE)
	puce.position = Vector2(9, (ENSEIGNE - PUCE) * 0.5)
	plaque.add_child(puce)
	var niveau := Label.new()
	niveau.name = "Niveau"
	niveau.mouse_filter = MOUSE_FILTER_IGNORE
	niveau.add_theme_font_size_override("font_size", 12)
	niveau.add_theme_font_override("font", Style.fonte(800))
	niveau.add_theme_color_override("font_color", Style.ENCRE)
	niveau.add_theme_stylebox_override("normal", Style.boite(Style.JAUNE, Color.TRANSPARENT, 0, 8, 6, 0))
	plaque.add_child(niveau)
	taux.mouse_filter = MOUSE_FILTER_IGNORE
	taux.add_theme_font_size_override("font_size", 13)
	taux.add_theme_font_override("font", Style.fonte(800))
	bouton.add_child(taux)
	taux.set_anchors_preset(PRESET_BOTTOM_WIDE)
	taux.offset_top = -26


func _vie(id: String) -> Control:
	return _facade(id).get_node("Vie") as Control


## Le niveau s'écrit sur la pancarte et choisit l'apparence : 1 à 3, 4 à 7, 8 à 10.
func montrer_niveau(id: String, niveau: int) -> void:
	(_cibles[id].get_node("Enseigne/Niveau") as Label).text = Langues.texte("FICHE_NIVEAU", [niveau])
	var palier := Decoration.palier(niveau)
	if _paliers[id] != palier:
		_paliers[id] = palier
		_charger()
		_vie(id).queue_redraw()


func souligner(id: String, selection: bool, survole: bool, taux: Label) -> void:
	var bouton: Button = _cibles[id]
	var plaque := bouton.get_node("Enseigne") as Pancarte
	var niveau := plaque.get_node("Niveau") as Label
	var texte := bouton.get_theme_font("font").get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var gauche := PUCE + 15
	niveau.reset_size()
	var largeur := ceilf(maxf(116, maxf(texte + 7 + niveau.size.x, taux.get_combined_minimum_size().x) + gauche + 12))
	plaque.position = Vector2(roundf(DEMI - largeur / 2), bouton.size.y - ENSEIGNE)
	plaque.size = Vector2(largeur, ENSEIGNE)
	plaque.choisie = selection
	plaque.survolee = survole
	niveau.position = Vector2(ceilf(gauche + texte + 7), 6)
	var vide := bouton.get_theme_stylebox("normal") as StyleBoxEmpty
	vide.content_margin_left = plaque.position.x + gauche
	vide.content_margin_right = 0
	taux.offset_left = vide.content_margin_left
	taux.offset_right = 0
	var vue := _facade(id)
	if _fete != id:
		vue.modulate = Color(1.1, 1.1, 1.1) if survole else Color.WHITE
	# Choisi : cerné de jaune. Sous la souris : cerné de blanc, plus clair et un peu plus grand.
	vue.scale = Vector2.ONE * (1.03 if survole else 1.0)
	var liseret := vue.get_node("Liseret") as TextureRect
	liseret.visible = selection or survole
	liseret.self_modulate = Color.WHITE if survole else Style.JAUNE


## La destination visée par la souris ou le clavier, marquée au sol et par une flèche ; `refus` : le Mon n'y entrera pas.
func viser(id: String, refus: bool) -> void:
	_destination = id if _cibles.has(id) else ""
	_refusee = refus
	_dessous.queue_redraw()
	_dessus.queue_redraw()


## Le dessin de ce Mon sur les lieux de son travail, null s'il est ailleurs.
func ouvrier(uid: int) -> Ouvrier:
	for equipe: Node2D in _equipes.values():
		for mon: Ouvrier in equipe.get_children():
			if mon.uid == uid:
				return mon
	return null


## L'ouvrier sous ce point de la fenêtre, null s'il n'y en a pas.
func sous(point: Vector2) -> Ouvrier:
	for equipe: Node2D in _equipes.values():
		for mon: Ouvrier in equipe.get_children():
			if mon.prise.get_global_rect().has_point(point):
				return mon
	return null


## Le bâtiment amélioré rebondit sous une pluie d'étoiles.
func feter(id: String) -> void:
	_fete = id
	_age_fete = 0.0


func _rebondir() -> void:
	var vue := _facade(_fete)
	var t := _age_fete / DUREE_FETE
	if t >= 1.0:
		_fete = ""
		vue.scale = Vector2.ONE
		vue.modulate = Color.WHITE
		return
	var elan := sin(t * PI * 3.0) * (1.0 - t)
	vue.scale = Vector2(1.0 - 0.06 * elan, 1.0 + 0.12 * elan)
	vue.modulate = Color.WHITE.lerp(Color(1.9, 1.8, 1.5), maxf(0.0, 1.0 - t * 3.0))


func _placer() -> void:
	for id: String in _cibles:
		var cible: Button = _cibles[id]
		var pied: Vector2 = PIED[id]
		var cote: int = COTE[id]
		var haut := maxf(0, pied.y - cote)
		var hauteur := pied.y - haut + ENSEIGNE - 2
		cible.position = Vector2(pied.x - DEMI, haut)
		var vide := cible.get_theme_stylebox("normal") as StyleBoxEmpty
		vide.content_margin_top = hauteur - ENSEIGNE + 3
		cible.size = Vector2(DEMI * 2, hauteur)
		var vue := _facade(id)
		vue.size = Vector2.ONE * cote
		vue.position = Vector2(DEMI - cote * 0.5, pied.y - haut - cote).round()
		# Il grandit depuis le sol.
		vue.pivot_offset = Vector2(cote * 0.5, cote)
		_vie(id).size = vue.size
		var liseret := vue.get_node("Liseret") as TextureRect
		liseret.size = vue.size * 1.08
		liseret.position = -vue.size * 0.04
		(cible.get_node("Enseigne") as Panel).position.y = hauteur - ENSEIGNE
		var equipe: Node2D = _equipes[id]
		equipe.position = Vector2(DEMI, pied.y - haut - 7)
		placer_ouvriers(id)
	_placer_couveuse()


func placer_ouvriers(id: String) -> void:
	var mons := (_equipes[id] as Node2D).get_children()
	for i: int in mons.size():
		mons[i].scale = Vector2.ONE * _taille_ouvrier(id) / Portrait.HAUTEUR_IMAGE
	_faire_tourner(id, 0.0)


func _taille_ouvrier(id: String) -> float:
	var nombre := (_equipes[id] as Node2D).get_child_count()
	return minf(HAUTEUR_OUVRIER, (DEMI * 2 - 6) / maxf(1, 0.84 * nombre + 0.16))


func _place(id: String, rang: int) -> Vector2:
	var nombre := (_equipes[id] as Node2D).get_child_count()
	# Seul, il se tient à côté de la porte pour la laisser voir.
	if nombre == 1:
		return Vector2(roundf(COTE[id] * (-0.3 if id in ["mine", "atelier"] else 0.3)), 0)
	return Vector2(roundf((rang - (nombre - 1) / 2.0) * _taille_ouvrier(id) * 0.84), -3 if rang % 2 else 0)


func _halo(cible: Control, centre: Vector2, rayon: float, couleur: Color) -> void:
	if _lueur != null:
		cible.draw_texture_rect(_lueur, Rect2(centre - Vector2.ONE * rayon, Vector2.ONE * rayon * 2), false, couleur)


## Dans le repère du bâtiment : ses fenêtres et son feu palpitent, ses ailes ou sa roue tournent.
func _peindre_vie(id: String) -> void:
	if _ailes == null:
		return
	var vie := _vie(id)
	var cote: float = COTE[id]
	var reperes: Dictionary = VIE[id][_paliers[id] - 1]
	var teinte := Color("d9a6ff") if id == "mine" else Color("ffd27a")
	for i: int in reperes.lueurs.size():
		var l: Vector3 = reperes.lueurs[i]
		var force := 0.42 + 0.2 * sin(_temps * 2.1 + i * 1.9) + 0.08 * sin(_temps * 7.3 + i)
		_halo(vie, Vector2(l.x, l.y) * cote, l.z * cote, Color(teinte, force))
	for piece: String in ["ailes", "roue"]:
		if not reperes.has(piece):
			continue
		var axe: Vector3 = reperes[piece]
		var taille := axe.z * cote
		vie.draw_set_transform(Vector2(axe.x, axe.y) * cote, _temps * (0.45 if piece == "ailes" else -0.6))
		vie.draw_texture_rect(_ailes if piece == "ailes" else _roue, Rect2(Vector2.ONE * -taille * 0.5, Vector2.ONE * taille), false)
	vie.draw_set_transform_matrix(Transform2D.IDENTITY)


func _peindre_dessous() -> void:
	for i: int in REVERBERES.size():
		_halo(_dessous, REVERBERES[i], 15, Color("ffd98a", 0.5 + 0.18 * sin(_temps * 1.7 + i * 2.3)))
	# Les reflets glissent le long du courant et s'effacent aux deux bouts.
	for courant: Array in COURANTS:
		for i: int in 5:
			var avance := fposmod(_temps * 0.16 + i / 5.0, 1.0) * (courant.size() - 1)
			var rang := int(avance)
			var point: Vector2 = (courant[rang] as Vector2).lerp(courant[rang + 1], avance - rang)
			point.x += sin(i * 2.4) * 9
			var force := sin(avance / (courant.size() - 1) * PI)
			Lisse.ellipse(_dessous, point, Vector2(7, 1.6), Color("e6fcff", 0.85 * force))
	for i: int in 4:
		var souffle := 0.5 + 0.5 * sin(_temps * 3.1 + i * 1.6)
		Lisse.ellipse(_dessous, CASCADE + Vector2(i * 11 - 17, absf(i - 1.5) * -1.5), Vector2(6 + 2 * souffle, 2.4 + souffle),
			Color(Style.BLANC, 0.45 + 0.35 * souffle))
	for id: String in _cibles:
		if id != _destination and not depot:
			continue
		var vise := id == _destination
		var couleur := Style.JAUNE if not vise or not _refusee else Style.DANGER
		var rayons := Vector2(COTE[id] * 0.54, 36)
		var centre: Vector2 = PIED[id] - Vector2(0, 30)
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
	for id: String in _cibles:
		var reperes: Dictionary = VIE[id][_paliers[id] - 1]
		if reperes.has("fumee"):
			_peindre_fumee(PIED[id] + (reperes.fumee - Vector2(0.5, 1.0)) * COTE[id], id == "cuisine")
	for i: int in 2:
		var t := _temps * 0.35 + i * 2.6
		var vol := Vector2(476 + i * 44 + sin(t) * 22, 284 + i * 8 + sin(t * 2.3) * 10)
		var ouverture := 0.35 + 0.65 * absf(sin(_temps * 5 + i))
		for sens: int in [-1, 1]:
			var aile := vol + Vector2(sens * 4 * ouverture, -1)
			Lisse.ellipse(_dessus, aile, Vector2(4.6 * ouverture + 1, 5.4), TRAIT)
			Lisse.ellipse(_dessus, aile, Vector2(4.6 * ouverture, 4.2), Color("ff9dc0") if i else Style.JAUNE)
		Lisse.ligne(_dessus, vol - Vector2(0, 4), vol + Vector2(0, 4), TRAIT, 2)
	if _fete != "":
		_peindre_fete()
	if _destination.is_empty():
		return
	var cote: int = COTE[_destination]
	var pointe: Vector2 = PIED[_destination] - Vector2(0, cote * 0.66 + 3 * sin(_temps * 5))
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


## Des volutes rondes, ombrées dessous. La vapeur de la marmite est plus claire et part de toute sa largeur.
func _peindre_fumee(depart: Vector2, vapeur: bool) -> void:
	for i: int in 5:
		var avance := fposmod(_temps * 0.16 + i / 5.0, 1.0)
		var large := sin(i * 2.6) * 14 if vapeur else 0.0
		var bouffee := depart + Vector2(large + sin(avance * 5 + i) * 4 + avance * 13, -avance * 40)
		var rayon := 3.5 + avance * 7
		var force := minf(1.0, avance * 6) * (1 - avance) * (0.7 if vapeur else 0.9)
		Lisse.cercle(_dessus, bouffee + Vector2(0.8, 1.4), rayon, Color(Color("b9b3c9") if not vapeur else Color("ffe9d2"), force))
		Lisse.cercle(_dessus, bouffee, rayon - 0.8, Color(Style.BLANC, force))


func _peindre_fete() -> void:
	var t := minf(1.0, _age_fete / DUREE_FETE)
	var cote: float = COTE[_fete]
	var centre: Vector2 = PIED[_fete] - Vector2(0, cote * 0.45)
	var sortie := 1.0 - pow(1.0 - t, 3)
	Lisse.arc(_dessus, centre, cote * (0.15 + 0.5 * sortie), 0, TAU, Color(Style.JAUNE, 1 - t), 9 * (1 - t) + 1, 48)
	for i: int in 12:
		var angle := TAU * i / 12.0 + 0.3 * sin(i * 5.0)
		var point := centre + Vector2.from_angle(angle) * cote * (0.2 + 0.42 * sortie) * (1.0 if i % 2 else 0.78) + Vector2(0, 26 * t * t)
		var r := (11.0 if i % 2 else 8.0) * (1.0 - t * t)
		if r < 1:
			continue
		var etoile := PackedVector2Array()
		for j: int in 10:
			etoile.append(point + Vector2.from_angle(j * PI / 5 + t * 4 + i) * r * (0.5 if j % 2 else 1.0))
		Lisse.polyligne(_dessus, etoile, TRAIT, 3, true)
		Lisse.polygone(_dessus, etoile, Style.BLANC if i % 3 == 0 else Style.JAUNE)
