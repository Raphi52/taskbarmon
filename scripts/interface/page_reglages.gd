## Onglet Réglages : la mise en page. Une carte par thème — la bande, le son, la langue, Windows, la sauvegarde — et, en bas,
## les actions qui restent en place quand les licences remplacent les cartes. Le panneau y pose ses commandes.
extends Control

const Style := preload("res://scripts/interface/style.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const ApercuBande := preload("res://scripts/interface/apercu_bande.gd")
const NOTICES := Rect2(112, 62, 1074, 454)

var page_refaite := true
var titre: Label
## Les cartes, cachées pendant la lecture des licences.
var options: Control
var bande: VBoxContainer
var son: VBoxContainer
var langue: VBoxContainer
var windows: VBoxContainer
var sauvegarde: VBoxContainer
var actions := HBoxContainer.new()
var apercus: Array[ApercuBande] = []


func _init(p_options: Control) -> void:
	size = Vector2(1200, 602)
	titre = Style.titre_page(self)
	options = p_options
	options.size = size
	options.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(options)
	bande = _carte(options, Rect2(112, 62, 640, 330))
	son = _carte(options, Rect2(112, 402, 640, 114))
	langue = _carte(options, Rect2(766, 62, 420, 214))
	windows = _carte(options, Rect2(766, 286, 420, 106))
	sauvegarde = _carte(options, Rect2(766, 402, 420, 114))
	var bas := _carte(self, Rect2(112, 526, 1074, 64))
	actions.add_theme_constant_override("separation", 12)
	bas.add_child(actions)


static func _carte(parent: Control, cadre: Rect2) -> VBoxContainer:
	var carte := Panel.new()
	carte.position = cadre.position
	carte.size = cadre.size
	carte.mouse_filter = MOUSE_FILTER_IGNORE
	carte.add_theme_stylebox_override("panel", Style.carte())
	parent.add_child(carte)
	var colonne := VBoxContainer.new()
	colonne.position = Vector2(16, 10)
	colonne.size = cadre.size - Vector2(32, 20)
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_theme_constant_override("separation", 6)
	carte.add_child(colonne)
	return colonne


static func filet(colonne: VBoxContainer) -> void:
	var trait_fin := ColorRect.new()
	trait_fin.color = Style.RAIL_BARRE
	trait_fin.custom_minimum_size.y = 1
	trait_fin.mouse_filter = MOUSE_FILTER_IGNORE
	colonne.add_child(trait_fin)


## Une disposition de la bande : son bureau en miniature, son nom dessous, un anneau jaune quand elle est choisie.
func ajouter_vue(rangee: HBoxContainer, vue: String, partie: Partie) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(144, 142)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 14)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var forme := Style.boite(Color("dfe4fa") if etat.contains("hover") else Style.BOUTON_CLAIR, Style.JAUNE,
			4 if etat.contains("pressed") else 0, 16, 4, 6)
		forme.content_margin_top = 106
		b.add_theme_stylebox_override(etat, forme)
	b.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, 16, 0, 0))
	rangee.add_child(b)
	var apercu := ApercuBande.new(vue, partie, Vector2(128, 96))
	apercu.position = Vector2(8, 8)
	b.add_child(apercu)
	apercus.append(apercu)
	return b
