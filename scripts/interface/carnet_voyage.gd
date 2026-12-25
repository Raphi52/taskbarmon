## Le carnet ne modifie ni la partie ni l'équipe en préparation. Seul le numéro
## d'une boucle proposée revient à Expedition. Zéro signifie retour sans choix.
extends Control

signal retour(numero: int)
signal voir_succes

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Paysage := preload("res://scripts/interface/paysage_aventure.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Village := preload("res://scripts/interface/village.gd")
const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const PageSucces := preload("res://scripts/interface/succes.gd")
const DEFIS := ["boss", "vitesse", "recolte"]
## L'encre de chaque tampon : boss, chrono, récolte. Celles des métiers et des états, sur leur pastille pâle.
const ENCRES: Array[Color] = [Style.DANGER_TEXTE, Style.INFO, Style.REUSSITE_TEXTE]
## Repère du panneau : la page se pose sur toute sa surface et range tout dans sa zone de contenu.
const TAILLE := Vector2(1200, 602)
const LARGE := 616.0
const DETAIL := Rect2(570, 60, LARGE, 530)
const COLONNES: Array[Vector2] = [Vector2(586, 190), Vector2(780, 140), Vector2(926, 114), Vector2(1046, 124)]
const LIGNES := 302.0

## Le panneau donne à cette page sa surface entière.
var page_refaite := true

var numero := 1
var _partie: Partie
var _projet: Dictionary
var _priorites: Dictionary
var _destination := -1
var _confirmer := false
var _lettres_pretes := false
var _cartes: Array[Button] = []
var _textes: Dictionary[String, Label] = {}
var _preparer := Button.new()
var _retour := Button.new()
var _suite := Button.new()
var succes := Button.new()
var _paysage := Paysage.new()
var _boss := Portrait.new()


static func rendre_accessible(b: Button) -> void:
	b.focus_mode = FOCUS_ALL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, 14, 0, 0))


static func habiller_onglet(b: Button, p: Partie) -> void:
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var cadre := Style.boite(Style.BLANC if etat == "normal" else Style.PALE_SURVOL, Color.TRANSPARENT, 0, 16, 3, 36)
		# Cinq lignes de 20 px en chinois entre le livre et le bouton d'ouverture.
		cadre.content_margin_top = 52
		b.add_theme_stylebox_override(etat, cadre)
	b.add_theme_constant_override("line_spacing", 0)
	b.draw.connect(func() -> void:
		b.draw_set_transform(Vector2(55, 8))
		dessiner_tuile(b, Vector2(40, 40), p.aventure.carnet.total() == 30)
		b.draw_set_transform(Vector2.ZERO)
		b.draw_style_box(Style.boite(Style.JAUNE, Color.TRANSPARENT, 0, 10, 0, 0), Rect2(9, b.size.y - 35, 132, 27))
		b.draw_string(Style.fonte(800), Vector2(9, b.size.y - 17), Langues.texte("CARNET_OUVRIR"),
			HORIZONTAL_ALIGNMENT_CENTER, 132, 14, Style.ENCRE))


static func _objectif(p: Partie, f: Dictionary) -> String:
	match f.objectif:
		"boss":
			var id: String = p.aventure.niveaux[f.numero - 1].boss
			return Langues.texte("CARNET_PRISE", [Langues.nom_espece(p.especes[id])])
		"vitesse":
			return Langues.texte("CARNET_VITESSE", [Village.temps(f.seuil_secondes)])
		"recolte":
			return Langues.texte("CARNET_RECOLTE", [f.seuil_recolte])
	return Langues.texte("CARNET_TRIO")


static func resume(p: Partie, f: Dictionary) -> String:
	var c := p.aventure.carnet
	var suite := Langues.texte("CARNET_TROPHEE") if f.is_empty() else (
		Langues.texte("CARNET_CARTE", [f.numero]) + "\n" + _objectif(p, f))
	return "%s\n%s\n%s" % [Langues.texte("CARNET_TITRE"), Langues.texte("CARNET_TOTAL", [c.total()]), suite]


func _init(p: Partie) -> void:
	_partie = p
	size = TAILLE
	_textes["titre"] = Style.titre_page(self)
	_textes.titre.size.x = 300
	_texte("total", Rect2(570, 14, 220, 38), 15)
	for n: int in range(1, p.aventure.niveaux.size() + 1):
		_ajouter_carte(n)
	_action(_preparer, Rect2(822, 540, 348, 40), _demander, 16)
	Style.bouton_principal(_preparer, 16)
	_action(_retour, Rect2(586, 540, 220, 40), retour.emit.bind(0), 14)
	Style.bouton_secondaire(_retour, 14)
	_action(_suite, Rect2(112, 546, 442, 44), _prochain, 13)
	_suite.add_theme_stylebox_override("normal", Style.carte(16))
	_suite.add_theme_stylebox_override("hover", Style.boite(Style.PALE_SURVOL, Color.TRANSPARENT, 0, 16, 4, 1))
	_illustrer()
	for i: int in 4:
		var x := COLONNES[i].x
		var w := COLONNES[i].y
		_texte("titre%d" % i, Rect2(x + (12 if i == 0 else 0), 270, w - (12 if i == 0 else 0), 28), 13, Style.SECONDAIRE, i == 0)
		for j: int in 3:
			var marge := 52 if i == 0 else 0
			_texte("case%d%d" % [j, i], Rect2(x + marge, LIGNES + j * 40, w - marge, 38), 16, Style.ENCRE, i == 0)
	_texte("forces", Rect2(594, 430, 568, 26), 15)
	_texte("astuce", Rect2(594, 456, 568, 24), 14, Style.INFO_TEXTE)
	_texte("consigne", Rect2(586, 512, 584, 24), 13, Style.SECONDAIRE, false, false)
	_texte("regles", Rect2(586, 487, 584, 24), 12, Style.SECONDAIRE, false, false)
	# En dernier : Tab passe toujours de la carte à sa préparation.
	_action(succes, Rect2(802, 14, 284, 38), voir_succes.emit, 14)
	for etat: String in ["normal", "hover", "pressed"]:
		var cadre := Style.boite(Style.BLANC if etat == "normal" else Style.PALE_SURVOL, Color.TRANSPARENT, 0, 19, 12, 1)
		cadre.content_margin_left = 40
		succes.add_theme_stylebox_override(etat, cadre)
	succes.draw.connect(func() -> void:
		PageSucces.coupe(succes, Vector2(24, 19), 1.05, Style.ENCRE)
		if not _partie.succes.a_lire.is_empty():
			Lisse.cercle(succes, Vector2(276, 5), 7, Style.BLANC)
			Lisse.cercle(succes, Vector2(276, 5), 5, Style.DANGER))


func _ready() -> void:
	visibility_changed.connect(_rendre_focus)
	PageSucces.occuper_panneau(self)


func _texte(id: String, cadre: Rect2, taille: int, couleur := Style.ENCRE, gauche := false, gras := true) -> void:
	var l := Label.new()
	l.name = id
	l.position = cadre.position
	l.size = cadre.size
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if gauche else HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	if gras:
		l.add_theme_font_override("font", Style.fonte(800))
	add_child(l)
	_textes[id] = l


func _action(b: Button, cadre: Rect2, action: Callable, taille: int) -> void:
	b.position = cadre.position
	b.size = cadre.size
	rendre_accessible(b)
	b.pressed.connect(action)
	b.add_theme_font_size_override("font_size", taille)
	add_child(b)


func _ajouter_carte(n: int) -> void:
	var b := Button.new()
	var x := 112 + ((n - 1) % 2) * 226
	var y := 60 + ((n - 1) >> 1) * 97
	_action(b, Rect2(x, y, 216, 88), _choisir.bind(n), 14)
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.gui_input.connect(_fleches.bind(n))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var cadre := Style.boite(Style.PALE_SURVOL if etat == "hover" else Style.BLANC,
			Style.JAUNE if etat.contains("pressed") else Color.TRANSPARENT, 4 if etat.contains("pressed") else 0, 18, 5, 2)
		cadre.content_margin_left = 68
		cadre.content_margin_bottom = 44
		cadre.content_margin_top = 6
		b.add_theme_stylebox_override(etat, cadre)
	var niveau: Dictionary = _partie.aventure.niveaux[n - 1]
	var portrait := Portrait.new()
	portrait.process_mode = PROCESS_MODE_DISABLED
	portrait.configurer(_partie.especes[niveau.boss], {"stade": 1}, 0.0)
	portrait.scale = Vector2.ONE * 1.45
	portrait.position = Vector2(40, 72)
	b.add_child(portrait)
	b.draw.connect(_dessiner_carte.bind(b, n))
	_cartes.append(b)


func _illustrer() -> void:
	var vue := Control.new()
	vue.position = DETAIL.position + Vector2(12, 12)
	vue.size = Vector2(LARGE - 24, 190)
	vue.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(vue)
	_paysage.rayon = 14
	_paysage.size = vue.size
	vue.add_child(_paysage)
	var ombre := Control.new()
	ombre.mouse_filter = MOUSE_FILTER_IGNORE
	vue.add_child(ombre)
	ombre.draw.connect(func() -> void: Lisse.ellipse(ombre, Vector2(296, 172), Vector2(74, 10), Style.OMBRE_SOL))
	_boss.process_mode = PROCESS_MODE_DISABLED
	_boss.position = Vector2(296, 174)
	vue.add_child(_boss)
	_texte("lieu", Rect2(594, 80, 0, 32), 18, Style.ENCRE)
	_texte("nom", Rect2(594, 116, 0, 26), 14, Style.BLANC)
	_textes.lieu.add_theme_stylebox_override("normal", Style.boite(Style.BLANC, Color.TRANSPARENT, 0, 14, 12, 2))
	Style.pastille_sombre(_textes.nom, 14)


func ouvrir(n: int) -> void:
	var a := _partie.aventure
	numero = n if n >= 1 and n <= _cartes.size() else a.carnet.prochain().get("numero", a.niveau)
	_confirmer = false
	if visible:
		_rendre_focus()
	else:
		show()


## Un détour par Réglages retire le focus du panneau. Au retour les
## flèches doivent repartir de la carte consultée, même après retraduction.
func _rendre_focus() -> void:
	if is_visible_in_tree():
		_cartes[numero - 1].grab_focus()
	else:
		_confirmer = false


func _choisir(n: int) -> void:
	numero = n
	_confirmer = false
	_afficher()
	_cartes[n - 1].grab_focus()


func _prochain() -> void:
	_choisir(_partie.aventure.carnet.prochain().get("numero", numero))


func _fleches(evt: InputEvent, n: int) -> void:
	if not evt is InputEventKey or not evt.pressed:
		return
	var pas: int = {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -2, KEY_DOWN: 2}.get(evt.keycode, 0)
	if pas != 0:
		accept_event()
		if n + pas >= 1 and n + pas <= _cartes.size():
			_choisir(n + pas)


func _unhandled_key_input(evt: InputEvent) -> void:
	if is_visible_in_tree() and (evt.is_action_pressed("ui_cancel") or evt.is_action_pressed("ui_text_backspace")):
		get_viewport().set_input_as_handled()
		retour.emit(0)


func _demander() -> void:
	if _destination >= 0 and _destination != numero and not _confirmer:
		_confirmer = true
		_afficher()
		return
	retour.emit(numero)


func actualiser(projet: Dictionary, priorites: Dictionary, destination: int) -> void:
	if destination != _destination:
		_confirmer = false
	_destination = destination
	_projet = projet
	_priorites = priorites
	_afficher()


func _afficher() -> void:
	var a := _partie.aventure
	var c := a.carnet
	var total := c.total()
	var f := c.carte(numero)
	var suite := c.prochain()
	_textes.titre.text = Langues.texte("CARNET_TITRE")
	_textes.total.text = Langues.texte("CARNET_TOTAL", [total])
	if a.ascension_max > 1:
		_textes.total.text += "\n" + Langues.texte("ASCENSION_RECORD", [a.ascension_max])
	_textes.total.add_theme_constant_override("line_spacing", -3)
	_textes.total.add_theme_font_size_override("font_size", 12 if a.ascension_max > 1 else 15)
	succes.text = Langues.texte("SUCCES_OUVRIR", PageSucces.resume(_partie))
	succes.queue_redraw()
	_retour.text = Langues.texte("CARNET_RETOUR")
	_suite.visible = not suite.is_empty()
	if _suite.visible:
		_suite.text = "%s   ·   %s   ·   %s   →" % [Langues.texte("CARNET_PROCHAIN"),
			Langues.texte("CARNET_CARTE", [suite.numero]), _objectif(_partie, suite)]
	for i: int in _cartes.size():
		var b := _cartes[i]
		b.text = "%d · %s" % [i + 1, Langues.texte(a.niveaux[i].nom)]
		# Le plus long nom de lieu garde sa place : 142 px à droite du boss.
		var large := Style.fonte(800).get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		b.add_theme_font_size_override("font_size", mini(14, floori(14 * 142 / large)))
		b.set_pressed_no_signal(i + 1 == numero)
		b.focus_mode = FOCUS_ALL if i + 1 == numero else FOCUS_CLICK
		b.queue_redraw()
	var niveau: Dictionary = a.niveaux[numero - 1]
	if _paysage.lieu != niveau.nom:
		_paysage.ouvrir(niveau.nom)
		_boss.configurer(_partie.especes[niveau.boss], {"stade": 1}, 0.0)
		_boss.scale = Vector2.ONE * 3.5
	_textes.lieu.text = _cartes[numero - 1].text
	_textes.nom.text = Langues.texte("AVENTURE_BOSS", [Langues.nom_espece(_partie.especes[niveau.boss])])
	for id: String in ["lieu", "nom"]:
		# L'étiquette suit la longueur du nom, à gauche du boss.
		_textes[id].size.x = 0
	var essai: Dictionary = _projet.get("cartes", {}).get(numero, {})
	_tableau(f, essai)
	_conseils(f, essai, niveau)
	_commandes(essai)
	if not _lettres_pretes and is_visible_in_tree():
		_preparer_lettres()
		_lettres_pretes = true
	queue_redraw()


## Préparer chaque lettre une fois par police et par taille, avant le premier
## dessin groupé des libellés. Le moteur garde la main sur le tracé du texte.
func _preparer_lettres() -> void:
	var serveur := TextServerManager.get_primary_interface()
	var prepares := {}
	for libelle: Label in _textes.values():
		var police := libelle.get_theme_font("font")
		var taille := libelle.get_theme_font_size("font_size")
		var par_taille: Dictionary = prepares.get_or_add(police, {})
		var lettres: Dictionary = par_taille.get_or_add(taille, {})
		var fontes := police.get_rids()
		var texte := libelle.text
		for i: int in texte.length():
			var code := texte.unicode_at(i)
			if code <= 32 or lettres.has(code):
				continue
			lettres[code] = true
			for fonte: RID in fontes:
				if serveur.font_has_char(fonte, code):
					var glyphe := serveur.font_get_glyph_index(fonte, taille, code, 0)
					serveur.font_render_glyph(fonte, Vector2i(taille, 0), glyphe)
					break


func _tableau(f: Dictionary, essai: Dictionary) -> void:
	var victoire: bool = not essai.is_empty() and not essai.defaite
	var resultat := "—" if essai.is_empty() else Langues.texte("CARNET_GAGNE" if victoire else "VILLAGE_REPLI")
	var colonnes := ["CARNET_DEFI", "CARNET_CIBLE", "CARNET_RECORD", "CARNET_PREVISION"]
	var valeurs := [
		[Langues.texte("CARNET_BOSS"), Langues.texte("CARNET_GAGNER"),
			Langues.texte("CARNET_CAPTURE") if f.boss else "—", resultat],
		[Langues.texte("CARNET_CHRONO"), "≤ " + Village.temps(f.seuil_secondes),
			Village.temps(f.record_secondes) if f.record_secondes else "—", Village.temps(essai.duree) if victoire else "—"],
		[Langues.texte("CARNET_BUTIN"), "≥ %d" % f.seuil_recolte,
			str(f.record_recolte) if f.record_recolte else "—", str(essai.recolte_parcours) if victoire else "—"]]
	for i: int in 4:
		_textes["titre%d" % i].text = Langues.texte(colonnes[i])
		for j: int in 3:
			var l := _textes["case%d%d" % [j, i]]
			l.text = valeurs[j][i]
			var couleur := Style.INFO_TEXTE if i == 3 else Style.ENCRE
			if i == 2 and f[DEFIS[j]]:
				couleur = ENCRES[2]
			l.add_theme_color_override("font_color", couleur)
	_textes.regles.text = Langues.texte("CARNET_REGLES")


func _commandes(essai: Dictionary) -> void:
	var a := _partie.aventure
	var ferme := numero > a.niveau_debloque
	_preparer.disabled = ferme
	_preparer.focus_mode = FOCUS_NONE if ferme else FOCUS_ALL
	_preparer.text = Langues.texte("CARNET_PREPARER", [numero])
	_textes.consigne.text = Langues.texte("CARNET_VALIDER")
	if ferme:
		_preparer.text = Langues.texte("EXP_VERROU")
		_textes.consigne.text = Langues.texte("EXP_FERMEE", [numero - 1])
	elif _confirmer:
		var ancien := Langues.texte("CARNET_AVANCER") if _destination == 0 else Langues.texte("CARNET_CARTE", [_destination])
		_textes.consigne.text = Langues.texte("CARNET_CHANGER", [ancien, numero])
		_preparer.text = Langues.texte("CARNET_CONFIRMER", [numero])
	elif essai.is_empty():
		_preparer.text = Langues.texte("EXP_AJOUTER")
	elif a.carte_ciblee == numero and a.ascension_ciblee == 1:
		_preparer.text = Langues.texte("CARNET_EN_COURS")


func _conseils(f: Dictionary, essai: Dictionary, niveau: Dictionary) -> void:
	if essai.is_empty():
		_textes.forces.text = Langues.texte("EXP_AJOUTER")
		_textes.astuce.text = _objectif(_partie, f)
		return
	var stats := PackedStringArray()
	for id: String in ["combat", niveau.postes[0], niveau.postes[1]]:
		stats.append("%s %s" % [Village.nom(id), Langues.nombre(_projet.forces[id], 1)])
	_textes.forces.text = "    ·    ".join(stats)
	var objectif: String = f.objectif
	if not essai.accessible:
		_textes.astuce.text = Langues.texte("CARNET_APERCU") + "   ·   " + _objectif(_partie, f)
	elif objectif == "":
		_textes.astuce.text = Langues.texte("CARNET_TRIO")
	elif not essai.defaite and (objectif == "boss" or (objectif == "vitesse" and essai.duree <= f.seuil_secondes)
			or (objectif == "recolte" and essai.recolte_parcours >= f.seuil_recolte)):
		_textes.astuce.text = _objectif(_partie, f) + "   ·   " + Langues.texte("CARNET_OK")
	else:
		_textes.astuce.text = _suggestion(essai, objectif == "recolte" and not essai.defaite, niveau)


## Ne conseiller un changement de priorité que si un tour entier le confirme.
## Une récolte plus élevée au prix d'un repli ne gagne aucun tampon.
func _suggestion(essai: Dictionary, recolte: bool, niveau: Dictionary) -> String:
	var meilleur := essai
	var conseil := ""
	for uid: int in _projet.equipe:
		var mon := _partie.trouver(uid)
		var choix := _priorites.duplicate()
		var role := "combat" if choix.get(uid, mon.priorite) == "recolte" else "recolte"
		choix[uid] = role
		var autre: Dictionary = _partie.prevoir_cartes(_projet.equipe, choix).cartes[numero]
		if autre.defaite:
			continue
		if not meilleur.defaite and (autre.recolte_parcours <= meilleur.recolte_parcours if recolte else autre.duree >= meilleur.duree):
			continue
		meilleur = autre
		var nom := Langues.nom_espece(_partie.especes[mon.espece], mon.stade)
		var priorite := Langues.texte("EXP_COMBAT" if role == "combat" else "EXP_RECOLTE")
		var resultat := "%s → %s" % [Village.temps(essai.duree), Village.temps(autre.duree)]
		if recolte:
			resultat = "%d → %d" % [essai.recolte_parcours, autre.recolte_parcours]
		conseil = Langues.texte("CARNET_CONSEIL", [nom, priorite]) + "   ·   " + resultat
	if conseil != "":
		return conseil
	if essai.defaite:
		return Langues.texte("EXP_ECHEC", [essai.etape_echec + 1]) + "   ·   " + Langues.texte("CARNET_RENFORCER", [Village.nom("combat")])
	if recolte:
		var postes := "%s + %s" % [Village.nom(niveau.postes[0]), Village.nom(niveau.postes[1])]
		return Langues.texte("CARNET_RENFORCER", [postes])
	# Sans meilleure répartition, cibler l'étape qui prend le plus de temps.
	var debut := 0
	var duree := 0
	var poste := ""
	for gain: Dictionary in essai.gains:
		if gain.seconde - debut > duree:
			duree = gain.seconde - debut
			poste = gain.poste if gain.type == "ressource" else "combat"
		debut = gain.seconde
	return Langues.texte("CARNET_RENFORCER", [Village.nom(poste)]) + "   ·   " + Langues.texte("CARNET_ETAPE", [Village.temps(duree)])


func _draw() -> void:
	draw_style_box(Style.fond_panneau(), Rect2(Vector2.ZERO, size))
	draw_style_box(Style.carte(19), Rect2(570, 14, 220, 38))
	draw_style_box(Style.carte(22), DETAIL)
	if _partie.aventure.carnet.total() == 30:
		draw_style_box(Style.boite(Style.JAUNE, Color.TRANSPARENT, 0, 16, 0, 0), Rect2(112, 546, 442, 44))
		var texte := Langues.texte("CARNET_TROPHEE") + "  ·  " + Langues.texte("CARNET_COMPLET")
		draw_string(Style.fonte(800), Vector2(152, 574), texte, HORIZONTAL_ALIGNMENT_CENTER, 390, 17, Style.ENCRE)
		PageSucces.coupe(self, Vector2(138, 568), 1.4, Style.ENCRE)
	draw_style_box(Style.boite(Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 10, 0, 0), Rect2(586, 270, 584, 28))
	var f := _partie.aventure.carnet.carte(numero)
	for j: int in 3:
		var y := LIGNES + j * 40
		if f.objectif == DEFIS[j]:
			draw_style_box(Style.boite(Style.JAUNE_PALE, Color.TRANSPARENT, 0, 12, 0, 0), Rect2(586, y, 584, 38))
		elif j > 0:
			Lisse.ligne(self, Vector2(598, y - 1), Vector2(1158, y - 1), Style.RAIL_BARRE, 1)
		_tampon(self, Vector2(612, y + 19), j, f[DEFIS[j]], 1.1)
	draw_style_box(Style.boite(Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 14, 0, 0), Rect2(586, 427, 584, 56))


func _dessiner_carte(b: Button, n: int) -> void:
	var f := _partie.aventure.carnet.carte(n)
	for j: int in 3:
		_tampon(b, Vector2(86 + j * 32, 62), j, f[DEFIS[j]], 0.95)
	if n > _partie.aventure.niveau_debloque:
		Lisse.arc(b, Vector2(188, 58), 5, PI, TAU, Style.SECONDAIRE, 3)
		Lisse.rect(b, Rect2(180, 58, 16, 12), Style.SECONDAIRE, 3)
		Lisse.cercle(b, Vector2(188, 63), 2, Style.BLANC)
	else:
		b.draw_string(Style.fonte(800), Vector2(168, 67), "%d/3" % f.tampons, HORIZONTAL_ALIGNMENT_CENTER, 40, 14,
			Style.REUSSITE_TEXTE if f.tampons == 3 else Style.ENCRE)


## Empreinte, cadran, panier. L'encre remplit le cercle seulement après la victoire.
static func _tampon(c: Control, centre: Vector2, type: int, acquis: bool, taille: float) -> void:
	c.draw_set_transform(centre, 0, Vector2.ONE * taille)
	var encre: Color = ENCRES[type] if acquis else Style.TAMPON_VIDE
	var motif := Style.BLANC if acquis else encre
	Lisse.cercle(c, Vector2.ZERO, 13, encre if acquis else Style.BLANC)
	Lisse.arc(c, Vector2.ZERO, 14, 0, TAU, encre, 1.3)
	match type:
		0:
			_patte(c, motif)
		1:
			Lisse.arc(c, Vector2.ZERO, 8, 0, TAU, motif, 2)
			Lisse.polyligne(c, PackedVector2Array([Vector2(0, -6), Vector2.ZERO, Vector2(5, 2)]), motif, 2)
		2:
			Lisse.arc(c, Vector2(0, -1), 6, PI, TAU, motif, 2)
			Lisse.rect(c, Rect2(-8, -1, 16, 9), motif, 3)
			Lisse.ligne(c, Vector2(-10, -1), Vector2(10, -1), motif, 2.5)
			for x: int in [-3, 3]:
				Lisse.ligne(c, Vector2(x, 1), Vector2(x, 6), encre if acquis else Style.BLANC, 1.5)
	c.draw_set_transform(Vector2.ZERO)


static func _patte(c: Control, couleur: Color) -> void:
	Lisse.ellipse(c, Vector2(0, 4), Vector2(6.7, 4.7), couleur)
	for i: int in 4:
		Lisse.ellipse(c, Vector2(-7.5 + 5 * i, -3 if i == 0 or i == 3 else -6), Vector2(2, 3), couleur)


## Le livre blanc sur sa tuile bleue ; une fois les trente tampons réunis, la coupe sur une tuile jaune.
static func dessiner_tuile(c: Control, taille: Vector2, trophee: bool) -> void:
	c.draw_style_box(Style.boite(Style.JAUNE if trophee else Style.INFO, Color.TRANSPARENT, 0, roundi(taille.x * 0.3), 0, 0),
		Rect2(Vector2.ZERO, taille))
	var u := taille.x / 44.0
	if trophee:
		# Même tracé que la coupe des succès, sans changer le repère de l'appelant.
		for sens: int in [-1, 1]:
			Lisse.arc(c, taille * 0.5 + Vector2(9 * sens, -7) * u, 5 * u, 0, TAU, Style.ENCRE, 2.4 * u)
		Lisse.polygone(c, Transform2D(0, Vector2.ONE * 1.6 * u, 0, taille * 0.5) * PackedVector2Array(PageSucces.VASQUE), Style.ENCRE)
		return
	Lisse.cadre(c, Rect2(Vector2(14, 12) * u, Vector2(17, 20) * u), Style.BLANC, 2.2 * u, 3 * u)
	Lisse.ligne(c, Vector2(14, 27) * u, Vector2(31, 27) * u, Style.BLANC, 2.2 * u)
	Lisse.ligne(c, Vector2(19, 17) * u, Vector2(26, 17) * u, Style.BLANC, 2.2 * u)