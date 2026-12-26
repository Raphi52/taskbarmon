## Le menu de gauche : une capsule sombre et translucide, des icônes pleines séparées d'un court trait, et un ovale vert
## vif sur l'onglet ouvert. Le nom d'un onglet s'affiche à côté de son icône, au survol ou au clavier.
extends VBoxContainer

const Style := preload("res://scripts/interface/style.gd")

const ONGLET := Vector2(56, 60)
const TRAIT := Vector2(18, 2)

var _trait := Style.boite(Color(Style.TRAIT, 0.45), Color.TRANSPARENT, 0, 1, 0, 0)


func _init() -> void:
	add_theme_constant_override("separation", 4)
	sort_children.connect(queue_redraw)


## Un trait entre deux onglets voisins, sauf de part et d'autre de l'onglet ouvert.
func _draw() -> void:
	var precedent: Button = null
	for enfant: Control in get_children():
		if not enfant.visible:
			continue
		var bouton := enfant as Button
		if bouton != null and precedent != null and not bouton.button_pressed and not precedent.button_pressed:
			var milieu := Vector2(size.x, precedent.get_rect().end.y + bouton.position.y) / 2
			draw_style_box(_trait, Rect2((milieu - TRAIT / 2).round(), TRAIT))
		precedent = bouton


class OngletRail extends Button:
	## Le nom de l'onglet, dans la langue du jeu.
	var nom := "":
		set(valeur):
			nom = valeur
			accessibility_name = valeur
			_ecrire()
	## Une nouvelle ajoutée au nom, par exemple un bilan à lire.
	var precision := "":
		set(valeur):
			precision = valeur
			_ecrire()
	var etiquette := Label.new()

	func _init() -> void:
		Style.onglet_rail(self)
		custom_minimum_size = ONGLET
		Style.pastille(etiquette, Style.RAIL, Style.BLANC, 14)
		var fond: StyleBoxFlat = etiquette.get_theme_stylebox("normal")
		fond.set_corner_radius_all(15)
		fond.content_margin_left = 13
		fond.content_margin_right = 13
		etiquette.custom_minimum_size.y = 30
		etiquette.mouse_filter = MOUSE_FILTER_IGNORE
		etiquette.hide()
		add_child(etiquette)
		for changement: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, visibility_changed]:
			changement.connect(_suivre_etiquette)

	## Un bouton se redessine quand il s'ouvre ou se ferme : les traits du rail suivent.
	func _draw() -> void:
		(get_parent() as CanvasItem).queue_redraw()

	func _ecrire() -> void:
		etiquette.text = nom if precision.is_empty() else "%s · %s" % [nom, precision]
		etiquette.size = etiquette.get_minimum_size()
		etiquette.position = Vector2(ONGLET.x + 10, (ONGLET.y - etiquette.size.y) / 2)

	func _suivre_etiquette() -> void:
		etiquette.visible = is_visible_in_tree() and (is_hovered() or has_focus(true))
