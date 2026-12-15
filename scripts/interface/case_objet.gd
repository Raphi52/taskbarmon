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

static var _boites := {}

## Ce que la page a rangé dans la case : pièces du groupe, recette… La case ne fait que le porter.
var contenu := {}
## Dernier état peint. Les pages se relisent chaque seconde, une case inchangée ne se redessine pas.
var etat := {}
var _habit := -2
var _porteur: Portrait


func _init(cote: float) -> void:
	custom_minimum_size = Vector2.ONE * cote
	size = custom_minimum_size
	toggle_mode = true
	Carnet.rendre_accessible(self)
	afficher(null, VIDE)


## Une boîte par qualité et par état, partagée par toutes les cases.
static func _boite(qualite: int, nom: String) -> StyleBoxFlat:
	var cle := [qualite, nom]
	if not _boites.has(cle):
		var choisie := nom.contains("pressed")
		var boite: StyleBoxFlat
		if qualite == VIDE:
			boite = Style.boite(Color("1f110e8c"), Style.OR if choisie else Color(Style.OR, 0.28), 3 if choisie else 2, 12, 0, 0)
		else:
			var teinte := Objets.couleur(qualite)
			var fond := Style.CREME.lerp(teinte, 0.12 if qualite == 0 else 0.34)
			boite = Style.boite(fond, Color("fffbe6") if choisie else teinte, 4 if choisie else 3, 12, 0, 0)
			if choisie:
				boite.shadow_color = Style.OR
				boite.shadow_size = 3
		if nom.contains("hover"):
			boite.bg_color = boite.bg_color.lightened(0.35) if qualite != VIDE else Color(Style.OR, 0.22)
		_boites[cle] = boite
	return _boites[cle]


## `signes`, tous facultatifs : nombre, complet (assez pour une fusion), verrou, mieux (que la pièce portée),
## pale (recette impayable ou emplacement vide : le dessin reste lisible, en retrait).
func afficher(dessin: Texture2D, rang: int, signes := {}) -> void:
	var nouvel := {"dessin": dessin, "rang": rang}
	nouvel.merge(signes)
	if nouvel == etat:
		return
	etat = nouvel
	if _habit != rang:
		_habit = rang
		for nom: String in ETATS:
			add_theme_stylebox_override(nom, _boite(rang, nom))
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
		var cote := minf(size.x, size.y) - 14
		draw_texture_rect(etat.dessin, Rect2((size - Vector2.ONE * cote) / 2, Vector2.ONE * cote), false,
			Color(1, 1, 1, 0.34 if etat.get("pale", false) else 1.0))
	if etat.get("nombre", 0) > 1:
		_pastille("×%d" % etat.nombre, Style.ORANGE if etat.get("complet", false) else Style.CREME)
	if etat.get("verrou", false):
		_cadenas(Vector2(14, 15))
	if etat.get("mieux", false):
		var centre := Vector2(size.x - 13, 13)
		Lisse.cercle(self, centre, 11, Style.CONTOUR)
		Lisse.cercle(self, centre, 9, Color("2fae72"))
		Lisse.polygone(self, PackedVector2Array([centre + Vector2(0, -6), centre + Vector2(6, 1), centre + Vector2(2, 1),
			centre + Vector2(2, 6), centre + Vector2(-2, 6), centre + Vector2(-2, 1), centre + Vector2(-6, 1)]), Color.WHITE)


func _pastille(texte: String, fond: Color) -> void:
	var police := Style.theme().get_font("font", "Button")
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 11
	var cadre := Rect2(size.x - largeur - 3, size.y - 22, largeur, 19)
	Lisse.rect(self, cadre, Style.CONTOUR, 9.5)
	Lisse.rect(self, cadre.grow(-1.5), fond, 8)
	draw_string(police, cadre.position + Vector2(5.5, 14), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.CONTOUR)


func _cadenas(centre: Vector2) -> void:
	Lisse.cercle(self, centre, 11, Style.CONTOUR)
	Lisse.cercle(self, centre, 9, Style.OR)
	Lisse.arc(self, centre + Vector2(0, -1.5), 3.2, PI, TAU, Style.CONTOUR, 1.8)
	Lisse.rect(self, Rect2(centre + Vector2(-5, -1.5), Vector2(10, 7.5)), Style.CONTOUR, 2)
