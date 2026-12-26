## La carte haute d'un Mon dans la grille de la Collection (art/direction-artistique.md) : numéro, grand portrait, coupe
## en biais, nom en filigrane, l'autre stade en petit, puce de métier et nom. Une espèce inconnue reste en silhouette.
##
## Les images ne sont chargées qu'à l'approche de l'écran (`charger`) et rendues ensuite (`liberer`) : quarante cartes à
## deux dessins de 512 px prendraient plus de 100 Mo.
extends Control

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

enum Etat { INCONNUE, VUE, OBTENUE }

## La carte dans sa cellule : autour, la place de l'anneau de sélection et des cartes du dessous d'une pile.
const FACE := Rect2(5, 6, 129, 224)
const CELLULE := Vector2(139, 236)
const COUPE := 126.0
const PENTE := 0.36397
const BANDEAU := 24.0
const PIED := 27.0
const SURVOL := 1.03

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
## Tout ce qui est découpé par les coins ronds de la carte.
var boite := Panel.new()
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
var _mini := Vignette.new()
var _anneau := Panel.new()
var _biais := Control.new()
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
	boite.size = FACE.size
	boite.mouse_filter = MOUSE_FILTER_IGNORE
	boite.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var metier: String = fiche.get("metier", "")
	var connue := etat != Etat.INCONNUE
	boite.add_theme_stylebox_override("panel", Style.boite(Style.METIERS_PALES.get(metier, Style.RAIL_BARRE) if connue
		else Style.RAIL_BARRE, Color.TRANSPARENT, 0, 20, 0, 0))
	_corps.add_child(boite)
	vignette = Vignette.new(fiche, etat, false)
	vignette.size = FACE.size
	vignette.cadrer(168, Vector2(64, 162))
	boite.add_child(vignette)
	_biais.size = FACE.size
	_biais.mouse_filter = MOUSE_FILTER_IGNORE
	_biais.draw.connect(_peindre_biais)
	boite.add_child(_biais)
	var stade: int = fiche.get("portrait", {}).get("stade", 1)
	titre = Langues.texte("COLLECTION_INCONNUE") if not connue else Langues.nom_espece(fiche, stade)
	# Le nom de la pile ne change pas quand l'un des Mons évolue.
	nom.text = Langues.nom_espece(fiche) if nombre > 1 and connue else titre
	if connue:
		_poser_filigrane(Style.METIERS.get(metier, Style.SECONDAIRE))
	_mini.size = FACE.size
	_mini.cadrer(52, Vector2(64, 195))
	boite.add_child(_mini)
	var bandeau := Panel.new()
	bandeau.size = Vector2(FACE.size.x, BANDEAU)
	bandeau.mouse_filter = MOUSE_FILTER_IGNORE
	bandeau.add_theme_stylebox_override("panel", Style.boite(Color(Style.BLANC, 0.85), Color.TRANSPARENT, 0, 0, 0, 0))
	boite.add_child(bandeau)
	var chiffre := Label.new()
	chiffre.name = "Numero"
	chiffre.text = numero
	chiffre.position = Vector2(10, 0)
	chiffre.size = Vector2(66, BANDEAU)
	chiffre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chiffre.mouse_filter = MOUSE_FILTER_IGNORE
	chiffre.add_theme_font_override("font", Style.fonte(700))
	chiffre.add_theme_font_size_override("font_size", 13)
	chiffre.add_theme_color_override("font_color", Style.SECONDAIRE)
	boite.add_child(chiffre)
	if connue:
		var puce := Style.Puce.new(metier)
		puce.position = Vector2(FACE.size.x - 31, FACE.size.y - 56)
		boite.add_child(puce)
	_pied.position = Vector2(0, FACE.size.y - PIED)
	_pied.size = Vector2(FACE.size.x, PIED)
	_pied.mouse_filter = MOUSE_FILTER_IGNORE
	boite.add_child(_pied)
	nom.name = "Nom"
	nom.position = Vector2(4, FACE.size.y - PIED - 1)
	nom.size = Vector2(FACE.size.x - 8, PIED)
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
		coche.position = Vector2(FACE.size.x - 23, 4)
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


## Le nom de l'espèce en grand et pâle, le long de la coupe.
func _poser_filigrane(couleur: Color) -> void:
	var filigrane := Label.new()
	filigrane.name = "Filigrane"
	filigrane.text = Langues.nom_espece(fiche).to_upper()
	filigrane.mouse_filter = MOUSE_FILTER_IGNORE
	# Le lecteur d'écran a déjà le nom.
	filigrane.accessibility_name = " "
	filigrane.add_theme_font_override("font", Style.fonte(900))
	filigrane.add_theme_font_size_override("font_size", 23)
	filigrane.add_theme_color_override("font_color", Color(couleur, 0.17))
	boite.add_child(filigrane)
	var taille := Style.fonte(900).get_string_size(filigrane.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23)
	filigrane.position = Vector2(-6, 141)
	filigrane.size = taille
	filigrane.pivot_offset = taille * 0.5
	filigrane.rotation = deg_to_rad(-20)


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
	# L'autre stade, dans la même variante : ce que ce Mon devient, ou d'où il vient.
	var autre := fiche.duplicate()
	var portrait: Dictionary = fiche.get("portrait", {"uid": 0, "stade": 1, "variante": 0, "decalage_teinte": 0.0}).duplicate()
	portrait.stade = 1 if portrait.stade == 2 else 2
	portrait.erase("accessoires")
	autre.portrait = portrait
	_mini.montrer(autre, etat)


func liberer() -> void:
	vignette.vider()
	_mini.vider()


# --- Étiquettes ----------------------------------------------------------------------------------------------------

## Sous le bandeau : combien d'exemplaires, ou le niveau, ou pourquoi ce Mon n'est pas libre.
func etiqueter(texte: String, p_nom := "Etiquette") -> Label:
	var l := Label.new()
	l.name = p_nom
	l.mouse_filter = MOUSE_FILTER_IGNORE
	Style.pastille_sombre(l)
	l.position = Vector2(6, BANDEAU + 5)
	_corps.add_child(l)
	ecrire_etiquette(l, texte)
	return l


static func ecrire_etiquette(l: Label, texte: String) -> void:
	l.text = texte
	var police := l.get_theme_font("font")
	var taille := 12
	var place := FACE.size.x - 12 - 14
	while taille > 10 and police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > place:
		taille -= 1
	l.add_theme_font_size_override("font_size", taille)
	l.reset_size()


## Les variantes rares déjà trouvées, à côté de la coche.
func etoiler(obtenues: Array[bool]) -> void:
	var etoiles := Etoiles.new(obtenues, 12.0, 5.0)
	etoiles.position = Vector2(FACE.size.x - 66, 0)
	etoiles.size = Vector2(40, BANDEAU)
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
	tooltip_text = "%s\n%s" % [titre, detail]
	if not motif.is_empty():
		tooltip_text += "\n" + motif


# --- Mouvements et marques -----------------------------------------------------------------------------------------

## Ce Mon n'entre pas dans le cadre de droite : la carte pâlit, sa raison reste nette.
func bloquer(raison: String) -> void:
	motif = raison
	var voile := ColorRect.new()
	voile.color = Color(Style.PALE_SURVOL, 0.66)
	voile.size = FACE.size
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	boite.add_child(voile)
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
	_pied.add_theme_stylebox_override("panel", Style.boite(pied, Color.TRANSPARENT, 0, 0, 0, 0))


func _grandir(echelle: float) -> void:
	if not is_inside_tree() or not motif.is_empty():
		return
	if _mouvement != null:
		_mouvement.kill()
		_corps.modulate.a = 1.0
		_corps.position = FACE.position
	_mouvement = create_tween()
	_mouvement.tween_property(_corps, "scale", Vector2.ONE * echelle, Style.DUREE_SURVOL).set_ease(Tween.EASE_OUT) \
		.set_trans(Tween.TRANS_QUAD)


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
		_corps.draw_style_box(Style.boite(Style.BLANC.darkened(0.06 * i), Color(Style.FOND_HAUT, 0.55), 1, 20, 0, 0), dos)


func _peindre_biais() -> void:
	var milieu := FACE.size.x * 0.5
	var gauche := Vector2(-10, COUPE + PENTE * (milieu + 10))
	var droite := Vector2(FACE.size.x + 10, COUPE - PENTE * (milieu + 10))
	Lisse.polygone(_biais, PackedVector2Array([gauche, droite, Vector2(droite.x, FACE.size.y + 4), Vector2(gauche.x, FACE.size.y + 4)]),
		Style.CARTE_BAS.lerp(Style.BLANC, 0.6))
	Lisse.ligne(_biais, gauche, droite, Style.BLANC, 3)


func _peindre_coche(coche: Control) -> void:
	var centre := coche.size * 0.5
	Lisse.cercle(coche, centre, 8.0, Style.REUSSITE_TEXTE)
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
			Lisse.polygone(self, etoile(Vector2(depart + _pas * i, size.y * 0.5), _rayon),
				Style.ETOILE if obtenues[i] else Style.ETOILE_VIDE)

	static func etoile(centre: Vector2, rayon: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i: int in 10:
			var a: float = -PI * 0.5 + PI * float(i) / 5.0
			points.append(centre + Vector2(cos(a), sin(a)) * (rayon if i % 2 == 0 else rayon * 0.45))
		return points
