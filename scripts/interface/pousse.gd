## Le médaillon « pousse » : l'accès aux compétences d'un Mon, posé au coin de son portrait. Sa pastille compte les
## points encore à placer. Partout ailleurs où un Mon se voit, `relier` y mène par un clic droit
## (scripts/interface/panneau.gd).
extends Button

const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

## Marque des contrôles qui montrent un Mon : une fonction qui rend son numéro, 0 quand la place est vide.
const LIEN := &"mon"

var _points := 0


func _init() -> void:
	name = "Pousse"
	size = Vector2(44, 44)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for etat: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(etat, StyleBoxEmpty.new())


static func relier(cible: Control, mon: Callable) -> void:
	cible.set_meta(LIEN, mon)


## Le Mon montré par ce contrôle, ou par ce qui le contient. 0 : aucun.
static func montre_par(cible: Control) -> int:
	while cible != null:
		if cible.has_meta(LIEN):
			return cible.get_meta(LIEN).call()
		cible = cible.get_parent_control()
	return 0


## Une infobulle, et le geste qui mène aux compétences.
static func aide(texte: String) -> String:
	return texte + "\n" + Langues.texte("COMP_CLIC_DROIT")


func compter(points: int) -> void:
	tooltip_text = Langues.texte("COMP_OUVRIR")
	if points > 0:
		tooltip_text += "\n" + Langues.texte("FICHE_POINTS", [points])
	accessibility_name = tooltip_text.replace("\n", " · ")
	_points = points
	queue_redraw()


func _draw() -> void:
	var rayon := minf(size.x, size.y) * 0.5
	var centre := Vector2(rayon, rayon)
	if has_focus():
		Lisse.cercle(self, centre, rayon + 3.0, Style.INFO)
	Lisse.cercle(self, centre, rayon, Style.REUSSITE_CHOISIE if is_hovered() else Style.REUSSITE_PALE)
	var pied := centre + Vector2(0, rayon * 0.6)
	Lisse.ligne(self, pied, centre, Style.REUSSITE_TEXTE, rayon * 0.14)
	for sens: int in [-1, 1]:
		_feuille(centre + Vector2(0, rayon * 0.08), Vector2(sens * 0.66, -0.56) * rayon)
	if _points > 0:
		var pastille := Vector2(size.x - rayon * 0.28, rayon * 0.3)
		Lisse.cercle(self, pastille, 10.0, Style.BLANC)
		Lisse.cercle(self, pastille, 8.5, Style.REUSSITE_TEXTE)
		draw_string(Style.fonte(800), pastille + Vector2(-20, 4), str(_points), HORIZONTAL_ALIGNMENT_CENTER, 40, 12, Style.BLANC)


func _feuille(base: Vector2, axe: Vector2) -> void:
	var bord := axe.orthogonal() * 0.42
	var contour := PackedVector2Array()
	for sens: int in [1, -1]:
		var milieu := base + axe * 0.45 + bord * sens
		var debut := base if sens == 1 else base + axe
		var fin := base + axe if sens == 1 else base
		for i: int in 10:
			contour.append(debut.bezier_interpolate(milieu, milieu, fin, i / 10.0))
	Lisse.polygone(self, contour, Style.REUSSITE)
