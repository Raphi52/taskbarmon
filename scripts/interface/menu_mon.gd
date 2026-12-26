## Le menu d'un Mon au village, ouvert à côté de lui : ses compétences, sa fiche, ses pièces, et les endroits où
## l'envoyer. Il suit le Mon quand il change de poste. Un clic ailleurs ou Échap le referme.
extends Control

signal voir_competences(uid: int)
signal voir_fiche(uid: int)
signal voir_inventaire(uid: int)
signal envoi(uid: int, role: String)
## La souris entre sur une destination, ou la quitte ("").
signal survol(role: String)
## Un clic hors du menu, en coordonnées de la fenêtre.
signal clic_dehors(point: Vector2)

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Village := preload("res://scripts/interface/village.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Decoration := preload("res://scripts/jeu/decoration_village.gd")

const TAILLE := Vector2(316, 390)
const MARGE := 14.0
const LARGEUR := TAILLE.x - 2 * MARGE
const INTERVALLE := 6.0
const DISQUE := Vector2(46, 47)
## Entre le Mon et le menu : la place de la flèche.
const ECART := 18.0

var partie: Partie
var uid := 0
var competences: Button
var fiche: Button
var inventaire: Button
var fermer: Button
## Rôle → bouton de destination.
var destinations: Dictionary[String, Button] = {}
var nom: Label
var etat: Label
var occupation: Label
var aide: Label
## Autour du menu et du Mon choisi, la page s'éteint un peu.
var voile := Panel.new()
var _portrait := Portrait.new()
var _puce := Style.Puce.new("", 22)
var _fond_portrait := Style.BOUTON_CLAIR
var _envoyer: Label
var _pousse: Pousse
## Rôle → Label des places prises, sous le nom du bâtiment.
var _places: Dictionary[String, Label] = {}
var _noms: Dictionary[String, Label] = {}
## Rôle → le bâtiment tel qu'il est dans le village.
var _facades: Dictionary[String, TextureRect] = {}
var _survole := ""
## Vers le Mon : le côté où pointe la flèche (-1 à gauche, 1 à droite) et sa hauteur dans le menu.
var _cote := -1
var _pointe := 0.0
var _entree: Tween


func _init(p: Partie) -> void:
	partie = p
	name = "MenuMon"
	size = TAILLE
	z_index = 2
	hide()
	# Les coins ronds du panneau restent ronds.
	voile.add_theme_stylebox_override("panel", Style.boite(Color(Style.ENCRE, 0.45), Color.TRANSPARENT, 0, 26, 0, 0))
	voile.mouse_filter = MOUSE_FILTER_IGNORE
	voile.hide()
	visibility_changed.connect(func() -> void:
		voile.visible = visible
		if not visible:
			for facade: TextureRect in _facades.values():
				facade.texture = null)
	_portrait.process_mode = PROCESS_MODE_DISABLED
	_portrait.avec_ombre = false
	_portrait.position = DISQUE + Vector2(0, 25)
	add_child(_portrait)
	_puce.position = DISQUE + Vector2(12, 11)
	add_child(_puce)
	nom = Pose.texte(self, Rect2(88, 13, 186, 28), 20, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	nom.add_theme_font_override("font", Style.fonte(900))
	etat = Pose.texte(self, Rect2(88, 40, 214, 20), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	occupation = Pose.texte(self, Rect2(88, 59, 214, 20), 13, Style.SECONDAIRE, false, HORIZONTAL_ALIGNMENT_LEFT)
	fermer = Pose.bouton(self, Rect2(TAILLE.x - 38, 10, 28, 28), refermer, 17)
	Style.bouton_secondaire(fermer, 17)
	fermer.name = "Fermer"
	fermer.text = "×"
	competences = Pose.bouton(self, Rect2(MARGE, 90, LARGEUR, 46), func() -> void: voir_competences.emit(uid), 17)
	Style.bouton_principal(competences, 17)
	competences.name = "Competences"
	_pousse = Pousse.new()
	_pousse.mouse_filter = MOUSE_FILTER_IGNORE
	_pousse.focus_mode = FOCUS_NONE
	_pousse.position = Vector2(8, 6)
	_pousse.size = Vector2(34, 34)
	competences.add_child(_pousse)
	var moitie := (LARGEUR - INTERVALLE) / 2
	fiche = _raccourci("Fiche", Rect2(MARGE, 142, moitie, 36), func() -> void: voir_fiche.emit(uid))
	inventaire = _raccourci("Inventaire", Rect2(MARGE + moitie + INTERVALLE, 142, moitie, 36),
		func() -> void: voir_inventaire.emit(uid))
	_envoyer = Pose.texte(self, Rect2(MARGE, 186, LARGEUR, 20), 13, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	var postes := p.postes()
	var pas := (LARGEUR + INTERVALLE) / postes.size()
	for i: int in postes.size():
		_lieu(postes[i].id, Rect2(MARGE + i * pas, 210, pas - INTERVALLE, 82))
	pas = (LARGEUR + INTERVALLE) / 3
	var roles := [Partie.Village.AVENTURE, Partie.Village.RESERVE, Partie.Village.AUTO]
	for i: int in roles.size():
		_destination(roles[i], Rect2(MARGE + i * pas, 298, pas - INTERVALLE, 36))
	aide = Pose.texte(self, Rect2(MARGE, 339, LARGEUR, 42), 13, Style.SECONDAIRE, false)
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _raccourci(id: String, cadre: Rect2, rappel: Callable) -> Button:
	var b := Pose.bouton(self, cadre, rappel, 14)
	Style.bouton_secondaire(b, 14)
	b.name = id
	return b


func _destination(role: String, cadre: Rect2) -> Button:
	var b := Pose.bouton(self, cadre, func() -> void: envoi.emit(uid, role), 14)
	Style.bouton_secondaire(b, 14)
	b.name = "Envoyer_" + role
	# Le poste actuel garde l'anneau jaune des cartes choisies, même survolé.
	b.toggle_mode = true
	for etat_bouton: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat_bouton, Style.choisie(Style.boite(Style.BLANC, Color.TRANSPARENT, 0, 14, 8, 2)))
	b.mouse_entered.connect(_viser.bind(role))
	b.focus_entered.connect(_viser.bind(role))
	b.mouse_exited.connect(_quitter.bind(role))
	b.focus_exited.connect(_quitter.bind(role))
	destinations[role] = b
	return b


## Un bâtiment : son dessin, son nom, ses places prises.
func _lieu(id: String, cadre: Rect2) -> void:
	var b := _destination(id, cadre)
	_facades[id] = Pose.image(b, Rect2(6, 3, cadre.size.x - 12, 44), null)
	_noms[id] = Pose.texte(b, Rect2(4, 45, cadre.size.x - 8, 17), 13, Style.ENCRE)
	_places[id] = Pose.texte(b, Rect2(4, 60, cadre.size.x - 8, 16), 12, Style.SECONDAIRE)


# --- Ouvrir, suivre, refermer -------------------------------------------------------------------------------------

## `cible` : le Mon à montrer du doigt, dans le repère du parent.
func ouvrir(id: int, cible: Rect2) -> void:
	uid = id
	_survole = ""
	show()
	actualiser()
	suivre(cible)
	if _entree != null:
		_entree.kill()
	pivot_offset = Vector2(0.0 if _cote < 0 else size.x, _pointe)
	scale = Vector2.ONE * 0.94
	modulate.a = 0.0
	voile.modulate.a = 0.0
	_entree = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_entree.tween_property(self, "scale", Vector2.ONE, Style.DUREE_ARRIVEE)
	for element: CanvasItem in [self, voile]:
		_entree.tween_property(element, "modulate:a", 1.0, Style.DUREE_ARRIVEE)


func refermer() -> void:
	if visible:
		hide()
		_quitter(_survole)


## À droite du Mon s'il y a la place, sinon à sa gauche ; toujours entier dans la page.
func suivre(cible: Rect2) -> void:
	var page := (get_parent() as Control).size
	_cote = -1 if cible.end.x + ECART + size.x <= page.x else 1
	var x := cible.end.x + ECART if _cote < 0 else cible.position.x - ECART - size.x
	var y := clampf(cible.get_center().y - size.y * 0.5, 0.0, maxf(0.0, page.y - size.y))
	position = Vector2(clampf(x, 0.0, maxf(0.0, page.x - size.x)), y).round()
	_pointe = clampf(cible.get_center().y - y, 34.0, size.y - 34.0)
	queue_redraw()


func _input(evt: InputEvent) -> void:
	var clic := evt as InputEventMouseButton
	if clic == null or not clic.pressed or not is_visible_in_tree() \
			or clic.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if not Rect2(Vector2.ZERO, size).has_point((make_input_local(clic) as InputEventMouseButton).position):
		clic_dehors.emit(clic.position)


# --- Contenu ------------------------------------------------------------------------------------------------------

func _viser(role: String) -> void:
	_survole = role
	survol.emit(role)
	_expliquer()


func _quitter(role: String) -> void:
	if role != "" and _survole == role:
		_viser("")


func actualiser() -> void:
	var c := partie.trouver(uid)
	if c.is_empty():
		refermer()
		return
	Village.portrait(partie, _portrait, c, 54)
	var metier := partie.metier(c)
	_puce.metier = metier
	_fond_portrait = Style.fond_effet(metier)
	nom.text = "%s #%d" % [Langues.nom_mon(partie.especes[c.espece], c), uid]
	Pose.ajuster_nom(nom, 20)
	etat.text = "%s · %s" % [Langues.texte("FICHE_NIVEAU", [c.niveau]), Langues.metier(metier)]
	Pose.ajuster(etat, 14)
	var ici := _role(c)
	occupation.text = Langues.texte("ONGLET_NURSERIE") if partie.reproduction.reserve(uid) else (
		Langues.texte("ROLE_AVENTURE") if ici == Partie.Village.AVENTURE else (
		Langues.texte("ROLE_RESERVE") if ici == Partie.Village.RESERVE else Village.nom(ici)))
	competences.text = Langues.texte("COMP_OUVRIR")
	var libres := partie.competences.disponibles(c)
	_pousse.compter(libres)
	competences.tooltip_text = Langues.texte("FICHE_POINTS", [libres]) if libres > 0 else ""
	fiche.text = Langues.texte("MENU_FICHE")
	inventaire.text = Langues.texte("FICHE_TENUE")
	# Tant que l'onglet Inventaire est fermé, la fiche prend toute la ligne.
	inventaire.visible = "inventaire" not in partie.onglets.fermes
	fiche.size.x = (inventaire.position.x - INTERVALLE if inventaire.visible else TAILLE.x - MARGE) - MARGE
	fermer.tooltip_text = Langues.texte("PANNEAU_FERMER")
	_envoyer.text = Langues.texte("MENU_ENVOYER")
	for role: String in destinations:
		_actualiser_destination(role, ici, c.consigne == Partie.Village.AUTO)
	_expliquer()
	queue_redraw()


func _role(c: Dictionary) -> String:
	if partie.aventuriers.has(uid):
		return Partie.Village.AVENTURE
	return Partie.Village.RESERVE if c.poste == "" else c.poste


func _actualiser_destination(role: String, ici: String, auto: bool) -> void:
	var b := destinations[role]
	var actuel := role == ici or (role == Partie.Village.AUTO and auto and ici != Partie.Village.AVENTURE)
	if _places.has(role):
		_facades[role].texture = Decoration.image(Decoration.nom_facade(role, partie.village.niveaux[role]))
		_noms[role].text = Village.nom(role)
		Pose.ajuster(_noms[role], 13)
		_places[role].text = "%d/%d" % [partie.creatures.filter(func(c: Dictionary) -> bool: return c.poste == role).size(),
			partie.village.places(role)]
		b.accessibility_name = "%s %s" % [_noms[role].text, _places[role].text]
	else:
		b.text = {Partie.Village.AVENTURE: Langues.texte("ROLE_AVENTURE"), Partie.Village.RESERVE: Langues.texte("ROLE_RESERVE"),
			Partie.Village.AUTO: Langues.texte("ROLE_AUTO")}[role]
		Pose.ajuster_bouton(b, 14)
	b.set_pressed_no_signal(actuel)
	Style.desactiver(b, not actuel and partie.refus_role(uid, role) != "")
	for enfant: CanvasItem in b.get_children():
		enfant.modulate.a = 0.5 if b.disabled and enfant is TextureRect else 1.0


## Une ligne sous les destinations : pourquoi celle-ci est fermée, sinon ce que le départ change à la production.
func _expliquer() -> void:
	aide.add_theme_color_override("font_color", Style.SECONDAIRE)
	if _survole == "":
		aide.text = Langues.texte("MENU_AIDE")
		return
	var projet := partie.prevoir(uid, _survole)
	if projet.refus != "":
		aide.text = Langues.texte(Village.REFUS[projet.refus])
		aide.add_theme_color_override("font_color", Style.DANGER_TEXTE)
		return
	var ecarts := PackedStringArray()
	var actuels := partie.revenus_nets(partie.revenus())
	for poste: Dictionary in partie.postes():
		var ecart := float(projet.revenus[poste.id]) - float(actuels[poste.id])
		if absf(ecart) >= 0.05:
			ecarts.append("%s %s%s" % [Langues.ressource(poste.ressource), "+" if ecart > 0 else "−",
				Langues.texte("VILLAGE_TAUX", [Langues.taux(absf(ecart))])])
	aide.text = " · ".join(ecarts) if not ecarts.is_empty() else Langues.texte("MENU_ICI")
	aide.add_theme_color_override("font_color", Style.ENCRE)


func _draw() -> void:
	var x := 1.0 if _cote < 0 else size.x - 1.0
	Lisse.polygone(self, PackedVector2Array([Vector2(x, _pointe - 12), Vector2(x + _cote * 13, _pointe),
		Vector2(x, _pointe + 12)]), Style.BLANC)
	draw_style_box(Style.carte(), Rect2(Vector2.ZERO, size))
	Lisse.cercle(self, DISQUE, 33, _fond_portrait)
