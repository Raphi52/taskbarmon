## La destination et le carnet restent ici. La composition et les priorités sont
## celles de Mon équipe, y compris pendant la comparaison des parcours.
## Ordre de lecture : la carte visée à gauche, puis l'équipe, sa prévision et le bouton jaune ; en bas, plus discrets,
## le bâtiment à améliorer et le carnet.
extends Control

signal modification
signal objectif_change
signal voir_batiment(poste: String)
signal voir_fiche(uid: int)
signal voir_equipe

const Partie := preload("res://scripts/jeu/partie.gd")
const Affichage := preload("res://scripts/jeu/affichage_aventure.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const CarnetVoyage := preload("res://scripts/interface/carnet_voyage.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Paysage := preload("res://scripts/interface/paysage_aventure.gd")
## Les pages du carnet pas encore refaites gardent leur ancien repère, où l'expédition commençait à 168 px.
## Le paysage prend la place du palier tant que le palier 2 est fermé.
const PAYSAGE := Rect2(120, 70, 356, 316)
const HAUTEUR_AVEC_PALIER := 206.0
## Largeur du décor pour une hauteur de 1 : celle du panneau entier.
const PANORAMA := 1200.0 / 602.0
const MonEquipe := preload("res://scripts/interface/mon_equipe.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const ROLES := MonEquipe.ROLES

var partie: Partie
var reglages: Reglages
var groupe: MonEquipe
var equipe: Array[int]:
	get: return groupe.equipe
var priorites: Dictionary:
	get: return groupe.priorites
var place: int:
	get: return groupe.place
var poste := ""
var numero := 1
## -1 suit le choix réel, 0 suit la progression, 1..10 fixe la destination.
var _destination := -1
## Palier regardé, puis celui de la destination en attente.
var ascension := 1
var _palier := 1
var _projet := {}
var _conseil := 0
var _poste_manquant := ""
var _boutons := {}
var _textes := {}
## La largeur de chaque texte et bouton, telle que posée.
var _largeurs := {}
var _portraits := {}
var _barre := ProgressBar.new()
var _paysage := Panel.new()
var _decor := Paysage.new()
## Sans équipe, aucune carte à montrer : l'icône de la page tient sa place.
var _sans_carte: TextureRect
var _emblemes: Array[TextureRect] = []
var _trajet: Panel
var _boss := Portrait.new()
var _preparation := Control.new()
var _ascension := Panel.new()
var carnet: CarnetVoyage
var succes: CarnetVoyage.PageSucces
## Biome de la carte montrée : l'Essence qu'on y gagne (donnees/aventure.json, biomes).
var biome := PanelContainer.new()
var _essence := TextureRect.new()
var _nom_biome := Label.new()
## Le dernier butin de biome (Essence ou pièce tombée sur un boss), vide tant que rien n'est tombé.
var dernier_butin := {}


func _init(p: Partie, r: Reglages, composition: MonEquipe) -> void:
	partie = p
	reglages = r
	groupe = composition
	groupe.parcours = parcours
	_construire()
	partie.butin_obtenu.connect(_sur_butin)


func _sur_butin(details: Dictionary) -> void:
	dernier_butin = details
	if is_visible_in_tree():
		_actualiser_butin()
		_ranger_recus()


## Collés à droite du titre, avant les boutons du panneau ; l'un sous l'autre s'ils arrivent ensemble.
func _ranger_recus() -> void:
	var deux: bool = _textes.butin.visible and _textes.tampons.visible
	for id: String in ["butin", "tampons"]:
		var l: Label = _textes[id]
		l.size = Vector2(l.get_minimum_size().x + 10, 20)
		l.position = Vector2(1084 - l.size.x, (7 if id == "butin" else 29) if deux else 18)


func _actualiser_butin() -> void:
	var texte: Label = _textes.butin
	texte.visible = not dernier_butin.is_empty()
	if texte.visible:
		texte.text = Objets.butin(dernier_butin, partie.atelier.qualites)


static func objectif(p: Partie, choix: String) -> String:
	if p.village.niveaux.has(choix):
		return choix
	for batiment: Dictionary in p.postes():
		if not p.village.amelioration(batiment.id).is_empty():
			return batiment.id
	return "mine"


func parcours() -> Dictionary:
	var a := partie.aventure
	var cible := _destination if _destination >= 0 else a.carte_ciblee
	var palier := _palier if _destination >= 0 else a.ascension_ciblee
	return {"numero": cible if cible > 0 else a.niveau_progression,
		"ascension": palier if cible > 0 else a.ascension_progression,
		"poste": objectif(partie, reglages.objectif), "cible": cible}


func _annuler() -> void:
	_destination = -1
	groupe.annuler()
	actualiser()


func _suivre(id: String) -> void:
	reglages.objectif = id
	objectif_change.emit()
	actualiser()


func _choisir_carte(n: int, palier := ascension) -> void:
	var a := partie.aventure
	_destination = -1 if n == a.carte_ciblee and (n == 0 or palier == a.ascension_ciblee) else n
	_palier = palier
	actualiser()


## Même carte au palier voisin, ou la plus haute déjà ouverte.
func _changer_palier(pas: int) -> void:
	var palier := ascension + pas
	_choisir_carte(mini(numero, partie.aventure.cartes_ouvertes(palier)), palier)


## Le raccourci de Mon équipe revient à la validation, même après un détour par le carnet.
func montrer_preparation() -> void:
	_fermer_succes()
	if carnet != null and carnet.visible:
		_retour_carnet(0)


## Depuis Adventure, afficher d'abord l'onglet Expedition puis ouvrir_carnet(n).
## Sans numéro, montrer le prochain exploit. Feuilleter ne choisit aucune destination.
func ouvrir_carnet(n: int = 0) -> void:
	if carnet == null:
		carnet = CarnetVoyage.new(partie)
		carnet.retour.connect(_retour_carnet)
		_loger(carnet)
		carnet.voir_succes.connect(ouvrir_succes)
	_fermer_succes()
	_preparation.hide()
	carnet.ouvrir(n)
	actualiser()


## Le carnet et ses succès couvrent la préparation. Ils prennent le panneau entier, comme cette page.
func _loger(page: Control) -> void:
	page.position = Vector2.ZERO
	page.size = size
	add_child(page)


## La page couvre le carnet. En sortir y revient, sur la même carte.
func ouvrir_succes() -> void:
	if succes == null:
		succes = CarnetVoyage.PageSucces.new(partie)
		succes.hide()
		succes.retour.connect(func() -> void:
			_fermer_succes()
			carnet.succes.grab_focus())
		_loger(succes)
	carnet.hide()
	succes.show()


func _fermer_succes() -> void:
	if succes != null and succes.visible:
		succes.hide()
		carnet.show()
		actualiser()


func _marque_page() -> Dictionary:
	var c := partie.aventure.carnet
	if _destination > 0 and _palier == 1 and _destination <= partie.aventure.niveau_debloque:
		var fiche := c.carte(_destination)
		if fiche.objectif != "":
			return fiche
	return c.prochain()


## Le bas de la préparation compare les cycles avec repos et les débits par minute.
## Sous le seuil du tampon, comparer le temps actif ou les deux gisements du tour.
func _resume_carnet() -> String:
	var fiche := _marque_page()
	var texte := CarnetVoyage.resume(partie, fiche)
	if _projet.refus != "" or fiche.get("numero") != numero or ascension != 1 or fiche.objectif == "boss":
		return texte
	var carte: Dictionary = _projet.cartes[numero]
	if carte.defaite:
		return texte + "\n" + MonEquipe.issue(carte)
	var valeur := Village.temps(carte.duree) if fiche.objectif == "vitesse" else str(carte.recolte_parcours)
	return texte + "\n%s · %s" % [Langues.texte("CARNET_PREVISION"), valeur]


func _retour_carnet(n: int) -> void:
	carnet.hide()
	_preparation.show()
	if n > 0 and n <= partie.aventure.niveau_debloque:
		_choisir_carte(n, 1)
		_boutons["place%d" % place].grab_focus()
	else:
		actualiser()
		_boutons.carnet.grab_focus()


func _choisir_place(i: int) -> void:
	groupe.choisir_place(i)
	actualiser()


func _priorite(i: int, role: String) -> void:
	groupe.priorite(i, role)
	actualiser()


func _lancer() -> void:
	var a := partie.aventure
	if _destination > a.cartes_ouvertes(_palier) or not groupe.appliquer():
		actualiser()
		return
	if _destination == 0:
		a.reprendre_progression()
	elif _destination > 0:
		a.choisir_carte(_destination, _palier)
	modification.emit()
	_annuler()


func _bouton(id: String, cadre: Rect2, action: Callable, taille := 14) -> Button:
	var b := Button.new()
	b.name = id
	b.position = cadre.position
	b.size = cadre.size
	Style.bouton_secondaire(b, taille)
	b.pressed.connect(action)
	_preparation.add_child(b)
	_boutons[id] = b
	_largeurs[id] = cadre.size.x
	return b


func _texte(id: String, cadre: Rect2, taille := 14, poids := 700, couleur := Style.ENCRE,
		alignement := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Pose.texte(_preparation, cadre, taille, couleur, false, alignement)
	l.name = id
	l.add_theme_font_override("font", Style.fonte(poids))
	_textes[id] = l
	_largeurs[id] = cadre.size.x
	return l


## Le texte le plus long garde sa place en réduisant la police. Le moteur élargit un nœud dès que son texte déborde :
## il est remis à sa place une fois la police réduite.
func _ajuster(id: String, taille: int) -> void:
	var n: Control = _textes[id] if _textes.has(id) else _boutons[id]
	var largeur := n.get_theme_font("font").get_multiline_string_size(n.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var place: float = _largeurs[id] - n.get_theme_stylebox("normal").get_minimum_size().x
	n.add_theme_font_size_override("font_size", mini(taille, floori(taille * place / maxf(1.0, largeur))))
	n.size.x = _largeurs[id]


func _fond(cadre: Rect2, forme: StyleBox) -> Panel:
	var fond := Panel.new()
	fond.position = cadre.position
	fond.size = cadre.size
	fond.add_theme_stylebox_override("panel", forme)
	fond.mouse_filter = MOUSE_FILTER_IGNORE
	_preparation.add_child(fond)
	return fond


## Deux choix côte à côte sur un même fond sombre : le choisi est une pilule blanche.
func _capsule(cadre: Rect2, gauche: float, ids: Array[String], actions: Array[Callable]) -> Panel:
	var fond := _fond(cadre, Style.boite(Style.RAIL, Color.TRANSPARENT, 0, 18, 0, 0))
	var x := cadre.position.x + 3
	for i: int in 2:
		var largeur := gauche if i == 0 else cadre.size.x - gauche - 6
		Style.bouton_capsule(_bouton(ids[i], Rect2(x, cadre.position.y + 3, largeur, cadre.size.y - 6), actions[i]))
		x += largeur
	return fond


func _construire() -> void:
	size = Vector2(1200, 602)
	_preparation.size = size
	add_child(_preparation)
	_textes["titre"] = Style.titre_page(_preparation)
	# Le premier Tab ouvre le carnet ; le reste suit l'ordre de lecture.
	_construire_carnet()
	_construire_carte()
	_construire_equipe()
	_construire_prevision()
	_construire_batiment()
	# Deux reçus discrets, à droite du titre : le butin du boss et les tampons gagnés.
	for id: String in ["butin", "tampons"]:
		Style.pastille_sombre(_texte(id, Rect2(600, 18, 484, 21)))
	_textes.butin.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING


func _construire_carte() -> void:
	_fond(Rect2(112, 62, 372, 528), Style.carte())
	_sans_carte = Pose.image(_preparation, Rect2(238, 200, 120, 120), Style.icone("expedition"))
	_sans_carte.modulate = Color(1, 1, 1, 0.55)
	_paysage.position = PAYSAGE.position
	_paysage.size = PAYSAGE.size
	_paysage.mouse_filter = MOUSE_FILTER_IGNORE
	_paysage.add_theme_stylebox_override("panel", Style.boite(Style.FOND_MILIEU, Color.TRANSPARENT, 0, 14, 0, 0))
	_paysage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_preparation.add_child(_paysage)
	_paysage.add_child(_decor)
	_boss.process_mode = PROCESS_MODE_DISABLED
	_boss.sauvage = true
	_paysage.add_child(_boss)
	for fleche: Array in [["precedente", 128, "←", -1], ["suivante", 432, "→", 1]]:
		var b := _bouton(fleche[0], Rect2(fleche[1], 78, 36, 36), func() -> void: _choisir_carte(numero + fleche[3]))
		Style.bouton_rond(b)
		b.add_theme_color_override("font_disabled_color", Color(Style.BLANC, 0.35))
		b.text = fleche[2]
	Style.pastille(_texte("carte", Rect2(172, 79, 252, 34)), Style.BLANC, Style.ENCRE, 16)
	Style.pastille_sombre(_texte("boss", Rect2(128, 300, 176, 44)), 13)
	_construire_biome()
	_texte("richesse", Rect2(128, 392, 340, 24), 15, 800, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
	_construire_ascension()
	_bouton("conseil", Rect2(124, 422, 348, 34), func() -> void: _choisir_carte(_conseil), 13)
	_trajet = _capsule(Rect2(124, 464, 348, 40), 196, ["rester", "avancer"],
		[func() -> void: _choisir_carte(numero), func() -> void: _choisir_carte(0)])
	_texte("actuel", Rect2(124, 516, 348, 26), 14, 700, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
	_texte("gain", Rect2(144, 542, 308, 26), 14, 700, Style.REUSSITE_TEXTE, HORIZONTAL_ALIGNMENT_CENTER)


func _construire_equipe() -> void:
	_fond(Rect2(498, 62, 688, 262), Style.carte())
	_texte("equipe", Rect2(514, 71, 330, 30), 17, 800)
	_texte("etat", Rect2(848, 71, 214, 30), 13, 700, Style.REUSSITE_TEXTE, HORIZONTAL_ALIGNMENT_RIGHT)
	_bouton("annuler", Rect2(1072, 71, 102, 30), _annuler, 13)
	for i: int in 3:
		var x := 510 + 224 * i
		var id := "place%d" % i
		var b := _bouton(id, Rect2(x, 108, 216, 122), _choisir_place.bind(i))
		b.toggle_mode = true
		for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var cadre := Style.boite(Style.PLACE_SURVOL if etat.contains("hover") else Style.PLACE, Style.JAUNE,
				4 if etat.contains("pressed") else 0, 18, 8, 2)
			b.add_theme_stylebox_override(etat, cadre)
		Pousse.relier(b, func() -> int: return equipe[i] if i < equipe.size() else 0)
		var fond := Style.Vedette.new(16.0)
		fond.position = Vector2(8, 8)
		fond.size = Vector2(88, 74)
		b.add_child(fond)
		_portraits["fond%d" % i] = fond
		_portraits[id] = MonEquipe.portrait(b, Vector2(52, 77), 1.7)
		_portraits[id].avec_ombre = false
		_texte("nom%d" % i, Rect2(x + 102, 120, 110, 24), 15, 800)
		_texte("niveau%d" % i, Rect2(x + 102, 144, 110, 22), 13, 700, Style.SECONDAIRE)
		_texte("forces%d" % i, Rect2(x + 24, 190, 168, 38), 13, 700, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
		var roles: Array[String] = []
		var actions: Array[Callable] = []
		for role: String in ROLES:
			roles.append(role + str(i))
			actions.append(_priorite.bind(i, role))
		_portraits["roles%d" % i] = _capsule(Rect2(x, 236, 216, 34), 105, roles, actions)
	_bouton("fiche", Rect2(510, 280, 216, 34), func() -> void: voir_fiche.emit(equipe[place]))
	_bouton("modifier", Rect2(734, 280, 440, 34), voir_equipe.emit)


func _construire_prevision() -> void:
	_fond(Rect2(498, 334, 688, 126), Style.carte())
	_texte("prevision", Rect2(514, 341, 436, 20), 13, 700, Style.SECONDAIRE)
	_texte("debit", Rect2(514, 362, 436, 29), 20, 800, Style.REUSSITE_TEXTE)
	_texte("issue", Rect2(514, 391, 436, 22), 14, 800)
	_texte("residents", Rect2(514, 414, 436, 40), 13, 600, Style.SECONDAIRE)
	_textes.residents.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Style.bouton_principal(_bouton("lancer", Rect2(962, 352, 212, 90), _lancer), 17)


func _construire_batiment() -> void:
	_fond(Rect2(498, 470, 458, 120), Style.carte())
	var x := 510
	for site: Dictionary in partie.postes():
		var b := _bouton(site.id, Rect2(x, 478, 105, 28), _suivre.bind(site.id))
		Style.bouton_choix(b, 12)
		for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var forme := b.get_theme_stylebox(etat) as StyleBoxFlat
			forme.content_margin_left = 25
			forme.content_margin_right = 3
		var puce := Style.Puce.new(site.id, 18)
		puce.position = Vector2(5, 5)
		b.add_child(puce)
		x += 109
	_texte("benefice", Rect2(514, 507, 430, 20), 12, 700, Style.SECONDAIRE)
	_texte("stock", Rect2(514, 526, 292, 38), 14, 800)
	# Habillée avant d'être posée : le pourcentage qu'elle perd lui donnait 27 px de haut.
	Style.barre(_barre, Style.REUSSITE)
	_barre.position = Vector2(514, 574)
	_barre.size = Vector2(292, 7)
	_preparation.add_child(_barre)
	_bouton("village", Rect2(814, 532, 130, 46), func() -> void: voir_batiment.emit(poste))


func _construire_carnet() -> void:
	var b := _bouton("carnet", Rect2(966, 470, 220, 120),
		func() -> void: ouvrir_carnet(_marque_page().get("numero", 0)), 12)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("line_spacing", -1)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var forme := Style.relief(Style.BLANC if etat == "normal" else Style.BOUTON_CLAIR, 20, 8, Style.ENFONCE if "pressed" in etat else Style.LEVE)
		forme.content_margin_left = 62
		forme.content_margin_bottom = 22
		b.add_theme_stylebox_override(etat, forme)
	var pastille := Panel.new()
	pastille.position = Vector2(12, 12)
	pastille.size = Vector2(40, 40)
	pastille.mouse_filter = MOUSE_FILTER_IGNORE
	pastille.add_theme_stylebox_override("panel", Style.boite(Style.INFO.lightened(0.35), Style.CONTOUR, 2, 13, 0, 0))
	b.add_child(pastille)
	for icone: String in ["carnet", "trophee"]:
		_emblemes.append(Pose.image(pastille, Rect2(3, 3, 34, 34), Style.icone(icone)))
	var ouvrir := Pose.texte(b, Rect2(62, 97, 146, 18), 12, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_textes["ouvrir"] = ouvrir


## Sous le paysage : le palier, ce qu'il coûte et ce qu'il rapporte. Absent tant que le palier 2 est fermé.
func _construire_ascension() -> void:
	_ascension.position = Vector2(124, 310)
	_ascension.size = Vector2(348, 104)
	_ascension.add_theme_stylebox_override("panel", Style.boite(Style.METIERS_PALES.mine, Color.TRANSPARENT, 0, 16, 0, 0))
	_ascension.mouse_filter = MOUSE_FILTER_PASS
	_preparation.add_child(_ascension)
	_texte("ascension", Rect2(138, 315, 152, 28), 15, 800)
	for fleche: Array in [["palier_moins", 296, "←", -1], ["palier_plus", 438, "→", 1]]:
		var b := _bouton(fleche[0], Rect2(fleche[1], 315, 28, 28), func() -> void: _changer_palier(fleche[3]))
		Style.bouton_rond(b)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_disabled_color", Color(Style.BLANC, 0.35))
		b.text = fleche[2]
	_texte("palier", Rect2(326, 315, 110, 28), 16, 800, Style.ENCRE, HORIZONTAL_ALIGNMENT_CENTER)
	_texte("difficulte", Rect2(138, 347, 160, 38), 13, 700, Style.DANGER_TEXTE)
	_texte("meilleur_palier", Rect2(138, 387, 160, 22), 12, 700, Style.SECONDAIRE)
	_texte("avantages", Rect2(304, 347, 160, 62), 13, 700, Style.REUSSITE_TEXTE)
	for id: String in ["ascension", "palier", "difficulte", "avantages", "meilleur_palier"]:
		# Sinon un texte long élargit le libellé avant que _ajuster ne le réduise.
		_textes[id].clip_text = true


func _actualiser_ascension() -> void:
	var a := partie.aventure
	var ouverte: bool = a.ascension_max > 1 and _projet.refus == ""
	_ascension.visible = ouverte
	_cadrer_paysage(HAUTEUR_AVEC_PALIER if ouverte else PAYSAGE.size.y)
	for id: String in ["palier_moins", "palier_plus"]:
		_boutons[id].visible = ouverte
	for id: String in ["ascension", "palier", "difficulte", "avantages", "meilleur_palier"]:
		_textes[id].visible = ouverte
	if not ouverte:
		return
	Style.desactiver(_boutons.palier_moins, ascension <= 1)
	Style.desactiver(_boutons.palier_plus, ascension >= a.ascension_max)
	var ouvert := Affichage.palier_du_repos(a)
	_textes.ascension.text = Langues.texte("ASCENSION_TITRE") if ouvert == 0 else Langues.texte("ASCENSION_DEBLOQUE", [ouvert])
	_textes.ascension.add_theme_color_override("font_color", Style.ENCRE if ouvert == 0 else Style.REUSSITE_TEXTE)
	_ascension.tooltip_text = Langues.texte("ASCENSION_AIDE")
	_textes.palier.text = Langues.texte("ASCENSION_PALIER", [ascension])
	_textes.difficulte.text = "%s\n%s" % [Langues.texte("ASCENSION_VIE", [Langues.nombre(a.paliers.facteur("vie", ascension))]),
		Langues.texte("ASCENSION_RIPOSTE", [Langues.nombre(a.paliers.facteur("riposte", ascension))])]
	_textes.avantages.text = "%s\n%s\n%s" % [
		Langues.texte("ASCENSION_RECOLTE", [Langues.nombre(a.paliers.facteur("recolte", ascension))]),
		Langues.texte("ASCENSION_XP", [Langues.nombre(a.paliers.facteur("xp", ascension))]),
		Langues.texte("ASCENSION_QUALITE", [Langues.nombre(100.0 * a.chance_belle_piece(numero, ascension), 1)])]
	_textes.meilleur_palier.text = Langues.texte("ASCENSION_RECORD", [a.ascension_max])
	for id: String in ["difficulte", "avantages", "ascension", "palier", "meilleur_palier"]:
		_ajuster(id, {"palier": 16, "ascension": 15, "meilleur_palier": 12}.get(id, 13))


## Le décor se coupe au cadre, sans se déformer ; ce qui est posé dessus suit son bord bas.
func _cadrer_paysage(hauteur: float) -> void:
	_paysage.size = Vector2(PAYSAGE.size.x, hauteur)
	_decor.size = Vector2(hauteur * PANORAMA, hauteur)
	# Le bâtiment de chaque lieu est un peu à droite du milieu : le cadre se centre sur lui.
	_decor.position.x = clampf(PAYSAGE.size.x * 0.5 - _decor.size.x * 0.6, PAYSAGE.size.x - _decor.size.x, 0.0)
	_cadrer_boss()
	var bas := PAYSAGE.position.y + hauteur
	_textes.boss.position.y = bas - 80
	biome.position.y = bas - 32
	_textes.richesse.position.y = bas + 6


func _cadrer_boss() -> void:
	var grand := _paysage.size.y > HAUTEUR_AVEC_PALIER
	_boss.position = Vector2(270 if grand else 276, _paysage.size.y - (20 if grand else 14))
	_boss.scale = Vector2.ONE * (3.3 if grand else 2.7)


func _construire_biome() -> void:
	biome.name = "Biome"
	biome.position = Vector2(128, 350)
	biome.custom_minimum_size = Vector2(120, 24)
	biome.add_theme_stylebox_override("panel", Style.boite(Color(Style.RAIL, 0.92), Color.TRANSPARENT, 0, 12, 10, 0))
	biome.mouse_filter = MOUSE_FILTER_PASS
	_preparation.add_child(biome)
	var ligne := HBoxContainer.new()
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", 5)
	ligne.mouse_filter = MOUSE_FILTER_IGNORE
	biome.add_child(ligne)
	_essence.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_essence.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_essence.custom_minimum_size = Vector2(20, 20)
	_essence.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.add_child(_essence)
	_nom_biome.add_theme_font_override("font", Style.fonte(800))
	_nom_biome.add_theme_font_size_override("font_size", 13)
	_nom_biome.add_theme_color_override("font_color", Style.BLANC)
	_nom_biome.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.add_child(_nom_biome)


func actualiser() -> void:
	groupe.synchroniser()
	if succes != null and succes.visible:
		succes.actualiser()
		return
	var route := parcours()
	poste = route.poste
	numero = route.numero
	ascension = route.ascension
	# Le carnet compare toujours au palier 1, le seul à donner des tampons.
	var palier := 1 if carnet != null and carnet.visible else ascension
	var reel := partie.prevoir_cartes(partie.aventuriers, {}, palier)
	_projet = partie.prevoir_cartes(equipe, priorites, palier) if groupe.en_attente() else reel
	if carnet != null and carnet.visible:
		carnet.actualiser(_projet, priorites, _destination)
		return
	_textes.titre.text = Langues.texte("ONGLET_EXPEDITION")
	_textes.ouvrir.text = Langues.texte("CARNET_OUVRIR")
	_boutons.carnet.text = _resume_carnet()
	_ajuster("carnet", 12)
	var complet: bool = partie.aventure.carnet.total() == 30
	_emblemes[0].visible = not complet
	_emblemes[1].visible = complet
	var a := partie.aventure
	var nouveaux := Affichage.details_tampons(a)
	_textes.tampons.visible = not nouveaux.is_empty()
	if not nouveaux.is_empty():
		_textes.tampons.text = "%s · %s · %s" % [Langues.texte("CARNET_CARTE", [a.dernier_gain.niveau]),
			Affichage.gain_tampons(nouveaux.size()), " · ".join(nouveaux)]
	_actualiser_besoin()
	_actualiser_equipe()
	_boutons.annuler.text = Langues.texte("EXP_ANNULER")
	Style.desactiver(_boutons.annuler, _destination == -1 and not groupe.en_attente())
	var disponible: bool = _projet.refus == ""
	for id: String in ["precedente", "suivante", "rester", "avancer"]:
		_boutons[id].visible = disponible
	for id: String in ["carte", "boss", "richesse", "actuel", "gain", "debit", "issue", "residents"]:
		_textes[id].visible = disponible
	_paysage.visible = disponible
	_sans_carte.visible = not disponible
	_trajet.visible = disponible
	biome.visible = disponible
	_actualiser_ascension()
	_actualiser_butin()
	_ranger_recus()
	if _projet.refus != "":
		_textes.prevision.text = Langues.texte("NUR_TRAVAIL" if _projet.refus == "travail" else "EXP_AJOUTER")
		Style.desactiver(_boutons.lancer, true)
		_boutons.lancer.text = Langues.texte("EXP_VIDE")
		return
	_actualiser_carte(route.cible)
	_comparer(reel)


func _actualiser_besoin() -> void:
	var v := partie.village
	for id: String in v.niveaux:
		_boutons[id].text = "%s %d" % [Village.nom(id), v.niveaux[id]]
		_boutons[id].set_pressed_no_signal(id == poste)
		_ajuster(id, 13)
	var offre := partie.besoin_amelioration(poste)
	var res := partie.ressource_du_poste(poste)
	var max_atteint := offre.is_empty()
	_barre.visible = not max_atteint
	var pret := not max_atteint and partie.peut_payer(offre.cout)
	_conseil = 0
	_poste_manquant = poste
	if max_atteint:
		_textes.benefice.text = Langues.texte("EXP_MAX", [v.places(poste), roundi(v.bonus(poste) * 100)])
		_textes.stock.text = "%s %s · %s" % [Langues.ressource(res), _quantite(partie.ressources[res]), Langues.texte("VILLAGE_MAX")]
	else:
		# La projection donne la destination. Le prix et les stocks restent ceux du jeu, même sans projection.
		var manques := Langues.manques(offre.cout, partie.ressources)
		if not manques.is_empty():
			res = offre.ressource
			_poste_manquant = v.poste_de_ressource(res)
			_conseil = _projet.get("besoins", {}).get(poste, {}).get("carte", 0)
		_barre.max_value = offre.cout[res]
		_barre.value = partie.ressources[res]
		var lignes: PackedStringArray = []
		for id: String in offre.cout:
			var ligne := "%s %s / %s" % [Langues.ressource(id), _quantite(partie.ressources[id]), Langues.nombre(offre.cout[id])]
			if manques.has(id):
				ligne += " · " + Langues.texte("EXP_MANQUE", [_quantite(manques[id], true)])
			elif pret and id == res:
				ligne += " · " + Langues.texte("EXP_PRET")
			lignes.append(ligne)
		_textes.stock.text = "\n".join(lignes)
		_textes.benefice.text = Village.benefice(v.places(poste), offre.places,
			roundi(v.bonus(poste) * 100), roundi(offre.bonus * 100))
	_ajuster("stock", 14)
	_ajuster("benefice", 12)
	_boutons.village.text = Langues.texte("EXP_AMELIORER" if pret else "EXP_VOIR", [Village.nom(poste)])
	if _conseil > 0:
		_boutons.conseil.text = Langues.texte("EXP_CONSEIL", [Langues.texte(_projet.cartes[_conseil].nom)])
	else:
		_boutons.conseil.text = Langues.texte("VILLAGE_MAX" if max_atteint else ("EXP_PRET" if pret else "EXP_AUCUNE"))
		if not max_atteint and not pret:
			_indiquer_source()
	Style.desactiver(_boutons.conseil, _conseil == 0)
	_ajuster("conseil", 13)
	_ajuster("village", 14)


## Une carte verrouillée peut être consultée. Sans équipe, indiquer son nom sans proposer un départ.
func _indiquer_source() -> void:
	for i: int in partie.aventure.niveaux.size():
		var carte: Dictionary = partie.aventure.niveaux[i]
		if _poste_manquant not in carte.postes:
			continue
		var nom := Langues.texte(carte.nom)
		if i >= partie.aventure.cartes_ouvertes(ascension):
			_boutons.conseil.text = Langues.texte("EXP_DEBLOQUER", [nom])
			if _projet.refus == "":
				_conseil = i + 1
		elif _projet.refus != "":
			_boutons.conseil.text = "%d · %s" % [i + 1, nom]
		return


static func _quantite(valeur: float, manque := false) -> String:
	if valeur == floorf(valeur):
		return Langues.nombre(valeur)
	return Village.stock(valeur, manque)


func _actualiser_carte(cible: int) -> void:
	var a := partie.aventure
	var carte: Dictionary = _projet.cartes[numero]
	Style.desactiver(_boutons.precedente, numero <= 1)
	Style.desactiver(_boutons.suivante, numero == a.niveaux.size())
	_textes.carte.text = "%d · %s" % [numero, Langues.texte(carte.nom)]
	var boss := Langues.nom_espece(partie.especes[carte.boss])
	var acces := Langues.texte("EXP_OUVERTE") if carte.accessible else Langues.texte("EXP_FERMEE", [numero - 1])
	_textes.boss.text = "%s\n%s" % [acces, Langues.texte("AVENTURE_BOSS", [boss])]
	var essence := a.essence_de_carte(numero)
	biome.visible = essence != ""
	if biome.visible:
		_essence.texture = Objets.illustration(essence)
		_nom_biome.text = Langues.texte("BIOME_" + a.biome(numero).to_upper())
		biome.tooltip_text = Langues.texte("BIOME_AIDE", [Langues.ressource(essence)])
	if _boss.espece_id != carte.boss:
		_boss.configurer(partie.especes[carte.boss], {"uid": 0, "stade": 1}, 0.0)
		_cadrer_boss()
	var lieu: String = a.niveaux[numero - 1].nom
	if _decor.lieu != lieu:
		_decor.ouvrir(lieu)
	_ajuster("carte", 16)
	var richesses: PackedStringArray = []
	for id: String in partie.aventure.niveaux[numero - 1].postes:
		var res := partie.ressource_du_poste(id)
		richesses.append("%s ×%s" % [Langues.ressource(res), Langues.nombre(carte.richesse.get(id, 1))])
	_textes.richesse.text = "  ·  ".join(richesses)
	_boutons.rester.text = Langues.texte("EXP_RESTER" if carte.accessible else "EXP_VERROU")
	Style.desactiver(_boutons.rester, not carte.accessible)
	_boutons.avancer.text = Langues.texte("EXP_AVANCER" if a.carte_ciblee == 0 else "EXP_REPRENDRE", [a.niveau_progression])
	if a.ascension_progression > 1:
		_boutons.avancer.text += " · " + Affichage.sigle(a.ascension_progression)
	_ajuster("avancer", 13)
	_boutons.rester.set_pressed_no_signal(cible > 0 and carte.accessible)
	_boutons.avancer.set_pressed_no_signal(cible == 0)
	# L'équipe joue dès la première seconde. Seul un changement attend confirmation.
	var en_route: bool = _boutons.annuler.disabled
	Style.desactiver(_boutons.lancer, not carte.accessible or en_route)
	var verbe := "EXP_EN_ROUTE" if en_route else "EXP_LANCER"
	_boutons.lancer.text = "%s\n%s" % [Langues.texte(verbe if carte.accessible else "EXP_VERROU"),
		_boutons.rester.text + " · " + str(numero) if cible > 0 and carte.accessible else
		(_boutons.avancer.text if carte.accessible else acces)]
	var nom := Langues.ressource(partie.ressource_du_poste(a.cible.poste)) if a.cible.type == "ressource" \
		else Langues.nom_espece(partie.especes[a.cible.espece])
	_textes.actuel.text = Langues.texte("EXP_EN_COURS", [a.niveau, nom, a.restant, a.cible.total])
	if a.repos > 0:
		_textes.actuel.text = Langues.texte("EXP_REPOS", [a.repos, a.niveau])
	if a.ascension > 1:
		_textes.actuel.text = Affichage.sigle(a.ascension) + " · " + _textes.actuel.text
	var g := a.dernier_gain
	_textes.gain.text = Langues.texte("EXP_FILON" if a.cible.type == "ressource" else "EXP_PREMIER")
	if not g.is_empty():
		if g.defaite:
			_textes.gain.text = Langues.texte("EXP_REVERS", [g.restant]) if g.has("restant") else Langues.texte("VILLAGE_REPLI")
		else:
			_textes.gain.text = Langues.texte("ASCENSION_ENTRAINEMENT") if a.en_entrainement() and a.ascension_ciblee > 1 \
				else Langues.recu(partie.ressource_du_poste(g.poste), g) + " · " + Langues.texte("AVENTURE_XP", [g.xp])
	for id: String in ["actuel", "gain"]:
		_ajuster(id, 14)
	_ajuster("lancer", 17)


func _actualiser_equipe() -> void:
	var specialite := groupe.specialite_carte(numero, poste, _projet)
	for i: int in 3:
		var id := "place%d" % i
		var b: Button = _boutons[id]
		b.set_pressed_no_signal(i == place)
		Style.desactiver(b, i > equipe.size())
		var libre := i >= equipe.size()
		b.text = Langues.texte("EXP_VIDE") if libre else ""
		b.tooltip_text = "" if libre else Langues.texte("COMP_CLIC_DROIT")
		_portraits[id].visible = not libre
		_portraits["fond%d" % i].visible = not libre
		for cle: String in ["nom", "niveau", "forces"]:
			_textes[cle + str(i)].visible = not libre
		for role: String in ROLES:
			var choix: Button = _boutons[role + str(i)]
			choix.visible = not libre
			_portraits["roles%d" % i].visible = not libre
			choix.text = Langues.texte(ROLES[role])
		if libre:
			continue
		var c := partie.trouver(equipe[i])
		var role := groupe.role_de(c)
		var forces := partie.forces_aventure(c, role)
		groupe.habiller(_portraits[id], c)
		MonEquipe._cadrer(_portraits[id], Vector2(92, 80))
		_portraits["fond%d" % i].montrer(partie.metier(c), partie.steam.portrait(c).variante)
		_textes["nom%d" % i].text = groupe.nom(c)
		Pose.ajuster_nom(_textes["nom%d" % i], 15)
		_textes["niveau%d" % i].text = Langues.texte("FICHE_NIVEAU", [c.niveau])
		_textes["forces%d" % i].text = "%s %s%s\n%s %s%s" % [
			Village.nom("combat"), Langues.nombre(forces.combat, 1), Village.baisse_du_role(partie, role, "combat"),
			Village.nom(specialite), Langues.nombre(forces[specialite], 1), Village.baisse_du_role(partie, role, specialite)]
		for choix: String in ROLES:
			_boutons[choix + str(i)].set_pressed_no_signal(choix == role)
	_textes.equipe.text = groupe.resume()
	_ajuster("equipe", 17)
	groupe.afficher_etat(_textes.etat)
	_ajuster("etat", 13)
	_boutons.modifier.text = Langues.texte("EQUIPE_MODIFIER") + " →"
	_boutons.fiche.visible = place < equipe.size()
	if place < equipe.size():
		_boutons.fiche.text = Langues.texte("EXP_FICHE", [groupe.nom(partie.trouver(equipe[place]))])
		_ajuster("fiche", 14)


func _comparer(reel: Dictionary) -> void:
	var carte: Dictionary = _projet.cartes[numero]
	var bilan := groupe.comparer(numero, poste, _projet, reel)
	_textes.prevision.text = Langues.texte("EXP_PREVISION")
	if carte.defaite:
		_textes.prevision.text = Langues.texte("EXP_RISQUE")
	elif _conseil > 0 and _poste_manquant not in partie.aventure.niveaux[numero - 1].postes:
		_textes.prevision.text = Langues.texte("EXP_ABSENT", [
			Langues.ressource(partie.ressource_du_poste(_poste_manquant)), _boutons.conseil.text])
	_textes.debit.text = bilan.debit
	_textes.issue.text = bilan.issue
	_textes.issue.add_theme_color_override("font_color", Style.DANGER_TEXTE if carte.defaite else Style.ENCRE)
	_textes.residents.text = bilan.residents
	for id: String in ["prevision", "debit", "issue"]:
		_ajuster(id, {"prevision": 13, "debit": 20}.get(id, 14))
