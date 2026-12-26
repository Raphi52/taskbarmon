## Infobulle d'une créature survolée : son nom (dans la langue du jeu, selon son stade), son niveau, son métier, et
## « Rare », « Sauvage » ou « Vigoureuse » s'il y a lieu, puis le geste
## qui ouvre ses compétences si elle est à nous. Posée par scripts/interface/interface.gd dans une petite fenêtre au-dessus
## de la bande, qui ne prend ni le focus ni les clics.
extends PanelContainer

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")

## Fonds des marques : rose pour une passante, jaune pour une rare de l'équipe.
const SAUVAGE := Style.COMBAT_PALE

var _puce := Style.Puce.new("", 30.0)
var _nom := Label.new()
var _details := Label.new()
var _marque := Label.new()
var _geste := Label.new()


func _init() -> void:
	theme = Style.theme()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Le bord sombre détache la carte blanche d'une page blanche ouverte derrière elle.
	add_theme_stylebox_override("panel", Style.boite(Style.BLANC, Style.RAIL, 2, 14, 11, 8))
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 9)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rangee)
	_puce.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(_puce)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 0)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(colonne)
	_nom.add_theme_font_override("font", Style.fonte(800))
	_nom.add_theme_font_size_override("font_size", 16)
	colonne.add_child(_nom)
	_details.add_theme_font_override("font", Style.fonte(700))
	_details.add_theme_font_size_override("font_size", 13)
	_details.add_theme_color_override("font_color", Style.SECONDAIRE)
	colonne.add_child(_details)
	_marque.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	colonne.add_child(_marque)
	Style.texte_carte(_geste, 12, 700, Style.SECONDAIRE)
	colonne.add_child(_geste)


## `fiche` : espèce de donnees/especes.json. `variante` > 0 : rare. `sauvage` : elle traverse la bande.
func montrer(fiche: Dictionary, niveau: int, stade: int, variante: int, sauvage: bool,
		vigoureuse := false, surnom := "") -> void:
	_puce.metier = str(fiche.get("metier", ""))
	_nom.text = Langues.nom_espece(fiche, stade) if surnom.is_empty() else surnom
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
	Style.pastille(_marque, SAUVAGE if sauvage else Style.JAUNE, Style.DANGER_TEXTE if sauvage else Style.ENCRE, 12)
	_geste.visible = not sauvage
	_geste.text = Langues.texte("COMP_CLIC_DROIT")
	size = Vector2.ZERO
	reset_size()


## Lignes montrées (tests).
func lignes() -> Array[String]:
	var textes: Array[String] = [_nom.text, _details.text]
	if _marque.visible:
		textes.append(_marque.text)
	if _geste.visible:
		textes.append(_geste.text)
	return textes
