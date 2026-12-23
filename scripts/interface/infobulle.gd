## Infobulle d'une créature survolée : son nom (dans la langue du jeu, selon son stade), son niveau, son métier, et
## « Rare », « Sauvage » ou « Vigoureuse » s'il y a lieu. Posée par scripts/interface/interface.gd dans une petite fenêtre au-dessus
## de la bande, qui ne prend ni le focus ni les clics.
extends PanelContainer

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")

var _nom: Label = null
var _details: Label = null
var _marque: Label = null


func _init() -> void:
	theme = Style.theme()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Style.boite(Style.CREME, Style.CONTOUR, 2, 10, 10, 5))
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 0)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(colonne)
	_nom = Label.new()
	_nom.add_theme_font_override("font", Style.gras(Style.theme().default_font))
	_nom.add_theme_font_size_override("font_size", 14)
	colonne.add_child(_nom)
	_details = Label.new()
	_details.add_theme_font_size_override("font_size", Style.TAILLE_PETIT)
	colonne.add_child(_details)
	_marque = Label.new()
	_marque.add_theme_font_size_override("font_size", Style.TAILLE_PETIT)
	colonne.add_child(_marque)


## `fiche` : espèce de donnees/especes.json. `variante` > 0 : rare. `sauvage` : elle traverse la bande.
func montrer(fiche: Dictionary, niveau: int, stade: int, variante: int, sauvage: bool,
		vigoureuse := false) -> void:
	_nom.text = Langues.nom_espece(fiche, stade)
	_details.text = "%s · %s" % [Langues.texte("INFOBULLE_NIVEAU", [niveau]), Langues.metier(str(fiche.get("metier", "")))]
	var marques := PackedStringArray()
	if sauvage:
		marques.append(Langues.texte("INFOBULLE_SAUVAGE"))
	elif variante > 0:
		marques.append(Langues.texte("INFOBULLE_RARE"))
	if vigoureuse:
		marques.append(Langues.texte("SAUVAGE_VIGOUREUSE"))
	_marque.visible = not marques.is_empty()
	_marque.text = " · ".join(marques)
	_marque.add_theme_color_override("font_color", Style.ROSE.darkened(0.2) if sauvage else Color("c98a00"))
	size = Vector2.ZERO
	reset_size()


## Lignes montrées (tests).
func lignes() -> Array[String]:
	var textes: Array[String] = [_nom.text, _details.text]
	if _marque.visible:
		textes.append(_marque.text)
	return textes
