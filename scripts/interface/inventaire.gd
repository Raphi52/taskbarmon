## Les Mons, la tenue de celui qu'on regarde et le sac commun, sur une seule page.
## Un clic montre une pièce, un double-clic ou un clic droit l'équipe, un glissé la donne à un Mon.
## Les exemplaires identiques s'empilent : aucune pièce n'a de numéro à retenir.
extends Control

signal modification
signal fabrication
signal voir_competences(uid: int)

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
const Pousse := preload("res://scripts/interface/pousse.gd")


const COLONNES := 8
const RANGEES := 3
const COTE := 56
const ECART := 6
const CARTE_MONS := Rect2(112, 62, 206, 528)
const CARTE_STATS := Rect2(328, 372, 310, 218)
const CARTE_SAC := Rect2(648, 62, 538, 262)
const FICHE := Rect2(648, 332, 538, 258)
const CARTES := [CARTE_MONS, CARTE_STATS, CARTE_SAC, FICHE]
## Trois cases de chaque côté du Mon, dans l'ordre d'Objets.PLACES. Le dessin pâle dit ce qui manque.
const CASES_PAR_COTE := 3
const COTE_TENUE := 62
const PIED_MON := Vector2(483, 338)
const TAILLE_MON := 196.0
## Ce qui reste à la créature entre les deux colonnes.
const LARGEUR_MON := 172.0
const PRIORITES := {"combat": "EXP_COMBAT", "recolte": "EXP_RECOLTE"}
const HAUSSE := Style.REUSSITE_TEXTE
const BAISSE := Style.DANGER_TEXTE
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
var _porte: Label
## Ce que le Mon porte à cette place, face à la pièce choisie.
var comparaison: Panel
var _portee: CaseObjet
var _choisie: CaseObjet
var _bonus_porte: Label
var _bonus_choisi: Label
var _fleche: Label
var _titre: Label
var _aide: Label
var _titre_mons: Label
var _besace: TextureRect
var _nom: Label
var _role: Label
var _portrait := Portrait.new()
var competences := Pousse.new()
var _fond_mon := Style.Vedette.new(26.0)
var _grille_mons := GridContainer.new()
var _grille := GridContainer.new()
var _filtres := Style.Capsule.new()
var _defilement: ScrollContainer
var _retour_au_sac := false
## Exemplaires exacts dont le recyclage attend un deuxième clic.
var _a_confirmer: Array[int] = []
## Les pièces qu'« Équiper au mieux » mettrait sur ce Mon : elles seules portent la flèche verte.
var _meilleures := {}


## Portrait, niveau, place dans l'équipe et couleur des pièces portées.
class CaseMon extends Button:
	const TAILLE := Vector2(56, 62)
	const RAYON := 14
	var dessin := Portrait.new()
	var niveau := 0
	var place_equipe := 0
	var tenue: Array[int] = []
	var metier := ""
	## Pendant un glissé : ce Mon peut recevoir la pièce tenue.
	var cible := false:
		set(valeur):
			cible = valeur
			_signes.queue_redraw()
	var _signes := Control.new()

	func _init(p_metier: String) -> void:
		metier = p_metier
		custom_minimum_size = TAILLE
		toggle_mode = true
		Carnet.rendre_accessible(self)
		var fond: Color = Style.METIERS.get(metier, Style.SECONDAIRE).lightened(0.35)
		for etat: String in ["normal", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(etat, Style.boite(fond, Style.CONTOUR, 2, RAYON, 0, 0))
		add_theme_stylebox_override("hover", Style.boite(fond.lightened(0.25), Style.CONTOUR, 2, RAYON, 0, 0))
		add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, RAYON, 0, 0))
		dessin.process_mode = PROCESS_MODE_DISABLED
		dessin.avec_ombre = false
		dessin.position = Vector2(29, 47)
		add_child(dessin)
		_signes.mouse_filter = MOUSE_FILTER_IGNORE
		_signes.draw.connect(_peindre)
		add_child(_signes)
		toggled.connect(_signes.queue_redraw.unbind(1))

	func choisir(oui: bool) -> void:
		if button_pressed != oui:
			set_pressed_no_signal(oui)
			_signes.queue_redraw()

	func relire(p_niveau: int, p_place: int, p_tenue: Array[int]) -> void:
		if [niveau, place_equipe, tenue] != [p_niveau, p_place, p_tenue]:
			niveau = p_niveau
			place_equipe = p_place
			tenue = p_tenue
			_signes.queue_redraw()

	func _peindre() -> void:
		var police := Style.fonte(800)
		var texte := str(niveau)
		var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10
		Lisse.rect(_signes, Rect2(TAILLE.x - largeur - 2, TAILLE.y - 17, largeur, 15), Style.RAIL, 7.5)
		_signes.draw_string(police, Vector2(TAILLE.x - largeur + 3, TAILLE.y - 5.5), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Style.BLANC)
		if place_equipe > 0:
			Lisse.cercle(_signes, Vector2(11, 11), 9.5, Style.BLANC)
			Lisse.cercle(_signes, Vector2(11, 11), 8, Style.JAUNE)
			_signes.draw_string(police, Vector2(6, 15), str(place_equipe), HORIZONTAL_ALIGNMENT_CENTER, 10, 11, Style.ENCRE)
		for i: int in tenue.size():
			var centre := Vector2(7 + 8 * (i % CASES_PAR_COTE), 48 + 8 * floori(float(i) / CASES_PAR_COTE))
			Lisse.cercle(_signes, centre, 3.8, Style.BLANC)
			Lisse.cercle(_signes, centre, 2.8, Style.ETOILE_VIDE if tenue[i] < 0 else Objets.couleur(tenue[i]))
		if cible or button_pressed:
			var anneau := Style.anneau_selection(RAYON)
			anneau.border_color = Style.REUSSITE if cible else Style.JAUNE
			_signes.draw_style_box(anneau, Rect2(Vector2.ZERO, TAILLE))


func _init(p: Partie) -> void:
	partie = p
	size = Vector2(1200, 602)
	_titre = Style.titre_page(self)
	_construire_mons()
	_construire_tenue()
	_construire_sac()
	_construire_fiche()


func _draw() -> void:
	for cadre: Rect2 in CARTES:
		draw_style_box(Style.carte(), cadre)
	if _retour_au_sac:
		var anneau := Style.anneau_selection()
		anneau.border_color = Style.REUSSITE
		draw_style_box(anneau, CARTE_SAC)


## L'anneau d'une case choisie dépasse d'elle : la fenêtre de défilement lui garde quatre pixels tout autour.
func _liste(cadre: Rect2, grille: GridContainer, colonnes: int, ecart: int) -> ScrollContainer:
	var defilement := ScrollContainer.new()
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	defilement.position = cadre.position - Vector2(4, 4)
	defilement.size = cadre.size + Vector2(12, 8)
	Style.defilement(defilement.get_v_scroll_bar(), false)
	var marge := MarginContainer.new()
	marge.mouse_filter = MOUSE_FILTER_PASS
	for cote: String in ["left", "top", "right", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 4)
	grille.columns = colonnes
	grille.add_theme_constant_override("h_separation", ecart)
	grille.add_theme_constant_override("v_separation", ecart)
	marge.add_child(grille)
	defilement.add_child(marge)
	add_child(defilement)
	return defilement


func _construire_mons() -> void:
	_titre_mons = Pose.texte(self, Rect2(124, 70, 182, 28), 16, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_liste(Rect2(122, 104, 180, 474), _grille_mons, 3, 6)


func _construire_tenue() -> void:
	_nom = Pose.texte(self, Rect2(328, 58, 310, 34), 26, Style.BLANC)
	Style.texte_clair(_nom, 28)
	_role = Pose.texte(self, Rect2(328, 94, 310, 22), 13, Style.BLANC)
	Style.pastille_sombre(_role, 13)
	_fond_mon.position = Vector2(328, 120)
	_fond_mon.size = Vector2(310, 246)
	_fond_mon.poser(PIED_MON - _fond_mon.position - Vector2(0, 5), 80)
	add_child(_fond_mon)
	_portrait.process_mode = PROCESS_MODE_DISABLED
	_portrait.avec_ombre = false
	_portrait.position = PIED_MON
	add_child(_portrait)
	competences.position = Vector2(520, 124)
	competences.size = Vector2(40, 40)
	competences.pressed.connect(func() -> void: voir_competences.emit(uid))
	add_child(competences)
	for place: String in Objets.PLACES:
		var rang := places.size()
		var c := CaseObjet.new(COTE_TENUE)
		c.name = place
		c.position = Vector2(332 if rang < CASES_PAR_COTE else 572, 128 + 78 * (rang % CASES_PAR_COTE))
		c.pressed.connect(_choisir_place.bind(place))
		c.gui_input.connect(_geste_place.bind(place))
		c.set_drag_forwarding(_saisir_place.bind(place), _accepte.bind(place), _recevoir)
		add_child(c)
		places[place] = c
	for i: int in Partie.Caracteristiques.APTITUDES.size():
		var cle: String = Partie.Caracteristiques.APTITUDES[i]
		var haut := 382 + 25 * i
		var puce := Style.Puce.new(cle, 20)
		puce.position = Vector2(341, haut + 2)
		add_child(puce)
		var titre := Pose.texte(self, Rect2(368, haut, 96, 24), 13, Style.ENCRE, false, HORIZONTAL_ALIGNMENT_LEFT)
		# Deux barres l'une sur l'autre : la pâle dépasse de ce que la pièce fait gagner ou perdre.
		var teinte := Style.couleur_effet(cle)
		var ecart := _barre(Rect2(468, haut + 8, 62, 8), teinte.lerp(Style.BLANC, 0.55), Style.RAIL_BARRE)
		var barre := _barre(Rect2(468, haut + 8, 62, 8), teinte, Color.TRANSPARENT)
		var valeur := Pose.texte(self, Rect2(534, haut, 92, 24), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
		valeurs[cle] = {"titre": titre, "valeur": valeur, "barre": barre, "ecart": ecart}
	au_mieux = Pose.bouton(self, Rect2(340, 520, 180, 48), _equiper_au_mieux)
	Style.bouton_principal(au_mieux)
	tout_retirer = Pose.bouton(self, Rect2(528, 520, 98, 48), _tout_retirer)
	Style.bouton_secondaire(tout_retirer)


func _barre(cadre: Rect2, couleur: Color, fond: Color) -> ProgressBar:
	var b := ProgressBar.new()
	Style.barre(b, couleur, fond)
	b.position = cadre.position
	b.size = cadre.size
	b.max_value = 1.0
	b.step = 0.0
	add_child(b)
	return b


func _construire_sac() -> void:
	_filtres.position = Vector2(836, 14)
	_filtres.size = Vector2(252, 36)
	add_child(_filtres)
	for cle: String in [""] + Objets.PLACES.keys():
		var b := _filtres.ajouter("", _filtrer.bind(cle))
		Pose.Carnet.rendre_accessible(b)
		b.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.JAUNE, 2, 15, 0, 0))
		if cle != "":
			for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
				var forme := b.get_theme_stylebox(etat)
				forme.content_margin_left = 1
				forme.content_margin_right = 1
			b.icon = Objets.illustration(Objets.PLACES[cle])
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width", 28)
		onglets[cle] = b
	_defilement = _liste(Rect2(660, 74, COLONNES * COTE + (COLONNES - 1) * ECART + 12, RANGEES * COTE + (RANGEES - 1) * ECART),
		_grille, COLONNES, ECART)
	_defilement.set_drag_forwarding(Callable(), _accepte_retrait, _recevoir_retrait)
	prix_lot = Pose.texte(self, Rect2(662, 260, 344, 60), 13, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	prix_lot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tout_fusionner = Pose.bouton(self, Rect2(1014, 267, 160, 46), _tout_fusionner)
	Style.bouton_secondaire(tout_fusionner)


func _construire_fiche() -> void:
	apercu = _case_muette(106, FICHE.position + Vector2(14, 14))
	var x := FICHE.position.x + 132
	nom_piece = Pose.texte(self, Rect2(x, 339, 200, 30), 20, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	qualite = Pose.texte(self, Rect2(x, 370, 200, 20), 13, Style.ENCRE)
	_porte = Pose.texte(self, Rect2(x, 391, 200, 17), 12, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	effet = Pose.texte(self, Rect2(x, 392, 200, 22), 16, Style.REUSSITE_TEXTE, true, HORIZONTAL_ALIGNMENT_LEFT)
	detail = Pose.texte(self, Rect2(x, 414, 200, 38), 13, Style.SECONDAIRE, false, HORIZONTAL_ALIGNMENT_LEFT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_construire_comparaison()
	equiper = Pose.bouton(self, Rect2(988, 346, 186, 48), _equiper)
	Style.bouton_principal(equiper)
	Pose.bouton(self, Rect2(988, 400, 186, 50), _recycler.bind(false), 14, Style.BLANC, recycler)
	Style.bouton_danger(recycler)
	Pose.bouton(self, Rect2(1134, 400, 40, 50), _recycler.bind(true), 14, Style.BLANC, recycler_pile)
	Style.bouton_danger(recycler_pile)
	cadenas = Pose.bouton(self, Rect2(988, 456, 186, 36), _basculer_cadenas)
	Style.bouton_secondaire(cadenas, 13)
	Pose.bouton(self, Rect2(660, 502, 253, 76), _affuter, 14, Style.BLANC, affuter)
	Pose.bouton(self, Rect2(921, 502, 253, 76), _fusionner, 14, Style.BLANC, fusionner)
	for b: Button in [affuter, fusionner]:
		Style.bouton_secondaire(b)
	# La police s'ajuste à la place : un libellé long n'élargit jamais son bouton.
	for b: Button in [affuter, cadenas, equiper, fusionner, recycler, recycler_pile]:
		b.clip_text = true
	# Le libellé monte, les ressources rendues prennent la moitié basse du bouton.
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		recycler.get_theme_stylebox(etat).content_margin_bottom = 23
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		for cote: String in ["left", "right"]:
			recycler_pile.get_theme_stylebox(etat).set("content_margin_" + cote, 2)
	for i: int in 3:
		var part := Control.new()
		part.mouse_filter = MOUSE_FILTER_IGNORE
		recycler.add_child(part)
		rendus.append({"part": part, "image": Pose.image(part, Rect2(0, 26, 18, 18)),
			"texte": Pose.texte(part, Rect2(20, 25, 36, 20), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)})
		# Sa place change avec la pile : la largeur du texte d'avant ne doit pas la retenir.
		rendus[i].texte.clip_text = true
	_besace = Pose.image(self, Rect2(FICHE.get_center().x - 48, FICHE.position.y + 18, 96, 96), Objets.illustration(Objets.PLACES.dos))
	_aide = Pose.texte(self, Rect2(FICHE.position + Vector2(40, 122), Vector2(458, 60)), 16, Style.ENCRE)
	_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fabriquer = Pose.bouton(self, Rect2(FICHE.get_center().x - 120, FICHE.end.y - 64, 240, 46), func() -> void: fabrication.emit())
	Style.bouton_secondaire(fabriquer)


func _case_muette(cote: float, place: Vector2, parent: Control = self) -> CaseObjet:
	var c := CaseObjet.new(cote)
	c.position = place
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.focus_mode = FOCUS_NONE
	parent.add_child(c)
	return c


func _construire_comparaison() -> void:
	comparaison = Panel.new()
	comparaison.position = Vector2(662, 458)
	comparaison.size = Vector2(318, 34)
	comparaison.mouse_filter = MOUSE_FILTER_IGNORE
	comparaison.add_theme_stylebox_override("panel", Style.boite(Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 14, 0, 0))
	add_child(comparaison)
	_portee = _case_muette(28, Vector2(4, 3), comparaison)
	_bonus_porte = Pose.texte(comparaison, Rect2(37, 0, 108, 34), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_fleche = Pose.texte(comparaison, Rect2(146, 0, 22, 34), 16, Style.ENCRE)
	_fleche.text = "→"
	_choisie = _case_muette(28, Vector2(172, 3), comparaison)
	_bonus_choisi = Pose.texte(comparaison, Rect2(205, 0, 108, 34), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)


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
	var support := Control.new()
	# L'aperçu vit hors de la page : sans cela, l'image réduite perdrait son lissage.
	support.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tenue := _case_muette(COTE_TENUE, Vector2.ONE * -COTE_TENUE / 2.0, support)
	tenue.afficher(Objets.illustration(partie.atelier.pieces[id]), partie.atelier.rang(id))
	tenue.pivot_offset = tenue.size / 2
	tenue.rotation = deg_to_rad(-6)
	tenue.modulate.a = 0.92
	source.set_drag_preview(support)
	_viser(id)
	return {"piece": id}


## Pendant le glissé, un anneau vert entoure chaque endroit qui prendrait la pièce ; les autres places pâlissent.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_DRAG_BEGIN and is_visible_in_tree():
		_montrer_cibles(get_viewport().gui_get_drag_data())
	elif quoi == NOTIFICATION_DRAG_END:
		_montrer_cibles(null)


func _montrer_cibles(donnees: Variant) -> void:
	var tenue := _piece_glissee(donnees) != 0
	for place: String in places:
		var c: CaseObjet = places[place]
		c.cible = _accepte(Vector2.ZERO, donnees, place)
		c.modulate.a = 0.45 if tenue and not c.cible else 1.0
	for id: int in mons:
		mons[id].cible = _accepte_mon(Vector2.ZERO, donnees, id)
	var retour := _accepte_retrait(Vector2.ZERO, donnees)
	if _retour_au_sac != retour:
		_retour_au_sac = retour
		queue_redraw()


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
	return Langues.nom_mon(partie.especes[c.espece], c)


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
		var neuve := CaseMon.new(str(partie.especes[partie.trouver(id).espece].get("metier", "")))
		neuve.name = "Mon%d" % id
		neuve.pressed.connect(choisir.bind(id))
		neuve.set_drag_forwarding(Callable(), _accepte_mon.bind(id), _recevoir_mon.bind(id))
		_grille_mons.add_child(neuve)
		mons[id] = neuve
	return mons[id]


func _actualiser_mons() -> void:
	_titre.text = Langues.texte("ONGLET_INVENTAIRE")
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
		Village.portrait(partie, b.dessin, c, 44)
		var tenue: Array[int] = []
		for place: String in places:
			tenue.append(partie.atelier.rang(c.equipements[place]) if c.equipements[place] != 0 else -1)
		b.relire(c.niveau, partie.aventuriers.find(c.uid) + 1, tenue)
		b.choisir(c.uid == uid)
		var resume := "%s #%d\n%s · %s" % [_nom_de(c), c.uid, Langues.texte("FICHE_NIVEAU", [c.niveau]), _occupation(c)]
		b.tooltip_text = Pousse.aide(resume)
		b.accessibility_name = resume.replace("\n", " · ")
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
	Pose.ajuster(_nom, 28)
	_etiqueter(_role, Langues.texte("FICHE_NIVEAU", [c.niveau]) + " · " + _occupation(c), 13, 310)
	_role.position.x = 483 - _role.size.x / 2
	# Une bête large doit tenir entre les deux colonnes de cases.
	Village.portrait(partie, _portrait, c, TAILLE_MON)
	_fond_mon.montrer(partie.metier(c), partie.steam.portrait(c).variante)
	if _portrait.texture != null:
		var taille := _portrait.texture.get_size()
		_portrait.scale *= minf(1.0, LARGEUR_MON * taille.y / (TAILLE_MON * taille.x))
	competences.compter(partie.competences.disponibles(c))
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
	Pose.ajuster_bouton(au_mieux, 16)
	Style.desactiver(au_mieux, _meilleures.is_empty())
	tout_retirer.text = Langues.texte("INV_TOUT_RETIRER")
	Pose.ajuster_bouton(tout_retirer, 13)
	Style.desactiver(tout_retirer, c.equipements == Partie.Atelier.TENUE_VIDE)


## Une étiquette ronde prend la largeur de son texte, puis réduit la police.
static func _etiqueter(l: Label, texte: String, taille: int, largeur: float) -> void:
	l.text = texte
	l.size.x = largeur - 14
	Pose.ajuster(l, taille)
	l.size.x = 0
	l.size.x = minf(largeur, l.get_combined_minimum_size().x)


## En aventure, les forces du parcours. Au village, le rendement. Les valeurs futures sont celles du jeu.
func _forces(c: Dictionary) -> Dictionary:
	return partie.forces_aventure(c) if partie.aventuriers.has(c.uid) else partie.stats(c)


func _actualiser_valeurs(c: Dictionary) -> void:
	var en_aventure := partie.aventuriers.has(c.uid)
	var actuelles := _forces(c)
	var futures := actuelles
	if piece != 0 and partie.porteur(piece) != uid:
		futures = _forces(partie.avec_piece(c, partie.atelier.emplacement(piece), piece))
	var echelle: float = 1.15 * maxf(0.1, maxf(actuelles.values().max(), futures.values().max()))
	for cle: String in valeurs:
		var note: Label = valeurs[cle].valeur
		valeurs[cle].titre.text = Village.nom(cle) + (Village.baisse_du_role(partie, c.priorite, cle) if en_aventure else "")
		var ecart: float = futures[cle] - actuelles[cle]
		if is_zero_approx(ecart):
			note.text = Langues.nombre(actuelles[cle], 1)
		else:
			note.text = "%s → %s" % [Langues.nombre(actuelles[cle], 1), Langues.nombre(futures[cle], 1)]
		Pose.ajuster(note, 14)
		Pose.ajuster(valeurs[cle].titre, 13)
		valeurs[cle].barre.value = minf(actuelles[cle], futures[cle]) / echelle
		valeurs[cle].ecart.value = maxf(actuelles[cle], futures[cle]) / echelle
		note.add_theme_color_override("font_color", Style.ENCRE if is_zero_approx(ecart) else (HAUSSE if ecart > 0 else BAISSE))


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
		var rang := Pose.texte(neuve, Rect2(2, COTE - 19, 27, 17), 11, Style.BLANC)
		rang.name = "Affutage"
		rang.add_theme_stylebox_override("normal", Style.boite(Style.INFO_TEXTE, Style.BLANC, 1, 8, 0, 0))
		_grille.add_child(neuve)
		cases.append(neuve)
	return cases[i]


func _actualiser_sac() -> void:
	for cle: String in onglets:
		onglets[cle].set_pressed_no_signal(cle == filtre)
		onglets[cle].tooltip_text = Langues.texte("INV_TOUT") if cle == "" else Objets.emplacement(cle)
		onglets[cle].accessibility_name = onglets[cle].tooltip_text
	_filtres.ecrire(0, Langues.texte("INV_TOUT"))
	for i: int in range(1, _filtres.boutons.size()):
		_filtres.boutons[i].size_flags_stretch_ratio = 31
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
	_ajuster_paragraphe(prix_lot, 13)
	Pose.ajuster_bouton(tout_fusionner, 14)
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
			marque.position.x = 2 if b.contenu.porteur == 0 else COTE - 29
		if b.contenu.is_empty():
			_vider_case(b)
		else:
			_remplir_case(b)


static func _ajuster_paragraphe(l: Label, taille: int, hauteur := 0.0) -> void:
	hauteur = l.size.y if hauteur == 0.0 else hauteur
	l.add_theme_font_size_override("font_size", taille)
	while taille > 11 and l.get_line_count() * l.get_line_height() > hauteur:
		taille -= 1
		l.add_theme_font_size_override("font_size", taille)
	l.size.y = hauteur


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
	_porte.visible = false
	comparaison.visible = piece != 0
	_besace.visible = piece == 0
	_aide.visible = piece == 0
	fabriquer.visible = piece == 0
	if piece == 0:
		_aide.text = Langues.texte("INV_VIDE" if partie.atelier.pieces.is_empty() else "INV_AIDE")
		_ajuster_paragraphe(_aide, 16)
		fabriquer.text = Langues.texte("ONGLET_ATELIER") + " →"
		return
	var a := partie.atelier
	var groupe := _groupe_de(piece)
	var modele: Dictionary = a.recettes[groupe.recette]
	apercu.afficher(Objets.illustration(groupe.recette), groupe.rang)
	nom_piece.text = _nom_piece(piece)
	Style.pastille(qualite, Style.QUALITES_PALES[groupe.rang], Style.QUALITES_TEXTES[groupe.rang])
	_etiqueter(qualite, Objets.qualite(groupe.rang, a.qualites) + " · " + Objets.emplacement(modele.emplacement), 13, 200)
	effet.text = Objets.bonus(modele, a.bonus_piece(piece))
	detail.text = Objets.detail(groupe.recette)
	_actualiser_comparaison(c, groupe, modele)
	cadenas.text = Langues.texte("INV_OUVRIR" if a.verrous.has(piece) else "INV_FERMER")
	cadenas.tooltip_text = Langues.texte("INV_CADENAS_AIDE")
	Pose.ajuster_bouton(cadenas, 13)
	_actualiser_equiper(c, groupe, modele.emplacement)
	_actualiser_affutage(groupe)
	_actualiser_fusion(groupe)
	_actualiser_recyclage(groupe)


## Portée par ce Mon, la pièce dit sur qui elle est ; sinon elle se mesure à celle qu'il porte à la même place.
func _actualiser_comparaison(c: Dictionary, groupe: Dictionary, modele: Dictionary) -> void:
	var a := partie.atelier
	var sienne: bool = groupe.porteur == uid
	if groupe.porteur != 0:
		_porte.text = Langues.texte("TENUE_PORTE", [_nom_de(partie.fiche(groupe.porteur))])
		Pose.ajuster(_porte, 12)
		_porte.show()
	# « Sur X » ajoute une ligne : le reste se resserre pour garder les deux lignes du détail.
	var serre := _porte.visible
	Pose.ajuster(nom_piece, 18 if serre else 20)
	Pose.ajuster(effet, 15 if serre else 16)
	var y := 336.0 if serre else 339.0
	for ligne: Array in [[nom_piece, 26 if serre else 30], [qualite, 22], [_porte, 18 if serre else 0], [effet, 22 if serre else 24]]:
		ligne[0].position.y = y
		ligne[0].size.y = ligne[1]
		y += ligne[1]
	comparaison.position.y = 460 if serre else 458
	comparaison.size.y = 32 if serre else 34
	detail.position.y = y
	_ajuster_paragraphe(detail, 13, comparaison.position.y - y)
	var portee: int = c.equipements[modele.emplacement]
	comparaison.visible = not sienne
	if sienne:
		return
	var gain := a.bonus_piece(piece)
	_choisie.afficher(Objets.illustration(groupe.recette), groupe.rang)
	_bonus_choisi.text = Objets.bonus(modele, gain, true)
	var couleur := HAUSSE
	if portee == 0:
		_portee.afficher(Objets.illustration(Objets.PLACES[modele.emplacement]), CaseObjet.VIDE, {"pale": true})
		_bonus_porte.text = Langues.texte("TENUE_VIDE")
	else:
		var ancien: Dictionary = a.recettes[a.pieces[portee]]
		var avant := a.bonus_piece(portee)
		_portee.afficher(Objets.illustration(a.pieces[portee]), a.rang(portee))
		_bonus_porte.text = Objets.bonus(ancien, avant, true)
		# Deux effets différents ne se comparent pas en plus ou en moins.
		if ancien.effet != modele.effet or is_equal_approx(avant, gain):
			couleur = Style.ENCRE
		elif gain < avant:
			couleur = BAISSE
	_bonus_choisi.add_theme_color_override("font_color", couleur)
	Pose.ajuster(_bonus_porte, 13)
	Pose.ajuster(_bonus_choisi, 13)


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
	recycler.size.x = 142 if recycler_pile.visible else 186
	recycler.text = Langues.texte("INV_CONFIRMER" if _a_confirmer == [piece] else "INV_RECYCLER")
	var manque := partie.place_a_liberer(valeur)
	recycler.informer(Objets.aide_retour(valeur, manque) if possible else "")
	if possible and not manque.is_empty():
		_a_confirmer.clear()
		recycler.text = Langues.texte("ATELIER_PLACE")
		possible = false
	Pose.ajuster_bouton(recycler, 14)
	_placer_rendus(valeur, possible)
	recycler.accessibility_name = recycler.text + " · " + recycler.tooltip_text
	Style.desactiver(recycler, not possible)


## Chaque ressource rendue prend la place de son nombre ; la police ne baisse que si la rangée déborde.
func _placer_rendus(valeur: Dictionary, possible: bool) -> void:
	var cote := 18
	var police := 13
	var ecart := 8.0
	var largeurs: Array[float] = []
	var total := 0.0
	while true:
		largeurs.clear()
		total = ecart * (valeur.size() - 1)
		for nombre: int in valeur.values():
			largeurs.append(cote + 1 + ceilf(rendus[0].texte.get_theme_font("font").get_string_size(
				"+" + Langues.nombre(nombre if possible else 0), HORIZONTAL_ALIGNMENT_LEFT, -1, police).x))
			total += largeurs[-1]
		if total <= recycler.size.x - 8 or police == 11:
			break
		police -= 1
		cote -= 2
		ecart = 3.0
	var x := (recycler.size.x - total) / 2
	for i: int in rendus.size():
		var vue := rendus[i]
		vue.part.visible = i < valeur.size()
		if not vue.part.visible:
			continue
		var ressource: String = valeur.keys()[i]
		vue.image.texture = Objets.illustration(ressource)
		vue.texte.text = "+" + Langues.nombre(valeur[ressource] if possible else 0)
		vue.image.size = Vector2(cote, cote)
		vue.texte.position.x = cote + 1
		vue.texte.add_theme_font_size_override("font_size", police)
		vue.texte.size.x = largeurs[i] - cote - 1
		vue.part.position.x = x
		vue.part.modulate.a = 1.0 if possible else 0.5
		x += largeurs[i] + ecart
