## Les Mons, la tenue de celui qu'on regarde et le sac commun, sur une seule page.
## Un clic montre une pièce, un double-clic ou un clic droit l'équipe, un glissé la donne à un Mon.
## Les exemplaires identiques s'empilent : aucune pièce n'a de numéro à retenir.
extends Control

signal modification
signal fabrication

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const CaseObjet := preload("res://scripts/interface/case_objet.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Village := preload("res://scripts/interface/village.gd")
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")
const Pose := preload("res://scripts/interface/pose.gd")

const COLONNES := 8
const RANGEES := 3
const COTE := 62
const ECART := 6
const PANNEAUX := [Rect2(12, 10, 222, 521), Rect2(242, 10, 322, 521), Rect2(572, 10, 592, 521)]
const FICHE := Rect2(584, 314, 568, 205)
## Trois cases de chaque côté du Mon, dans l'ordre d'Objets.PLACES. Le dessin pâle dit ce qui manque.
const CASES_PAR_COTE := 3
const COTE_TENUE := 66
## Ce qui reste à la créature entre les deux colonnes.
const LARGEUR_MON := 156.0
const PRIORITES := {"combat": "EXP_COMBAT", "recolte": "EXP_RECOLTE"}
const HAUSSE := Color("8fe6b4")
const BAISSE := Color("ffa8a0")
## À partir de Rare, recycler demande un deuxième clic.
const RANG_PRECIEUX := 2

var partie: Partie
var uid := 0
## "" = tout le sac, sinon un emplacement.
var filtre := ""
## Pièce détaillée, dans le sac ou sur un Mon. 0 = aucune.
var piece := 0
var mons := {}
var places := {}
var cases: Array[CaseObjet] = []
var onglets := {}
var tout_fusionner: Button
var prix_lot: Label
var _lot_affiche := {}
var _prix_affutage := {}
var _prix_fusion := {}
var au_mieux: Button
var tout_retirer: Button
var equiper: Button
var fusionner := Pose.BoutonSuivi.new()
var affuter := Pose.BoutonSuivi.new()
var recycler := Pose.BoutonSuivi.new()
var recycler_pile := Pose.BoutonSuivi.new()
## Ce que le recyclage rend, en images : le même dessin qu'à la fabrication.
var rendus: Array[Dictionary] = []
var cadenas: Button
var fabriquer: Button
var apercu: CaseObjet
var valeurs := {}
var nom_piece: Label
var qualite: Label
var effet: Label
var detail: Label
var _aide: Label
var _titre_mons: Label
var _nom: Label
var _role: Label
var _portrait := Portrait.new()
var _grille_mons := GridContainer.new()
var _grille := GridContainer.new()
var _defilement: ScrollContainer
## Exemplaires exacts dont le recyclage attend un deuxième clic.
var _a_confirmer: Array[int] = []
## Les pièces qu'« Équiper au mieux » mettrait sur ce Mon : elles seules portent la flèche verte.
var _meilleures := {}


## Portrait, niveau, place dans l'équipe et couleur des pièces portées.
class CaseMon extends Button:
	var dessin := Portrait.new()
	var niveau := 0
	var place_equipe := 0
	var tenue: Array[int] = []
	var _signes := Control.new()

	func _init() -> void:
		custom_minimum_size = Vector2(60, 60)
		toggle_mode = true
		Carnet.rendre_accessible(self)
		add_theme_stylebox_override("normal", Style.boite(Style.CREME, Style.FAUVE, 2, 12, 0, 0))
		add_theme_stylebox_override("hover", Style.boite(Style.PECHE_SURVOL, Style.OR, 2, 12, 0, 0))
		for etat: String in ["pressed", "hover_pressed"]:
			add_theme_stylebox_override(etat, Style.boite(Style.ORANGE, Color("fffbe6"), 4, 12, 0, 0))
		dessin.process_mode = PROCESS_MODE_DISABLED
		dessin.position = Vector2(30, 51)
		add_child(dessin)
		_signes.mouse_filter = MOUSE_FILTER_IGNORE
		_signes.draw.connect(_peindre)
		add_child(_signes)

	func relire(p_niveau: int, p_place: int, p_tenue: Array[int]) -> void:
		if [niveau, place_equipe, tenue] != [p_niveau, p_place, p_tenue]:
			niveau = p_niveau
			place_equipe = p_place
			tenue = p_tenue
			_signes.queue_redraw()

	func _peindre() -> void:
		var police := Style.theme().get_font("font", "Button")
		var texte := str(niveau)
		var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
		Lisse.rect(_signes, Rect2(58 - largeur, 41, largeur, 17), Style.CONTOUR, 8)
		_signes.draw_string(police, Vector2(63 - largeur, 54), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.CREME)
		if place_equipe > 0:
			Lisse.cercle(_signes, Vector2(12, 12), 10, Style.CONTOUR)
			Lisse.cercle(_signes, Vector2(12, 12), 8.5, Style.OR)
			_signes.draw_string(police, Vector2(7, 16.5), str(place_equipe), HORIZONTAL_ALIGNMENT_CENTER, 10, 12, Style.CONTOUR)
		for i: int in tenue.size():
			var centre := Vector2(8 + 8 * (i % CASES_PAR_COTE), 45 + 8 * floori(float(i) / CASES_PAR_COTE))
			Lisse.cercle(_signes, centre, 4, Style.CONTOUR)
			Lisse.cercle(_signes, centre, 2.8, Color("7b6457") if tenue[i] < 0 else Objets.couleur(tenue[i]).lightened(0.2))


func _init(p: Partie) -> void:
	partie = p
	size = Vector2(1176, 541)
	_construire_mons()
	_construire_tenue()
	_construire_sac()
	_construire_fiche()


func _draw() -> void:
	for cadre: Rect2 in PANNEAUX:
		draw_style_box(Style.cuir(), cadre)
	draw_style_box(Style.boite(Style.CREME, Style.OR, 2, 14, 0, 0), FICHE)


func _liste(cadre: Rect2, grille: GridContainer, colonnes: int, ecart: int) -> ScrollContainer:
	var defilement := ScrollContainer.new()
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	defilement.position = cadre.position
	defilement.size = cadre.size
	grille.columns = colonnes
	grille.add_theme_constant_override("h_separation", ecart)
	grille.add_theme_constant_override("v_separation", ecart)
	defilement.add_child(grille)
	add_child(defilement)
	return defilement


func _construire_mons() -> void:
	_titre_mons = Pose.texte(self, Rect2(20, 16, 206, 32), 18, Style.OR)
	_liste(Rect2(26, 52, 204, 466), _grille_mons, 3, 5)


func _construire_tenue() -> void:
	_nom = Pose.texte(self, Rect2(250, 16, 306, 32), 21, Style.CREME)
	_role = Pose.texte(self, Rect2(250, 46, 306, 22), 14, Style.OR)
	var sol := Pose.image(self, Rect2(325, 252, 156, 46), Style.illustration("socle"))
	sol.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.process_mode = PROCESS_MODE_DISABLED
	_portrait.position = Vector2(403, 274)
	add_child(_portrait)
	for place: String in Objets.PLACES:
		var rang := places.size()
		var c := CaseObjet.new(COTE_TENUE)
		c.name = place
		c.position = Vector2(257 if rang < CASES_PAR_COTE else 483, 78 + 80 * (rang % CASES_PAR_COTE))
		c.pressed.connect(_choisir_place.bind(place))
		c.gui_input.connect(_geste_place.bind(place))
		c.set_drag_forwarding(_saisir_place.bind(place), _accepte.bind(place), _recevoir)
		add_child(c)
		places[place] = c
	for i: int in Partie.Caracteristiques.APTITUDES.size():
		var cle: String = Partie.Caracteristiques.APTITUDES[i]
		var haut := 330 + 25 * i
		Pose.image(self, Rect2(262, haut + 1, 22, 22), Objets.icone_effet(cle))
		var titre := Pose.texte(self, Rect2(292, haut, 100, 24), 14, Style.CREME, false, HORIZONTAL_ALIGNMENT_LEFT)
		var valeur := Pose.texte(self, Rect2(386, haut, 160, 24), 15, Style.CREME, true, HORIZONTAL_ALIGNMENT_RIGHT)
		valeurs[cle] = {"titre": titre, "valeur": valeur}
	au_mieux = Pose.bouton(self, Rect2(258, 464, 186, 52), _equiper_au_mieux, 15, Color("9ceac4"))
	tout_retirer = Pose.bouton(self, Rect2(450, 464, 98, 52), _tout_retirer, 13)


func _construire_sac() -> void:
	var x := 590
	for cle: String in [""] + Objets.PLACES.keys():
		var large := 72 if cle == "" else 42
		var b := Pose.bouton(self, Rect2(x, 19, large, 40), _filtrer.bind(cle), 15)
		b.toggle_mode = true
		if cle != "":
			b.icon = Objets.illustration(Objets.PLACES[cle])
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width", 32)
		onglets[cle] = b
		x += large + 4
	tout_fusionner = Pose.bouton(self, Rect2(946, 19, 200, 40), _tout_fusionner, 15, Style.OR)
	prix_lot = Pose.texte(self, Rect2(590, 59, 556, 55), 13, Style.CREME)
	_defilement = _liste(Rect2(590, 114, 568, RANGEES * COTE + (RANGEES - 1) * ECART), _grille, COLONNES, ECART)
	_defilement.set_drag_forwarding(Callable(), _accepte_retrait, _recevoir_retrait)


func _construire_fiche() -> void:
	apercu = CaseObjet.new(66)
	apercu.position = FICHE.position + Vector2(26, 8)
	apercu.mouse_filter = MOUSE_FILTER_IGNORE
	apercu.focus_mode = FOCUS_NONE
	add_child(apercu)
	cadenas = Pose.bouton(self, Rect2(594, 392, 98, 34), _basculer_cadenas, 12)
	var x := FICHE.position.x + 116
	nom_piece = Pose.texte(self, Rect2(x, 315, 246, 27), 18, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_LEFT)
	qualite = Pose.texte(self, Rect2(x, 342, 246, 23), 14, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_LEFT)
	effet = Pose.texte(self, Rect2(x, 365, 246, 23), 15, Color("20634f"), true, HORIZONTAL_ALIGNMENT_LEFT)
	detail = Pose.texte(self, Rect2(x, 388, 246, 40), 13, Style.CONTOUR, false, HORIZONTAL_ALIGNMENT_LEFT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	equiper = Pose.bouton(self, Rect2(952, 323, 190, 46), _equiper, 15, Color("9ceac4"))
	Pose.bouton(self, Rect2(594, 433, 270, 77), _affuter, 14, Color("9ceac4"), affuter)
	Pose.bouton(self, Rect2(872, 433, 270, 77), _fusionner, 14, Style.OR, fusionner)
	Pose.bouton(self, Rect2(952, 376, 190, 50), _recycler.bind(false), 14, Style.CREME, recycler)
	# Le libellé monte, les ressources rendues prennent la moitié basse du bouton.
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		recycler.get_theme_stylebox(etat).content_margin_bottom = 22
	for i: int in 3:
		var part := Control.new()
		part.mouse_filter = MOUSE_FILTER_IGNORE
		recycler.add_child(part)
		rendus.append({"part": part, "image": Pose.image(part, Rect2(0, 24, 19, 19)),
			"texte": Pose.texte(part, Rect2(20, 23, 36, 20), 13, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_LEFT)})
	Pose.bouton(self, Rect2(1090, 376, 52, 50), _recycler.bind(true), 14, Style.CREME, recycler_pile)
	_aide = Pose.texte(self, Rect2(FICHE.position + Vector2(40, 14), Vector2(492, 88)), 16, Style.CONTOUR)
	_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fabriquer = Pose.bouton(self, Rect2(758, 456, 220, 46), func() -> void: fabrication.emit(), 16, Style.OR)


# --- Choisir ------------------------------------------------------------------------------------------------------

func choisir(id: int) -> void:
	if partie.trouver(id).is_empty():
		return
	uid = id
	_a_confirmer.clear()
	# Garder sous les yeux la pièce du sac, pas celle que portait le Mon précédent.
	if partie.porteur(piece) != 0:
		piece = 0
	actualiser()


## Ouverture depuis Mon équipe : le bon Mon, la bonne poche, la pièce qu'il porte déjà.
func ouvrir(id: int, place := "") -> void:
	filtre = place
	piece = 0
	choisir(id)
	if place != "":
		_viser(partie.equipements(uid)[place])


func montrer_piece(id: int) -> void:
	filtre = ""
	_viser(id)


func _viser(id: int) -> void:
	piece = id
	_a_confirmer.clear()
	actualiser()


func _filtrer(cle: String) -> void:
	filtre = cle
	actualiser()


func _choisir_place(place: String) -> void:
	var portee: int = partie.equipements(uid)[place]
	if portee == 0:
		_filtrer(place)
	else:
		_viser(portee)


## Une pièce qui rejoint une pile après affûtage reste sélectionnée.
func _exemplaire(c: CaseObjet) -> int:
	return piece if c.contenu.ids.has(piece) else c.contenu.ids[0]


func _choisir_case(c: CaseObjet) -> void:
	if not c.contenu.is_empty():
		_viser(_exemplaire(c))


# --- Gestes -------------------------------------------------------------------------------------------------------

static func _geste_rapide(evt: InputEvent) -> bool:
	var clic := evt as InputEventMouseButton
	return clic != null and clic.pressed and (clic.button_index == MOUSE_BUTTON_RIGHT
		or (clic.button_index == MOUSE_BUTTON_LEFT and clic.double_click))


func _geste_case(evt: InputEvent, c: CaseObjet) -> void:
	if _geste_rapide(evt) and not c.contenu.is_empty():
		accept_event()
		_donner(uid, _exemplaire(c))


func _geste_place(evt: InputEvent, place: String) -> void:
	if _geste_rapide(evt) and partie.retirer(uid, place):
		accept_event()
		_apres()


func _saisir(source: Control, id: int) -> Dictionary:
	var image := TextureRect.new()
	image.texture = Objets.illustration(partie.atelier.pieces[id])
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2(58, 58)
	image.position = Vector2(-29, -29)
	var support := Control.new()
	support.add_child(image)
	source.set_drag_preview(support)
	_viser(id)
	return {"piece": id}


func _saisir_case(_point: Vector2, c: CaseObjet) -> Variant:
	return null if c.contenu.is_empty() else _saisir(c, _exemplaire(c))


func _saisir_place(_point: Vector2, place: String) -> Variant:
	var id: int = partie.equipements(uid)[place]
	return null if id == 0 else _saisir(places[place], id)


static func _piece_glissee(donnees: Variant) -> int:
	return int(donnees.get("piece", 0)) if donnees is Dictionary else 0


func _accepte(_point: Vector2, donnees: Variant, place: String) -> bool:
	var id := _piece_glissee(donnees)
	return id != 0 and partie.atelier.emplacement(id) == place and partie.porteur(id) != uid


func _recevoir(_point: Vector2, donnees: Variant) -> void:
	_donner(uid, _piece_glissee(donnees))


func _accepte_mon(_point: Vector2, donnees: Variant, id: int) -> bool:
	var glissee := _piece_glissee(donnees)
	return glissee != 0 and partie.porteur(glissee) != id


## Le Mon qui reçoit la pièce passe au centre : on voit aussitôt ce qu'elle change.
func _recevoir_mon(_point: Vector2, donnees: Variant, id: int) -> void:
	_donner(id, _piece_glissee(donnees))


func _accepte_retrait(_point: Vector2, donnees: Variant) -> bool:
	var id := _piece_glissee(donnees)
	return id != 0 and partie.porteur(id) == uid


func _recevoir_retrait(_point: Vector2, donnees: Variant) -> void:
	if partie.retirer(uid, partie.atelier.emplacement(_piece_glissee(donnees))):
		_apres()


# --- Actions ------------------------------------------------------------------------------------------------------

func _apres() -> void:
	_a_confirmer.clear()
	actualiser()
	modification.emit()


func _donner(id: int, choisie: int) -> void:
	if not partie.donner(id, choisie):
		actualiser()
		return
	piece = choisie
	uid = id
	_apres()


## La pièce affichée peut avoir changé de main entre deux gestes : relire avant d'agir.
func _equiper() -> void:
	if partie.porteur(piece) != uid:
		_donner(uid, piece)
	elif partie.retirer(uid, partie.atelier.emplacement(piece)):
		_apres()


func _si_change(change: bool) -> void:
	if change:
		_apres()
	else:
		actualiser()


func _equiper_au_mieux() -> void:
	_si_change(partie.equiper_au_mieux(uid) > 0)


func _tout_retirer() -> void:
	var change := false
	for place: String in places:
		change = partie.retirer(uid, place) or change
	_si_change(change)


func _affuter() -> void:
	_si_change(_prix_affutage == partie.cout_affutage(piece) and partie.affuter(piece))


func _fusionner() -> void:
	_si_change(_prix_fusion == partie.cout_fusion(piece) and partie.fusionner(piece))


func _tout_fusionner() -> void:
	# Une livraison ou une dépense entre l'affichage et le clic peut changer le prix du lot.
	if _lot_affiche != partie.prevoir_fusions():
		actualiser()
		return
	_si_change(partie.fusionner_tout() > 0)


func _recycler(pile: bool) -> void:
	var groupe := _groupe_de(piece)
	if groupe.is_empty() or not partie.consommable(piece) or (pile and groupe.ids.size() < 2):
		_a_confirmer.clear()
		actualiser()
		return
	var liste: Array[int] = []
	liste.assign(groupe.ids if pile else [piece])
	if groupe.rang >= RANG_PRECIEUX and _a_confirmer != liste:
		_a_confirmer = liste
		actualiser()
		return
	_a_confirmer.clear()
	var reste: Array = groupe.ids.filter(func(id: int) -> bool: return not liste.has(id))
	var change := partie.recycler(liste) > 0
	if change and not reste.is_empty():
		piece = reste[0]
	_si_change(change)


func _basculer_cadenas() -> void:
	var groupe := _groupe_de(piece)
	if groupe.is_empty():
		return
	var liste: Array[int] = []
	liste.assign(groupe.ids)
	partie.verrouiller(liste, not partie.atelier.verrous.has(piece))
	_apres()


# --- Relire -------------------------------------------------------------------------------------------------------

func _nom_de(c: Dictionary) -> String:
	return Langues.nom_espece(partie.especes[c.espece], c.stade)


## Les exemplaires d'un même rang d'affûtage s'empilent. Une pièce portée reste seule.
func groupes(place := "") -> Array[Dictionary]:
	var a := partie.atelier
	var porteurs := partie.porteurs()
	var par_cle := {}
	for id: int in a.pieces:
		if place != "" and a.emplacement(id) != place:
			continue
		var ferme: bool = a.verrous.has(id)
		var cle := [a.pieces[id], a.rang(id), ferme, porteurs.get(id, 0), a.affutage(id)]
		if not par_cle.has(cle):
			par_cle[cle] = {"ids": [], "recette": cle[0], "rang": cle[1], "verrou": ferme, "porteur": cle[3]}
		par_cle[cle].ids.append(id)
	var liste: Array[Dictionary] = []
	liste.assign(par_cle.values())
	var ordre: Array = a.recettes.keys()
	liste.sort_custom(func(g: Dictionary, h: Dictionary) -> bool:
		if (g.porteur == 0) != (h.porteur == 0):
			return g.porteur == 0
		if g.rang != h.rang:
			return g.rang > h.rang
		if g.recette != h.recette:
			return ordre.find(g.recette) < ordre.find(h.recette)
		return g.ids[0] < h.ids[0])
	return liste


func _groupe_de(id: int) -> Dictionary:
	for groupe: Dictionary in groupes():
		if groupe.ids.has(id):
			return groupe
	return {}


func actualiser() -> void:
	if partie.creatures.is_empty():
		return
	if partie.trouver(uid).is_empty():
		uid = partie.aventuriers[0] if not partie.aventuriers.is_empty() else partie.creatures[0].uid
	if not partie.atelier.pieces.has(piece):
		piece = 0
		_a_confirmer.clear()
	var c := partie.trouver(uid)
	_actualiser_mons()
	_actualiser_tenue(c)
	_actualiser_valeurs(c)
	_actualiser_sac()
	_actualiser_fiche(c)


## L'équipe d'abord, dans son ordre, puis les plus expérimentés.
func _ranger(a: Dictionary, b: Dictionary) -> bool:
	var ra := partie.aventuriers.find(a.uid)
	var rb := partie.aventuriers.find(b.uid)
	if ra != rb:
		return rb < 0 or (ra >= 0 and ra < rb)
	return a.niveau > b.niveau if a.niveau != b.niveau else a.uid < b.uid


func _case_mon(id: int) -> CaseMon:
	if not mons.has(id):
		var neuve := CaseMon.new()
		neuve.name = "Mon%d" % id
		neuve.pressed.connect(choisir.bind(id))
		neuve.set_drag_forwarding(Callable(), _accepte_mon.bind(id), _recevoir_mon.bind(id))
		_grille_mons.add_child(neuve)
		mons[id] = neuve
	return mons[id]


func _actualiser_mons() -> void:
	_titre_mons.text = Langues.texte("INV_MONS", [partie.creatures.size()])
	var liste := partie.creatures.duplicate()
	liste.sort_custom(_ranger)
	var presents := {}
	for i: int in liste.size():
		var c: Dictionary = liste[i]
		presents[c.uid] = true
		var b := _case_mon(c.uid)
		if b.get_index() != i:
			_grille_mons.move_child(b, i)
		Village.portrait(partie, b.dessin, c, 42)
		var tenue: Array[int] = []
		for place: String in places:
			tenue.append(partie.atelier.rang(c.equipements[place]) if c.equipements[place] != 0 else -1)
		b.relire(c.niveau, partie.aventuriers.find(c.uid) + 1, tenue)
		b.set_pressed_no_signal(c.uid == uid)
		b.tooltip_text = "%s #%d\n%s · %s" % [_nom_de(c), c.uid, Langues.texte("FICHE_NIVEAU", [c.niveau]), _occupation(c)]
		b.accessibility_name = b.tooltip_text.replace("\n", " · ")
	for id: int in mons.keys():
		if not presents.has(id):
			mons[id].queue_free()
			mons.erase(id)


func _occupation(c: Dictionary) -> String:
	if partie.reproduction.reserve(c.uid):
		return Langues.texte("ONGLET_NURSERIE")
	if partie.aventuriers.has(c.uid):
		return Langues.texte("ROLE_AVENTURE") + " · " + Langues.texte(PRIORITES[c.priorite])
	return Village.nom(c.poste) if c.poste != "" else Langues.texte("ROLE_RESERVE")


func _actualiser_tenue(c: Dictionary) -> void:
	_nom.text = _nom_de(c)
	_role.text = Langues.texte("FICHE_NIVEAU", [c.niveau]) + " · " + _occupation(c)
	# Une bête large doit tenir entre les deux colonnes de cases.
	Village.portrait(partie, _portrait, c, 184)
	if _portrait.texture != null:
		var taille := _portrait.texture.get_size()
		_portrait.scale *= minf(1.0, LARGEUR_MON * taille.y / (184.0 * taille.x))
	_meilleures.clear()
	for place: String in places:
		var id: int = c.equipements[place]
		var b: CaseObjet = places[place]
		if id == 0:
			b.afficher(Objets.illustration(Objets.PLACES[place]), CaseObjet.VIDE, {"pale": true})
			b.tooltip_text = Objets.emplacement(place) + " · " + Langues.texte("TENUE_VIDE")
		else:
			b.afficher(Objets.illustration(partie.atelier.pieces[id]), partie.atelier.rang(id),
				{"verrou": partie.atelier.verrous.has(id)})
			b.tooltip_text = _resume(id)
		b.accessibility_name = b.tooltip_text.replace("\n", " · ")
		b.set_pressed_no_signal(id != 0 and id == piece)
		var meilleure := partie.meilleure_piece(uid, place)
		if meilleure != id:
			_meilleures[meilleure] = true
	au_mieux.text = Langues.texte("INV_AU_MIEUX")
	au_mieux.tooltip_text = Langues.texte("INV_AU_MIEUX_AIDE")
	Pose.ajuster_bouton(au_mieux, 15)
	Style.desactiver(au_mieux, _meilleures.is_empty())
	tout_retirer.text = Langues.texte("INV_TOUT_RETIRER")
	Pose.ajuster_bouton(tout_retirer, 13)
	Style.desactiver(tout_retirer, c.equipements == Partie.Atelier.TENUE_VIDE)


## En aventure, les forces du parcours. Au village, le rendement. Les valeurs futures sont celles du jeu.
func _forces(c: Dictionary) -> Dictionary:
	return partie.forces_aventure(c) if partie.aventuriers.has(c.uid) else partie.stats(c)


func _actualiser_valeurs(c: Dictionary) -> void:
	var en_aventure := partie.aventuriers.has(c.uid)
	var actuelles := _forces(c)
	var futures := actuelles
	if piece != 0 and partie.porteur(piece) != uid:
		futures = _forces(partie.avec_piece(c, partie.atelier.emplacement(piece), piece))
	for cle: String in valeurs:
		var note: Label = valeurs[cle].valeur
		valeurs[cle].titre.text = Village.nom(cle) + (Village.baisse_du_role(partie, c.priorite, cle) if en_aventure else "")
		var ecart: float = futures[cle] - actuelles[cle]
		if is_zero_approx(ecart):
			note.text = Langues.nombre(actuelles[cle], 1)
		else:
			note.text = "%s → %s" % [Langues.nombre(actuelles[cle], 1), Langues.nombre(futures[cle], 1)]
		note.add_theme_color_override("font_color", Style.CREME if is_zero_approx(ecart) else (HAUSSE if ecart > 0 else BAISSE))


func _nom_piece(id: int) -> String:
	var nom := Objets.nom(partie.atelier.pieces[id])
	var rang := partie.atelier.affutage(id)
	return nom + (" +%d" % rang if rang > 0 else "")


func _resume(id: int) -> String:
	var modele: Dictionary = partie.atelier.recettes[partie.atelier.pieces[id]]
	return "%s\n%s · %s\n%s" % [_nom_piece(id), Objets.qualite(partie.atelier.rang(id), partie.atelier.qualites),
		Objets.emplacement(modele.emplacement), Objets.bonus(modele, partie.atelier.bonus_piece(id))]


func _case(i: int) -> CaseObjet:
	if i == cases.size():
		var neuve := CaseObjet.new(COTE)
		neuve.pressed.connect(_choisir_case.bind(neuve))
		neuve.gui_input.connect(_geste_case.bind(neuve))
		neuve.set_drag_forwarding(_saisir_case.bind(neuve), _accepte_retrait, _recevoir_retrait)
		var rang := Pose.texte(neuve, Rect2(3, COTE - 22, 27, 19), 12, Style.CREME)
		rang.name = "Affutage"
		rang.add_theme_stylebox_override("normal", Style.boite(Style.CONTOUR, Style.OR, 1, 8, 0, 0))
		_grille.add_child(neuve)
		cases.append(neuve)
	return cases[i]


func _actualiser_sac() -> void:
	for cle: String in onglets:
		onglets[cle].set_pressed_no_signal(cle == filtre)
		onglets[cle].tooltip_text = Langues.texte("INV_TOUT") if cle == "" else Objets.emplacement(cle)
		onglets[cle].accessibility_name = onglets[cle].tooltip_text
	onglets[""].text = Langues.texte("INV_TOUT")
	_lot_affiche = partie.prevoir_fusions()
	var possibles: int = _lot_affiche.nombre
	tout_fusionner.text = Langues.texte("INV_TOUT_FUSIONNER") + ("  ·  %d" % possibles if possibles > 0 else "")
	var aide := Langues.texte("INV_FUSION_AIDE", [partie.atelier.fusion])
	var suivant: Dictionary = _lot_affiche.suivant
	prix_lot.text = aide
	if possibles > 0:
		prix_lot.text = Langues.texte("INV_PRIX_LOT", [Langues.quantites(_lot_affiche.cout, 4)])
	elif not suivant.is_empty():
		prix_lot.text = Langues.texte("INV_PRIX_SUIVANT", [Langues.quantites(suivant)])
	if not suivant.is_empty():
		var reste := partie.ressources.duplicate()
		for nom: String in _lot_affiche.cout:
			reste[nom] -= _lot_affiche.cout[nom]
		var manque := Langues.manques(suivant, reste)
		prix_lot.text += "\n" + Langues.texte("INV_MANQUE_SUIVANT" if possibles > 0 else "ATELIER_MANQUE",
			[Langues.quantites(manque, 0, true)])
	Pose.ajuster(prix_lot, 13)
	tout_fusionner.tooltip_text = aide if prix_lot.text == aide else prix_lot.text + "\n" + aide
	tout_fusionner.accessibility_name = tout_fusionner.text + " · " + prix_lot.text
	Style.desactiver(tout_fusionner, possibles == 0)
	# La tenue du Mon affiché est déjà à côté de lui.
	var liste := groupes(filtre).filter(func(g: Dictionary) -> bool: return g.porteur != uid)
	var nombre := maxi(COLONNES * RANGEES, ceili(float(liste.size()) / COLONNES) * COLONNES)
	for i: int in maxi(nombre, cases.size()):
		var b := _case(i)
		b.visible = i < nombre
		b.contenu = liste[i] if i < liste.size() else {}
		var marque: Label = b.get_node("Affutage")
		var rang := 0 if b.contenu.is_empty() else partie.atelier.affutage(b.contenu.ids[0])
		marque.visible = rang > 0
		if marque.visible:
			marque.text = "+%d" % rang
			marque.position.x = 3 if b.contenu.porteur == 0 else COTE - 30
		if b.contenu.is_empty():
			_vider_case(b)
		else:
			_remplir_case(b)


func _vider_case(b: CaseObjet) -> void:
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_ARROW
	b.afficher(null, CaseObjet.VIDE)
	b.porteur(partie, {})
	b.tooltip_text = ""
	b.accessibility_name = Langues.texte("TENUE_VIDE")
	b.set_pressed_no_signal(false)


func _remplir_case(b: CaseObjet) -> void:
	var g := b.contenu
	var a := partie.atelier
	b.focus_mode = FOCUS_ALL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.afficher(Objets.illustration(g.recette), g.rang, {"nombre": g.ids.size(), "verrou": g.verrou,
		"complet": not g.verrou and g.ids.size() >= a.fusion and g.rang < a.qualites.size() - 1,
		"mieux": g.ids.any(func(id: int) -> bool: return _meilleures.has(id))})
	b.porteur(partie, partie.fiche(g.porteur))
	b.tooltip_text = _resume(g.ids[0])
	if g.porteur != 0:
		b.tooltip_text += "\n" + Langues.texte("TENUE_PORTE", [_nom_de(partie.fiche(g.porteur))])
	b.accessibility_name = b.tooltip_text.replace("\n", " · ") + " ×%d" % g.ids.size()
	b.set_pressed_no_signal(g.ids.has(piece))


func _actualiser_fiche(c: Dictionary) -> void:
	for controle: Control in [apercu, cadenas, nom_piece, qualite, effet, detail, equiper, affuter, fusionner, recycler, recycler_pile]:
		controle.visible = piece != 0
	_aide.visible = piece == 0
	fabriquer.visible = piece == 0
	if piece == 0:
		_aide.text = Langues.texte("INV_VIDE" if partie.atelier.pieces.is_empty() else "INV_AIDE")
		fabriquer.text = Langues.texte("ONGLET_ATELIER") + " →"
		return
	var a := partie.atelier
	var groupe := _groupe_de(piece)
	var modele: Dictionary = a.recettes[groupe.recette]
	apercu.afficher(Objets.illustration(groupe.recette), groupe.rang)
	nom_piece.text = _nom_piece(piece)
	Pose.ajuster(nom_piece, 18)
	qualite.text = Objets.qualite(groupe.rang, a.qualites) + " · " + Objets.emplacement(modele.emplacement)
	qualite.add_theme_color_override("font_color", Objets.couleur(groupe.rang).darkened(0.42))
	effet.text = Objets.bonus(modele, a.bonus_piece(piece))
	Pose.ajuster(effet, 15)
	detail.text = Objets.detail(groupe.recette)
	if groupe.porteur != 0 and groupe.porteur != uid:
		qualite.text += " · " + Langues.texte("TENUE_PORTE", [_nom_de(partie.fiche(groupe.porteur))])
	Pose.ajuster(qualite, 14)
	cadenas.text = Langues.texte("INV_OUVRIR" if a.verrous.has(piece) else "INV_FERMER")
	cadenas.tooltip_text = Langues.texte("INV_CADENAS_AIDE")
	Pose.ajuster_bouton(cadenas, 13)
	_actualiser_equiper(c, groupe, modele.emplacement)
	_actualiser_affutage(groupe)
	_actualiser_fusion(groupe)
	_actualiser_recyclage(groupe)


func _actualiser_equiper(c: Dictionary, groupe: Dictionary, place: String) -> void:
	if groupe.porteur == uid:
		equiper.text = Langues.texte("ATELIER_RETIRER")
	elif groupe.porteur != 0:
		equiper.text = Langues.texte("INV_ECHANGER", [_nom_de(partie.fiche(groupe.porteur))])
	else:
		equiper.text = Langues.texte("ATELIER_REMPLACER" if c.equipements[place] != 0 else "ATELIER_EQUIPER")
	Pose.ajuster_bouton(equiper, 16)


func _actualiser_affutage(groupe: Dictionary) -> void:
	var a := partie.atelier
	var rang := a.affutage(piece)
	var cout := partie.cout_affutage(piece)
	_prix_affutage = cout
	if cout.is_empty():
		affuter.text = "%s +%d" % [Langues.texte("INV_AFFUTAGE_MAX"), rang]
	else:
		var suivant := a.bonus(groupe.recette, groupe.rang, rang + 1)
		affuter.text = "%s +%d → +%d · +%s → +%s\n%s" % [Langues.texte("INV_AFFUTER"), rang, rang + 1,
			Objets.pourcent(a.bonus_piece(piece)), Objets.pourcent(suivant), Langues.quantites(cout, 2)]
	_prix_action(affuter, cout, partie.peut_affuter(piece))


func _actualiser_fusion(groupe: Dictionary) -> void:
	var a := partie.atelier
	var cout := partie.cout_fusion(piece)
	_prix_fusion = cout
	if cout.is_empty():
		fusionner.text = Langues.texte("INV_MAX")
	else:
		var matieres := partie.matieres(piece).slice(0, a.fusion - 1)
		var affutage := a.affutage(piece)
		for id: int in matieres:
			affutage = maxi(affutage, a.affutage(id))
		var suivant := a.bonus(groupe.recette, groupe.rang + 1, affutage)
		fusionner.text = "%s %d/%d · %s +%s\n%s" % [Langues.texte("INV_FUSIONNER"), matieres.size() + 1,
			a.fusion, Objets.qualite(groupe.rang + 1, a.qualites), Objets.pourcent(suivant), Langues.quantites(cout, 2)]
	_prix_action(fusionner, cout, partie.peut_fusionner(piece), Langues.texte("INV_FUSION_AIDE", [a.fusion]))


func _prix_action(bouton: Pose.BoutonSuivi, cout: Dictionary, possible: bool, aide := "") -> void:
	var manque := Langues.manques(cout, partie.ressources)
	if not manque.is_empty():
		aide = Langues.texte("ATELIER_MANQUE", [Langues.quantites(manque, 2, true)])
	bouton.informer(aide)
	bouton.accessibility_name = bouton.text + (" · " + aide if aide != "" else "")
	Pose.ajuster_bouton(bouton, 14)
	Style.desactiver(bouton, not possible)


func _actualiser_recyclage(groupe: Dictionary) -> void:
	var a := partie.atelier
	var valeur := a.valeur(groupe.recette, groupe.rang)
	var affute := a.valeur_affutage(groupe.recette, a.affutage(piece))
	for id: String in affute:
		valeur[id] = int(valeur.get(id, 0)) + int(affute[id])
	var possible := partie.consommable(piece)
	if not possible or (_a_confirmer.size() > 1 and _a_confirmer != groupe.ids):
		_a_confirmer.clear()
	recycler_pile.visible = possible and groupe.ids.size() > 1
	recycler_pile.text = "×%d" % groupe.ids.size()
	if recycler_pile.visible:
		var pile := valeur.duplicate()
		for id: String in pile:
			pile[id] *= groupe.ids.size()
		var manque_pile := partie.place_a_liberer(pile)
		Style.desactiver(recycler_pile, not manque_pile.is_empty())
		var aide := Langues.texte("INV_RECYCLER_PILE")
		if _a_confirmer.size() > 1:
			if manque_pile.is_empty():
				recycler_pile.text += " ?"
				aide += " · " + Langues.texte("INV_CONFIRMER")
			else:
				_a_confirmer.clear()
		recycler_pile.informer(aide + "\n" + Objets.aide_retour(pile, manque_pile))
		recycler_pile.accessibility_name = recycler_pile.tooltip_text + " · " + recycler_pile.text
		Pose.ajuster_bouton(recycler_pile, 14)
	recycler.size.x = 132 if recycler_pile.visible else 190
	recycler.text = Langues.texte("INV_CONFIRMER" if _a_confirmer == [piece] else "INV_RECYCLER")
	var manque := partie.place_a_liberer(valeur)
	recycler.informer(Objets.aide_retour(valeur, manque) if possible else "")
	if possible and not manque.is_empty():
		_a_confirmer.clear()
		recycler.text = Langues.texte("ATELIER_PLACE")
		possible = false
	Pose.ajuster_bouton(recycler, 14)
	var largeur := minf(57.0, (recycler.size.x - 12) / valeur.size())
	for i: int in rendus.size():
		var vue := rendus[i]
		vue.part.visible = i < valeur.size()
		if not vue.part.visible:
			continue
		var ressource: String = valeur.keys()[i]
		vue.image.texture = Objets.illustration(ressource)
		vue.texte.text = "+%d" % (valeur[ressource] if possible else 0)
		var cote := 16 if largeur < 50.0 else 19
		vue.image.size = Vector2(cote, cote)
		vue.texte.position.x = cote
		vue.texte.size.x = largeur - cote
		Pose.ajuster(vue.texte, 13)
		vue.part.position.x = recycler.size.x / 2 + largeur * (i - valeur.size() / 2.0)
		vue.part.modulate.a = 1.0 if possible else 0.5
	recycler.accessibility_name = recycler.text + " · " + recycler.tooltip_text
	Style.desactiver(recycler, not possible)
