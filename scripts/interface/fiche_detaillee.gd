## La fiche d'un Mon en grand : portrait, identité, expérience, potentiels et tenue à gauche ; ligne d'évolution,
## variantes rares et apparences à droite. Elle montre ; fiche_mon.gd choisit le Mon et agit sur les apparences.
extends Control

signal voir_inventaire(uid: int, place: String)
signal voir_competences
## Le Mon a reçu ou perdu un petit nom.
signal modification

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Village := preload("res://scripts/interface/village.gd")
const TenueMon := preload("res://scripts/interface/tenue_mon.gd")
const CarteMon := preload("res://scripts/interface/carte_mon.gd")
const Collection := preload("res://scripts/interface/collection.gd")

const MINIMUM := Vector2(830, 516)
const GAUCHE := 400.0
const ECART := 12.0
## Le fond du Mon, qui en déborde par le haut, puis sa carte d'identité dessous.
const HAUT_VEDETTE := 24.0
const VEDETTE := Vector2(GAUCHE, 266)
const PIED := Vector2(200, 278)
const HAUT_CARTE := 298.0
## Une apparence Steam n'a que son nom : sa carte raccourcit et le Mon descend au milieu de la colonne.
const DESCENTE_ASPECT := 90.0
const HAUTEUR_ASPECT := 72.0
## Les six pièces de part et d'autre du Mon, sous ses étiquettes.
const TENUE := {"x": 14.0, "y": 124.0, "pas": 53.0}
## Au plus court ; la lignée prend ensuite toute la hauteur que les apparences laissent.
const HAUT_LIGNEE := 250.0
## Hauteur prise dans la carte de la lignée par les libellés, les étoiles et les marges.
const MARGES_LIGNEE := 106.0
const INTERLIGNE := 20.0
const ECART_STADES := 72.0
const LARGEUR_NOM := 230.0
const VARIANTES := 3
const NOMS_VARIANTES := ["I", "II", "III"]

var partie: Partie
## Les variantes déjà trouvées ; sans elle, seules celles de ce Mon se voient.
var collection: Collection
var competences := Button.new()
var tenue: TenueMon
var nom: Label
## Le petit nom s'écrit à la place du nom. Entrée ou un clic ailleurs le garde, Échap l'abandonne.
var renommer := Button.new()
var surnom := LineEdit.new()
var _nommee := 0
var niveau: Label
var etat: Label
var xp := ProgressBar.new()
var barres := {}
var marques: Array[Style.Etiquette] = []
var stades: Array[Label] = []
var variantes: Array[Label] = []
var _uid := 0
var _montre := {}
var _apercu: Portrait
var _aspect := false
var _vedette := Style.Vedette.new(26.0)
var _medaille := Style.Medaille.new(52.0)
var _identite := Panel.new()
var _lignee := Panel.new()
var _trait := Control.new()
var _aspects := PanelContainer.new()
var _apparence: Control
var _puce := Style.Puce.new("", 28)
var _colonne_marques := VBoxContainer.new()
var _titre_xp: Label
var _compte_xp: Label
var _seuil := Style.Etiquette.new(13)
var _compte_variantes: Label
## Sous chaque dessin de la lignée : son métier, et le cadre de sa rareté.
var _fonds: Array[Style.Vedette] = []
var _vignettes: Array[CarteMon.Vignette] = []
var _etoiles := CarteMon.Etoiles.new([] as Array[bool], 14.0)


## `apercu` et `apparence` restent à fiche_mon.gd, qui les remplit : ils sont seulement posés ici.
func _init(p: Partie, apercu: Portrait, apparence: Control) -> void:
	partie = p
	_apercu = apercu
	custom_minimum_size = MINIMUM
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	_construire_portrait()
	_construire_identite()
	_construire_lignee()
	_aspects.add_theme_stylebox_override("panel", _marge(Style.carte().duplicate(), 14, 10))
	add_child(_aspects)
	var defilement := ScrollContainer.new()
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	_aspects.add_child(defilement)
	_apparence = apparence
	apparence.minimum_size_changed.connect(disposer, CONNECT_DEFERRED)
	apparence.size_flags_horizontal = SIZE_EXPAND_FILL
	apparence.size_flags_vertical = SIZE_EXPAND_FILL
	defilement.add_child(apparence)
	resized.connect(disposer)
	visibility_changed.connect(_sur_visibilite)


static func _marge(boite: StyleBox, x: float, y: float) -> StyleBox:
	boite.content_margin_left = x
	boite.content_margin_right = x
	boite.content_margin_top = y
	boite.content_margin_bottom = y
	return boite


func _construire_portrait() -> void:
	add_child(_vedette)
	_apercu.avec_ombre = false
	_apercu.process_mode = PROCESS_MODE_DISABLED
	add_child(_apercu)
	_colonne_marques.mouse_filter = MOUSE_FILTER_IGNORE
	_colonne_marques.add_theme_constant_override("separation", 4)
	add_child(_colonne_marques)
	add_child(_medaille)
	tenue = TenueMon.new(partie, 1, TenueMon.COTE, false)
	tenue.inventaire.connect(voir_inventaire.emit)
	add_child(tenue)
	var rang := 0
	for case_objet: Control in tenue.emplacements.values():
		case_objet.position = Vector2(TENUE.x if rang < 3 else GAUCHE - TENUE.x - TenueMon.COTE, TENUE.y + TENUE.pas * (rang % 3))
		rang += 1
	for i: int in 3:
		var marque := Style.Etiquette.new(12)
		marque.size_flags_horizontal = SIZE_SHRINK_BEGIN
		_colonne_marques.add_child(marque)
		marques.append(marque)
	competences.name = "VoirCompetences"
	Style.bouton_principal(competences, 16)
	competences.pressed.connect(voir_competences.emit)


## La barre se place une fois habillée : avant, elle garde la hauteur de son pourcentage.
static func _barrer(barre: ProgressBar, cadre: Rect2, couleur: Color) -> void:
	Style.barre(barre, couleur)
	barre.position = cadre.position
	barre.size = cadre.size


func _construire_identite() -> void:
	_identite.mouse_filter = MOUSE_FILTER_IGNORE
	_identite.add_theme_stylebox_override("panel", Style.carte())
	add_child(_identite)
	_puce.position = Vector2(12, 11)
	_identite.add_child(_puce)
	nom = Pose.texte(_identite, Rect2(48, 8, LARGEUR_NOM, 32), 20, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	nom.add_theme_font_override("font", Style.fonte(900))
	niveau = Pose.texte(_identite, Rect2(316, 8, 72, 32), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_construire_surnom()
	etat = Pose.texte(_identite, Rect2(12, 40, 376, 20), 13, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_titre_xp = Pose.texte(_identite, Rect2(12, 62, 90, 20), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_identite.add_child(xp)
	_barrer(xp, Rect2(104, 67, 194, 9), Style.ETOILE)
	_compte_xp = Pose.texte(_identite, Rect2(302, 62, 86, 20), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 81.0
	for cle: String in Partie.Caracteristiques.APTITUDES:
		var ligne := Control.new()
		ligne.name = cle
		ligne.position = Vector2(12, y)
		ligne.size = Vector2(376, 22)
		_identite.add_child(ligne)
		var barre := ProgressBar.new()
		ligne.add_child(barre)
		_barrer(barre, Rect2(92, 7, 168, 9), Style.METIERS.get(cle, Style.COMBAT))
		barres[cle] = {
			"ligne": ligne, "barre": barre,
			"nom": Pose.texte(ligne, Rect2(0, 0, 88, 22), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT),
			"potentiel": Pose.texte(ligne, Rect2(266, 0, 54, 22), 12, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_RIGHT),
			"valeur": Pose.texte(ligne, Rect2(324, 0, 52, 22), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT),
		}
		y += INTERLIGNE
	add_child(competences)

func _construire_surnom() -> void:
	renommer.name = "Renommer"
	Style.bouton_secondaire(renommer)
	renommer.icon = Style.icone("crayon")
	renommer.expand_icon = true
	renommer.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for etat_bouton: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		renommer.add_theme_stylebox_override(etat_bouton, _marge(renommer.get_theme_stylebox(etat_bouton), 6, 6))
	renommer.position = Vector2(282, 8)
	renommer.size = Vector2(32, 32)
	renommer.pressed.connect(_nommer)
	_identite.add_child(renommer)
	surnom.name = "Surnom"
	surnom.max_length = Partie.SURNOM_MAX
	surnom.add_theme_font_override("font", Style.fonte(800))
	surnom.add_theme_font_size_override("font_size", 17)
	for propriete: String in ["font_color", "caret_color"]:
		surnom.add_theme_color_override(propriete, Style.ENCRE)
	surnom.add_theme_color_override("font_placeholder_color", Style.SECONDAIRE)
	surnom.add_theme_color_override("selection_color", Style.JAUNE)
	surnom.add_theme_color_override("font_selected_color", Style.ENCRE)
	surnom.add_theme_stylebox_override("normal", Style.boite(Style.BOUTON_CLAIR, Style.JAUNE, 3, 12, 9, 0))
	surnom.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	surnom.position = Vector2(46, 7)
	surnom.size = Vector2(342, 33)
	surnom.visible = false
	surnom.text_submitted.connect(_garder_surnom.unbind(1))
	surnom.focus_exited.connect(_garder_surnom)
	surnom.gui_input.connect(_touche_surnom)
	_identite.add_child(surnom)


func _nommer() -> void:
	var c := partie.trouver(_uid)
	if c.is_empty():
		return
	_nommee = _uid
	surnom.text = c.get("surnom", "")
	surnom.placeholder_text = Langues.nom_espece(partie.especes[c.espece], c.stade)
	_montrer_champ(true)
	surnom.grab_focus()
	surnom.edit()
	surnom.select_all()


func _montrer_champ(ouvert: bool) -> void:
	surnom.visible = ouvert
	nom.visible = not ouvert
	renommer.visible = not ouvert and not _aspect
	niveau.visible = renommer.visible


func _touche_surnom(evt: InputEvent) -> void:
	var touche := evt as InputEventKey
	if touche != null and touche.pressed and touche.keycode == KEY_ESCAPE:
		surnom.accept_event()
		_nommee = 0
		_fermer_champ()


## Au clavier, on revient d'où l'on vient. Un clic ailleurs a déjà choisi où aller.
func _fermer_champ() -> void:
	var au_clavier := surnom.has_focus()
	_montrer_champ(false)
	if au_clavier and renommer.is_visible_in_tree():
		renommer.grab_focus()


## Cacher le champ lui retire aussi le clavier : `_nommee`, vidé d'abord, évite un second passage.
func _garder_surnom() -> void:
	if _nommee == 0:
		return
	var id := _nommee
	_nommee = 0
	_fermer_champ()
	if partie.surnommer(id, surnom.text):
		modification.emit()


func _construire_lignee() -> void:
	_lignee.mouse_filter = MOUSE_FILTER_IGNORE
	_lignee.add_theme_stylebox_override("panel", Style.carte())
	add_child(_lignee)
	for i: int in 2 + VARIANTES:
		var fond := Style.Vedette.new(18.0 if i < 2 else 15.0)
		_lignee.add_child(fond)
		_fonds.append(fond)
	_trait.mouse_filter = MOUSE_FILTER_IGNORE
	_trait.draw.connect(_peindre_lignee)
	_lignee.add_child(_trait)
	for i: int in 2 + VARIANTES:
		var vignette := CarteMon.Vignette.new()
		vignette.avec_ombre = false
		_lignee.add_child(vignette)
		_vignettes.append(vignette)
		var l := Pose.texte(_lignee, Rect2(), 13, Style.ENCRE)
		(stades if i < 2 else variantes).append(l)
	_lignee.add_child(_seuil)
	_compte_variantes = Pose.texte(_lignee, Rect2(), 13, Style.ENCRE)
	_lignee.add_child(_etoiles)


func disposer() -> void:
	var bas := DESCENTE_ASPECT if _aspect else 0.0
	_vedette.position = Vector2(0, HAUT_VEDETTE)
	_vedette.size = VEDETTE + Vector2(0, bas)
	_vedette.poser(PIED + Vector2(0, bas - HAUT_VEDETTE - 6), 118)
	_medaille.position = Vector2(GAUCHE - 62, HAUT_VEDETTE + 12)
	_colonne_marques.position = Vector2(14, HAUT_VEDETTE + 14)
	_apercu.position = PIED + Vector2(0, bas)
	_identite.position = Vector2(0, HAUT_CARTE + bas)
	_identite.size = Vector2(GAUCHE, HAUTEUR_ASPECT if _aspect else size.y - HAUT_CARTE)
	competences.size = Vector2(GAUCHE - 24, 36)
	competences.position = Vector2(12, size.y - 44)
	var x := GAUCHE + ECART
	var l := size.x - x
	var haut := maxf(HAUT_LIGNEE, size.y - ECART - _apparence.get_combined_minimum_size().y - 20.0)
	_lignee.position = Vector2(x, 0)
	_lignee.size = Vector2(l, haut)
	_trait.size = _lignee.size
	_aspects.position = Vector2(x, haut + ECART)
	_aspects.size = Vector2(l, size.y - haut - ECART)
	for i: int in 2:
		var cadre := _cadre_stade(i)
		stades[i].position = Vector2(cadre.position.x, cadre.end.y + 2)
		stades[i].size = Vector2(cadre.size.x, 22)
		_vignettes[i].cadrer(minf(cadre.size.y + 4, cadre.size.x), Vector2(cadre.get_center().x, cadre.end.y - 9))
		_poser_fond(i, cadre)
	# Le compte et les étoiles sur une ligne, puis une vignette par variante.
	var y := _haut_variantes()
	_compte_variantes.position = Vector2(14, y + 6)
	_etoiles.position = Vector2(l - 72, y + 8)
	_etoiles.size = Vector2(58, 18)
	_compte_variantes.size = Vector2(l - 100, 22)
	var largeur := (l - 24 - 10 * (VARIANTES - 1)) / VARIANTES
	for i: int in VARIANTES:
		var cadre := Rect2(12 + (largeur + 10) * i, y + 32, largeur, _lignee.size.y - y - 32 - 28)
		_vignettes[2 + i].cadrer(minf(cadre.size.y, cadre.size.x * 0.94), Vector2(cadre.get_center().x, cadre.end.y - 8))
		_poser_fond(2 + i, cadre)
		variantes[i].position = Vector2(cadre.position.x, cadre.end.y + 3)
		variantes[i].size = Vector2(largeur, 20)
	_placer_seuil()
	_trait.queue_redraw()


func _poser_fond(i: int, cadre: Rect2) -> void:
	_fonds[i].position = cadre.position
	_fonds[i].size = cadre.size
	_fonds[i].poser(Vector2(cadre.size.x * 0.5, cadre.size.y - 12), cadre.size.x * 0.32)


## Les stades prennent les six dixièmes de ce qui reste sous les libellés.
func _haut_stades() -> float:
	return (_lignee.size.y - MARGES_LIGNEE) * 0.58


func _haut_variantes() -> float:
	return 12 + _haut_stades() + 34


func _cadre_stade(i: int) -> Rect2:
	var largeur := (_lignee.size.x - 24 - ECART_STADES) * 0.5
	return Rect2(12 + i * (largeur + ECART_STADES), 12, largeur, _haut_stades())


func _placer_seuil() -> void:
	var milieu := (_cadre_stade(0).end.x + _cadre_stade(1).position.x) * 0.5
	_seuil.position = Vector2(milieu - _seuil.size.x * 0.5, _cadre_stade(0).get_center().y - 38)


## Les deux stades reliés, l'actuel dans son cadre jaune ; les variantes sous un filet.
func _peindre_lignee() -> void:
	_trait.draw_style_box(Style.anneau_selection(18), _cadre_stade(_montre.get("stade", 1) - 1))
	var a := Vector2(_cadre_stade(0).end.x + 10, _cadre_stade(0).get_center().y)
	var b := Vector2(_cadre_stade(1).position.x - 10, a.y)
	Lisse.ligne(_trait, a, b, Style.CONTOUR, 5)
	Lisse.polyligne(_trait, PackedVector2Array([b + Vector2(-7, -6), b, b + Vector2(-7, 6)]), Style.CONTOUR, 5)
	var y := _haut_variantes()
	Lisse.ligne(_trait, Vector2(18, y), Vector2(_lignee.size.x - 18, y), Style.RAIL_BARRE, 2)


## Relu chaque seconde : les images ne se rechargent que pour un autre Mon.
func montrer(c: Dictionary, titre: String, role: String) -> void:
	_uid = c.uid
	if _nommee != _uid:
		_garder_surnom()
	var espece: Dictionary = partie.especes[c.espece]
	var liee := partie.steam.liee(c.uid)
	if _aspect != liee:
		_aspect = liee
		disposer()
	_puce.metier = partie.metier(c) if not liee else str(espece.metier)
	var variante: int = partie.steam.portrait(c).variante
	_vedette.montrer(_puce.metier, variante)
	_medaille.variante = variante
	nom.size.x = _identite.size.x - nom.position.x - 12 if liee else LARGEUR_NOM
	nom.text = titre
	Pose.ajuster_nom(nom, 20)
	_montrer_champ(_nommee == _uid)
	renommer.tooltip_text = Langues.texte("SURNOM_AIDE")
	renommer.accessibility_name = Langues.texte("SURNOM_CHANGER" if c.has("surnom") else "SURNOM_DONNER")
	competences.text = Langues.texte("COMP_OUVRIR")
	competences.visible = not liee
	etat.text = role
	if not liee:
		niveau.text = Langues.texte("FICHE_NIVEAU", [c.niveau])
		var bonus := " +%d%%" % roundi(100 * float(partie.aventure.specialites.get(c.espece, 0))) if c.boss else ""
		etat.text = Langues.metier(_puce.metier) + bonus + " · " + role
	Pose.ajuster(etat, 13)
	_actualiser_marques(c, liee)
	_actualiser_progres(c, liee)
	tenue.actualiser(c.uid)
	_actualiser_lignee(c, espece)


func _actualiser_marques(c: Dictionary, liee: bool) -> void:
	var textes: Array[Dictionary] = []
	if not liee and c.boss:
		textes.append({"texte": Langues.texte("AVENTURE_BOSS", [Langues.nom_espece(partie.especes[c.espece])]), "aide": ""})
	if c.get("vigoureuse", false):
		textes.append({"texte": Langues.texte("SAUVAGE_VIGOUREUSE"),
			"aide": Langues.texte("SAUVAGE_VIGOUREUSE_AIDE", [int(partie.reglages.sauvages.vigoureuse.potentiel_min)])})
	var aspect := c if liee else partie.steam.portee(c.uid)
	if not aspect.is_empty():
		textes.append({"texte": _type(aspect.variante) + " · Steam", "aide": ""})
	elif c.variante > 0:
		textes.append({"texte": _type(c.variante) + " · " + Langues.texte("SHINY_DEMO" if c.get("demo", false) else "STEAM_SUR_PC"), "aide": ""})
	elif c.has("ascendance"):
		textes.append({"texte": Langues.texte("NUR_PARENTS", [c.ascendance.a.uid, c.ascendance.b.uid]), "aide": ""})
	for i: int in marques.size():
		var marque := marques[i]
		marque.visible = i < textes.size()
		if marque.visible:
			marque.montrer(textes[i].texte, null, Style.RAIL, Style.BLANC)
			marque.tooltip_text = textes[i].aide
			marque.mouse_filter = MOUSE_FILTER_STOP if textes[i].aide != "" else MOUSE_FILTER_IGNORE


func _actualiser_progres(c: Dictionary, liee: bool) -> void:
	for controle: Control in [_titre_xp, xp, _compte_xp]:
		controle.visible = not liee
	for cle: String in barres:
		barres[cle].ligne.visible = not liee
	if liee:
		return
	_titre_xp.text = Langues.texte("TALENT_XP")
	var fini: bool = c.niveau >= partie._niveau_max()
	var besoin := partie.xp_pour_niveau(c.niveau)
	xp.value = 100.0 if fini else 100.0 * c.xp / maxf(1.0, besoin)
	_compte_xp.text = "" if fini else "%s/%s" % [Langues.nombre(floorf(c.xp), 0), Langues.nombre(besoin, 0)]
	Pose.ajuster(_titre_xp, 13)
	Pose.ajuster(_compte_xp, 13)
	var stats := partie.stats(c)
	for cle: String in barres:
		var ligne: Dictionary = barres[cle]
		ligne.nom.text = Village.nom(cle)
		ligne.barre.value = c.potentiel[cle]
		ligne.potentiel.text = "%d/100" % c.potentiel[cle]
		ligne.valeur.text = Langues.nombre(float(stats[cle]), 1)
		var aide := Langues.texte("FICHE_POTENTIEL", [c.potentiel[cle]])
		if c.has("ascendance"):
			var parent: Dictionary = c.ascendance[c.ascendance.sources[cle]]
			aide += "\n" + Langues.texte("NUR_ORIGINE", [parent.uid, parent.potentiel[cle], c.ascendance.gain])
		ligne.ligne.tooltip_text = aide


func _type(variante: int) -> String:
	return Langues.texte("SHINY_TYPE", [NOMS_VARIANTES[variante - 1]])


func _trouvee(c: Dictionary, variante: int) -> bool:
	return c.variante == variante or (collection != null and collection.a_la_rare(c.espece, variante))


func _actualiser_lignee(c: Dictionary, espece: Dictionary) -> void:
	var obtenues: Array[bool] = []
	for i: int in VARIANTES:
		obtenues.append(_trouvee(c, i + 1))
	var stade: int = c.get("stade", 1)
	for i: int in 2:
		stades[i].text = Langues.nom_espece(espece, i + 1)
		Pose.ajuster(stades[i], 14)
	for i: int in VARIANTES:
		variantes[i].text = _type(i + 1)
		Pose.ajuster(variantes[i], 12)
	_seuil.montrer(Langues.texte("FICHE_NIVEAU", [partie._niveau_evolution()]), null, Style.BOUTON_CLAIR)
	_placer_seuil()
	_compte_variantes.text = Langues.texte("COLLECTION_VARIANTES", [obtenues.count(true), VARIANTES])
	Pose.ajuster(_compte_variantes, 13)
	_etoiles.obtenues = obtenues
	var montre := {"espece": c.espece, "stade": stade, "variante": c.variante, "obtenues": obtenues}
	if montre == _montre:
		return
	_montre = montre
	for i: int in _vignettes.size():
		var variante: int = c.variante if i < 2 else i - 1
		var fiche := espece.duplicate()
		fiche.portrait = {"uid": 0, "stade": i + 1 if i < 2 else stade, "variante": variante,
			"decalage_teinte": partie.decalage_teinte(espece, variante)}
		_vignettes[i].montrer(fiche, CarteMon.Etat.OBTENUE if i < 2 or obtenues[i - 2] else CarteMon.Etat.INCONNUE)
		_fonds[i].montrer(_puce.metier if i < 2 or obtenues[i - 2] else "", variante)
	disposer()


## Cinq dessins de 512 px : ils repartent avec la fiche.
func _sur_visibilite() -> void:
	if is_visible_in_tree() or not is_inside_tree():
		return
	_montre = {}
	for vignette: CarteMon.Vignette in _vignettes:
		vignette.vider()
