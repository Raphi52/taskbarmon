## Une découverte attend sur la patte. Seul un clic crée cette vue dans le panneau existant.
extends Control

signal lue(uid: int)

const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const RANGS := ["I", "II", "III"]


class Decouverte:
	var espece: String
	var variante: int
	var uid: int
	var demo: bool
	var objet: String
	var compte: String

	## L'annonce d'un gain peut devancer l'inventaire. Ne jamais substituer un autre exemplaire.
	func exemplaire(partie: Partie) -> int:
		if uid > 0 and not objet.is_empty():
			var aspect := partie.steam.portee(uid)
			return uid if compte == partie.steam.compte and aspect.get("objet_steam") == objet \
				and aspect.espece == espece and aspect.variante == variante else 0
		if not objet.is_empty():
			if compte == partie.steam.compte:
				for mon: Dictionary in partie.steam.fiches():
					if mon.objet_steam == objet and mon.espece == espece and mon.variante == variante:
						return mon.uid
			return 0
		var mon := partie.trouver(uid)
		return uid if mon.get("espece") == espece and mon.variante == variante else 0


var voir_fiche := Button.new()
var continuer := Button.new()
var portrait := CreatureJeu.new()
var _partie: Partie
var _decouverte: Decouverte
var _temps := 0.0
var _accent: Color
var _ciel := Control.new()
var _aura := GradientTexture2D.new()
var _rayons := Node2D.new()


func _init(partie: Partie, decouverte: Decouverte) -> void:
	_partie = partie
	_decouverte = decouverte
	var rang := decouverte.variante
	var fiche: Dictionary = partie.especes[decouverte.espece]
	_accent = [Style.PECHE, Color("7dfad5"), Color("dcb1ff"), Style.OR][rang]
	clip_contents = true
	var fond := Control.new()
	fond.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fond)
	fond.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Style.verger(fond)
	_ciel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ciel)
	_ciel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ciel.draw.connect(_peindre.bind(_ciel))
	_aura.gradient = Gradient.new()
	_aura.gradient.colors = PackedColorArray([Color(_accent, 0.86), Color(_accent, 0.0)])
	_aura.fill = GradientTexture2D.FILL_RADIAL
	_aura.fill_from = Vector2(0.5, 0.5)
	_aura.fill_to = Vector2(1.0, 0.5)
	_aura.width = 512
	_aura.height = 512
	# Posés une fois et tournés ensuite : chaque rayon s'efface vers son bout, sans arête sous le nom.
	for i: int in 24:
		var rayon := Polygon2D.new()
		var direction := Vector2.from_angle(TAU * i / 24.0) * (280.0 if i % 2 else 380.0)
		rayon.polygon = PackedVector2Array([Vector2.ZERO, direction.rotated(-0.06), direction.rotated(0.06)])
		rayon.vertex_colors = PackedColorArray([Color(_accent, 0.16), Color(_accent, 0.0), Color(_accent, 0.0)])
		_rayons.add_child(rayon)
	add_child(_rayons)
	portrait.sauvage = true
	portrait.process_mode = Node.PROCESS_MODE_DISABLED
	# Les étincelles sont dessinées autour de l'aura, à l'échelle de la fenêtre.
	portrait.configurer(fiche, {"variante": rang, "stade": 1}, partie.decalage_teinte(fiche, rang), false)
	portrait.scale = Vector2.ONE * (334.0 / CreatureJeu.HAUTEUR_IMAGE)
	add_child(portrait)
	var naissance_rare := decouverte.uid > 0 and not decouverte.objet.is_empty()
	var titre := Langues.texte("REVELATION_NAISSANCE_RARE" if naissance_rare else ("REVELATION_RARE" if rang else "REVELATION_ECLOSION"))
	_legende(titre, 9, 28, Style.CREME)
	_legende(Langues.nom_espece(fiche), 387, 44, Style.CREME)
	var detail := Langues.texte("REVELATION_VARIANTE", [RANGS[rang - 1]]) if rang else Langues.texte("REVELATION_ESPECE")
	if decouverte.demo:
		detail += "  ·  " + Langues.texte("SHINY_DEMO")
	_legende(detail, 448, 22, _accent)
	voir_fiche.text = Langues.texte("REVELATION_FICHE")
	continuer.text = Langues.texte("REVELATION_SUITE")
	voir_fiche.add_theme_stylebox_override("normal", Style.dore())
	for bouton: Button in [voir_fiche, continuer]:
		bouton.add_theme_font_size_override("font_size", 19)
		bouton.size = Vector2(195, 47)
		add_child(bouton)
		bouton.set_anchors_preset(PRESET_CENTER_TOP)
		bouton.position = Vector2(size.x * 0.5 + (-205 if bouton == voir_fiche else 10), 507)
	voir_fiche.pressed.connect(_ouvrir)
	continuer.pressed.connect(lue.emit.bind(0))
	partie.propriete_changee.connect(_actualiser.unbind(1))
	_actualiser()
	resized.connect(_placer)
	_placer()


func _legende(texte: String, y: float, taille: int, couleur: Color) -> void:
	var label := Label.new()
	label.text = texte
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Style.police())
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	label.add_theme_color_override("font_outline_color", Style.NUIT)
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	label.set_anchors_preset(PRESET_TOP_WIDE)
	label.offset_left = 0
	label.offset_right = 0
	label.offset_top = y
	label.offset_bottom = y + taille + 8


func _actualiser() -> void:
	var indisponible := _decouverte.exemplaire(_partie) == 0
	Style.desactiver(voir_fiche, indisponible)
	voir_fiche.tooltip_text = Langues.texte("REVELATION_ATTENTE") if indisponible and _decouverte.objet != "" else ""


func _ouvrir() -> void:
	var uid := _decouverte.exemplaire(_partie)
	if uid != 0:
		lue.emit(uid)


func _placer() -> void:
	portrait.position = Vector2(size.x * 0.5, 391.0 + 4.0 * sin(_temps * 2.2))
	_rayons.position = Vector2(size.x * 0.5, 224)
	_rayons.rotation = 0.07 * _temps


func _process(delta: float) -> void:
	_temps += delta
	_placer()
	_ciel.queue_redraw()


func _peindre(ciel: Control) -> void:
	var centre := _rayons.position
	Lisse.rect(ciel, Rect2(Vector2.ZERO, size), Color(Style.NUIT, 0.77))
	ciel.draw_texture_rect(_aura, Rect2(centre - Vector2(325, 280), Vector2(650, 560)), false)
	for i: int in 32:
		var angle := TAU * i / 32.0
		var p := centre + Vector2(cos(angle) * (215 + i % 5 * 42), sin(angle) * (120 + i % 4 * 19))
		var eclat := 0.5 + 0.5 * sin(i * 5.3 + _temps * 2.7)
		var r := 2.0 + eclat * (10.0 if i % 3 == 0 else 4.0)
		var etoile := PackedVector2Array()
		for j: int in 8:
			etoile.append(p + Vector2.from_angle(PI * j / 4.0) * (r if j % 2 == 0 else r * 0.34))
		Lisse.polygone(ciel, etoile, Color(_accent, 0.45 + eclat * 0.55))
