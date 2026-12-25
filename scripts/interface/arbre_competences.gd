## Vue temporaire de la fiche. Seuls les cinq boutons visibles gardent une texture.
extends Control

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const COULEURS := [Color("ff9161"), Color("c29bff"), Color("8bdd87"), Color("72d8ed"), Color("ffafcc")]

var partie: Partie
var uid: int
var boutons: Array[Competence] = []
var automatique := Button.new()
var reinitialiser := Button.new()
var _aide := Label.new()


class Competence extends Button:
	var id := ""
	var icone: Texture2D
	var initiale := ""
	var couleur: Color
	var verrou := false
	var nom := Label.new()
	var rang := Label.new()
	var _fond_rang := Style.boite(Style.FAUVE, Style.CONTOUR, 1, 13, 4, 0)

	func _init(teinte: Color) -> void:
		couleur = teinte
		custom_minimum_size = Vector2(276, 88)
		# fix-ok: les coins du bouton standard dépassaient des médaillons arrondis.
		var vide := StyleBoxEmpty.new()
		for etat: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(etat, vide)
		for ligne: Label in [nom, rang]:
			ligne.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ligne.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ligne.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
			ligne.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(ligne)
		nom.add_theme_font_size_override("font_size", 15)
		nom.position = Vector2(78, 12)
		nom.size = Vector2(190, 31)
		rang.position = Vector2(90, 45)
		rang.size = Vector2(166, 29)
		rang.add_theme_color_override("font_color", Style.CREME)
		rang.add_theme_stylebox_override("normal", _fond_rang)

	func actualiser(f: Dictionary, actuel: int, bloque: bool, possible: bool) -> void:
		if id != f.id:
			icone = null
			id = f.id
			var chemin := "res://assets/competences/%s.png" % id
			if ResourceLoader.exists(chemin):
				icone = load(chemin) as Texture2D
		verrou = bloque
		disabled = not possible
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if possible else CURSOR_ARROW
		var langue := Langues.cle_des_noms()
		nom.text = f.noms[langue]
		initiale = nom.text.left(1).to_upper()
		_fond_rang.bg_color = Color("59606a") if verrou else (Color("25624c") if possible else Style.FAUVE)
		rang.text = "%d/%d" % [actuel, int(f.rangs)]
		if verrou:
			rang.text += " · " + Langues.texte("COMP_STADE")
		elif possible:
			rang.text += "   +1"
		var rang_effet := maxi(1, actuel)
		var description: String = f.descriptions[langue].format({
			"valeur": int(f.valeurs[rang_effet - 1]), "periode": int(f.get("periode", 0))})
		if actuel == 0:
			description = Langues.texte("COMP_PROCHAIN_RANG", [description])
		var type := Langues.texte("COMP_ATTAQUE" if f.has("periode") else "COMP_PASSIF")
		tooltip_text = "%s · %s · %s\n%s" % [nom.text, type, Langues.texte("COMP_RANG", [actuel]), description]
		# fix-ok: le lecteur d'écran lit l'infobulle comme nom du bouton, mais Godot 4.7.2 ne la relit pas quand elle
		# change seule (mesuré sur l'export, lot 5 conv-2550 : 2e attaque du Mon précédent après un changement de Mon).
		# Poser le même texte comme nom demande la relecture à chaque changement de Mon ou de rang.
		accessibility_name = tooltip_text
		queue_redraw()

	func _draw() -> void:
		var centre := Vector2(44, 44)
		var teinte := Color("bdc1c6") if verrou else couleur
		var fond := Style.PECHE_SURVOL if is_hovered() and not disabled else Style.CREME
		if verrou:
			fond = Color("dcdde0")
		var cadre := Rect2(Vector2.ZERO, size)
		Lisse.rect(self, cadre.grow(3), Style.CONTOUR, 24)
		var bord := Color("9699a1") if verrou else Style.ORANGE
		Lisse.rect(self, cadre, Style.VERT if has_focus() else bord, 21)
		Lisse.rect(self, cadre.grow(-4), fond, 18)
		Lisse.ligne(self, Vector2(24, 7), Vector2(size.x - 24, 7), Color.WHITE, 2)
		Lisse.cercle(self, centre, 34, Style.CONTOUR)
		Lisse.cercle(self, centre, 31, teinte.darkened(0.28))
		Lisse.cercle(self, centre + Vector2.UP * 3, 28, teinte)
		if icone != null:
			draw_texture_rect(icone, Rect2(centre - Vector2.ONE * 29, Vector2.ONE * 58), false,
				Color(Color.WHITE, 0.4) if verrou else Color.WHITE)
		else:
			Lisse.arc(self, centre, 24, 3.8, 4.7, Color.WHITE, 3)
			draw_string(get_theme_font("font"), Vector2(12, 53), initiale, HORIZONTAL_ALIGNMENT_CENTER, 64, 27, Style.CONTOUR)


func _init(p: Partie) -> void:
	partie = p
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(876, 370)
	for teinte: Color in COULEURS:
		var bouton := Competence.new(teinte)
		bouton.pressed.connect(_placer.bind(bouton))
		boutons.append(bouton)
		add_child(bouton)
	var barre := PanelContainer.new()
	barre.add_theme_stylebox_override("panel", Village.cuir(18, 6))
	add_child(barre)
	barre.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	barre.offset_top = -64
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	barre.add_child(ligne)
	_aide.size_flags_horizontal = SIZE_EXPAND_FILL
	_aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aide.add_theme_color_override("font_color", Style.CREME)
	_aide.add_theme_font_size_override("font_size", 16)
	ligne.add_child(_aide)
	for action: Button in [automatique, reinitialiser]:
		action.custom_minimum_size = Vector2(148, 38)
		action.size_flags_vertical = SIZE_SHRINK_CENTER
		action.add_theme_stylebox_override("normal", Style.dore())
		action.pressed.connect(_mode.bind(action == automatique))
		ligne.add_child(action)
	resized.connect(_disposer)


func actualiser(id: int) -> void:
	uid = id
	var mon := partie.trouver(uid)
	var c := partie.competences
	var fiches := c.arbre(mon.espece)
	for i: int in fiches.size():
		var f: Dictionary = fiches[i]
		# fix-ok: avec mon.stade lu dans un Dictionary, Godot 4.7.2 ne déduit pas le type de verrou avec :=.
		var verrou: bool = str(f.id).ends_with("_a2") and mon.stade < 2
		boutons[i].actualiser(f, c.rang(mon, f.id), verrou, c.peut_placer(mon, f.id))
	automatique.text = Langues.texte("ROLE_AUTO")
	Style.desactiver(automatique, mon.auto_competences)
	reinitialiser.text = Langues.texte("COMP_RESET")
	Style.desactiver(reinitialiser, not mon.auto_competences and mon.rangs.is_empty())
	reinitialiser.tooltip_text = Langues.texte("COMP_GRATUIT")
	_aide.text = Langues.texte("COMP_AIDE_AUTO" if mon.auto_competences else "COMP_AIDE_MANUEL")
	if c.points(mon) == 0:
		_aide.text = Langues.texte("COMP_DEBUT")
	elif not mon.auto_competences and c.disponibles(mon) == 0:
		_aide.text = Langues.texte("COMP_EPUISE")


func _placer(bouton: Competence) -> void:
	var mon := partie.trouver(uid)
	if not mon.is_empty() and partie.competences.placer(mon, bouton.id):
		modification.emit()


func _mode(auto: bool) -> void:
	var mon := partie.trouver(uid)
	if mon.is_empty():
		return
	if auto:
		partie.competences.automatique(mon)
	else:
		partie.competences.reinitialiser(mon)
	modification.emit()


func _disposer() -> void:
	for i: int in boutons.size():
		var x: float = [0.33, 0.67, 0.165, 0.5, 0.835][i]
		var y := 72.0 if i < 2 else size.y - 138.0
		boutons[i].position = (Vector2(size.x * x, y) - boutons[i].size * 0.5).round()
	queue_redraw()


func _feuille(base: Vector2, axe: Vector2) -> void:
	var bord := axe.orthogonal() * 0.38
	var pointe := base + axe
	var feuille := PackedVector2Array()
	for sens: int in [1, -1]:
		var milieu := base + axe * 0.45 + bord * sens
		var debut := base if sens == 1 else pointe
		var fin := pointe if sens == 1 else base
		for i: int in 10:
			feuille.append(debut.bezier_interpolate(milieu, milieu, fin, i / 10.0))
	Lisse.polygone(self, feuille, Color("98d853"))
	Lisse.polyligne(self, feuille, Style.CONTOUR, 3, true)
	Lisse.ligne(self, base, base + axe * 0.72, Color("478434"), 3)
	Lisse.cercle(self, base + axe * 0.45 + bord * 0.4, 2.5, Color("e4ff91"))


func _draw() -> void:
	# La branche et ses reflets suivent les points d’ancrage des cinq médaillons.
	var coeur := Vector2(size.x * 0.5, (size.y - 66) * 0.5)
	for bouton: Competence in boutons:
		var fin := bouton.get_rect().get_center()
		var courbe := PackedVector2Array()
		var reflet := PackedVector2Array()
		var coude := Vector2(fin.x, coeur.y)
		for i: int in 21:
			var point := coeur.bezier_interpolate(coeur.lerp(coude, 0.4), coude, fin, i / 20.0)
			courbe.append(point)
			reflet.append(point + Vector2(-2, -3))
		Lisse.polyligne(self, courbe, Style.CONTOUR, 21)
		Lisse.polyligne(self, courbe, Color("ac5525"), 15)
		Lisse.polyligne(self, reflet, Color("f6ae52"), 5)
	for cote: int in [-1, 1]:
		_feuille(coeur, Vector2(cote * 38, -30))
		var pousse := coeur + Vector2(cote * size.x * 0.26, 22)
		_feuille(pousse, Vector2(9 * cote, -41))
		_feuille(pousse, Vector2(45 * cote, -15))
	Lisse.cercle(self, coeur, 14, Style.CONTOUR)
	Lisse.cercle(self, coeur, 11, Style.ORANGE)
	Lisse.cercle(self, coeur - Vector2(2, 3), 6, Style.CREME)
