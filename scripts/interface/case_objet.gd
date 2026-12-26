## Une case d'objet, la même dans le sac, sur le Mon, dans les recettes et la file. La couleur dit la qualité.
## Les pastilles disent le nombre, le cadenas, le porteur et si la pièce est meilleure que celle portée.
extends Button

const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Village := preload("res://scripts/interface/village.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const ETATS := ["normal", "hover", "pressed", "hover_pressed", "disabled"]
const VIDE := -1
## Un emplacement du Mon qui attend sa pièce : il se voit sur une carte comme sur le fond coloré.
const EN_ATTENTE := -2
const RAYON := 14

static var _boites := {}

## Ce que la page a rangé dans la case : pièces du groupe, recette… La case ne fait que le porter.
var contenu := {}
## Dernier état peint. Les pages se relisent chaque seconde, une case inchangée ne se redessine pas.
var etat := {}
## Pendant un glissé : la pièce tenue peut se poser ici.
var cible := false:
	set(valeur):
		if cible != valeur:
			cible = valeur
			queue_redraw()
var _habit := -3
## Les petites cases gardent des coins de même allure.
var _rayon := RAYON
var _porteur: Portrait


func _init(cote: float) -> void:
	custom_minimum_size = Vector2.ONE * cote
	size = custom_minimum_size
	toggle_mode = true
	_rayon = mini(RAYON, roundi(cote * 0.26))
	Carnet.rendre_accessible(self)
	add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, _rayon, 0, 0))
	afficher(null, VIDE)


## Une boîte par qualité, par état et par rayon, partagée par toutes les cases.
static func _boite(qualite: int, nom: String, rayon: int) -> StyleBoxFlat:
	var cle := [qualite, nom, rayon]
	if not _boites.has(cle):
		var boite: StyleBoxFlat
		if qualite == VIDE:
			boite = Style.boite(Color(Style.RAIL_BARRE, 0.55), Color.TRANSPARENT, 0, rayon, 0, 0)
		elif qualite == EN_ATTENTE:
			boite = Style.boite(Color(Style.BLANC, 0.6), Style.ETOILE_VIDE, 2, rayon, 0, 0)
		else:
			boite = Style.boite(Style.QUALITES_PALES[qualite], Style.QUALITES[qualite], 3 if rayon > 8 else 2, rayon, 0, 0)
		if nom.contains("hover"):
			boite.bg_color = Style.BLANC
		_boites[cle] = boite
	return _boites[cle]


## `signes`, tous facultatifs : nombre, complet (assez pour une fusion), verrou, mieux (que la pièce portée),
## pale (emplacement vide : le dessin reste lisible, en retrait).
func afficher(dessin: Texture2D, rang: int, signes := {}) -> void:
	var nouvel := {"dessin": dessin, "rang": rang}
	nouvel.merge(signes)
	if nouvel == etat:
		return
	etat = nouvel
	var habit := EN_ATTENTE if rang == VIDE and dessin != null else rang
	if _habit != habit:
		_habit = habit
		for nom: String in ETATS:
			add_theme_stylebox_override(nom, _boite(habit, nom, _rayon))
	queue_redraw()


func porteur(p: Partie, c: Dictionary) -> void:
	if c.is_empty():
		if _porteur != null:
			_porteur.hide()
		return
	if _porteur == null:
		_porteur = Portrait.new()
		_porteur.process_mode = PROCESS_MODE_DISABLED
		_porteur.position = Vector2(17, size.y - 4)
		add_child(_porteur)
	Village.portrait(p, _porteur, c, 27)


func _draw() -> void:
	if etat.dessin != null:
		var cote := minf(size.x, size.y) * 0.78
		draw_texture_rect(etat.dessin, Rect2((size - Vector2.ONE * cote) / 2, Vector2.ONE * cote), false,
			Color(1, 1, 1, 0.38 if etat.get("pale", false) else 1.0))
	if etat.get("nombre", 0) > 1:
		_pastille("×%d" % etat.nombre, etat.get("complet", false))
	if etat.get("verrou", false):
		_cadenas(Vector2(12, 12))
	if etat.get("mieux", false):
		var centre := Vector2(size.x - 11, 11)
		Lisse.cercle(self, centre, 10, Style.BLANC)
		Lisse.cercle(self, centre, 8.5, Style.REUSSITE_TEXTE)
		Lisse.polyligne(self, PackedVector2Array([centre + Vector2(-3.8, -0.4), centre + Vector2(0, -4.2),
			centre + Vector2(3.8, -0.4)]), Style.BLANC, 2.0)
		Lisse.ligne(self, centre + Vector2(0, -3.6), centre + Vector2(0, 4.4), Style.BLANC, 2.0)
	if cible:
		var forme := Style.anneau_selection(_rayon)
		forme.border_color = Style.REUSSITE
		draw_style_box(forme, Rect2(Vector2.ZERO, size))
	elif button_pressed:
		draw_style_box(Style.anneau_selection(_rayon), Rect2(Vector2.ZERO, size))


## Jaune : assez d'exemplaires pour une fusion.
func _pastille(texte: String, complete: bool) -> void:
	var police := Style.fonte(800)
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
	var cadre := Rect2(size.x - largeur - 2, size.y - 19, largeur, 17)
	Lisse.rect(self, cadre.grow(1.5), Style.BLANC, 10)
	Lisse.rect(self, cadre, Style.JAUNE if complete else Style.RAIL, 8.5)
	draw_string(police, cadre.position + Vector2(5, 13), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Style.ENCRE if complete else Style.BLANC)


func _cadenas(centre: Vector2) -> void:
	Lisse.cercle(self, centre, 10, Style.BLANC)
	Lisse.cercle(self, centre, 8.5, Style.RAIL)
	Lisse.arc(self, centre + Vector2(0, -1), 2.6, PI, TAU, Style.BLANC, 1.6)
	Lisse.rect(self, Rect2(centre + Vector2(-4, -1), Vector2(8, 5.6)), Style.BLANC, 1.5)
