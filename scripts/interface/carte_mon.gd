## La carte d'un Mon dans la grille de la Collection (art/direction-artistique.md) : le Mon en vedette sur la couleur de
## son métier, le cadre et l'étoile de sa rareté, son numéro en haut et son nom sur une plaque. Une espèce inconnue reste
## en silhouette.
##
## Les images ne sont chargées qu'à l'approche de l'écran (`charger`) et rendues ensuite (`liberer`) : quarante dessins de
## 512 px prendraient plus de 50 Mo.
extends Control

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

enum Etat { INCONNUE, VUE, OBTENUE }

## La carte dans sa cellule : autour, la place de l'anneau de sélection et des cartes du dessous d'une pile.
const FACE := Rect2(5, 9, 164, 199)
const CELLULE := Vector2(174, 214)
const BANDEAU := 30.0
const PIED := 30.0
## Côté du Mon, et place de ses pieds : ses oreilles et son outil passent par-dessus le cadre.
const COTE := 172.0
const PIEDS := Vector2(82, 164)
const SURVOL := 1.03
const ELAN := 1.08

var fiche: Dictionary
var uid: int
var nombre: int
var etat: Etat
var titre: String
## Infobulle et étiquette ; `rang` et `precision` en sont les deux moitiés, dans la fiche de droite.
var detail: String
var rang: String
var precision: String
var variantes: String
var statut: String
## Tout ce qui se lit sur la carte : numéro, étoiles, coche, nom.
var boite := Control.new()
var vignette: Vignette
var nom := Label.new()
var niveau: Label
## Déjà dans le cadre de droite, ou pourquoi il n'y entre pas (code, puis texte montré à la place du niveau).
var choisie := false:
	set(valeur):
		choisie = valeur
		_cercler()
var refus := ""
var motif := ""
var _active := false
var _corps := Control.new()
var _fond := Style.Vedette.new(20.0)
var _medaille := Style.Medaille.new(40.0)
var _anneau := Panel.new()
var _pied := Panel.new()
var _mouvement: Tween


func _init(p_fiche: Dictionary, p_etat: Etat, p_nombre: int, numero: String) -> void:
	fiche = p_fiche
	etat = p_etat
	nombre = p_nombre
	uid = fiche.get("portrait", {}).get("uid", 0)
	custom_minimum_size = CELLULE
	_corps.position = FACE.position
	_corps.size = FACE.size
	_corps.pivot_offset = FACE.size * 0.5
	_corps.mouse_filter = MOUSE_FILTER_IGNORE
	_corps.draw.connect(_peindre_dos)
	add_child(_corps)
	var metier: String = fiche.get("metier", "")
	var connue := etat != Etat.INCONNUE
	var variante: int = fiche.get("portrait", {}).get("variante", 0) if connue else 0
	_fond.size = FACE.size
	_fond.montrer(metier if connue else "", variante)
	_fond.poser(PIEDS - Vector2(0, 4), 58)
	_corps.add_child(_fond)
	vignette = Vignette.new(fiche, etat, false)
	vignette.avec_ombre = false
	vignette.size = FACE.size
	vignette.pivot_offset = PIEDS
	vignette.cadrer(COTE, PIEDS)
	_corps.add_child(vignette)
	boite.size = FACE.size
	boite.mouse_filter = MOUSE_FILTER_IGNORE
	_corps.add_child(boite)
	var stade: int = fiche.get("portrait", {}).get("stade", 1)
	titre = Langues.texte("COLLECTION_INCONNUE") if not connue else Langues.nom_espece(fiche, stade)
	# Le nom de la pile ne change pas quand l'un des Mons évolue.
	nom.text = Langues.nom_espece(fiche) if nombre > 1 and connue else titre
	var chiffre := Label.new()
	chiffre.name = "Numero"
	chiffre.text = numero
	chiffre.position = Vector2(14, 9)
	chiffre.size = Vector2(66, 20)
	chiffre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chiffre.mouse_filter = MOUSE_FILTER_IGNORE
	Style.texte_cerne(chiffre, 14)
	boite.add_child(chiffre)
	_medaille.variante = variante
	_medaille.position = Vector2(FACE.size.x - 48, FACE.size.y - PIED - 44)
	boite.add_child(_medaille)
	_pied.position = Vector2(8, FACE.size.y - PIED - 8)
	_pied.size = Vector2(FACE.size.x - 16, PIED)
	_pied.mouse_filter = MOUSE_FILTER_IGNORE
	boite.add_child(_pied)
	if connue:
		var puce := Style.Puce.new(metier, 26)
		puce.position = _pied.position + Vector2(3, 2)
		boite.add_child(puce)
	nom.name = "Nom"
	nom.position = _pied.position + Vector2(31 if connue else 6, 0)
	nom.size = Vector2(_pied.size.x - (37 if connue else 12), PIED)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nom.mouse_filter = MOUSE_FILTER_IGNORE
	nom.add_theme_font_override("font", Style.fonte(800))
	nom.add_theme_color_override("font_color", Style.ENCRE)
	_ajuster(nom, 15, 11)
	boite.add_child(nom)
	if etat == Etat.OBTENUE:
		var coche := Control.new()
		coche.name = "Coche"
		coche.position = Vector2(FACE.size.x - 29, 11)
		coche.size = Vector2(16, 16)
		coche.mouse_filter = MOUSE_FILTER_IGNORE
		coche.draw.connect(_peindre_coche.bind(coche))
		boite.add_child(coche)
	_anneau.size = FACE.size
	_anneau.mouse_filter = MOUSE_FILTER_IGNORE
	_corps.add_child(_anneau)
	_cercler()
	mouse_entered.connect(_grandir.bind(SURVOL))
	mouse_exited.connect(_grandir.bind(1.0))


## Un texte long réduit sa police ; au-delà, il finit en points de suspension.
static func _ajuster(l: Label, taille: int, minimum: int) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var police := l.get_theme_font("font")
	while taille > minimum and police.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > l.size.x:
		taille -= 1
	l.add_theme_font_size_override("font_size", taille)


# --- Images à la demande -------------------------------------------------------------------------------------------

func charger() -> void:
	if vignette.chargee():
		return
	vignette.montrer(fiche, etat)


func liberer() -> void:
	vignette.vider()


# --- Étiquettes ----------------------------------------------------------------------------------------------------

## Sous le bandeau : combien d'exemplaires, ou le niveau, ou pourquoi ce Mon n'est pas libre.
func etiqueter(texte: String, p_nom := "Etiquette") -> Label:
	var l := Label.new()
	l.name = p_nom
	l.mouse_filter = MOUSE_FILTER_IGNORE
	Style.pastille_sombre(l)
	l.position = Vector2(10, BANDEAU + 3)
	_corps.add_child(l)
	ecrire_etiquette(l, texte)
	return l


static func ecrire_etiquette(l: Label, texte: String) -> void:
	l.text = texte
	var police := l.get_theme_font("font")
	var taille := 12
	var place := FACE.size.x - 20 - 14
	while taille > 10 and police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > place:
		taille -= 1
	l.add_theme_font_size_override("font_size", taille)
	l.reset_size()


## Les variantes rares déjà trouvées, à côté de la coche.
func etoiler(obtenues: Array[bool]) -> void:
	var etoiles := Etoiles.new(obtenues, 12.0, 5.0)
	etoiles.position = Vector2(FACE.size.x - 74, 9)
	etoiles.size = Vector2(40, 20)
	boite.add_child(etoiles)


func actualiser_niveau(mon: Dictionary) -> void:
	if mon.has("objet_steam"):
		rang = "Steam"
		precision = Langues.texte("SHINY_TYPE", [["I", "II", "III"][mon.variante - 1]])
		detail = precision + " · Steam"
		if niveau != null:
			ecrire_etiquette(niveau, detail if motif.is_empty() else motif)
		tooltip_text = "%s\n%s\n%s" % [titre, detail, mon.objet_steam]
		return
	rang = Langues.texte("FICHE_NIVEAU", [mon.niveau])
	detail = rang
	if niveau == null:
		# La vitrine garde le compte des rares de l'espèce, déjà dans son infobulle.
		precision = variantes
		detail += " · " + variantes
		return
	precision = ""
	if fiche.portrait.variante != mon.variante:
		precision = Langues.texte("SHINY_TYPE", [["I", "II", "III"][fiche.portrait.variante - 1]])
	elif mon.variante > 0:
		precision = Langues.texte("INFOBULLE_RARE")
	if not precision.is_empty():
		detail += " · " + precision
	ecrire_etiquette(niveau, detail if motif.is_empty() else motif)
	tooltip_text = Pousse.aide("%s\n%s" % [titre, detail])
	if not motif.is_empty():
		tooltip_text += "\n" + motif


# --- Mouvements et marques -----------------------------------------------------------------------------------------

## Ce Mon n'entre pas dans le cadre de droite : la carte pâlit, sa raison reste nette.
func bloquer(raison: String) -> void:
	motif = raison
	var voile := Panel.new()
	voile.add_theme_stylebox_override("panel", Style.boite(Color(Style.PALE_SURVOL, 0.66), Color.TRANSPARENT, 0, 20, 0, 0))
	voile.size = FACE.size
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	_corps.add_child(voile)
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_ARROW


func activer(active: bool) -> void:
	_active = active
	_cercler()


func _cercler() -> void:
	_anneau.visible = _active or choisie
	var forme := Style.anneau_selection()
	if choisie:
		forme.border_color = Style.REUSSITE
	_anneau.add_theme_stylebox_override("panel", forme)
	var pied := Style.REUSSITE_CHOISIE if choisie else Style.BLANC
	_pied.add_theme_stylebox_override("panel", Style.boite(pied, Style.CONTOUR, 2, 11, 0, 0))


func _grandir(echelle: float) -> void:
	if not is_inside_tree() or not motif.is_empty():
		return
	if _mouvement != null:
		_mouvement.kill()
		_corps.modulate.a = 1.0
		_corps.position = FACE.position
	_mouvement = create_tween().set_parallel()
	_mouvement.tween_property(_corps, "scale", Vector2.ONE * echelle, Style.DUREE_SURVOL).set_ease(Tween.EASE_OUT) \
		.set_trans(Tween.TRANS_QUAD)
	# Le Mon grandit plus que sa carte : il vient vers la souris.
	_mouvement.tween_property(vignette, "scale", Vector2.ONE * (ELAN if echelle > 1.0 else 1.0), Style.DUREE_SURVOL) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## La carte monte à sa place, une fois, à l'ouverture de la page ou d'une pile.
func arriver(retard: float) -> void:
	if not is_inside_tree():
		return
	_corps.modulate.a = 0.0
	_corps.position = FACE.position + Vector2(0, 14)
	_mouvement = create_tween().set_parallel()
	_mouvement.tween_property(_corps, "modulate:a", 1.0, Style.DUREE_ARRIVEE).set_delay(retard)
	_mouvement.tween_property(_corps, "position", FACE.position, Style.DUREE_ARRIVEE).set_delay(retard) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


# --- Dessin --------------------------------------------------------------------------------------------------------

func _peindre_dos() -> void:
	var cadre := Rect2(Vector2.ZERO, FACE.size)
	for i: int in range(mini(2, nombre - 1), 0, -1):
		var dos := Rect2(cadre.position + Vector2(2.5, -2.5) * i, cadre.size)
		_corps.draw_style_box(Style.boite(Style.BLANC.darkened(0.06 * i), Style.CONTOUR, 2, 20, 0, 0), dos)


func _peindre_coche(coche: Control) -> void:
	var centre := coche.size * 0.5
	Lisse.cercle(coche, centre, 9.5, Style.CONTOUR)
	Lisse.cercle(coche, centre, 7.5, Style.REUSSITE_TEXTE)
	Lisse.polyligne(coche, PackedVector2Array([centre + Vector2(-3.4, 0.2), centre + Vector2(-0.8, 2.8),
		centre + Vector2(3.6, -2.6)]), Color.WHITE, 2.0)


## Un Mon immobile : celui du jeu (image de l'espèce, ou son dessin provisoire).
class Vignette:
	extends Control

	# Pose immobile du dessin provisoire : corps et ombre jusqu'à -17, outil jusqu'à +32.
	const GAUCHE := 17.0
	const DROITE := 32.0
	const SILHOUETTE := Color(0.09, 0.1, 0.2, 0.42)
	var avec_ombre := true
	var _creature: CreatureJeu = null
	var _cote := 100.0
	var _pied := Vector2(50, 100)

	## Sans `charge`, l'image attend `montrer`.
	func _init(fiche: Dictionary = {}, etat: int = Etat.INCONNUE, charge := true) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if charge and not fiche.is_empty():
			montrer(fiche, etat)

	## Côté de l'image et place de ses pieds, quel que soit le stade.
	func cadrer(cote: float, pied: Vector2) -> void:
		_cote = cote
		_pied = pied
		_placer()

	func chargee() -> bool:
		return _creature != null

	func montrer(fiche: Dictionary, etat: int) -> void:
		if _creature == null:
			_creature = CreatureJeu.new()
			_creature.process_mode = Node.PROCESS_MODE_DISABLED
			_creature.avec_ombre = avec_ombre
			add_child(_creature)
		_creature.configurer(fiche, {}, 0.0)
		_creature.modulate = SILHOUETTE if etat == Etat.INCONNUE else Color.WHITE
		_placer()

	func vider() -> void:
		if _creature != null:
			_creature.queue_free()
			_creature = null

	func _placer() -> void:
		if _creature == null:
			return
		var image := _creature.texture != null
		var echelle := _cote / (CreatureJeu.HAUTEUR_IMAGE if image else GAUCHE + DROITE)
		_creature.scale = Vector2.ONE * echelle
		_creature.position = _pied - Vector2(0.0 if image else (DROITE - GAUCHE) * echelle * 0.5, 0)


## Les variantes rares d'une espèce : une étoile par variante, dorée après découverte, pâle sinon.
class Etoiles:
	extends Control

	var obtenues: Array[bool] = []:
		set(valeur):
			obtenues = valeur
			queue_redraw()
	var _pas := 15.0
	var _rayon := 6.0

	func _init(p_obtenues: Array[bool] = [], pas := 15.0, rayon := 6.0) -> void:
		obtenues = p_obtenues
		_pas = pas
		_rayon = rayon
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var depart := size.x * 0.5 - _pas * (obtenues.size() - 1) * 0.5
		for i: int in obtenues.size():
			var centre := Vector2(depart + _pas * i, size.y * 0.5)
			Lisse.polygone(self, etoile(centre, _rayon + 2.5), Style.CONTOUR)
			Lisse.polygone(self, etoile(centre, _rayon),
				Style.ETOILE if obtenues[i] else Style.ETOILE_VIDE)

	static func etoile(centre: Vector2, rayon: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i: int in 10:
			var a: float = -PI * 0.5 + PI * float(i) / 5.0
			points.append(centre + Vector2(cos(a), sin(a)) * (rayon if i % 2 == 0 else rayon * 0.45))
		return points
