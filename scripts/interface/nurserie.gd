## La liste de gauche est celle de FicheMon. On choisit par UID, même entre
## deux Mons de même espèce. Après paiement, seule la filiation enregistrée sert.
extends VBoxContainer

signal modification
signal ouvrir_fiche(uid: int)

const Partie := preload("res://scripts/jeu/partie.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const REFUS := {"choix": "NUR_GUIDE", "identique": "NUR_IDENTIQUE", "absent": "NUR_ABSENT",
	"aventure": "NUR_AVENTURE", "duel": "NUR_DUEL", "travail": "NUR_TRAVAIL", "plats": "NUR_PLATS"}
const CLES := Partie.Caracteristiques.APTITUDES

var partie: Partie
var uid := 0
var a := 0
var b := 0
var _dernier_vu := 0
var _bebe := 0
var automatique := Label.new()
var choix_a := Button.new()
var choix_b := Button.new()
var _choix := HBoxContainer.new()
var _table := GridContainer.new()
var _oeuf := Node2D.new()
var _portrait := Portrait.new()
var espece := Label.new()
var regle := Label.new()
var chance := Label.new()
var cout := Label.new()
var aide := Label.new()
var progression := ProgressBar.new()
var lancer := Button.new()
var fiche := Button.new()
var nouveau := Button.new()


func _init(p: Partie) -> void:
	partie = p
	add_theme_constant_override("separation", 7)
	size_flags_vertical = SIZE_EXPAND_FILL
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(automatique)
	add_child(_choix)
	_choix.add_child(choix_a)
	_choix.add_child(choix_b)
	choix_a.pressed.connect(_placer.bind(true))
	choix_b.pressed.connect(_placer.bind(false))
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", Style.boite(Color.WHITE, Style.PECHE, 2, 12, 8, 8))
	add_child(fond)
	fond.add_child(_table)
	_table.columns = CLES.size() + 1
	_table.add_theme_constant_override("v_separation", 5)
	for i: int in 4 * _table.columns:
		var note := Label.new()
		note.add_theme_font_size_override("font_size", 12)
		if i % _table.columns == 0:
			note.custom_minimum_size.x = 130
			note.clip_text = true
			note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			note.size_flags_horizontal = SIZE_EXPAND_FILL
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_table.add_child(note)
	var resultat := HBoxContainer.new()
	resultat.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(resultat)
	var apercu := Control.new()
	apercu.custom_minimum_size = Vector2(50, 46)
	resultat.add_child(apercu)
	_oeuf.position = Vector2(25, 40)
	_oeuf.scale = Vector2.ONE * 1.25
	_oeuf.draw.connect(Jeu.dessiner_oeuf.bind(_oeuf, Style.ROSE))
	apercu.add_child(_oeuf)
	_portrait.position = Vector2(18, 41)
	_portrait.process_mode = PROCESS_MODE_DISABLED
	apercu.add_child(_portrait)
	resultat.add_child(espece)
	for label: Label in [regle, chance, cout, aide]:
		add_child(label)
	for label: Label in [automatique, espece, regle, chance, cout, aide]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13)
	for label: Label in [espece, chance, cout]:
		label.add_theme_font_override("font", Style.gras(Style.theme().default_font))
	automatique.add_theme_color_override("font_color", Style.GRIS_DOUX.darkened(0.25))
	progression.custom_minimum_size.y = 12
	progression.show_percentage = false
	progression.add_theme_stylebox_override("background", Style.boite(Style.PECHE, Style.PECHE, 0, 6, 0, 0))
	progression.add_theme_stylebox_override("fill", Style.boite(Style.VERT, Style.VERT, 0, 6, 0, 0))
	add_child(progression)
	var actions := HBoxContainer.new()
	add_child(actions)
	for bouton: Button in [lancer, fiche, nouveau]:
		actions.add_child(bouton)
	for bouton: Button in [choix_a, choix_b, lancer, fiche, nouveau]:
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		bouton.custom_minimum_size.y = 33
		bouton.add_theme_font_size_override("font_size", 13)
	lancer.pressed.connect(_lancer)
	fiche.pressed.connect(func() -> void: ouvrir_fiche.emit(_bebe))
	nouveau.pressed.connect(_nouveau)


func etat_automatique() -> String:
	var taux := partie.avancement_oeuf()
	var etat := Langues.texte("RESSOURCES_COUVEUSE_VIDE") if taux < 0.0 else Langues.texte("RESSOURCES_OEUF", [int(taux * 100)])
	return Langues.texte("NUR_AUTO", [etat])


func _placer(premier: bool) -> void:
	if premier:
		a = uid
	else:
		b = uid
	actualiser(uid)


func _lancer() -> void:
	if partie.reproduire(a, b):
		modification.emit()
	else:
		actualiser(uid)


func _nouveau() -> void:
	_dernier_vu = _bebe
	a = 0
	b = 0
	actualiser(uid)


func _derniere_naissance() -> Dictionary:
	for i: int in range(partie.creatures.size() - 1, -1, -1):
		var c: Dictionary = partie.creatures[i]
		if c.uid <= _dernier_vu:
			break
		if c.has("ascendance"):
			return c
	return {}


func _ligne(index: int, nom: String, c: Dictionary, fort: String = "") -> void:
	var debut := index * _table.columns
	var libelle := _table.get_child(debut) as Label
	libelle.text = nom
	libelle.tooltip_text = nom
	for i: int in CLES.size():
		var cle: String = CLES[i]
		var note := _table.get_child(debut + i + 1) as Label
		note.text = Village.nom(cle) if index == 0 else ("-" if c.is_empty() else str(c.potentiel[cle]))
		if index == 3 and _bebe != 0:
			note.text += " " + str(c.ascendance.sources[cle]).to_upper()
		note.add_theme_color_override("font_color", Style.VERT.darkened(0.5) if cle == fort else Style.CONTOUR)


func _nom(c: Dictionary) -> String:
	if c.is_empty():
		return "-"
	return "%s #%d" % [Langues.nom_espece(partie.especes[c.espece]), c.uid]


func _possibilites(premier: Dictionary, second: Dictionary, gain: int) -> void:
	var debut := 3 * _table.columns
	var libelle := _table.get_child(debut) as Label
	libelle.text = Langues.texte("NUR_POSSIBLE")
	libelle.tooltip_text = libelle.text
	for i: int in CLES.size():
		var cle: String = CLES[i]
		var note := _table.get_child(debut + i + 1) as Label
		var x := Partie.Reproduction.valeur(premier, cle, gain)
		var y := Partie.Reproduction.valeur(second, cle, gain)
		note.text = str(x) if x == y else "%d/%d" % [x, y]


func actualiser(selection: int) -> void:
	uid = selection
	automatique.text = etat_automatique()
	var dossier := partie.reproduction.oeuf
	var incubation := not dossier.is_empty()
	var bebe := {} if incubation else _derniere_naissance()
	_bebe = bebe.get("uid", 0)
	if _bebe != 0:
		dossier = bebe.ascendance
	var choix := dossier.is_empty()
	var offre := partie.prevoir_reproduction(a, b) if choix else dossier
	var premier: Dictionary = partie.trouver(a) if choix else dossier.a
	var second: Dictionary = partie.trouver(b) if choix else dossier.b
	var objectifs: Dictionary = offre.get("objectifs", {}) if choix else Partie.Reproduction.objectifs(premier, second, offre.gain)
	_choix.visible = choix
	choix_a.text = Langues.texte("NUR_PLACER", [uid, "A"])
	choix_b.text = Langues.texte("NUR_PLACER", [uid, "B"])
	_ligne(0, Langues.texte("NUR_BASE"), {})
	_ligne(1, "A   " + _nom(premier), premier, objectifs.get("a", ""))
	_ligne(2, "B   " + _nom(second), second, objectifs.get("b", ""))
	_oeuf.visible = _bebe == 0
	_portrait.visible = _bebe != 0
	if _bebe != 0:
		_ligne(3, Langues.texte("NUR_BEBE", [_bebe]), bebe)
		if _portrait.uid != _bebe:
			_portrait.configurer(partie.especes[bebe.espece], {"uid": _bebe, "stade": 1, "variante": 0}, 0.0)
	elif incubation or (not objectifs.is_empty() and uid in [a, b]):
		_possibilites(premier, second, offre.gain)
	else:
		var selectionne := partie.trouver(uid)
		_ligne(3, "→   " + _nom(selectionne), selectionne)
	espece.text = Langues.texte("NUR_COMPATIBLE") if premier.is_empty() else \
		Langues.texte("NUR_ESPECE", [Langues.nom_espece(partie.especes[premier.espece])])
	regle.text = Langues.texte("NUR_REGLE", [offre.gain])
	chance.text = Langues.texte("NUR_COMPATIBLE")
	chance.visible = not objectifs.is_empty()
	if chance.visible:
		chance.text = Langues.texte("NUR_CHANCE", [Village.nom(objectifs.a), premier.potentiel[objectifs.a],
			Village.nom(objectifs.b), second.potentiel[objectifs.b], objectifs.chance])
	lancer.visible = choix
	fiche.visible = _bebe != 0
	nouveau.visible = _bebe != 0
	progression.visible = incubation
	if choix:
		_afficher_offre(offre)
	elif incubation:
		_afficher_incubation(dossier)
	else:
		_afficher_naissance(bebe, objectifs)


func _afficher_offre(offre: Dictionary) -> void:
	cout.text = Langues.texte("NUR_COUT", [offre.cout.plats, offre.duree, Village.stock(partie.ressources.plats)])
	lancer.text = Langues.texte("NUR_LANCER")
	lancer.disabled = offre.refus != ""
	aide.text = Langues.texte(REFUS[offre.refus] if lancer.disabled else "NUR_OCCUPE")
	var erreur: bool = lancer.disabled and offre.refus != "choix"
	aide.add_theme_color_override("font_color", Style.ROSE.darkened(0.42) if erreur else Style.CONTOUR)


func _afficher_incubation(dossier: Dictionary) -> void:
	progression.value = 100.0 * (1.0 - float(dossier.restant) / dossier.duree)
	cout.text = Langues.texte("NUR_INCUBATION", [dossier.cout.plats, ceili(dossier.restant), dossier.duree])
	var absent := partie.trouver(dossier.a.uid).is_empty() or partie.trouver(dossier.b.uid).is_empty()
	aide.text = Langues.texte("NUR_DEPART" if absent else "NUR_OCCUPE")
	aide.add_theme_color_override("font_color", Style.CONTOUR)


func _afficher_naissance(bebe: Dictionary, objectifs: Dictionary) -> void:
	var reussis := 0
	for id: String in Partie.Reproduction.PARENTS:
		var cle: String = objectifs[id]
		if bebe.potentiel[cle] >= bebe.ascendance[id].potentiel[cle]:
			reussis += 1
	cout.text = Langues.texte("NUR_NAISSANCE", [_nom(bebe)])
	aide.text = Langues.texte("NUR_SUCCES") if reussis == 2 else Langues.texte("NUR_ECART", [reussis])
	aide.add_theme_color_override("font_color", Style.VERT.darkened(0.5) if reussis == 2 else Style.CONTOUR)
	fiche.text = Langues.texte("NUR_FICHE", [_bebe])
	nouveau.text = Langues.texte("NUR_NOUVEAU")
