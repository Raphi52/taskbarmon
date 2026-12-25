## La sélection reste individuelle, même pour deux Mons de même espèce.
## Porter une pièce se fait dans l'inventaire, choisir des parents dans la Collection.
extends MarginContainer

signal selection_changee(uid: int)
signal modification
signal voir_inventaire(uid: int, place: String)

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
const Arbre := preload("res://scripts/interface/arbre_competences.gd")
const FicheDetaillee := preload("res://scripts/interface/fiche_detaillee.gd")
const TalentsVillage := preload("res://scripts/interface/talents_village.gd")
const LIGNES := 7
## Le grand portrait de la fiche détaillée.
const HAUTEUR_APERCU := 212.0
const HAUTEUR_LIGNE := 59
const INTERLIGNE := 2
## 1176 px de page moins les marges, la colonne des Mons et l'intervalle.
const LARGEUR_ENTETE := 1176 - 16 - 228 - 12

var partie: Partie
var uid := 0
var temoin := 0
var village: Village
var competences := Button.new()
var arbre: Arbre
var talents := Button.new()
var arbre_talents: TalentsVillage
var _portee := Label.new()
var service: Service
var propriete := Button.new()
var inventaire := Button.new()
var marche := Button.new()
var statut := Label.new()
var _usage := Label.new()
var _apercu := Portrait.new()
var _choix := OptionButton.new()
var _porter := Button.new()
var _selection := 0
var _cibles: Array[int] = []
var _ligne_aspect := HBoxContainer.new()
var _echange := Label.new()
var _local := Label.new()
var _conditions := Label.new()
var _commerce := PanelContainer.new()
var detaillee: FicheDetaillee
var _details := false
var _dernier_jouable := 0
var _erreur_lien := false
## Un bouton par place (tête, cou), sous l'aperçu des apparences.
var accessoires := {}
var _ligne_accessoires := HBoxContainer.new()
var _essai := Label.new()
## Accessoires essayés sans les avoir : {place: nom}. Cet écran seul les connaît, ni la partie ni Steam ni un ami.
var essais := {}

var _defilement := ScrollContainer.new()
var _liste := VBoxContainer.new()
var _boutons := {}
var _comparer := Button.new()
var _bandeau := PanelContainer.new()
var _page := Label.new()
var _entete := PanelContainer.new()
var _titre := Label.new()
var _detail := Label.new()
var _scores := HBoxContainer.new()
var _stats := {}


func _init(p: Partie) -> void:
	partie = p
	for bord: String in ["left", "top", "right", "bottom"]:
		add_theme_constant_override("margin_" + bord, 8)
	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 12)
	add_child(colonnes)
	var gauche := VBoxContainer.new()
	gauche.custom_minimum_size.x = 228
	gauche.add_theme_constant_override("separation", 6)
	colonnes.add_child(gauche)
	_defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_defilement.follow_focus = true
	# Conserver sept lignes complètes même quand Comparer ou Propriété disparaît.
	_defilement.get_v_scroll_bar().changed.connect(_montrer_selection, CONNECT_DEFERRED)
	_defilement.custom_minimum_size.y = LIGNES * HAUTEUR_LIGNE + (LIGNES - 1) * INTERLIGNE
	gauche.add_child(_defilement)
	_liste.size_flags_horizontal = SIZE_EXPAND_FILL
	_liste.add_theme_constant_override("separation", INTERLIGNE)
	_defilement.add_child(_liste)
	_comparer.pressed.connect(_comparer_avec)
	gauche.add_child(_comparer)
	propriete.pressed.connect(_action_propriete)
	propriete.add_theme_font_size_override("font_size", 12)
	gauche.add_child(propriete)
	for bouton: Button in [_comparer, propriete]:
		bouton.custom_minimum_size.y = 38
		bouton.add_theme_stylebox_override("normal", Style.dore())
	var droite := VBoxContainer.new()
	droite.size_flags_horizontal = SIZE_EXPAND_FILL
	droite.add_theme_constant_override("separation", 5)
	colonnes.add_child(droite)
	p.creature_ajoutee.connect(_nouveau_mon)
	village = Village.new(p)
	_construire_bandeau()
	droite.add_child(_bandeau)
	visibility_changed.connect(_sur_visibilite)
	village.size_flags_vertical = SIZE_EXPAND_FILL
	droite.add_child(village)
	village.modification.connect(_apres_action)
	village.marche_demande.connect(_ouvrir.bind(true))
	_entete.add_theme_stylebox_override("panel", Village.cuir(18, 7))
	droite.add_child(_entete)
	var fiche := HBoxContainer.new()
	fiche.add_theme_constant_override("separation", 16)
	_entete.add_child(fiche)
	var identite := VBoxContainer.new()
	identite.custom_minimum_size.x = 372
	identite.alignment = BoxContainer.ALIGNMENT_CENTER
	identite.add_theme_constant_override("separation", 1)
	fiche.add_child(identite)
	_titre.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	_titre.add_theme_color_override("font_color", Style.OR)
	_titre.add_theme_font_size_override("font_size", 16)
	identite.add_child(_titre)
	_detail.mouse_filter = MOUSE_FILTER_PASS
	_detail.add_theme_font_size_override("font_size", 13)
	_detail.add_theme_color_override("font_color", Style.CREME)
	identite.add_child(_detail)
	_scores.size_flags_horizontal = SIZE_EXPAND_FILL
	fiche.add_child(_scores)
	for cle: String in Partie.Caracteristiques.APTITUDES:
		var note := Label.new()
		note.mouse_filter = MOUSE_FILTER_PASS
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.size_flags_horizontal = SIZE_EXPAND_FILL
		note.add_theme_font_size_override("font_size", 13)
		note.add_theme_constant_override("line_spacing", 0)
		_scores.add_child(note)
		_stats[cle] = note
	_commerce.size_flags_vertical = SIZE_EXPAND_FILL
	droite.add_child(_commerce)
	_commerce.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var informations := VBoxContainer.new()
	informations.alignment = BoxContainer.ALIGNMENT_CENTER
	informations.add_theme_constant_override("separation", 6)
	detaillee = FicheDetaillee.new(p, _apercu, informations)
	detaillee.voir_inventaire.connect(voir_inventaire.emit)
	detaillee.voir_competences.connect(_ouvrir_competences)
	_commerce.add_child(detaillee)
	statut.add_theme_font_override("font", Style.fonte(800))
	_usage.add_theme_stylebox_override("normal", Style.boite(Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 12, 10, 5))
	for ligne: Label in [statut, _usage, _echange, _local, _conditions]:
		# Avant la première disposition, une largeur nulle réserverait une ligne par lettre.
		ligne.size.x = 440
		ligne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ligne.add_theme_font_size_override("font_size", 13)
		informations.add_child(ligne)
		if ligne == _usage:
			informations.add_child(_ligne_aspect)
	Style.bouton_secondaire(_choix, 13)
	_choix.size_flags_horizontal = SIZE_EXPAND_FILL
	_choix.clip_text = true
	_choix.item_selected.connect(_choisir_cible)
	_ligne_aspect.add_theme_constant_override("separation", 8)
	_ligne_aspect.add_child(_choix)
	_porter.custom_minimum_size = Vector2(170, 36)
	_porter.pressed.connect(_appliquer)
	Style.bouton_principal(_porter, 13)
	_ligne_aspect.add_child(_porter)
	_construire_accessoires(informations)
	var liens := HBoxContainer.new()
	liens.add_theme_constant_override("separation", 8)
	informations.add_child(liens)
	for bouton: Button in [inventaire, marche]:
		bouton.pressed.connect(_ouvrir.bind(bouton == marche))
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		bouton.custom_minimum_size.y = 34
		Style.bouton_secondaire(bouton, 13)
		liens.add_child(bouton)
	rafraichir()
	if uid != 0:
		_informations(partie.fiche(uid))


func _construire_accessoires(parent: VBoxContainer) -> void:
	_ligne_accessoires.name = "Accessoires"
	_ligne_accessoires.add_theme_constant_override("separation", 8)
	parent.add_child(_ligne_accessoires)
	for place: String in [Cosmetiques.TETE, Cosmetiques.COU]:
		var b := Button.new()
		b.name = "Accessoire_" + place
		b.toggle_mode = true
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		Style.bouton_secondaire(b, 12)
		for etat: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(etat, Style.boite(Style.BOUTON_CLAIR, Style.JAUNE, 4, 14, 8, 2))
		b.icon = Cosmetiques.image(Cosmetiques.de_place(place))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 36)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("line_spacing", 0)
		b.pressed.connect(_changer_accessoire.bind(place))
		_ligne_accessoires.add_child(b)
		accessoires[place] = b
	_essai.add_theme_font_size_override("font_size", 13)
	_essai.add_theme_stylebox_override("normal", Style.boite(Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 12, 10, 5))
	parent.add_child(_essai)


## Possédé, l'accessoire se porte et se retire. Sinon le clic ne fait que l'essayer sur ce portrait.
func _changer_accessoire(place: String) -> void:
	var nom := Cosmetiques.de_place(place)
	if not partie.steam.cosmetiques.possede(nom):
		if essais.has(place):
			essais.erase(place)
		else:
			essais[place] = nom
	elif partie.steam.cosmetiques.parure(uid).has(place):
		partie.steam.ranger(partie, nom, uid)
		modification.emit()
	else:
		partie.steam.accessoiriser(partie, nom, uid)
		modification.emit()
	rafraichir()


func _parure_montree(id: int) -> Dictionary:
	var parure := partie.steam.cosmetiques.parure(id).duplicate()
	parure.merge(essais, true)
	return parure


func _actualiser_accessoires(c: Dictionary) -> void:
	var visibles := not partie.steam.liee(c.uid)
	_ligne_accessoires.visible = visibles
	var possessions := partie.steam.cosmetiques
	for place: String in accessoires:
		var nom := Cosmetiques.de_place(place)
		var possede := possessions.possede(nom)
		if possede or not visibles:
			essais.erase(place)
		var porte: bool = possessions.parure(c.uid).has(place)
		var etat := Village.etat_accessoire(possede, porte, essais.has(place))
		if possede and not porte:
			var libre := possessions.exemplaires(nom).any(func(e: Dictionary) -> bool: return e.porteur == 0)
			if not libre:
				etat = Langues.texte("COSM_AILLEURS", [_nom(partie.trouver(possessions.exemplaires(nom)[0].porteur))])
		var b: Button = accessoires[place]
		b.text = "%s\n%s" % [Langues.texte(Cosmetiques.NOMS[nom]), etat]
		b.set_pressed_no_signal(porte or essais.has(place))
		b.tooltip_text = Langues.texte("COSM_AIDE")
		b.accessibility_name = b.text.replace("\n", " · ")
	_essai.visible = visibles and not essais.is_empty()
	_essai.text = Langues.texte("COSM_ESSAI")


func _construire_bandeau() -> void:
	_bandeau.add_theme_stylebox_override("panel", Village.cuir(24, 6))
	_bandeau.custom_minimum_size = Vector2(700, 56)
	_bandeau.size_flags_horizontal = SIZE_SHRINK_CENTER
	var ligne := HBoxContainer.new()
	_bandeau.add_child(ligne)
	_page.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	_page.add_theme_font_size_override("font_size", 29)
	_page.add_theme_color_override("font_color", Style.CREME)
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	ligne.add_child(_page)
	_portee.add_theme_color_override("font_color", Style.OR)
	_portee.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portee.add_theme_font_size_override("font_size", 15)
	_portee.size_flags_horizontal = SIZE_EXPAND_FILL
	ligne.add_child(_portee)
	talents.name = "Talents"
	talents.pressed.connect(_basculer_arbre.bind(true))
	competences.name = "Competences"
	competences.pressed.connect(_basculer_arbre)
	# Le libellé change sous la souris. Godot calcule alors la largeur avec les marges du survol.
	for etat: String in ["hover", "pressed"]:
		var survol := Style.theme().get_stylebox(etat, "Button").duplicate() as StyleBox
		survol.content_margin_left = 18
		survol.content_margin_right = 18
		competences.add_theme_stylebox_override(etat, survol)
		talents.add_theme_stylebox_override(etat, survol)
	for info: Button in [village.tout_auto, talents, competences]:
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		info.custom_minimum_size.y = 34
		info.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
		info.add_theme_font_size_override("font_size", 16)
		var fond := Style.dore().duplicate() as StyleBoxTexture
		fond.content_margin_left = 18
		fond.content_margin_right = 18
		info.add_theme_stylebox_override("normal", fond)
		ligne.add_child(info)


func montrer() -> void:
	_fermer_arbre()
	_details = false
	_erreur_lien = false
	essais.clear()
	if partie.trouver(uid).is_empty() and not partie.creatures.is_empty():
		_reprendre_jouable()
	_pages()


func _sur_visibilite() -> void:
	# Le guide masque le parent de la fiche sans quitter l'onglet.
	if not visible:
		_fermer_arbre()


func _fermer_arbre() -> void:
	if arbre != null:
		arbre.free()
		arbre = null
	if arbre_talents != null:
		arbre_talents.free()
		arbre_talents = null


func _basculer_arbre(pour_village := false) -> void:
	if arbre != null or arbre_talents != null:
		_fermer_arbre()
	elif pour_village:
		arbre_talents = TalentsVillage.new(partie)
		arbre_talents.modification.connect(_apres_action)
		_bandeau.add_sibling(arbre_talents)
	elif not partie.trouver(uid).is_empty():
		arbre = Arbre.new(partie)
		arbre.modification.connect(_apres_action)
		_bandeau.add_sibling(arbre)
	rafraichir()


func _pages() -> void:
	var mon := partie.trouver(uid)
	var bloque := mon.is_empty()
	if not bloque:
		_dernier_jouable = uid
	_commerce.visible = _details or bloque
	if _commerce.visible:
		_fermer_arbre()
	# La fiche détaillée porte déjà le nom, les potentiels et la tenue de l'en-tête.
	_entete.visible = arbre_talents == null and not _commerce.visible
	_comparer.visible = not _commerce.visible and _entete.visible
	village.visible = not _commerce.visible and arbre == null and arbre_talents == null
	_bandeau.visible = not _commerce.visible
	competences.visible = arbre_talents == null
	competences.text = Langues.texte("CARNET_RETOUR" if arbre != null else "COMP_MON")
	talents.visible = arbre == null
	talents.text = Langues.texte("CARNET_RETOUR" if arbre_talents != null else "TALENT_OUVRIR")
	_portee.visible = arbre_talents != null
	if arbre_talents != null:
		_page.text = Langues.texte("TALENT_TITRE")
		_portee.text = Langues.texte("TALENT_PORTEE")
		arbre_talents.actualiser()
	elif arbre != null:
		_page.text = Langues.texte("COMP_TITRE", [partie.competences.disponibles(mon)])
		arbre.actualiser(uid)
	else:
		_page.text = Langues.texte("ONGLET_VILLAGE")
	village.tout_auto.visible = village.visible
	propriete.text = Langues.texte("CARNET_RETOUR" if _commerce.visible else "STEAM_FICHE")


func _reprendre_jouable() -> void:
	choisir(_dernier_jouable if not partie.trouver(_dernier_jouable).is_empty() else partie.creatures[0].uid)


## Fermer la vue de détail sans quitter le Village ni perdre le Mon sélectionné.
func retour() -> bool:
	if arbre_talents != null:
		_basculer_arbre()
		talents.grab_focus.call_deferred()
	elif arbre != null:
		_basculer_arbre()
	elif _commerce.visible and not partie.creatures.is_empty():
		_details = false
		_erreur_lien = false
		if partie.trouver(uid).is_empty():
			_reprendre_jouable()
		else:
			rafraichir()
	else:
		return false
	return true


func _action_propriete() -> void:
	if _commerce.visible:
		retour()
	else:
		montrer_propriete()


func montrer_propriete() -> void:
	_details = not _details and not partie.trouver(uid).is_empty()
	essais.clear()
	_erreur_lien = false
	rafraichir()


func _ouvrir_competences() -> void:
	_details = false
	_fermer_arbre()
	_basculer_arbre()
	arbre.boutons[0].grab_focus.call_deferred()


func _ouvrir(vers_marche: bool) -> void:
	_erreur_lien = service == null or not service.ouvrir_page(vers_marche)
	rafraichir()


## Depuis un Mon on choisit une apparence, depuis une apparence on choisit le Mon.
## Un rafraîchissement du panneau ne doit pas annuler le choix en cours.
func _preparer_choix(c: Dictionary) -> void:
	var aspect := partie.steam.liee(uid)
	var cibles: Array[int] = []
	if partie.steam.fiable:
		for autre: Dictionary in (partie.creatures if aspect else partie.steam.fiches()):
			if autre.espece == c.espece:
				cibles.append(autre.uid)
	_ligne_aspect.visible = not cibles.is_empty()
	if _selection != uid or _cibles != cibles:
		_selection = uid
		_cibles = cibles
		_choix.clear()
		var actuel: int = c.porteur if aspect else partie.steam.portee(uid).get("uid", 0)
		for cible: int in _cibles:
			_choix.add_item("")
			if cible == actuel:
				_choix.select(_choix.item_count - 1)
	for i: int in _cibles.size():
		var autre := partie.fiche(_cibles[i])
		var libelle := _nom(autre) if aspect else "%s · %s" % [_type(autre), autre.objet_steam]
		_choix.set_item_text(i, libelle)
	if not cibles.is_empty():
		_choisir_cible(_choix.selected)


func _nouveau_mon(c: Dictionary, _origine: String) -> void:
	if _commerce.visible and c.espece == partie.fiche(uid).get("espece"):
		rafraichir()


## Le couple est toujours constitué d’une apparence (UID négatif) et d’un Mon (UID positif).
func _choisir_cible(index: int) -> void:
	var cible := _cibles[index]
	var aspect := partie.steam.fiche(uid if partie.steam.liee(uid) else cible)
	var mon := partie.trouver(cible if partie.steam.liee(uid) else uid)
	if aspect.is_empty() or mon.is_empty():
		return
	var porte: bool = aspect.porteur == mon.uid
	var action := "ASPECT_PORTER"
	if porte:
		action = "ASPECT_RETIRER"
	elif aspect.porteur != 0:
		action = "ASPECT_DEPLACER"
	elif not partie.steam.portee(mon.uid).is_empty():
		action = "ASPECT_REMPLACER"
	_porter.text = Langues.texte(action)
	var dessin := aspect.duplicate()
	dessin.stade = mon.stade
	dessin.accessoires = _parure_montree(mon.uid)
	Village.portrait(partie, _apercu, dessin, HAUTEUR_APERCU)
	_usage.text = Langues.texte("ASPECT_PORTE" if porte else "ASPECT_APERCU", [_nom(mon), _type(aspect)])


func _appliquer() -> void:
	if _choix.selected < 0:
		return
	var cible := _cibles[_choix.selected]
	var aspect := uid if partie.steam.liee(uid) else cible
	var porteur := cible if partie.steam.liee(uid) else uid
	if partie.steam.portee(porteur).get("uid") == aspect:
		if partie.steam.retirer(partie, porteur):
			modification.emit()
	elif partie.steam.porter(partie, aspect, porteur):
		modification.emit()


func _informations(c: Dictionary) -> void:
	var confirme := partie.steam.confirmee(c.uid)
	var lie := partie.steam.liee(c.uid)
	detaillee.montrer(c, _nom(c), _role(c))
	_actualiser_accessoires(c)
	var dessin := c.duplicate()
	if not lie:
		dessin.accessoires = _parure_montree(c.uid)
	Village.portrait(partie, _apercu, dessin, HAUTEUR_APERCU)
	_usage.visible = not lie or confirme
	_local.visible = confirme
	_conditions.visible = confirme or _erreur_lien
	if confirme:
		statut.text = Langues.texte("STEAM_CONFIRME", [c.objet_steam])
		_usage.text = Langues.texte("ASPECT_OBTENIR", [Langues.nom_espece(partie.especes[c.espece])])
	elif lie:
		statut.text = Langues.texte("STEAM_ATTENTE")
	else:
		statut.text = Langues.texte("STEAM_DEMO" if c.get("demo", false) else "STEAM_LOCAL")
		_usage.text = Langues.texte("ASPECT_LOCAL")
	_preparer_choix(c)
	_echange.visible = confirme or _ligne_aspect.visible
	_echange.text = Langues.texte("STEAM_TRANSFERT")
	_local.text = Langues.texte("STEAM_RESTE")
	_conditions.text = Langues.texte("STEAM_INDISPONIBLE" if _erreur_lien else "STEAM_CONDITIONS")
	inventaire.text = Langues.texte("STEAM_INVENTAIRE")
	marche.text = Langues.texte("STEAM_MARCHE")
	inventaire.visible = service != null and not service.lien_steam(false).is_empty()
	marche.visible = inventaire.visible and not service.lien_steam(true).is_empty()


func _apres_action() -> void:
	rafraichir()
	modification.emit()


func choisir(id: int) -> void:
	if partie.fiche(id).is_empty():
		return
	_erreur_lien = false
	essais.clear()
	uid = id
	rafraichir()
	selection_changee.emit(uid)
	_montrer_selection.call_deferred()


func _montrer_selection() -> void:
	if is_inside_tree() and is_instance_valid(_boutons.get(uid)):
		_defilement.ensure_control_visible(_boutons[uid])


func _comparer_avec() -> void:
	temoin = uid if temoin == 0 else 0
	rafraichir()


func _glisser(_point: Vector2, id: int) -> Variant:
	var c := partie.trouver(id)
	if not village.visible or c.is_empty():
		return null
	choisir(id)
	var apercu := Control.new()
	apercu.theme = Style.theme()
	var etiquette := Button.new()
	etiquette.text = _nom(c)
	apercu.add_child(etiquette)
	etiquette.position = Vector2(-etiquette.get_combined_minimum_size().x - 72, -18)
	_boutons[id].set_drag_preview(apercu)
	return id


func _tenue(c: Dictionary) -> String:
	var noms: PackedStringArray = []
	for id: int in c.equipements.values():
		if id != 0:
			noms.append(Objets.nom(partie.atelier.pieces[id]))
	return Langues.texte("ATELIER_SANS") if noms.is_empty() else ", ".join(noms)


func _type(c: Dictionary) -> String:
	return Langues.texte("SHINY_TYPE", [["I", "II", "III"][c.variante - 1]])


func _nom(c: Dictionary) -> String:
	if partie.steam.liee(c.uid):
		return "%s · %s" % [Langues.nom_espece(partie.especes[c.espece]), _type(c)]
	return "%s #%d" % [Langues.nom_espece(partie.especes[c.espece], c.stade), c.uid]


func _role(c: Dictionary) -> String:
	if partie.steam.liee(c.uid):
		return Langues.texte("STEAM_VERROU" if partie.steam.confirmee(c.uid) else "STEAM_DOUTE")
	if partie.reproduction.reserve(c.uid):
		return Langues.texte("ONGLET_NURSERIE")
	if partie.aventuriers.has(c.uid):
		return Langues.texte("ROLE_AVENTURE")
	var poste := Village.nom(c.poste) if c.poste != "" else Langues.texte("ROLE_RESERVE")
	return poste + (" · " + Langues.texte("ROLE_AUTO") if c.consigne == Partie.Village.AUTO else "")


func _ligne(c: Dictionary) -> Button:
	var bouton := Button.new()
	bouton.name = "Mon%d" % c.uid
	bouton.toggle_mode = true
	bouton.custom_minimum_size.y = HAUTEUR_LIGNE
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.add_theme_font_size_override("font_size", 14)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var boite := Style.boite(Style.CONTOUR, Style.OR, 1, 9, 5, 3)
		if etat != "normal":
			boite = Style.theme().get_stylebox(etat, "Button").duplicate()
		boite.content_margin_left = 56
		boite.content_margin_right = 5
		bouton.add_theme_stylebox_override(etat, boite)
	bouton.add_theme_color_override("font_color", Style.CREME)
	bouton.add_theme_color_override("font_focus_color", Style.CREME)
	bouton.add_theme_color_override("font_pressed_color", Style.CONTOUR)
	bouton.add_theme_color_override("font_hover_pressed_color", Style.CONTOUR)
	bouton.pressed.connect(choisir.bind(c.uid))
	bouton.set_drag_forwarding(_glisser.bind(c.uid), Callable(), Callable())
	var portrait := Portrait.new()
	portrait.name = "Portrait"
	portrait.process_mode = PROCESS_MODE_DISABLED
	portrait.position = Vector2(28, 51)
	bouton.add_child(portrait)
	_liste.add_child(bouton)
	return bouton


func _relire_liste() -> void:
	var presents := {}
	for c: Dictionary in partie.fiches():
		presents[c.uid] = true
		if not _boutons.has(c.uid):
			_boutons[c.uid] = _ligne(c)
		var bouton: Button = _boutons[c.uid]
		var portrait := bouton.get_node("Portrait") as Portrait
		Village.portrait(partie, portrait, c, 46)
		bouton.text = "%s\n%s" % [_nom(c), _role(c)]
		bouton.tooltip_text = c.objet_steam if partie.steam.liee(c.uid) else "%s · %s" % [
			_nom(c), Langues.texte("INFOBULLE_NIVEAU", [c.niveau])]
		bouton.set_pressed_no_signal(c.uid == uid)
	for id: int in _boutons.keys():
		if not presents.has(id):
			_boutons[id].queue_free()
			_boutons.erase(id)


func rafraichir() -> void:
	if partie.creatures.is_empty():
		return
	if partie.fiche(uid).is_empty():
		uid = partie.creatures[0].uid
		_details = false
		_erreur_lien = false
	_pages()
	_relire_liste()
	var c := partie.fiche(uid)
	if _commerce.visible:
		_informations(c)
	var lie := partie.steam.liee(uid)
	_scores.visible = not lie
	if lie:
		_titre.text = _nom(c)
		_detail.text = _role(c)
		for note: Label in _stats.values():
			note.text = ""
		return
	var autre := partie.trouver(temoin)
	if autre.is_empty():
		temoin = 0
	var comparer := _comparer.visible and temoin != 0
	_comparer.text = Langues.texte("FICHE_COMPARER") if temoin == 0 else Langues.texte("FICHE_FIN", [temoin])
	_comparer.tooltip_text = Langues.texte("FICHE_AIDE")
	var titre := Langues.texte("AVENTURE_BOSS", [_nom(c)]) if c.boss else _nom(c)
	_titre.text = "%s  ·  %s  ·  %s" % [titre, Langues.texte("FICHE_NIVEAU", [c.niveau]), _role(c)]
	var metier := partie.metier(c)
	var specialite := Langues.metier(metier)
	if c.boss:
		specialite += " +%d%%" % roundi(100 * float(partie.aventure.specialites.get(c.espece, 0)))
	_detail.text = "%s   ·   %s" % [specialite, _tenue(c)]
	var complement := ""
	var aspect := partie.steam.portee(c.uid)
	if not aspect.is_empty():
		complement = _type(aspect) + " · Steam"
	elif c.variante > 0:
		complement = _type(c) + " · " + Langues.texte("SHINY_DEMO" if c.get("demo", false) else "STEAM_SUR_PC")
	elif c.has("ascendance"):
		complement = Langues.texte("NUR_PARENTS", [c.ascendance.a.uid, c.ascendance.b.uid])
	_detail.tooltip_text = ""
	if c.get("vigoureuse", false):
		complement = Langues.texte("SAUVAGE_VIGOUREUSE") + ("" if complement.is_empty() else " · " + complement)
		_detail.tooltip_text = Langues.texte("SAUVAGE_VIGOUREUSE_AIDE", [int(partie.reglages.sauvages.vigoureuse.potentiel_min)])
	# Avec trois noms et numéros longs, partager les deux lignes pour laisser
	# la largeur des cinq valeurs et de leurs écarts, même au niveau maximal.
	var police := _detail.get_theme_font("font")
	if not complement.is_empty():
		var complet := _detail.text + "   ·   " + complement
		if comparer and police.get_string_size(complet, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 470:
			_titre.text += "  ·  " + complement
		else:
			_detail.text = complet
	var largeur := _titre.get_theme_font("font").get_string_size(_titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_titre.add_theme_font_size_override("font_size", 14 if largeur > 400 else 16)
	var longueur := police.get_string_size(_detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_detail.add_theme_font_size_override("font_size", 12 if longueur > 470 and comparer else 13)
	var valeurs := partie.stats(c)
	var reference := partie.stats(autre) if comparer else {}
	for cle: String in _stats:
		var note: Label = _stats[cle]
		note.add_theme_font_size_override("font_size", 13)
		note.tooltip_text = Langues.texte("FICHE_POTENTIEL", [c.potentiel[cle]])
		if c.has("ascendance"):
			var parent: Dictionary = c.ascendance[c.ascendance.sources[cle]]
			note.tooltip_text += "\n" + Langues.texte("NUR_ORIGINE", [parent.uid, parent.potentiel[cle], c.ascendance.gain])
		var ecart: float = valeurs[cle] - float(reference.get(cle, valeurs[cle]))
		var valeur := Langues.nombre(float(valeurs[cle]), 1)
		if comparer:
			valeur += " %+.1f" % ecart
		note.text = "%s\n%s" % [Village.nom(cle), valeur]
		note.add_theme_color_override("font_color", Style.CREME if is_zero_approx(ecart) else
			(Style.VERT.lightened(0.4) if ecart > 0 else Style.ROSE.lightened(0.55)))
	if comparer and _entete.get_combined_minimum_size().x > LARGEUR_ENTETE:
		_titre.text = _titre.text.replace("  ·  ", " · ")
		_detail.text = _detail.text.replace("   ·   ", " · ")
		for note: Label in _stats.values():
			note.add_theme_font_size_override("font_size", 12)
	if village.visible:
		village.actualiser(uid)
		village.paysage.marche.visible = service != null and not service.lien_steam(true).is_empty() \
			and not partie.steam.cosmetiques.possede(Cosmetiques.de_place(Cosmetiques.COUVEUSE))
