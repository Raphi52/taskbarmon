## Contour lumineux d'un Mon, tiré de la forme de son image et dessiné derrière lui. À poser sous son portrait.
extends Node2D

const Style := preload("res://scripts/interface/style.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const MARGE := 0.16
const CODE := """
shader_type canvas_item;
uniform float trait = 2.4;
uniform vec4 teinte : source_color = vec4(1.0);

void fragment() {
	vec2 pas = fwidth(UV);
	float net = 0.0;
	float halo = 0.0;
	for (int i = 0; i < 60; i++) {
		// Vingt directions, trois distances : le trait, puis deux pas de halo.
		float loin = i < 20 ? 1.0 : (i < 40 ? 2.0 : 3.2);
		vec2 uv = UV + vec2(cos(float(i) * 0.314159), sin(float(i) * 0.314159)) * pas * trait * loin;
		vec2 dedans = step(vec2(0.0), uv) * step(uv, vec2(1.0));
		float forme = texture(TEXTURE, uv).a * dedans.x * dedans.y;
		net = max(net, i < 20 ? forme : 0.0);
		halo += i < 20 ? 0.0 : forme;
	}
	COLOR = vec4(teinte.rgb, teinte.a * max(net, halo / 40.0 * 0.75));
}
"""

static var _shader: Shader
## Jaune et animé pour le Mon choisi, clair pour celui sous la souris.
var vive := false
var _texture: Texture2D
var _pose := Transform2D.IDENTITY
var _temps := 0.0


func _init() -> void:
	show_behind_parent = true
	visible = false
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var rendu := ShaderMaterial.new()
	rendu.shader = _shader
	material = rendu


func suivre(mon: Portrait, delta: float) -> void:
	_temps += delta
	_texture = mon.texture
	_pose = mon.repere_du_corps()
	var souffle := 0.5 + 0.5 * sin(_temps * 4.0)
	var rendu := material as ShaderMaterial
	rendu.set_shader_parameter(&"teinte", Style.JAUNE if vive else Color(Style.BLANC, 0.85))
	# Un trait de même épaisseur se perdrait autour d'un grand portrait.
	var ampleur := clampf(sqrt(absf(mon.scale.y)), 1.0, 2.0)
	rendu.set_shader_parameter(&"trait", (2.0 + souffle * 1.2 if vive else 1.8) * ampleur)
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	var taille := _texture.get_size()
	var largeur := Portrait.HAUTEUR_IMAGE * taille.x / maxf(1.0, taille.y)
	var cadre := Rect2(-largeur * 0.5, -Portrait.HAUTEUR_IMAGE, largeur, Portrait.HAUTEUR_IMAGE)
	draw_set_transform_matrix(_pose)
	# Au-delà des bords de l'image, pour laisser au contour la place de déborder.
	draw_texture_rect_region(_texture, Rect2(cadre.position - cadre.size * MARGE, cadre.size * (1 + 2 * MARGE)),
		Rect2(-taille * MARGE, taille * (1 + 2 * MARGE)), Color.WHITE, false, false)
