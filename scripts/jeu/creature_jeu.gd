## Une vraie créature de l'équipe (ou une sauvage) sur la bande : espèce de donnees/especes.json, stade, variante.
##
## Elle garde la marche, le travail et le coup de pouce de scripts/creature_provisoire.gd. Son image : celle de
## l'espèce (assets/creatures/<id>/stadeN[-vK].png, 512 px réduits avec lissage) quand elle existe, sinon un dessin
## du code aux couleurs de l'espèce (scripts/jeu/apparence.gd). À défaut d'un second dessin, l'évolution
## garde le premier, agrandi et orné de deux chevrons dorés.
## Variante rare : teinte décalée et étincelles qui scintillent.
extends "res://scripts/creature_provisoire.gd"

## Un clic sur la créature (la bande appelle coup_de_pouce) : le jeu en fait une caresse.
signal caressee(uid: int)

const Apparence := preload("res://scripts/jeu/apparence.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
const ECHELLE_STADE2 := 1.3
## Hauteur de l'image d'une créature sur la bande (pixels, stade 1) : la taille d'un emoji.
const HAUTEUR_IMAGE := 40.0
## Hors de sa zone (elle rejoint son poste), elle court.
const ACCELERATION_RALLIEMENT := 3.0
## Tête et cou d'un Mon dessiné par le code, faute d'image (même repère que donnees/cosmetiques.json).
const ANCRAGES_DU_CODE := {"tete": [0.5, 0.36, 0.56, 0.0], "cou": [0.52, 0.8, 0.5, 0.0]}

var uid: int = 0
var espece_id: String = ""
var stade: int = 1
var variante: int = 0
var accent: Color = Color.WHITE
var poele: bool = false
## Sauvage : pas d'outil, et elle suit un but donné (aller_vers) au lieu de travailler.
var sauvage: bool = false
var texture: Texture2D = null
## Accessoires décoratifs dessinés sur ce Mon : {place: nom} (scripts/jeu/cosmetiques.gd).
var accessoires := {}

var _guidee: bool = false
var _temps: float = 0.0
var _chevrons := false
var _parures: Array[Dictionary] = []
var _etincelles: Etincelles
var _repli: ShaderMaterial
var _materiau_initial: Material
static var _shader_portrait: Shader


## Un seul passage pour l'encre de la bande et la rotation HSV des dessins manquants.
## Le shader est partagé, ses paramètres restent propres à chaque matériau.
static func materiau_portrait(encrer: bool, rotation_hsv: float) -> ShaderMaterial:
	if _shader_portrait == null:
		_shader_portrait = Shader.new()
		_shader_portrait.code = """
shader_type canvas_item;
uniform float rotation_hsv = 0.0;
uniform bool encrer = false;

vec3 tourner_teinte(vec3 rgb) {
	float v = max(rgb.r, max(rgb.g, rgb.b));
	float minimum = min(rgb.r, min(rgb.g, rgb.b));
	float chroma = v - minimum;
	if (chroma < 0.00001) { return rgb; }
	float h = (v == rgb.r) ? (rgb.g - rgb.b) / chroma :
		(v == rgb.g) ? 2.0 + (rgb.b - rgb.r) / chroma : 4.0 + (rgb.r - rgb.g) / chroma;
	vec3 secteurs = mod(vec3(h + rotation_hsv * 6.0) + vec3(0.0, 4.0, 2.0), 6.0);
	// Garder le minimum et le chroma conserve V et S = chroma / V.
	return minimum + chroma * clamp(abs(secteurs - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	if (TEXTURE_PIXEL_SIZE.x < 1.0) {
		if (rotation_hsv != 0.0) { COLOR.rgb = tourner_teinte(COLOR.rgb); }
		if (encrer) {
			vec2 pas = fwidth(UV) * 0.85;
			vec2 dx = vec2(pas.x, 0.0);
			vec2 dy = vec2(0.0, pas.y);
			float bord = max(max(texture(TEXTURE, UV + dx).a, texture(TEXTURE, UV - dx).a),
			                 max(texture(TEXTURE, UV + dy).a, texture(TEXTURE, UV - dy).a));
			COLOR.rgb = mix(vec3(0.169, 0.125, 0.2), COLOR.rgb, smoothstep(0.10, 0.72, COLOR.a));
			COLOR.a = max(COLOR.a, bord * 0.92);
		}
	}
}
"""
	var rendu := ShaderMaterial.new()
	rendu.shader = _shader_portrait
	rendu.set_shader_parameter(&"encrer", encrer)
	rendu.set_shader_parameter(&"rotation_hsv", rotation_hsv)
	return rendu


func _init() -> void:
	# Une fenêtre secondaire (Collection) n'hérite pas du filtre de la fenêtre principale.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Habille la créature : `fiche` de especes.json, `creature` de la partie, `decalage_teinte` de sa variante.
func configurer(fiche: Dictionary, creature: Dictionary, decalage_teinte: float, scintiller := true) -> void:
	# Une fiche de Collection précise l'exemplaire à représenter sur la vignette de l'espèce.
	if fiche.has("portrait"):
		creature = fiche.portrait
		decalage_teinte = creature.decalage_teinte
	uid = int(creature.get("uid", 0))
	espece_id = str(fiche.get("id", ""))
	stade = int(creature.get("stade", 1))
	variante = int(creature.get("variante", 0))
	graine = uid * 7919 + 1
	var allure: Dictionary = Apparence.de(espece_id, str(fiche.get("metier", "")))
	couleur = allure["couleur"]
	accent = allure["accent"]
	forme = allure["forme"] as Forme
	outil = allure["outil"] as Outil
	poele = allure["poele"]
	if variante > 0:
		couleur = _decaler_teinte(couleur, decalage_teinte)
		accent = _decaler_teinte(accent, decalage_teinte)
	texture = charger_image(fiche, stade, variante)
	if _repli != null:
		if material == _repli:
			material = _materiau_initial
		_repli = null
		_materiau_initial = null
	_chevrons = false
	if texture != null:
		var chemin := texture.resource_path
		_chevrons = stade == 2 and chemin != chemin_image(fiche, 2, 0) and chemin != chemin_image(fiche, 2, variante)
		var stade_dessine := 1 if _chevrons else stade
		if variante > 0 and chemin != chemin_image(fiche, stade_dessine, variante):
			_materiau_initial = material
			var encre := material as ShaderMaterial
			_repli = materiau_portrait(encre != null and encre.shader == _shader_portrait
				and encre.get_shader_parameter(&"encrer"), decalage_teinte)
			material = _repli
	var etoiles := scintiller and variante > 0
	if etoiles and _etincelles == null:
		_etincelles = Etincelles.new()
		add_child(_etincelles)
	if _etincelles != null:
		_etincelles.visible = etoiles
		_etincelles.set_process(etoiles)
	scale = Vector2.ONE * (ECHELLE_STADE2 if stade == 2 else 1.0)
	_preparer_parures(creature.get("accessoires", {}))
	queue_redraw()


## Vrai si ce dessin est déjà celui de cette fiche. Sinon l'appelant le configure à nouveau.
func montre(c: Dictionary) -> bool:
	return uid == c.get("uid", 0) and espece_id == c.get("espece") and stade == c.get("stade", 1) \
		and variante == c.get("variante", 0) and accessoires == c.get("accessoires", {})


## Un large chapeau dessiné avec le Mon s'enlève sous le casque décoratif (art/sources/cartoon, <g id="coiffe">).
func _preparer_parures(voulus: Dictionary) -> void:
	accessoires = voulus.duplicate()
	_parures.clear()
	if texture != null and accessoires.has(Cosmetiques.TETE):
		var nu := texture.resource_path.trim_suffix(".png") + "-nu.png"
		if ResourceLoader.exists(nu):
			texture = load(nu)
	for place: String in Cosmetiques.PLACES:
		if not accessoires.has(place):
			continue
		# L'ancien dessin d'un stade 1 agrandi garde les repères du stade 1.
		var ancre := Cosmetiques.ancrage(espece_id, place, 1 if _chevrons else stade)
		if texture == null or ancre.is_empty():
			ancre = ANCRAGES_DU_CODE[place]
		_parures.append({"place": place, "image": Cosmetiques.image(accessoires[place]), "ancre": ancre})


## Chemin de l'image d'un stade (et d'une variante) : celui de especes.json s'il est donné, sinon la convention
## assets/creatures/<id>/stadeN[-vK].png.
static func chemin_image(fiche: Dictionary, stade_voulu: int, variante_voulue: int) -> String:
	var cle: String = "stade%d" % stade_voulu
	var chemin: String = ""
	if variante_voulue > 0:
		for v: Variant in fiche.get("variantes", []):
			if v is Dictionary and int((v as Dictionary).get("indice", 0)) == variante_voulue:
				chemin = str((v as Dictionary).get(cle, ""))
		if chemin == "":
			chemin = "assets/creatures/%s/%s-v%d.png" % [fiche.get("id", ""), cle, variante_voulue]
	else:
		chemin = str((fiche.get("images", {}) as Dictionary).get(cle, ""))
		if chemin == "":
			chemin = "assets/creatures/%s/%s.png" % [fiche.get("id", ""), cle]
	return chemin if chemin.begins_with("res://") else "res://" + chemin


## Le bon stade en priorité, puis le premier dessin avec la même préférence pour la variante dédiée.
static func charger_image(fiche: Dictionary, stade_voulu: int, variante_voulue: int) -> Texture2D:
	for v: int in ([variante_voulue, 0] if variante_voulue > 0 else [0]):
		var chemin: String = chemin_image(fiche, stade_voulu, v)
		if ResourceLoader.exists(chemin):
			return load(chemin) as Texture2D
	if stade_voulu == 2:
		return charger_image(fiche, 1, variante_voulue)
	return null


## Rejoint une zone de travail depuis où elle est (en courant tant qu'elle en est dehors).
func rejoindre(gauche: float, droite: float) -> void:
	x_min = gauche
	x_max = maxf(gauche, droite)
	_guidee = false
	_etat = Etat.MARCHE
	_choisir_cible()


## Marche jusqu'à x puis attend là (sauvage qui traverse la bande).
func aller_vers(x: float, nouvelle_vitesse: float) -> void:
	_guidee = true
	vitesse = nouvelle_vitesse
	x_min = minf(x, position.x)
	x_max = maxf(x, position.x)
	_cible_x = x
	_etat = Etat.MARCHE


func est_arrivee() -> bool:
	return absf(_cible_x - position.x) < 0.5


## Saut de joie, sans effet sur la partie (l'équipe encourage une capture).
func sauter() -> void:
	_joie = 0.6


func coup_de_pouce() -> void:
	super.coup_de_pouce()
	caressee.emit(uid)


func intervalle_clic() -> Vector2:
	return Vector2(position.x - DEMI_LARGEUR * scale.x, position.x + DEMI_LARGEUR * scale.x)


func _process(delta: float) -> void:
	_temps += delta
	super._process(delta)


func _marcher(delta: float) -> void:
	var base: float = vitesse
	if not _guidee and (position.x < x_min - 1.0 or position.x > x_max + 1.0):
		vitesse = base * ACCELERATION_RALLIEMENT
	super._marcher(delta)
	vitesse = base


func _travailler(delta: float) -> void:
	if not _guidee:
		super._travailler(delta)
		return
	# Guidée et arrivée : elle attend en respirant.
	_saut = 0.0
	_etirement = Vector2(1.0, 1.0 + 0.04 * sin(_temps * 4.0))
	_angle_outil = 0.4


func _draw() -> void:
	super._draw()
	if _etincelles != null:
		_etincelles.position.y = -_saut


func _dessiner_corps() -> void:
	if texture == null:
		# Le dessin du code ne se découpe pas : il attend d'être sorti en entier.
		if coupe_droite == INF:
			super._dessiner_corps()
		return
	var taille: Vector2 = texture.get_size()
	var largeur: float = HAUTEUR_IMAGE * taille.x / maxf(1.0, taille.y)
	var cadre := Rect2(-largeur / 2.0, -HAUTEUR_IMAGE, largeur, HAUTEUR_IMAGE)
	if coupe_droite != INF:
		_dessiner_coupe(cadre, taille)
		return
	draw_texture_rect(texture, cadre, false)
	if _chevrons:
		# La bande compacte plafonne l'échelle. Le grade reste visible même à taille égale.
		for y: float in [-8.0, -4.0]:
			var points := PackedVector2Array([Vector2(-18, y), Vector2(-14, y - 2.5), Vector2(-10, y)])
			Lisse.polyligne(self, points, CONTOUR, 4.0)
			Lisse.polyligne(self, points, Color("ffd93d"), 2.0)


## Seule la part de l'image à gauche de coupe_droite est dessinée. Le bord se
## calcule dans le repère du parent, saut et étirement du dessin compris.
func _dessiner_coupe(cadre: Rect2, taille: Vector2) -> void:
	var t := transform * repere_du_corps()
	if is_zero_approx(t.x.x):
		return
	var borne := (coupe_droite - t.origin.x - t.y.x * cadre.get_center().y) / t.x.x
	var debut := cadre.position.x
	var fin := cadre.end.x
	if t.x.x > 0.0:
		fin = minf(fin, borne)
	else:
		debut = maxf(debut, borne)
	if fin <= debut:
		return
	var source := Rect2(taille.x * (debut - cadre.position.x) / cadre.size.x, 0.0,
		taille.x * (fin - debut) / cadre.size.x, taille.y)
	draw_texture_rect_region(texture, Rect2(debut, cadre.position.y, fin - debut, cadre.size.y), source)


func _dessiner_visage() -> void:
	if texture == null:
		super._dessiner_visage()
		if porte_coiffe_peinte():
			_dessiner_casque()
	if coupe_droite == INF:
		_dessiner_parures()


## Une seule coiffe à la fois : le casque décoratif remplace celui que le code peint au stade 2.
func porte_coiffe_peinte() -> bool:
	return texture == null and stade == 2 and not accessoires.has(Cosmetiques.TETE)


## Après le corps et avant l'outil, dans le repère du corps : saut, étirement et retournement compris.
func _dessiner_parures() -> void:
	if _parures.is_empty():
		return
	var largeur := HAUTEUR_IMAGE * texture.get_width() / maxf(1.0, texture.get_height()) if texture != null else HAUTEUR_IMAGE
	var corps := repere_du_corps()
	for parure: Dictionary in _parures:
		var ancre: Array = parure.ancre
		draw_set_transform_matrix(corps * Transform2D(deg_to_rad(ancre[3]),
			Vector2((ancre[0] - 0.5) * largeur, (ancre[1] - 1.0) * HAUTEUR_IMAGE)))
		draw_texture_rect(parure.image, Cosmetiques.cadre(parure.image, parure.place, ancre[2] * largeur), false)
	draw_set_transform_matrix(corps)


func repere_du_corps() -> Transform2D:
	return Transform2D(0.0, Vector2(_etirement.x * _direction, _etirement.y), 0.0, Vector2(0.0, -_saut))


func _dessiner_outil() -> void:
	if texture != null or sauvage:
		return
	if not poele:
		super._dessiner_outil()
		return
	# Cuisine : une poêle qui saute.
	var main := Vector2(TAILLE * 0.9, -TAILLE * 0.8)
	var axe := Vector2.RIGHT.rotated(_angle_outil * 0.5)
	var centre: Vector2 = main + axe * 12.0
	Lisse.ligne(self, main, main + axe * 6.0, accent.darkened(0.3), 3.0)
	Lisse.cercle(self, centre, 6.5, CONTOUR)
	Lisse.cercle(self, centre, 5.0, Color("5a6068"))
	Lisse.cercle(self, centre + Vector2(0.0, -1.0), 2.4, Color("ffd34d"))


## Dans le repère du coup, le manche tourne avec la tête de l'outil.
## Le métier est celui du portrait, même quand son image cache l'outil du village.
func dessiner_outil_special(toile: CanvasItem, teinte: Color) -> void:
	var haut := Vector2(0, -5)
	var bas := Vector2(0, 9)
	Lisse.ligne(toile, bas, haut, CONTOUR, 5)
	Lisse.ligne(toile, bas, haut, Color("ffc263"), 2.4)
	if poele:
		Lisse.cercle(toile, haut, 6.5, CONTOUR)
		Lisse.cercle(toile, haut, 5.2, teinte)
		Lisse.cercle(toile, haut, 3.9, Color("475074"))
		Lisse.cercle(toile, haut, 2.8, Color.WHITE)
		Lisse.cercle(toile, haut, 1.6, Color("ff9c36"))
		return
	match outil:
		Outil.PIOCHE:
			var centre := Vector2(0, 2)
			Lisse.arc(toile, centre, 9, -2.65, -0.49, CONTOUR, 5)
			Lisse.arc(toile, centre, 9, -2.65, -0.49, teinte, 2.6)
			Lisse.rect(toile, Rect2(-2, -10, 4, 6), Color("ffb849"), 1)
		Outil.MARTEAU:
			Lisse.rect(toile, Rect2(-8, -10, 16, 10), CONTOUR, 2)
			Lisse.rect(toile, Rect2(-6.5, -8.5, 13, 7), teinte, 1.5)
			Lisse.rect(toile, Rect2(-2, -9, 4, 8), Color("ff9c36"), 1)
		Outil.ARROSOIR:
			Lisse.arc(toile, Vector2(-4, -5), 4, PI / 2, 1.5 * PI, CONTOUR, 3)
			Lisse.ligne(toile, Vector2(2, -3), Vector2(8, -9), CONTOUR, 5)
			Lisse.ligne(toile, Vector2(2, -3), Vector2(8, -9), teinte, 2.4)
			Lisse.rect(toile, Rect2(-6, -10, 11, 11), CONTOUR, 3)
			Lisse.rect(toile, Rect2(-4.5, -8.5, 8, 8), teinte, 2)
	Lisse.ligne(toile, Vector2(-4, -7), Vector2(-1, -7), Color.WHITE, 1.6)


func _dessiner_casque() -> void:
	# Casque de chantier aux couleurs de l'espèce, avec sa lampe : le stade 2 se reconnaît de loin.
	var haut := Vector2(0.0, -TAILLE * 2.0 + 3.0)
	var dome := PackedVector2Array()
	for i: int in 17:
		var a: float = PI + PI * float(i) / 16.0
		dome.append(haut + Vector2(cos(a) * 10.0, sin(a) * 8.0))
	Lisse.polygone(self, dome, accent)
	Lisse.polyligne(self, dome, CONTOUR, 1.5)
	Lisse.ligne(self, haut + Vector2(-12.0, 0.0), haut + Vector2(12.0, 0.0), CONTOUR, 2.5)
	Lisse.cercle(self, haut + Vector2(4.0, -4.0), 2.6, Color("fff6b0"))


static func _decaler_teinte(c: Color, decalage: float) -> Color:
	return Color.from_hsv(fmod(c.h + decalage, 1.0), clampf(c.s + 0.15, 0.0, 1.0), c.v, c.a)


## L'aventure et les portraits désactivent la marche du parent. Les étoiles gardent leur propre rythme.
class Etincelles:
	extends Node2D

	const PLACES := [Vector2(-16, -29), Vector2(18, -24), Vector2(7, -6)]
	var temps := 0.0

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_PAUSABLE

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			temps += delta
			queue_redraw()

	func _draw() -> void:
		for i: int in PLACES.size():
			var eclat := sin(temps * 3.0 + i * 2.1)
			if eclat <= 0.05:
				continue
			var r := 2.0 + 3.5 * eclat
			var p: Vector2 = PLACES[i]
			var etoile := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.3, -r * 0.3), p + Vector2(r, 0),
				p + Vector2(r * 0.3, r * 0.3), p + Vector2(0, r), p + Vector2(-r * 0.3, r * 0.3), p + Vector2(-r, 0),
				p + Vector2(-r * 0.3, -r * 0.3)])
			Lisse.polygone(self, etoile, Color(1.0, 0.97, 0.6, eclat))
