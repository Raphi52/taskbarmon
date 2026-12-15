## La liste de gauche est celle de FicheMon. On choisit par UID, même entre
## deux Mons de même espèce. Après paiement, seule la filiation enregistrée sert.
extends VBoxContainer

signal modification
signal ouvrir_fiche(uid: int)

const Partie := preload("res://scripts/jeu/partie.gd")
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
var parents := Label.new()
var _places: Array[Label] = []
var _premier := Portrait.new()
var _second := Portrait.new()
var _table := GridContainer.new()
var _oeuf := TextureRect.new()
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
	add_theme_constant_override("separation", 4)
	var nid := Control.new()
	nid.custom_minimum_size = Vector2(700, 202)
	nid.size_flags_horizontal = SIZE_SHRINK_CENTER
	nid.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(nid)
	_oeuf.texture = Style.illustration("oeuf")
	_oeuf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_oeuf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_oeuf.size = Vector2(202, 202)
	_oeuf.position.x = 249
	nid.add_child(_oeuf)
	for dessin: Portrait in [_premier, _portrait, _second]:
		dessin.process_mode = PROCESS_MODE_DISABLED
		nid.add_child(dessin)
	_premier.position = Vector2(135, 192)
	_portrait.position = Vector2(350, 192)
	_second.position = Vector2(565, 192)
	for x: int in [135, 565]:
		var place := Label.new()
		place.text = "A" if x == 135 else "B"
		place.position = Vector2(x - 42, 66)
		place.size = Vector2(84, 84)
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		place.add_theme_stylebox_override("normal", Style.boite(Color(Style.CONTOUR, 0.78), Style.OR, 2, 42, 0, 0))
		place.add_theme_font_size_override("font_size", 32)
		place.add_theme_color_override("font_color", Style.OR)
		nid.add_child(place)
		_places.append(place)
	var choix := HBoxContainer.new()
	choix.alignment = BoxContainer.ALIGNMENT_CENTER
	choix.add_theme_constant_override("separation", 14)
	add_child(choix)
	choix.add_child(choix_a)
	choix.add_child(automatique)
	choix.add_child(choix_b)
	choix_a.pressed.connect(_placer.bind(true))
	choix_b.pressed.connect(_placer.bind(false))
	automatique.add_theme_stylebox_override("normal", Village.cuir(18, 8))
	automatique.add_theme_color_override("font_color", Style.CREME)
	automatique.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	automatique.add_theme_font_size_override("font_size", 19)
	automatique.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	automatique.custom_minimum_size.x = 320
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", Village.cuir(18, 11))
	add_child(fond)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 3)
	fond.add_child(details)
	details.add_child(_table)
	_table.columns = CLES.size() + 1
	_table.add_theme_constant_override("v_separation", 1)
	for i: int in 4 * _table.columns:
		var note := Label.new()
		note.add_theme_font_size_override("font_size", 14)
		if i % _table.columns == 0:
			note.custom_minimum_size.x = 190
			note.add_theme_color_override("font_color", Style.OR if i == 0 else Style.CREME)
			note.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
		else:
			note.size_flags_horizontal = SIZE_EXPAND_FILL
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_table.add_child(note)
	for paire: Array in [[espece, regle], [chance, cout]]:
		var ligne := HBoxContainer.new()
		details.add_child(ligne)
		for label: Label in paire:
			ligne.add_child(label)
			label.size_flags_horizontal = SIZE_EXPAND_FILL
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 14)
			label.add_theme_color_override("font_color", Style.CREME)
	for label: Label in [chance, cout]:
		label.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
		label.add_theme_color_override("font_color", Style.OR)
	Village.jauge(progression)
	details.add_child(progression)
	var actions := HBoxContainer.new()
	details.add_child(actions)
	actions.add_child(aide)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.size_flags_horizontal = SIZE_EXPAND_FILL
	for bouton: Button in [lancer, fiche, nouveau]:
		actions.add_child(bouton)
	for bouton: Button in [choix_a, choix_b, lancer, fiche, nouveau]:
		bouton.custom_minimum_size = Vector2(182, 34)
		bouton.size_flags_vertical = SIZE_SHRINK_CENTER
		bouton.add_theme_stylebox_override("normal", Style.dore())
	lancer.pressed.connect(_lancer)
	fiche.pressed.connect(func() -> void: ouvrir_fiche.emit(_bebe))
	nouveau.pressed.connect(_nouveau)


## Une filiation enregistrée contient l'espèce et l'UID, même après un départ.
## Le nom et le portrait suivent le même individu, même pendant l'incubation.
func _individu(c: Dictionary) -> Dictionary:
	if c.is_empty() or c.has("stade"):
		return c
	var actuel := partie.trouver(c.uid)
	return c if actuel.is_empty() else actuel


func _parent(dessin: Portrait, parent: Dictionary, place: int) -> void:
	_places[place].visible = parent.is_empty()
	Village.portrait(partie, dessin, _individu(parent), 184, place == 1)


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
	# Une vérification Steam peut remettre un ancien Mon en fin de liste.
	# Lui seul a changé de position, pas l'ordre des naissances locales.
	for i: int in range(partie.creatures.size() - 1, -1, -1):
		var c: Dictionary = partie.creatures[i]
		if c.has("ascendance"):
			return c if c.uid > _dernier_vu else {}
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
		note.add_theme_color_override("font_color", Style.VERT.lightened(0.4) if cle == fort else
			(Style.OR if index == 0 else Style.CREME))


func _nom(c: Dictionary) -> String:
	if c.is_empty():
		return "-"
	return "%s #%d" % [Langues.nom_espece(partie.especes[c.espece], _individu(c).get("stade", 1)), c.uid]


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
	_parent(_premier, premier, 0)
	_parent(_second, second, 1)
	if not premier.is_empty() and not second.is_empty():
		parents.text = Langues.texte("NUR_PARENTS", [premier.uid, second.uid])
	else:
		parents.text = "A  %s   +   B  %s" % ["—" if premier.is_empty() else "#%d" % premier.uid,
			"—" if second.is_empty() else "#%d" % second.uid]
	choix_a.visible = choix
	choix_b.visible = choix
	choix_a.text = Langues.texte("NUR_PLACER", [uid, "A"])
	choix_b.text = Langues.texte("NUR_PLACER", [uid, "B"])
	_ligne(0, Langues.texte("NUR_BASE"), {})
	_ligne(1, "A   " + _nom(premier), premier, objectifs.get("a", ""))
	_ligne(2, "B   " + _nom(second), second, objectifs.get("b", ""))
	_oeuf.visible = _bebe == 0
	Village.portrait(partie, _portrait, bebe, 160)
	if _bebe != 0:
		_ligne(3, Langues.texte("NUR_BEBE", [_bebe]), bebe)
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
	Style.desactiver(lancer, offre.refus != "")
	aide.text = Langues.texte(REFUS[offre.refus] if lancer.disabled else "NUR_OCCUPE")
	var erreur: bool = lancer.disabled and offre.refus != "choix"
	aide.add_theme_color_override("font_color", Style.ROSE.lightened(0.55) if erreur else Style.CREME)


func _afficher_incubation(dossier: Dictionary) -> void:
	progression.value = 100.0 * (1.0 - float(dossier.restant) / dossier.duree)
	cout.text = Langues.texte("NUR_INCUBATION", [dossier.cout.plats, ceili(dossier.restant), dossier.duree])
	var absent := partie.trouver(dossier.a.uid).is_empty() or partie.trouver(dossier.b.uid).is_empty()
	aide.text = Langues.texte("NUR_DEPART" if absent else "NUR_OCCUPE")
	aide.add_theme_color_override("font_color", Style.CREME)


func _afficher_naissance(bebe: Dictionary, objectifs: Dictionary) -> void:
	var reussis := 0
	for id: String in Partie.Reproduction.PARENTS:
		var cle: String = objectifs[id]
		if bebe.potentiel[cle] >= bebe.ascendance[id].potentiel[cle]:
			reussis += 1
	cout.text = Langues.texte("NUR_NAISSANCE", [_nom(bebe)])
	aide.text = Langues.texte("NUR_SUCCES") if reussis == 2 else Langues.texte("NUR_ECART", [reussis])
	aide.add_theme_color_override("font_color", Style.VERT.lightened(0.4) if reussis == 2 else Style.CREME)
	fiche.text = Langues.texte("NUR_FICHE", [_bebe])
	nouveau.text = Langues.texte("NUR_NOUVEAU")
