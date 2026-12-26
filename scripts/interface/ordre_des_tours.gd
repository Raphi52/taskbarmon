## La petite barre d'ordre du combat : qui joue maintenant (grand anneau doré), puis les suivants, dans l'ordre réel
## annoncé par le moteur. Elle ne se redessine que lorsque l'ordre change.
extends Control

const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const NUIT := Color("2b2350")
const NUIT_ENNEMI := Color("7a1f33")
const PLACES := 5
const PAS := 56.0
const CADRE := Rect2(0, 0, 300, 74)
const CODE := """
shader_type canvas_item;
uniform vec4 zone = vec4(0.0, 0.0, 1.0, 1.0);
uniform float sens = 1.0;
varying vec4 ambiance;

void vertex() {
	ambiance = COLOR;
}

void fragment() {
	vec2 uv = zone.xy + vec2(sens > 0.0 ? UV.x : 1.0 - UV.x, UV.y) * zone.zw;
	vec4 dessin = texture(TEXTURE, uv);
	vec2 dedans = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	float loin = distance(UV, vec2(0.5));
	COLOR = vec4(dessin.rgb, dessin.a * dedans.x * dedans.y * (1.0 - smoothstep(0.485, 0.5, loin))) * ambiance;
}
"""

static var _shader: Shader

## Chaque place : {texture, contenu (part du dessin occupée par le Mon), ennemi, speciale}.
var suite: Array[Dictionary] = []
var _portraits: Array[TextureRect] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = CADRE.size
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	for i: int in PLACES:
		var portrait := TextureRect.new()
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var rendu := ShaderMaterial.new()
		rendu.shader = _shader
		portrait.material = rendu
		var rayon := rayon_de(i) - 3.0
		portrait.size = Vector2.ONE * rayon * 2.0
		portrait.position = centre_de(i) - Vector2.ONE * rayon
		_portraits.append(portrait)
		add_child(portrait)


static func rayon_de(place: int) -> float:
	return 34.0 if place == 0 else 25.0


static func centre_de(place: int) -> Vector2:
	return Vector2(37.0 + (0.0 if place == 0 else 8.0 + PAS * place), 37.0)


func montrer(voulue: Array[Dictionary]) -> void:
	if voulue == suite:
		return
	suite = voulue
	for i: int in PLACES:
		var portrait := _portraits[i]
		portrait.visible = i < suite.size() and suite[i].texture != null
		if not portrait.visible:
			continue
		portrait.texture = suite[i].texture
		# La tête et les épaules, pas l'animal entier : on le reconnaît à 50 px.
		var contenu: Rect2 = suite[i].contenu
		var cote := maxf(contenu.size.x, contenu.size.y) * 0.80
		var x := clampf(contenu.get_center().x - cote * 0.42, contenu.position.x - cote * 0.1, contenu.end.x - cote * 0.9)
		var rendu := portrait.material as ShaderMaterial
		rendu.set_shader_parameter(&"zone", Vector4(x, contenu.position.y - cote * 0.07, cote, cote))
		rendu.set_shader_parameter(&"sens", -1.0 if suite[i].ennemi else 1.0)
	queue_redraw()


func _draw() -> void:
	for i: int in suite.size():
		var centre := centre_de(i)
		var rayon := rayon_de(i)
		if i == 0:
			Lisse.cercle(self, centre, rayon + 3.0, Style.TRAIT)
		Lisse.cercle(self, centre, rayon + (0.5 if i == 0 else 1.0), Style.JAUNE if i == 0 else (Style.JAUNE if suite[i].speciale else Style.BLANC))
		Lisse.cercle(self, centre, rayon - 3.0, NUIT_ENNEMI if suite[i].ennemi else NUIT)
