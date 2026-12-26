## Le cadre à droite de la grille de la Collection, quand un clic sur une carte y fait entrer le Mon : combinateur et
## nurserie. Les places en haut, les potentiels sur 100 en colonnes, et dessous ce qui peut en sortir.
extends Control

signal modification
signal selection_changee

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const CLES := Partie.Caracteristiques.APTITUDES
const TAILLE := Vector2(350, 526)
## La carte blanche sous les places ou le Mon sorti. Dedans, le numéro du Mon, puis cinq colonnes égales.
const CARTE := Rect2(0, 166, 350, 360)
const BORD := 14.0
const MARGE := 48.0
const COLONNE := 57.0
const PLACE := Vector2(108, 150)
## Un Mon seulement survolé, et les cases vides.
const PALE := 0.55

var partie: Partie
## Les Mons déjà entrés, dans l'ordre des places.
var choix: Array[int] = []
## En dessous de ce nombre de Mons libres, une espèce reste grisée.
var minimum := 1
var places: Array[Button] = []
var resultat: Array[Label] = []
var _survol := 0
var _entetes: Array[Label] = []
var _lignes: Array = []
var _portraits: Array[Portrait] = []
## Le Mon sorti, sur la couleur de son métier.
var _portrait := Portrait.new()
var _fond_sorti := Style.Vedette.new()
var _largeur_sorti := 180.0
var _fonds: Array[Style.Vedette] = []


func _init(p: Partie) -> void:
	partie = p
	size = TAILLE
	mouse_filter = MOUSE_FILTER_IGNORE
	var carte := Panel.new()
	carte.position = CARTE.position
	carte.size = CARTE.size
	carte.mouse_filter = MOUSE_FILTER_IGNORE
	carte.add_theme_stylebox_override("panel", Style.carte())
	add_child(carte)
	_fond_sorti.hide()
	_portrait.avec_ombre = false
	add_child(_fond_sorti)


# --- Ce que chaque cadre décide ----------------------------------------------------------------------------------

## Pourquoi ce Mon ne peut pas entrer, "" s'il le peut.
func refus(_uid: int) -> String:
	return ""


## Au-dessus de la grille, devant toutes les espèces ("") ou dans la pile de l'une d'elles.
func consigne(_pile: String) -> String:
	return ""


## Sous une espèce, devant toutes les espèces.
func etiquette(libres: int) -> String:
	return Langues.texte("COMBI_LIBRES", [libres])


## Un clic sur la carte : le Mon entre, ou ressort s'il y était.
func basculer(_uid: int) -> void:
	pass


func actualiser() -> void:
	pass


func _actualiser_notes() -> void:
	pass


# --- Dessin commun -----------------------------------------------------------------------------------------------

## Le Mon survolé s'essaie, pâle, dans la prochaine place libre.
func survoler(uid: int) -> void:
	_survol = uid
	_actualiser_notes()


func _retirer(i: int) -> void:
	if i < choix.size() and choix[i] != 0:
		basculer(choix[i])


func _ajouter_place(x: float) -> void:
	var i := places.size()
	var place := Pose.bouton(self, Rect2(Vector2(x, 0), PLACE), _retirer.bind(i), 13)
	place.name = "Place%d" % i
	Pousse.relier(place, func() -> int: return choix[i] if i < choix.size() else 0)
	place.add_theme_color_override("font_disabled_color", Style.ENCRE)
	# Une place vide laisse voir le fond ; un Mon posé dedans a la carte blanche de la grille.
	place.add_theme_stylebox_override("disabled", Style.boite(Color(Style.BLANC, 0.4), Color(Style.BLANC, 0.9), 2, 20, 4, 3))
	place.add_theme_stylebox_override("normal", Style.boite(Style.BLANC, Style.CONTOUR, 2, 20, 4, 3))
	for etat: String in ["hover", "pressed"]:
		place.add_theme_stylebox_override(etat, Style.boite(Style.DANGER_PALE, Style.DANGER, 3, 20, 4, 3))
	places.append(place)
	var fond := Style.Vedette.new()
	fond.size = Vector2(PLACE.x, 124)
	fond.poser(Vector2(PLACE.x * 0.5, 112), 38)
	place.add_child(fond)
	_fonds.append(fond)
	_portraits.append(_dessin(place, Vector2(PLACE.x * 0.5, 118)))


## Le numéro passe sous le portrait, le signe d'une place vide reste au milieu.
func _remplir_place(i: int, c: Dictionary, vide: String, numero: String) -> void:
	var place := places[i]
	Village.portrait(partie, _portraits[i], c, 112)
	_fonds[i].visible = not c.is_empty()
	if not c.is_empty():
		_fonds[i].montrer(_metier(c))
	place.text = vide if c.is_empty() else numero
	place.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	place.add_theme_font_size_override("font_size", 38 if c.is_empty() else 14)
	for etat: String in ["normal", "hover", "pressed", "disabled"]:
		place.get_theme_stylebox(etat).content_margin_top = 3 if c.is_empty() else 122
	place.tooltip_text = "" if c.is_empty() else Pousse.aide(_titre(c))
	Style.desactiver(place, c.is_empty())


func _dessin(parent: Control, pied: Vector2, dessin := Portrait.new()) -> Portrait:
	dessin.process_mode = PROCESS_MODE_DISABLED
	dessin.position = pied
	dessin.hide()
	parent.add_child(dessin)
	return dessin


## Le Mon sorti, en grand sur la couleur de son métier.
func _montrer_sorti(c: Dictionary, taille: float) -> void:
	Village.portrait(partie, _portrait, c, taille)
	_fond_sorti.visible = _portrait.visible
	if not _portrait.visible:
		return
	_fond_sorti.size = Vector2(_largeur_sorti, _portrait.position.y + 14)
	_fond_sorti.position = Vector2(_portrait.position.x - _largeur_sorti * 0.5, 0)
	_fond_sorti.poser(Vector2(_largeur_sorti * 0.5, _portrait.position.y - 4), _largeur_sorti * 0.32)
	_fond_sorti.montrer(_metier(c), partie.steam.portrait(c).variante)


## Un parent parti n'a plus que son espèce.
func _metier(c: Dictionary) -> String:
	return str(partie.especes[c.espece].metier) if not c.has("stade") else partie.metier(c)


func _ajouter_entetes(y: float) -> void:
	for i: int in CLES.size():
		_entetes.append(Pose.texte(self, Rect2(MARGE + COLONNE * i, y, COLONNE, 18), 13, Style.SECONDAIRE))


## Le numéro du Mon, puis ses cinq notes sous les mêmes colonnes.
func _rangee(y: float, hauteur: float, taille: int) -> Array[Label]:
	var ligne: Array[Label] = [Pose.texte(self, Rect2(BORD, y, MARGE - BORD, hauteur), taille, Style.SECONDAIRE)]
	for i: int in CLES.size():
		ligne.append(Pose.texte(self, Rect2(MARGE + COLONNE * i, y, COLONNE, hauteur), taille, Style.ENCRE))
	return ligne


func _ajouter_filet(y: float) -> void:
	var filet := ColorRect.new()
	filet.color = Style.RAIL_BARRE
	filet.position = Vector2(BORD, y)
	filet.size = Vector2(CARTE.size.x - 2 * BORD, 2)
	filet.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(filet)


func _traduire_entetes() -> void:
	for i: int in CLES.size():
		_entetes[i].text = Village.nom(CLES[i])
	_egaliser(_entetes, 13)


## Toute la rangée prend la taille du texte le plus long.
static func _egaliser(labels: Array[Label], taille: int) -> void:
	var commune := taille
	for label: Label in labels:
		Pose.ajuster(label, taille)
		commune = mini(commune, label.get_theme_font_size("font_size"))
	for label: Label in labels:
		label.add_theme_font_size_override("font_size", commune)


static func _noter(label: Label, valeur: int, pale := false) -> void:
	label.text = str(valeur)
	label.add_theme_color_override("font_color", Style.REUSSITE_TEXTE if valeur >= 67 else
		(Style.DANGER_TEXTE if valeur <= 33 else Style.ENCRE))
	label.modulate.a = PALE if pale else 1.0


## Les cinq potentiels d'un Mon, des tirets sans lui.
func _noter_ligne(ligne: Array[Label], c: Dictionary, pale: bool) -> void:
	ligne[0].text = "—" if c.is_empty() else "#%d" % c.uid
	Pose.ajuster(ligne[0], 14)
	ligne[0].modulate.a = PALE if pale else 1.0
	for i: int in CLES.size():
		if c.is_empty():
			ligne[i + 1].text = "—"
			ligne[i + 1].add_theme_color_override("font_color", Style.SECONDAIRE)
			ligne[i + 1].modulate.a = PALE
		else:
			_noter(ligne[i + 1], c.potentiel[CLES[i]], pale)


## Un parent parti ne laisse que son espèce et son numéro : son premier nom.
func _titre(c: Dictionary) -> String:
	return "%s #%d" % [Langues.nom_mon(partie.especes[c.espece], c), c.uid]
