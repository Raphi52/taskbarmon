## Arbre commun à la partie. Les liens viennent du catalogue et chaque état de l'offre de Partie.
extends HBoxContainer

signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")

# Nom, effet, illustration et centre du médaillon dans l'espace de dessin.
const DESSIN := {
	"production": ["TALENT_PRODUCTION", "TALENT_EFFET_PRODUCTION", "objets/panier", Vector2(0.5, 0.335)],
	"mine_atelier": ["TALENT_MINE", "TALENT_EFFET_MINE", "caravane/mine", Vector2(0.21, 0.13)],
	"ferme_cuisine": ["TALENT_FERME", "TALENT_EFFET_FERME", "caravane/ferme", Vector2(0.79, 0.13)],
	"apprentissage": ["TALENT_APPRENTISSAGE", "TALENT_EFFET_APPRENTISSAGE", "objets/bourgeon", Vector2(0.185, 0.565)],
	"xp_travail": ["TALENT_TRAVAIL", "TALENT_EFFET_TRAVAIL", "objets/maillet", Vector2(0.13, 0.86)],
	"xp_aventure": ["TALENT_AVENTURE", "TALENT_EFFET_AVENTURE", "objets/casque", Vector2(0.375, 0.86)],
	"couveuse": ["TALENT_COUVEUSE", "TALENT_EFFET_COUVEUSE", "caravane/oeuf", Vector2(0.815, 0.565)],
	"jeu_ouvert": ["TALENT_OUVERT", "TALENT_EFFET_OUVERT", "objets/arrosoir", Vector2(0.625, 0.86)],
	"hors_ligne": ["TALENT_ABSENT", "TALENT_EFFET_ABSENT", "objets/champignon", Vector2(0.87, 0.86)],
	"renfort": ["TALENT_RENFORT", "TALENT_EFFET_RENFORT", "caravane/socle", Vector2(0.5, 0.12)],
}
## Le Mon debout sur le socle de Renfort : celui de l'équipe de départ.
const FIGURANT := "res://assets/creatures/bouloche/stade1.png"
const BRANCHES := {
	"production": ["TALENT_RENDEMENT", Style.METIERS.atelier],
	"apprentissage": ["TALENT_XP", Style.REUSSITE],
	"couveuse": ["TALENT_ECLOSION", Style.METIERS.mine],
	"renfort": ["TALENT_PLACES_ACTIF", Style.INFO],
}

var partie: Partie
var boutons: Dictionary[String, Noeud] = {}
var selection := "production"
var acheter := Button.new()
var _plan := Control.new()
var _centre := Label.new()
var _maison := Style.illustration("atelier")
var _titre := Label.new()
var _rang := Label.new()
var _effet := Label.new()
var _legende := Label.new()
var _valeur := Label.new()
var _totaux := Label.new()
var _etat := Label.new()
var _prix := GridContainer.new()
var _lignes := {}


class Noeud extends Button:
	var parent: String
	var effets: Array
	var branche: String
	var couleur: Color
	var icone: Texture2D
	## Une place d'équipe s'illustre par un Mon sur son socle. null pour un bonus en pourcentage.
	var figurant: Texture2D
	var famille := Label.new()
	var nom := Label.new()
	var etat := Label.new()
	var rang := -1
	var maximum: int
	var refus: String
	var choisi := false

	func _init(id: String, fiche: Dictionary) -> void:
		name = id
		parent = fiche.parent
		effets = fiche.effets
		branche = id if parent.is_empty() else parent
		couleur = BRANCHES[branche][1]
		icone = load("res://assets/%s.png" % DESSIN[id][2])
		if Partie.TalentsVillage.PLACES in effets:
			figurant = load(FIGURANT)
		maximum = fiche.maximum
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var vide := StyleBoxEmpty.new()
		for cle: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(cle, vide)
		# Renfort part aussi du centre, mais sans spécialités : il garde la petite taille.
		var base := tete_de_branche()
		size = Vector2(192, 84) if base else Vector2(128, 102)
		var gauche := 60 if base else 0
		for texte: Label in [famille, nom, etat]:
			texte.mouse_filter = MOUSE_FILTER_IGNORE
			texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			texte.add_theme_font_override("font", Style.fonte(800))
			texte.add_theme_font_size_override("font_size", 12)
			add_child(texte)
		famille.visible = base
		famille.position = Vector2(gauche, 7)
		famille.size = Vector2(size.x - gauche - 24, 20)
		famille.add_theme_color_override("font_color", Style.SECONDAIRE)
		etat.add_theme_color_override("font_color", Style.SECONDAIRE)
		nom.add_theme_font_size_override("font_size", 15 if base else 14)
		nom.position = Vector2(gauche, 27 if base else 51)
		nom.size = Vector2(size.x - gauche - 4, 22)
		etat.position = Vector2(gauche, 53 if base else 75)
		etat.size = Vector2(size.x - gauche - 44, 20)

	func tete_de_branche() -> bool:
		return parent.is_empty() and figurant == null

	func actualiser(offre: Dictionary, actif: bool) -> void:
		var libelle := Langues.texte(DESSIN[offre.id][0])
		if nom.text == libelle and rang == offre.rang and refus == offre.refus and choisi == actif:
			return
		nom.text = libelle
		famille.text = Langues.texte(BRANCHES[branche][0])
		rang = offre.rang
		refus = offre.refus
		choisi = actif
		if refus == "maximum":
			etat.text = Langues.texte("TALENT_MAX")
		elif refus == "parent":
			etat.text = Langues.texte("TALENT_VERROU")
		elif rang > 0:
			etat.text = Langues.texte("TALENT_ACQUIS") + (" +" if refus.is_empty() else "")
		else:
			etat.text = Langues.texte("TALENT_DISPO" if refus.is_empty() else "TALENT_STOCK_BAS")
		accessibility_name = "%s · %s · %s · %s" % [famille.text, nom.text, etat.text,
			Langues.texte("TALENT_RANG", [rang, maximum])]
		queue_redraw()

	func _draw() -> void:
		var verrou := refus == "parent"
		var cadre := Rect2(Vector2.ZERO, size)
		if choisi:
			Lisse.rect(self, cadre.grow(5), Style.JAUNE, 21)
		elif has_focus():
			Lisse.rect(self, cadre.grow(4), Style.INFO, 20)
		var fond := Style.BLANC
		if verrou:
			fond = Style.RAIL_BARRE
		if is_hovered() and not choisi:
			fond = Style.BOUTON_CLAIR
		Lisse.rect(self, cadre, fond, 16)
		if has_focus() and choisi:
			Lisse.cadre(self, cadre.grow(-3), Style.INFO, 3, 14)
		var base := tete_de_branche()
		var cote := 46 if base else 40
		var origine := Vector2(10, 19) if base else Vector2((size.x - cote) * 0.5, 8)
		Lisse.rect(self, Rect2(origine, Vector2.ONE * cote).grow(3), Style.BLANC.lerp(couleur, 0.1 if verrou else 0.22), 13)
		var teinte := Color(Color.WHITE, 0.6) if verrou else Color.WHITE
		if figurant == null:
			draw_texture_rect(icone, Rect2(origine, Vector2.ONE * cote), false, teinte)
		else:
			# Le socle garde ses proportions ; le Mon reste une ombre tant qu'aucune place n'est achetée.
			var large := Vector2(cote, cote * float(icone.get_height()) / icone.get_width())
			draw_texture_rect(icone, Rect2(Vector2((size.x - large.x) * 0.5, origine.y + cote - large.y), large), false, teinte)
			var mon := Vector2.ONE * cote * 0.86
			draw_texture_rect(figurant, Rect2(Vector2((size.x - mon.x) * 0.5, origine.y + cote - large.y * 0.5 - mon.y), mon),
				false, teinte if rang > 0 else Color(Style.ENCRE, 0.55))
		for i: int in maximum:
			var point := Vector2(size.x - 15 - 11 * (maximum - i - 1), etat.position.y + 10)
			Lisse.cercle(self, point, 4.6, Style.REUSSITE_TEXTE if rang > i else Style.SECONDAIRE)
			if rang <= i:
				Lisse.cercle(self, point, 3, fond)
		_signe(Vector2(size.x - 18, 18))

	## L'état se lit à sa forme : cadenas, coche, plus, ou trois points quand il manque des ressources.
	func _signe(c: Vector2) -> void:
		match refus:
			"parent":
				Lisse.cercle(self, c, 11, Style.SECONDAIRE)
				Lisse.arc(self, c - Vector2(0, 1.5), 3.2, PI, TAU, Style.BLANC, 2)
				Lisse.rect(self, Rect2(c - Vector2(5, 1.5), Vector2(10, 7.5)), Style.BLANC, 2)
			"maximum":
				Lisse.cercle(self, c, 11, Style.REUSSITE_TEXTE)
				Lisse.polyligne(self, PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5, -4)]), Style.BLANC, 2.8)
			"":
				Lisse.cercle(self, c, 11, Style.ENCRE)
				Lisse.cercle(self, c, 9.5, Style.JAUNE)
				Lisse.ligne(self, c - Vector2(5, 0), c + Vector2(5, 0), Style.ENCRE, 2.8)
				Lisse.ligne(self, c - Vector2(0, 5), c + Vector2(0, 5), Style.ENCRE, 2.8)
			_:
				Lisse.cercle(self, c, 11, Style.BOUTON_CLAIR)
				for i: int in [-1, 0, 1]:
					Lisse.cercle(self, c + Vector2(i * 5, 0), 1.7, Style.ENCRE)


func _init(p: Partie) -> void:
	partie = p
	name = "TalentsVillage"
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_plan.custom_minimum_size = Vector2(552, 430)
	_plan.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(_plan)
	_plan.resized.connect(_disposer)
	_plan.draw.connect(_dessiner)
	_centre.mouse_filter = MOUSE_FILTER_IGNORE
	_centre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.pastille_sombre(_centre, 14)
	_plan.add_child(_centre)
	var catalogue := partie.catalogue_talents_village()
	for id: String in catalogue:
		var bouton := Noeud.new(id, catalogue[id])
		bouton.pressed.connect(_selectionner.bind(id))
		boutons[id] = bouton
		_plan.add_child(bouton)
	_construire_detail()


func _disposer() -> void:
	for id: String in boutons:
		var bouton := boutons[id]
		bouton.position = (_plan.size * DESSIN[id][3] - bouton.size * 0.5).round()
	_centre.size = Vector2(94, 26)
	_centre.position = (_coeur() + Vector2(-47, 26)).round()
	_plan.queue_redraw()


func _coeur() -> Vector2:
	return (_plan.size * Vector2(0.5, 0.565)).round()


func _dessiner() -> void:
	# Le lien de Renfort monte du centre derrière celui de la Production : le dessiner d'abord.
	var ordre: Array = boutons.values()
	ordre.sort_custom(func(a: Noeud, b: Noeud) -> bool: return a.figurant != null and b.figurant == null)
	for bouton: Noeud in ordre:
		var a := _coeur() if bouton.parent.is_empty() else boutons[bouton.parent].get_rect().get_center()
		var b := bouton.get_rect().get_center()
		var courbe := PackedVector2Array()
		var milieu := (a.y + b.y) * 0.5
		for i: int in 25:
			courbe.append(a.bezier_interpolate(Vector2(a.x, milieu), Vector2(b.x, milieu), b, i / 24.0))
		# Fermé : un pointillé blanc. Ouvert : un ruban blanc à la couleur de la branche.
		if bouton.refus == "parent":
			for i: int in range(1, courbe.size(), 2):
				Lisse.cercle(_plan, courbe[i], 3, Style.BLANC)
		else:
			Lisse.polyligne(_plan, courbe, Style.BLANC, 11)
			Lisse.polyligne(_plan, courbe, bouton.couleur, 5)
	Lisse.cercle(_plan, _coeur(), 48, Style.JAUNE)
	Lisse.cercle(_plan, _coeur(), 43, Style.BLANC)
	_plan.draw_texture_rect(_maison, Rect2(_coeur() - Vector2(36, 44), Vector2(72, 72)), false)


func _construire_detail() -> void:
	var fiche := PanelContainer.new()
	fiche.custom_minimum_size.x = 284
	fiche.add_theme_stylebox_override("panel", Village.carte(16, 16))
	add_child(fiche)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 6)
	fiche.add_child(colonne)
	for texte: Label in [_titre, _rang, _effet, _legende, _valeur, _totaux, _etat]:
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texte.add_theme_font_override("font", Style.fonte(800))
		colonne.add_child(texte)
		if texte == _totaux:
			_totaux.size_flags_vertical = SIZE_EXPAND_FILL
			_totaux.add_theme_constant_override("line_spacing", 6)
			_prix.columns = 4
			_prix.size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_CENTER
			_prix.add_theme_constant_override("h_separation", 7)
			_prix.add_theme_constant_override("v_separation", 7)
			colonne.add_child(_prix)
	_titre.add_theme_font_size_override("font_size", 23)
	_rang.add_theme_font_size_override("font_size", 15)
	_rang.add_theme_color_override("font_color", Style.SECONDAIRE)
	_effet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effet.size.x = 252
	_effet.custom_minimum_size.y = 45
	_effet.add_theme_font_size_override("font_size", 16)
	_legende.add_theme_font_size_override("font_size", 13)
	_legende.add_theme_color_override("font_color", Style.SECONDAIRE)
	_valeur.add_theme_font_size_override("font_size", 22)
	_valeur.add_theme_stylebox_override("normal", Style.boite(Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 12, 4, 6))
	_etat.custom_minimum_size.y = 40
	_etat.add_theme_font_size_override("font_size", 14)
	_ajouter_ligne("")
	for poste: Dictionary in partie.postes():
		_ajouter_ligne(poste.ressource)
	acheter.name = "Acheter"
	acheter.custom_minimum_size.y = 46
	Style.bouton_principal(acheter, 17)
	acheter.pressed.connect(_acheter)
	colonne.add_child(acheter)


func _ajouter_ligne(id: String) -> void:
	var ligne: Array[Label] = []
	for i: int in _prix.columns:
		var cellule := Label.new()
		cellule.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		cellule.size_flags_horizontal = SIZE_EXPAND_FILL
		cellule.add_theme_font_size_override("font_size", 13 if id.is_empty() else 14)
		cellule.add_theme_font_override("font", Style.fonte(800))
		cellule.add_theme_color_override("font_color", Style.SECONDAIRE if id.is_empty() else Style.ENCRE)
		_prix.add_child(cellule)
		ligne.append(cellule)
	_lignes[id] = ligne


func _selectionner(id: String) -> void:
	selection = id
	actualiser()


func _acheter() -> void:
	if partie.acheter_talent_village(selection):
		modification.emit()
	else:
		# Le stock peut changer entre le dernier rafraîchissement du panneau et le clic.
		actualiser()


func actualiser() -> void:
	_centre.text = Langues.texte("ONGLET_VILLAGE")
	for id: String in boutons:
		var offre := partie.consulter_talent_village(id)
		var bouton := boutons[id]
		if bouton.rang != offre.rang or bouton.refus != offre.refus:
			_plan.queue_redraw()
		bouton.actualiser(offre, id == selection)
		if id == selection:
			_detail(offre)


func _detail(offre: Dictionary) -> void:
	var maximum: bool = offre.refus == "maximum"
	_titre.text = boutons[selection].nom.text
	_rang.text = Langues.texte("TALENT_RANG", [offre.rang, offre.maximum])
	_effet.text = Langues.texte(DESSIN[selection][1])
	var places := Partie.TalentsVillage.PLACES in boutons[selection].effets
	if places:
		# Places comptées avec celle du départ, comme les cases de Mon équipe.
		_legende.text = Langues.texte("TALENT_PLACES_ACTIF" if maximum else "TALENT_PLACES_BONUS")
		_valeur.text = str(partie.places_equipe())
	else:
		_legende.text = Langues.texte("TALENT_ACTIF" if maximum else "TALENT_BONUS")
		_valeur.text = _gain(offre.bonus_actuel)
	_totaux.visible = maximum
	_prix.visible = not maximum
	if maximum:
		_totaux.text = Langues.texte("TALENT_PLACES_TOTAL", [partie.places_equipe()]) if places \
			else _bonus_branche(boutons[selection].branche)
	else:
		var suivantes := mini(Partie.Aventure.MAX_AVENTURIERS, partie.places_equipe() + offre.bonus_suivant - offre.bonus_actuel)
		_valeur.text += "   →   %d" % suivantes if places else "   →   " + _gain(offre.bonus_suivant)
		_remplir_prix(offre.prix)
	match offre.refus:
		"parent":
			_etat.text = Langues.texte("TALENT_PARENT", [Langues.texte(DESSIN[offre.parent][0])])
		"ressources":
			_etat.text = Langues.texte("TALENT_REFUS")
		"maximum":
			_etat.text = Langues.texte("TALENT_PORTEE")
		_:
			_etat.text = Langues.texte("TALENT_PRET")
	_etat.add_theme_color_override("font_color", Style.DANGER_TEXTE if offre.refus in ["parent", "ressources"] else Style.SECONDAIRE)
	acheter.text = Langues.texte("TALENT_MAX") if maximum else Langues.texte("TALENT_ACHETER", [offre.rang + 1])
	Style.desactiver(acheter, offre.refus != "")


## « +2 % » en français, « +2% » en anglais et en chinois.
func _gain(pourcent: int) -> String:
	return "+" + Langues.texte("ATELIER_POURCENT", [pourcent])


func _bonus_branche(branche: String) -> String:
	var cles := {"xp_travail": "TALENT_EFFET_TRAVAIL", "xp_aventure": "TALENT_EFFET_AVENTURE",
		"jeu_ouvert": "TALENT_EN_JEU", "hors_ligne": "TALENT_HORS_LIGNE"}
	var lignes: PackedStringArray = [Langues.texte("TALENT_TOTAL")]
	for cible: String in boutons[branche].effets:
		var nom := Langues.texte(cles[cible]) if cles.has(cible) else Village.nom(cible)
		lignes.append("%s   %s" % [nom, _gain(partie.bonus_talent_village(cible))])
	return "\n".join(lignes)


func _remplir_prix(prix: Dictionary) -> void:
	var entetes := ["TALENT_RESSOURCE", "TALENT_STOCK", "TALENT_PRIX", "TALENT_MANQUE"]
	for i: int in entetes.size():
		_lignes[""][i].text = Langues.texte(entetes[i])
	for id: String in _lignes:
		if id.is_empty():
			continue
		var ligne: Array[Label] = _lignes[id]
		for cellule: Label in ligne:
			cellule.visible = prix.has(id)
		if prix.has(id):
			var stock := float(partie.ressources[id])
			var manque := float(prix[id]) - stock
			ligne[0].text = Langues.ressource(id)
			ligne[1].text = Village.stock(stock)
			ligne[2].text = Langues.nombre(prix[id])
			ligne[3].text = Village.stock(manque, true) if manque > 0.0 else "0"
			ligne[3].add_theme_color_override("font_color", Style.DANGER_TEXTE if manque > 0.0 else Style.REUSSITE_TEXTE)
