## La forme d'un Mon remplie d'une seule couleur, posée sur lui : le halo de celui qui joue (floue, derrière) ou l'éclair
## blanc de celui qui est touché (nette, devant). Lue dans les mipmaps du dessin : aucune image de plus en mémoire.
extends Node2D

const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const MARGE := 0.22
const CODE := """
shader_type canvas_item;
uniform float marge = 0.0;
uniform float flou = 0.0;
uniform vec4 teinte = vec4(1.0);
varying vec4 ambiance;

void vertex() {
	ambiance = COLOR;
}

void fragment() {
	vec2 uv = (UV - 0.5) * (1.0 + 2.0 * marge) + 0.5;
	float forme = 0.0;
	if (flou == 0.0) {
		forme = texture(TEXTURE, uv).a;
	} else {
		for (int i = 0; i < 12; i++) {
			float angle = 0.5236 * float(i);
			float loin = (i % 2 == 0) ? 0.050 : 0.026;
			forme += textureLod(TEXTURE, uv + vec2(cos(angle), sin(angle)) * loin, flou).a;
		}
		forme = smoothstep(0.0, 1.0, forme / 12.0);
	}
	// Au-delà du dessin, le halo continue ; au-delà de sa marge, rien.
	vec2 dedans = step(vec2(-marge), uv) * step(uv, vec2(1.0 + marge));
	COLOR = ambiance * vec4(teinte.rgb, teinte.a * forme * dedans.x * dedans.y);
}
"""

static var _shader: Shader

var _mon: CreatureJeu
var _dessinee: Texture2D
var _marge := 0.0


func _init(mon: CreatureJeu, halo: bool) -> void:
	_mon = mon
	show_behind_parent = halo
	visible = false
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var rendu := ShaderMaterial.new()
	rendu.shader = _shader
	_marge = MARGE if halo else 0.0
	rendu.set_shader_parameter(&"marge", _marge)
	rendu.set_shader_parameter(&"flou", 4.0 if halo else 0.0)
	material = rendu
	mon.add_child(self)


func montrer(couleur: Color) -> void:
	visible = couleur.a > 0.005 and _mon.texture != null
	if not visible:
		return
	(material as ShaderMaterial).set_shader_parameter(&"teinte", couleur)
	if _dessinee != _mon.texture:
		_dessinee = _mon.texture
		queue_redraw()


func _draw() -> void:
	if _dessinee == null:
		return
	var haut := CreatureJeu.HAUTEUR_IMAGE
	var large := haut * _dessinee.get_width() / maxf(1.0, _dessinee.get_height())
	draw_texture_rect(_dessinee, Rect2(-large * 0.5, -haut, large, haut).grow_individual(large * _marge, haut * _marge,
		large * _marge, haut * _marge), false)
