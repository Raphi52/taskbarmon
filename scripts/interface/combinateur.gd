## Les trois places du combinateur, à droite de la grille de la Collection. Un clic sur une carte met le Mon dans une
## place, un clic sur la place l'en sort. Les notes sont des potentiels sur 100 : le tirage ne change qu'eux.
extends Control

signal modification
signal selection_changee

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const CLES := Partie.Caracteristiques.APTITUDES
const MONS := Partie.Combinateur.MONS
const TAILLE := Vector2(329, 349)
const DUREE_TIRAGE := 1.1
## Le numéro du Mon, puis cinq colonnes égales.
const MARGE := 34.0
const COLONNE := 59.0

var partie: Partie
## L'espèce ouverte dans la grille, "" devant toutes les espèces.
var espece := "":
	set(valeur):
		espece = valeur
		_actualiser_faibles()
var choix: Array[int] = []
## Le dernier Mon sorti, jusqu'au choix suivant. Les notes de ceux qui l'ont donné restent affichées à côté.
var sorti := {}
var places: Array[Button] = []
var faibles: Button
var lancer: Button
var regle: Label
var nom: Label
var niveau: Label
var resultat: Array[Label] = []
var _entres: Array[Dictionary] = []
var _survol := 0
var _entetes: Array[Label] = []
var _lignes: Array = []
var _portraits: Array[Portrait] = []
var _portrait := Portrait.new()
var _socle := Style.illustration("socle")
var _tirage: Tween


func _init(p: Partie) -> void:
	partie = p
	size = TAILLE
	for i: int in MONS:
		var place := Pose.bouton(self, Rect2(114 * i, 0, 101, 112), _retirer.bind(i), 13)
		place.name = "Place%d" % i
		place.add_theme_color_override("font_color", Style.CREME)
		place.add_theme_color_override("font_disabled_color", Style.OR)
		for etat: String in ["normal", "disabled"]:
			place.add_theme_stylebox_override(etat, Style.boite(Color("0a162bb5"), Style.OR, 2, 12, 4, 3))
		for etat: String in ["hover", "pressed"]:
			place.add_theme_stylebox_override(etat, Style.boite(Style.FAUVE, Style.ROSE, 3, 12, 4, 3))
		place.add_theme_color_override("font_hover_color", Style.CREME)
		places.append(place)
		_portraits.append(_dessin(place, Vector2(50, 84)))
	_dessin(self, Vector2(70, 100), _portrait)
	nom = Pose.texte(self, Rect2(130, 22, 197, 34), 22, Style.OR)
	niveau = Pose.texte(self, Rect2(130, 56, 197, 24), 16, Style.CREME)
	for i: int in CLES.size():
		_entetes.append(Pose.texte(self, Rect2(MARGE + COLONNE * i, 120, COLONNE, 16), 13, Style.OR))
	for i: int in MONS:
		_lignes.append(_rangee(137 + 20 * i, 20, 14))
	var filet := ColorRect.new()
	filet.color = Color(Style.OR, 0.5)
	filet.position = Vector2(4, 200)
	filet.size = Vector2(321, 1)
	filet.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(filet)
	resultat = _rangee(203, 30, 21)
	resultat[0].text = "="
	regle = Pose.texte(self, Rect2(4, 237, 321, 58), 13, Style.CREME, false)
	regle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	faibles = Pose.bouton(self, Rect2(0, 301, 122, 46), _placer_faibles, 14)
	faibles.name = "PlusFaibles"
	faibles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lancer = Pose.bouton(self, Rect2(130, 301, 199, 46), _lancer, 19, Style.OR)
	lancer.name = "Combiner"
	draw.connect(_peindre)
	actualiser()


func _dessin(parent: Control, pied: Vector2, dessin := Portrait.new()) -> Portrait:
	dessin.process_mode = PROCESS_MODE_DISABLED
	dessin.position = pied
	dessin.hide()
	parent.add_child(dessin)
	return dessin


## Le numéro du Mon, puis ses cinq notes sous les mêmes colonnes.
func _rangee(y: float, hauteur: float, taille: int) -> Array[Label]:
	var ligne: Array[Label] = [Pose.texte(self, Rect2(0, y, MARGE, hauteur), taille, Style.OR)]
	for i: int in CLES.size():
		ligne.append(Pose.texte(self, Rect2(MARGE + COLONNE * i, y, COLONNE, hauteur), taille, Style.CREME))
	return ligne


func _peindre() -> void:
	if _portrait.visible:
		draw_texture_rect(_socle, Rect2(8, 84, 124, 32), false)


## Entre dans la première place libre, ou en sort. Une autre espèce recommence le choix.
func basculer(uid: int) -> void:
	if not sorti.is_empty():
		vider()
	if choix.has(uid):
		choix.erase(uid)
	elif partie.refus_combinaison(uid) == "":
		if not choix.is_empty() and partie.trouver(choix[0]).espece != partie.trouver(uid).espece:
			choix.clear()
		if choix.size() < MONS:
			choix.append(uid)
	actualiser()
	selection_changee.emit()


func vider() -> void:
	if _tirage != null:
		_tirage.kill()
		_tirage = null
	choix.clear()
	_entres.clear()
	sorti = {}


## Les notes du Mon survolé s'essaient, pâles, dans la prochaine place libre.
func survoler(uid: int) -> void:
	_survol = uid
	if sorti.is_empty():
		_actualiser_notes()


func _retirer(i: int) -> void:
	if i < choix.size():
		basculer(choix[i])


## Remplace le choix en cours. Rien n'est combiné : les trois se voient et se changent avant.
func _placer_faibles() -> void:
	vider()
	choix = partie.plus_faibles(espece)
	actualiser()
	selection_changee.emit()


func _lancer() -> void:
	if not sorti.is_empty():
		vider()
	elif partie.prevoir_combinaison(choix) == "":
		var entres: Array[Dictionary] = []
		for uid: int in choix:
			entres.append(partie.trouver(uid))
		sorti = partie.combiner(choix)
		choix.clear()
		_entres = entres
		if is_inside_tree():
			_tirage = create_tween()
			_tirage.tween_method(_rouler, 0.0, 1.0, DUREE_TIRAGE)
		modification.emit()
	actualiser()
	selection_changee.emit()


## Les cinq chiffres s'arrêtent l'un après l'autre. Le tirage est déjà fait et enregistré.
func _rouler(avance: float) -> void:
	for i: int in CLES.size():
		if avance < (i + 1.0) / CLES.size():
			_noter(resultat[i + 1], randi_range(0, 100))
		else:
			_noter(resultat[i + 1], sorti.potentiel[CLES[i]])


static func _noter(label: Label, valeur: int, pale := false) -> void:
	label.text = str(valeur)
	label.add_theme_color_override("font_color", Style.VERT.lightened(0.4) if valeur >= 67 else
		(Style.ROSE.lightened(0.45) if valeur <= 33 else Style.CREME))
	label.modulate.a = 0.55 if pale else 1.0


func actualiser() -> void:
	# Un duel ou une équipe changée ailleurs peut reprendre un Mon déjà placé.
	choix = choix.filter(func(uid: int) -> bool: return partie.refus_combinaison(uid) == "")
	var fini := not sorti.is_empty()
	for i: int in MONS:
		var c: Dictionary = partie.trouver(choix[i]) if i < choix.size() else {}
		var place := places[i]
		place.visible = not fini
		Village.portrait(partie, _portraits[i], c, 72)
		place.text = "+" if c.is_empty() else "#%d" % c.uid
		place.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		place.add_theme_font_size_override("font_size", 34 if c.is_empty() else 13)
		# Le numéro passe sous le portrait, le signe + reste au milieu.
		for etat: String in ["normal", "hover", "pressed", "disabled"]:
			place.get_theme_stylebox(etat).content_margin_top = 3 if c.is_empty() else 88
		place.tooltip_text = "" if c.is_empty() else _titre(c)
		Style.desactiver(place, c.is_empty())
	Village.portrait(partie, _portrait, sorti, 92)
	nom.visible = fini
	niveau.visible = fini
	if fini:
		nom.text = _titre(sorti)
		Pose.ajuster(nom, 22)
		niveau.text = Langues.texte("FICHE_NIVEAU", [sorti.niveau])
	var taille := 13
	for i: int in CLES.size():
		_entetes[i].text = Village.nom(CLES[i])
		Pose.ajuster(_entetes[i], 13)
		taille = mini(taille, _entetes[i].get_theme_font_size("font_size"))
	for entete: Label in _entetes:
		entete.add_theme_font_size_override("font_size", taille)
	_actualiser_notes()
	var pret := choix.size() == MONS
	regle.text = Langues.texte("COMBI_SUITE" if fini else ("COMBI_PRET" if pret else "COMBI_REGLE"))
	regle.add_theme_color_override("font_color", Style.ORANGE if pret else Style.CREME)
	lancer.text = Langues.texte("COMBI_ENCORE") if fini else Langues.texte("COMBI_LANCER")
	if not fini and not pret:
		lancer.text += "  %d/%d" % [choix.size(), MONS]
	Pose.ajuster_bouton(lancer, 19)
	Style.desactiver(lancer, not fini and not pret)
	_actualiser_faibles()
	queue_redraw()


func _actualiser_faibles() -> void:
	faibles.text = Langues.texte("COMBI_FAIBLES", [MONS])
	faibles.tooltip_text = Langues.texte("COMBI_FAIBLES_AIDE")
	Style.desactiver(faibles, partie.plus_faibles(espece).is_empty())


func _titre(c: Dictionary) -> String:
	return "%s #%d" % [Langues.nom_espece(partie.especes[c.espece], c.stade), c.uid]


func _actualiser_notes() -> void:
	var mons := _entres.duplicate()
	for uid: int in choix:
		mons.append(partie.trouver(uid))
	var essai := partie.trouver(_survol) if not choix.has(_survol) and mons.size() < MONS else {}
	if not essai.is_empty():
		mons.append(essai)
	for i: int in MONS:
		var c: Dictionary = mons[i] if i < mons.size() else {}
		_lignes[i][0].text = "—" if c.is_empty() else "#%d" % c.uid
		Pose.ajuster(_lignes[i][0], 14)
		_lignes[i][0].modulate.a = 0.55 if c == essai else 1.0
		for j: int in CLES.size():
			var note: Label = _lignes[i][j + 1]
			if c.is_empty():
				note.text = "—"
				note.add_theme_color_override("font_color", Style.CREME)
				note.modulate.a = 0.55
			else:
				_noter(note, c.potentiel[CLES[j]], c == essai)
	if _tirage != null and _tirage.is_running():
		return
	for j: int in CLES.size():
		if sorti.is_empty():
			resultat[j + 1].text = "?"
			resultat[j + 1].add_theme_color_override("font_color", Style.OR)
			resultat[j + 1].modulate.a = 1.0
		else:
			_noter(resultat[j + 1], sorti.potentiel[CLES[j]])
