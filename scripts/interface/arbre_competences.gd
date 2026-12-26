## Vue temporaire de la fiche : le Mon en grand entre ses deux attaques, ses trois passifs dessous. Seuls les cinq boutons visibles gardent une texture.
extends Control

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const CarteMon := preload("res://scripts/interface/carte_mon.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
## Les deux attaques sur le rouge du combat, chaque passif sur la couleur d'un métier.
const COULEURS := [Style.COMBAT, Style.COMBAT, Style.METIERS.ferme, Style.INFO, Style.METIERS.mine]

## Le fond du Mon au milieu, en haut ; il en déborde.
const VEDETTE := Vector2(256, 252)

var partie: Partie
var uid: int
var boutons: Array[Competence] = []
var automatique := Button.new()
var reinitialiser := Button.new()
var _aide := Label.new()
var _fond := Style.Vedette.new(26.0)
var _medaille := Style.Medaille.new(46.0)
var _mon := CarteMon.Vignette.new()


class Competence extends Button:
	var id := ""
	var icone: Texture2D
	var initiale := ""
	var couleur: Color
	var verrou := false
	var nom := Label.new()
	var rang := Label.new()
	var _rangs := 1
	var _actuel := 0
	var _possible := false

	func _init(teinte: Color) -> void:
		couleur = teinte
		custom_minimum_size = Vector2(262, 96)
		Style.bouton_carte(self, 22)
		for etat: String in ["normal", "disabled"]:
			add_theme_stylebox_override(etat, Style.carte(22))
		nom.name = "Nom"
		nom.position = Vector2(94, 10)
		nom.size = Vector2(136, 40)
		rang.name = "Rang"
		rang.position = Vector2(94, 50)
		rang.size = Vector2(156, 20)
		for ligne: Label in [nom, rang]:
			ligne.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ligne.add_theme_font_override("font", Style.fonte(800))
			ligne.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(ligne)
		nom.add_theme_constant_override("line_spacing", -3)
		nom.add_theme_font_size_override("font_size", 15)
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rang.add_theme_font_size_override("font_size", 14)
		rang.add_theme_color_override("font_color", Style.ENCRE)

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
		_rangs = int(f.rangs)
		_actuel = actuel
		_possible = possible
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
		var centre := Vector2(48, size.y * 0.5)
		var teinte := Style.ETOILE_VIDE if verrou else couleur
		Lisse.cercle(self, centre, 38, Color(teinte, 0.28))
		Lisse.cercle(self, centre, 33, teinte)
		if icone != null:
			draw_texture_rect(icone, Rect2(centre - Vector2.ONE * 33, Vector2.ONE * 66), false,
				Color(Color.WHITE, 0.45) if verrou else Color.WHITE)
		else:
			draw_string(Style.fonte(900), centre + Vector2(-33, 11), initiale, HORIZONTAL_ALIGNMENT_CENTER, 66, 30, Style.ENCRE)
		_peindre_rangs()
		var coin := Vector2(size.x - 20, 20)
		if verrou:
			Style.repere(self, coin, 11, Style.Repere.VERROU)
		elif _actuel >= _rangs:
			Style.repere(self, coin, 11, Style.Repere.COMPLET)
		elif _possible:
			Style.repere(self, coin, 11, Style.Repere.LIBRE)

	## Un segment par rang : on les compte d'un coup d'œil.
	func _peindre_rangs() -> void:
		var place := size.x - 94 - 14
		var ecart := 3.0
		var largeur := (place - ecart * (_rangs - 1)) / _rangs
		for i: int in _rangs:
			var cadre := Rect2(94 + (largeur + ecart) * i, 74, largeur, 8)
			Lisse.rect(self, cadre, (Style.ETOILE_VIDE if verrou else couleur) if i < _actuel else Style.RAIL_BARRE, 4)


func _init(p: Partie) -> void:
	partie = p
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(830, 370)
	_fond.size = VEDETTE
	_fond.poser(Vector2(VEDETTE.x * 0.5, VEDETTE.y - 20), 82)
	add_child(_fond)
	_mon.avec_ombre = false
	_mon.cadrer(262, Vector2(VEDETTE.x * 0.5, VEDETTE.y - 14))
	_fond.add_child(_mon)
	_medaille.position = Vector2(VEDETTE.x - 54, 10)
	_fond.add_child(_medaille)
	for teinte: Color in COULEURS:
		var bouton := Competence.new(teinte)
		bouton.pressed.connect(_placer.bind(bouton))
		boutons.append(bouton)
		add_child(bouton)
	var barre := PanelContainer.new()
	var fond := Style.carte().duplicate() as StyleBoxTexture
	fond.content_margin_left = 18
	fond.content_margin_right = 12
	barre.add_theme_stylebox_override("panel", fond)
	add_child(barre)
	barre.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	barre.offset_top = -58
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	barre.add_child(ligne)
	_aide.size_flags_horizontal = SIZE_EXPAND_FILL
	_aide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aide.add_theme_font_override("font", Style.fonte(700))
	_aide.add_theme_font_size_override("font_size", 14)
	ligne.add_child(_aide)
	for action: Button in [automatique, reinitialiser]:
		action.custom_minimum_size = Vector2(140, 38)
		action.size_flags_vertical = SIZE_SHRINK_CENTER
		Style.bouton_secondaire(action, 14)
		action.pressed.connect(_mode.bind(action == automatique))
		ligne.add_child(action)
	resized.connect(_disposer)


func actualiser(id: int) -> void:
	uid = id
	var mon := partie.trouver(uid)
	var c := partie.competences
	var fiches := c.arbre(mon.espece)
	var espece: Dictionary = partie.especes[mon.espece]
	var visage := partie.steam.portrait(mon)
	var montre := espece.duplicate()
	montre.portrait = {"uid": uid, "stade": mon.stade, "variante": visage.variante,
		"decalage_teinte": partie.decalage_teinte(espece, visage.variante)}
	_mon.montrer(montre, CarteMon.Etat.OBTENUE)
	_medaille.variante = visage.variante
	_fond.montrer(partie.metier(mon), visage.variante)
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
		var x: float = [0.165, 0.835, 0.165, 0.5, 0.835][i]
		var y := 128.0 if i < 2 else size.y - 138.0
		boutons[i].position = (Vector2(size.x * x, y) - boutons[i].size * 0.5).round()
	_fond.position = Vector2((size.x - VEDETTE.x) * 0.5, 6).round()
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
	Lisse.polygone(self, feuille, Style.BRANCHE_FEUILLE)
	Lisse.polyligne(self, feuille, Style.BLANC, 2.5, true)
	Lisse.ligne(self, base, base + axe * 0.72, Style.BLANC, 2)


func _draw() -> void:
	# Une branche claire part du cœur vers les cinq cartes ; celle d'une compétence verrouillée est en pointillés.
	var coeur := Vector2(size.x * 0.5, 6 + VEDETTE.y * 0.5)
	for bouton: Competence in boutons:
		var fin := bouton.get_rect().get_center()
		var courbe := PackedVector2Array()
		# Vers une attaque, à la hauteur du Mon, la branche va droit ; vers un passif, elle s'arrondit.
		var coude := Vector2(fin.x, fin.y if absf(fin.y - coeur.y) < 40.0 else coeur.y + 50.0)
		for i: int in 41:
			courbe.append(coeur.bezier_interpolate(coeur.lerp(coude, 0.4), coude, fin, i / 40.0))
		if bouton.verrou:
			for i: int in range(0, 40, 4):
				Lisse.polyligne(self, courbe.slice(i, i + 3), Style.BLANC, 5)
		else:
			Lisse.polyligne(self, courbe, Style.BLANC, 13)
			Lisse.polyligne(self, courbe, Style.BRANCHE, 7)
	for cote: int in [-1, 1]:
		var pousse := coeur + Vector2(cote * (VEDETTE.x * 0.5 + 24), 112)
		_feuille(pousse, Vector2(9 * cote, -36))
		_feuille(pousse, Vector2(40 * cote, -14))
