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
const ENCRES := [Color("b53f38"), Color("295b9c"), Color("177357")]
const PAPIER := Color("fff7dd")
const FILET := Color("d9b786")
const PETROLE := Color("154955")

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
	b.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Color("19768a"), 3, 10, 0, 0))


static func habiller_onglet(b: Button, p: Partie) -> void:
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fond := Style.PECHE_SURVOL if etat != "normal" else PAPIER
		var cadre := Style.boite(fond, Style.FAUVE, 3, 12, 3, 36)
		# Cinq lignes de 20 px en chinois entre le livre et le bouton d'ouverture.
		cadre.content_margin_top = 52
		b.add_theme_stylebox_override(etat, cadre)
	b.add_theme_constant_override("line_spacing", 0)
	b.draw.connect(func() -> void:
		_embleme(b, Vector2(75, 27), p.aventure.carnet.total() == 30, 0.76)
		Lisse.rect(b, Rect2(9, b.size.y - 35, 132, 27), PETROLE, 8)
		b.draw_string(b.get_theme_font("font"), Vector2(9, b.size.y - 17), Langues.texte("CARNET_OUVRIR"),
			HORIZONTAL_ALIGNMENT_CENTER, 132, 14, PAPIER))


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
	position = Vector2(-160, 0)
	size = Vector2(1160, 540)
	_texte("titre", Rect2(93, 20, 154, 54), 17, Style.CONTOUR, true)
	_texte("total", Rect2(411, 23, 130, 46), 16, PAPIER)
	for n: int in range(1, p.aventure.niveaux.size() + 1):
		_ajouter_carte(n)
	_action(_preparer, Rect2(763, 463, 369, 51), _demander, 17)
	_action(_retour, Rect2(582, 463, 167, 51), retour.emit.bind(0), 16)
	_action(_suite, Rect2(27, 468, 510, 46), _prochain, 15)
	_illustrer()
	for i: int in 4:
		var x: int = [582, 769, 890, 1000][i]
		var w: int = [187, 121, 110, 132][i]
		_texte("titre%d" % i, Rect2(x, 180, w, 29), 14, PAPIER)
		for j: int in 3:
			var marge := 58 if i == 0 else 0
			_texte("case%d%d" % [j, i], Rect2(x + marge, 211 + j * 44, w - marge, 44),
				16, Style.CONTOUR, i == 0)
	_texte("regles", Rect2(577, 345, 560, 28), 13, Style.GRIS_DOUX, false, false)
	_texte("forces", Rect2(582, 377, 550, 27), 15, PETROLE)
	_texte("astuce", Rect2(582, 403, 550, 27), 15)
	_texte("consigne", Rect2(580, 431, 554, 27), 14, Style.FAUVE, false, false)
	# En dernier : Tab passe toujours de la carte à sa préparation.
	_action(succes, Rect2(252, 25, 152, 42), voir_succes.emit, 14)
	for etat: String in ["normal", "hover"]:
		var cadre := Style.boite(Style.OR if etat == "normal" else Style.PECHE_SURVOL, Style.FAUVE, 2, 14, 4, 1)
		cadre.content_margin_left = 30
		succes.add_theme_stylebox_override(etat, cadre)
	succes.draw.connect(func() -> void:
		PageSucces.coupe(succes, Vector2(17, 21), 1.05, Style.FAUVE)
		if not _partie.succes.a_lire.is_empty():
			Lisse.cercle(succes, Vector2(146, 5), 7, PAPIER)
			Lisse.cercle(succes, Vector2(146, 5), 5, ENCRES[0]))


func _ready() -> void:
	visibility_changed.connect(_rendre_focus)


func _texte(id: String, cadre: Rect2, taille: int, couleur := Style.CONTOUR, gauche := false, gras := true) -> void:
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
		l.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	add_child(l)
	_textes[id] = l


func _action(b: Button, cadre: Rect2, action: Callable, taille: int) -> void:
	b.position = cadre.position
	b.size = cadre.size
	rendre_accessible(b)
	b.pressed.connect(action)
	b.add_theme_font_size_override("font_size", taille)
	if b == _preparer:
		b.add_theme_stylebox_override("normal", Style.dore())
		b.add_theme_stylebox_override("hover", Style.boite(Style.OR, Style.FAUVE, 2, 14, 4, 1))
	add_child(b)


func _ajouter_carte(n: int) -> void:
	var b := Button.new()
	var x := 27 + ((n - 1) % 2) * 260
	var y := 82 + ((n - 1) >> 1) * 77
	_action(b, Rect2(x, y, 250, 70), _choisir.bind(n), 14)
	b.toggle_mode = true
	b.gui_input.connect(_fleches.bind(n))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var actif := etat.contains("pressed")
		var papier := Color("ffe1a0") if actif else Color("fffdf2")
		var fond := Style.PECHE if etat.contains("hover") else papier
		var cadre := Style.boite(fond, Style.FAUVE if actif else FILET, 2, 10, 3, 2)
		cadre.content_margin_left = 60
		cadre.content_margin_bottom = 36
		b.add_theme_stylebox_override(etat, cadre)
	var niveau: Dictionary = _partie.aventure.niveaux[n - 1]
	var portrait := Portrait.new()
	portrait.process_mode = PROCESS_MODE_DISABLED
	portrait.configurer(_partie.especes[niveau.boss], {"stade": 1}, 0.0)
	portrait.scale = Vector2.ONE * 1.35
	portrait.position = Vector2(34, 62)
	b.add_child(portrait)
	b.draw.connect(_dessiner_carte.bind(b, n))
	_cartes.append(b)


func _illustrer() -> void:
	var vue := Control.new()
	vue.position = Vector2(582, 25)
	vue.size = Vector2(550, 147)
	vue.clip_contents = true
	vue.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(vue)
	Style.verger(vue)
	_paysage.size = Vector2(550, 253)
	_paysage.position.y = -31
	vue.add_child(_paysage)
	var cadre := Control.new()
	cadre.mouse_filter = MOUSE_FILTER_IGNORE
	vue.add_child(cadre)
	cadre.draw.connect(func() -> void:
		Lisse.ellipse(cadre, Vector2(422, 135), Vector2(83, 10), Color(Style.CONTOUR, 0.53))
		Lisse.rect(cadre, Rect2(16, 29, 312, 89), Color(Style.CONTOUR, 0.94), 12)
		Lisse.cadre(cadre, Rect2(20, 33, 304, 81), Style.OR, 1.5, 9))
	_boss.process_mode = PROCESS_MODE_DISABLED
	_boss.position = Vector2(422, 139)
	vue.add_child(_boss)
	_texte("lieu", Rect2(604, 60, 300, 43), 23, Style.OR)
	_texte("nom", Rect2(605, 99, 298, 32), 17, PAPIER)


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
	_textes.total.add_theme_font_size_override("font_size", 12 if a.ascension_max > 1 else 16)
	succes.text = Langues.texte("SUCCES_OUVRIR", PageSucces.resume(_partie))
	var large := succes.get_theme_font("font").get_string_size(succes.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	succes.add_theme_font_size_override("font_size", mini(14, floori(14 * 116 / large)))
	succes.queue_redraw()
	_retour.text = Langues.texte("CARNET_RETOUR")
	_suite.visible = not suite.is_empty()
	if _suite.visible:
		_suite.text = "%s   ·   %s   ·   %s   →" % [Langues.texte("CARNET_PROCHAIN"),
			Langues.texte("CARNET_CARTE", [suite.numero]), _objectif(_partie, suite)]
	for i: int in _cartes.size():
		var b := _cartes[i]
		b.text = "%d · %s" % [i + 1, Langues.texte(a.niveaux[i].nom)]
		b.set_pressed_no_signal(i + 1 == numero)
		b.focus_mode = FOCUS_ALL if i + 1 == numero else FOCUS_CLICK
		b.queue_redraw()
	var niveau: Dictionary = a.niveaux[numero - 1]
	if _paysage.lieu != niveau.nom:
		_paysage.ouvrir(niveau.nom)
		_boss.configurer(_partie.especes[niveau.boss], {"stade": 1}, 0.0)
		_boss.scale = Vector2.ONE * 3.25
	_textes.lieu.text = _cartes[numero - 1].text
	_textes.nom.text = Langues.texte("AVENTURE_BOSS", [Langues.nom_espece(_partie.especes[niveau.boss])])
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
			var couleur := PETROLE if i == 3 else Style.CONTOUR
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
	draw_style_box(Style.cuir(), Rect2(Vector2.ZERO, size))
	for page: Rect2 in [Rect2(11, 10, 549, 516), Rect2(560, 10, 589, 516)]:
		Lisse.rect(self, page.grow_individual(0, 0, 0, 5), FILET, 13)
		Lisse.rect(self, page, PAPIER, 13)
		Lisse.cadre(self, page.grow(-6), FILET, 1, 10)
	for i: int in 8:
		var y := 44 + 64 * i
		for x: int in [548, 572]:
			Lisse.cercle(self, Vector2(x, y), 5, Style.CONTOUR)
		Lisse.rect(self, Rect2(546, y - 3, 28, 8), Style.FAUVE, 4)
		Lisse.rect(self, Rect2(546, y - 3, 28, 5), Style.OR, 2.5)
	var fini := _partie.aventure.carnet.total() == 30
	_embleme(self, Vector2(59, 46), fini)
	Lisse.rect(self, Rect2(411, 26, 130, 40), PETROLE, 18)
	if fini:
		draw_style_box(Style.dore(), Rect2(27, 468, 510, 46))
		for cote: int in [-1, 1]:
			draw_set_transform(Vector2.ZERO)
			var pied := Vector2(282 + cote * 193, 506)
			Lisse.ligne(self, pied, pied + Vector2(cote * 32, -26), ENCRES[2], 2)
			for i: int in 4:
				var base := pied + Vector2(cote * (3 + 8 * i), -3 - 6 * i)
				for angle: float in [0.0, -1.35]:
					var feuille := Vector2(8 * cote, 0).rotated(angle * cote)
					draw_set_transform(base + feuille, angle * cote)
					Lisse.ellipse(self, Vector2.ZERO, Vector2(8, 3.2), ENCRES[2])
		draw_set_transform(Vector2.ZERO)
		var texte := Langues.texte("CARNET_TROPHEE") + "    ·    " + Langues.texte("CARNET_COMPLET")
		draw_string(Style.theme().get_font("font", "Button"), Vector2(27, 498), texte,
			HORIZONTAL_ALIGNMENT_CENTER, 510, 20, Style.CONTOUR)
	Lisse.cadre(self, Rect2(580, 23, 554, 151), Style.FAUVE, 3, 3)
	Lisse.rect(self, Rect2(582, 180, 550, 29), PETROLE, 9)
	var f := _partie.aventure.carnet.carte(numero)
	for j: int in 3:
		var y := 211 + j * 44
		if f.objectif == DEFIS[j]:
			Lisse.rect(self, Rect2(582, y, 550, 44), Color("ffe6ac"), 8)
		_tampon(self, Vector2(611, y + 22), j, f[DEFIS[j]], 1.25)
		Lisse.ligne(self, Vector2(590, y + 44), Vector2(1124, y + 44), FILET, 1)
	Lisse.rect(self, Rect2(582, 375, 550, 55), Color("f5e6bf"), 10)


func _dessiner_carte(b: Button, n: int) -> void:
	var f := _partie.aventure.carnet.carte(n)
	for j: int in 3:
		_tampon(b, Vector2(87 + j * 39, 48), j, f[DEFIS[j]], 1.0)
	if n > _partie.aventure.niveau_debloque:
		Lisse.arc(b, Vector2(218, 45), 5, PI, TAU, Style.GRIS_DOUX, 3)
		Lisse.rect(b, Rect2(210, 45, 16, 12), Style.GRIS_DOUX, 3)
		Lisse.cercle(b, Vector2(218, 50), 2, PAPIER)
	else:
		b.draw_string(Style.theme().get_font("font", "Button"), Vector2(197, 54),
			"%d/3" % f.tampons, HORIZONTAL_ALIGNMENT_CENTER, 42, 15, ENCRES[2] if f.tampons == 3 else Style.CONTOUR)


## Empreinte, cadran, panier. L'encre remplit le cercle seulement après la victoire.
static func _tampon(c: Control, centre: Vector2, type: int, acquis: bool, taille: float) -> void:
	c.draw_set_transform(centre, 0, Vector2.ONE * taille)
	var encre: Color = ENCRES[type] if acquis else Color("968369")
	var motif := PAPIER if acquis else encre
	Lisse.cercle(c, Vector2.ZERO, 13, encre if acquis else PAPIER)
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
				Lisse.ligne(c, Vector2(x, 1), Vector2(x, 6), encre if acquis else PAPIER, 1.5)
	c.draw_set_transform(Vector2.ZERO)


static func _patte(c: Control, couleur: Color) -> void:
	Lisse.ellipse(c, Vector2(0, 4), Vector2(6.7, 4.7), couleur)
	for i: int in 4:
		Lisse.ellipse(c, Vector2(-7.5 + 5 * i, -3 if i == 0 or i == 3 else -6), Vector2(2, 3), couleur)


static func _embleme(c: Control, centre: Vector2, trophee: bool, echelle := 1.0) -> void:
	c.draw_set_transform(centre, -0.10 if not trophee else 0, Vector2.ONE * echelle)
	if trophee:
		for sens: int in [-1, 1]:
			var bout := Vector2(26 * sens, 18)
			Lisse.polygone(c, PackedVector2Array([Vector2(14 * sens, -10), Vector2(24 * sens, -8),
				bout + Vector2(5 * sens, 0), bout + Vector2(-1 * sens, -4), bout + Vector2(-6 * sens, 1)]), Style.ROSE)
			Lisse.arc(c, Vector2(15 * sens, -10), 10, 0, TAU, Style.FAUVE, 7)
			Lisse.arc(c, Vector2(15 * sens, -10), 10, 0, TAU, Style.ORANGE, 4)
		Lisse.rect(c, Rect2(-5, 1, 10, 17), Style.ORANGE, 3)
		Lisse.rect(c, Rect2(-17, 15, 34, 10), Style.FAUVE, 3)
		Lisse.rect(c, Rect2(-13, 17, 26, 4), Style.OR, 2)
		Lisse.cercle(c, Vector2(0, -8), 18, Style.FAUVE)
		Lisse.cercle(c, Vector2(0, -8), 16, Style.ORANGE)
		Lisse.rect(c, Rect2(-19, -22, 38, 9), Style.ORANGE, 3)
		Lisse.rect(c, Rect2(-20, -23, 40, 4), Style.OR, 2)
		Lisse.arc(c, Vector2(0, -8), 13, PI * 0.75, PI * 1.21, PAPIER, 2.5)
		c.draw_set_transform(centre + Vector2(0, -7 * echelle), 0, Vector2.ONE * echelle)
		_patte(c, Style.FAUVE)
	else:
		Lisse.rect(c, Rect2(-20, -22, 40, 48), Style.CONTOUR, 6)
		Lisse.rect(c, Rect2(-16, -14, 35, 38), Style.OR, 3)
		Lisse.rect(c, Rect2(-19, -22, 39, 42), PETROLE, 5)
		Lisse.cadre(c, Rect2(-16, -19, 33, 36), Style.OR, 1, 4)
		Lisse.rect(c, Rect2(-11, 14, 7, 15), Style.ROSE, 1)
		_patte(c, Style.OR)
	c.draw_set_transform(Vector2.ZERO)
