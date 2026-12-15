## La sélection reste individuelle, même pour deux Mons de même espèce.
## Le village et l'atelier partagent le même sélecteur et la même comparaison.
extends MarginContainer

signal selection_changee(uid: int)
signal modification

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Atelier := preload("res://scripts/interface/atelier.gd")
const Nurserie := preload("res://scripts/interface/nurserie.gd")
const Arbre := preload("res://scripts/interface/arbre_competences.gd")
const LIGNES := 7
const HAUTEUR_LIGNE := 59
const INTERLIGNE := 2
## 1176 px de page moins les marges, la colonne des Mons et l'intervalle.
const LARGEUR_ENTETE := 1176 - 16 - 228 - 12

var partie: Partie
var uid := 0
var temoin := 0
var village: Village
var atelier: Atelier
var retour_equipe := Button.new()
var nurserie: Nurserie
var competences := Button.new()
var arbre: Arbre
var service: Service
var propriete := Button.new()
var inventaire := Button.new()
var marche := Button.new()
var statut := Label.new()
var garanties := Label.new()
var _echange := Label.new()
var _local := Label.new()
var _conditions := Label.new()
var _commerce := PanelContainer.new()
var _details := false
var _dernier_jouable := 0
var _erreur_lien := false
var _fabrication := false
var _elevage := false

var _defilement := ScrollContainer.new()
var _liste := VBoxContainer.new()
var _boutons := {}
var _comparer := Button.new()
var _bandeau := PanelContainer.new()
var _page := Label.new()
var _entete := PanelContainer.new()
var _titre := Label.new()
var _detail := Label.new()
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
	village = Village.new(p)
	atelier = Atelier.new(p)
	atelier.actualisation_demandee.connect(rafraichir)
	nurserie = Nurserie.new(p)
	_construire_bandeau()
	droite.add_child(_bandeau)
	visibility_changed.connect(_sur_visibilite)
	for page: Control in [village, atelier, nurserie]:
		page.size_flags_vertical = SIZE_EXPAND_FILL
		droite.add_child(page)
		page.connect("modification", _apres_action)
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
	_detail.add_theme_font_size_override("font_size", 13)
	_detail.add_theme_color_override("font_color", Style.CREME)
	identite.add_child(_detail)
	var scores := HBoxContainer.new()
	scores.size_flags_horizontal = SIZE_EXPAND_FILL
	fiche.add_child(scores)
	for cle: String in Partie.Caracteristiques.APTITUDES:
		var note := Label.new()
		note.mouse_filter = MOUSE_FILTER_PASS
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.size_flags_horizontal = SIZE_EXPAND_FILL
		note.add_theme_font_size_override("font_size", 13)
		note.add_theme_constant_override("line_spacing", 0)
		scores.add_child(note)
		_stats[cle] = note
	droite.add_child(_commerce)
	var informations := VBoxContainer.new()
	informations.add_theme_constant_override("separation", 6)
	_commerce.add_child(informations)
	statut.add_theme_font_override("font", Style.gras(Style.theme().default_font))
	garanties.add_theme_stylebox_override("normal", Style.boite(Style.PECHE, Style.ORANGE, 1, 8, 8, 4))
	for ligne: Label in [statut, garanties, _echange, _local, _conditions]:
		ligne.add_theme_font_size_override("font_size", 13)
		informations.add_child(ligne)
	var liens := HBoxContainer.new()
	informations.add_child(liens)
	for bouton: Button in [inventaire, marche]:
		bouton.pressed.connect(_ouvrir.bind(bouton == marche))
		liens.add_child(bouton)
	nurserie.actualiser(uid)
	nurserie.hide()
	rafraichir()
	if uid != 0:
		atelier.actualiser(uid)
		_informations(partie.fiche(uid))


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
	retour_equipe.hide()
	ligne.add_child(retour_equipe)
	ligne.add_child(_page)
	competences.name = "Competences"
	competences.pressed.connect(_basculer_arbre)
	# Le libellé change sous la souris. Godot calcule alors la largeur avec les marges du survol.
	for etat: String in ["hover", "pressed"]:
		var survol := Style.theme().get_stylebox(etat, "Button").duplicate() as StyleBox
		survol.content_margin_left = 18
		survol.content_margin_right = 18
		competences.add_theme_stylebox_override(etat, survol)
	for info: Control in [village.tout_auto, atelier.file, nurserie.parents, competences]:
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		info.custom_minimum_size.y = 34
		info.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
		info.add_theme_font_size_override("font_size", 16)
		var fond := Style.dore().duplicate() as StyleBoxTexture
		fond.content_margin_left = 18
		fond.content_margin_right = 18
		info.add_theme_stylebox_override("normal", fond)
		if info is Label:
			info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ligne.add_child(info)


func montrer(fabrication: bool, elevage: bool = false) -> void:
	_fermer_arbre()
	_fabrication = fabrication
	_elevage = elevage
	_details = false
	_erreur_lien = false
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


func _basculer_arbre() -> void:
	if arbre != null:
		_fermer_arbre()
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
	nurserie.visible = _elevage and not _commerce.visible
	_entete.visible = not nurserie.visible
	_comparer.visible = not nurserie.visible and not _commerce.visible
	atelier.visible = _fabrication and not _commerce.visible and arbre == null
	village.visible = not _fabrication and not _elevage and not _commerce.visible and arbre == null
	_bandeau.visible = not _commerce.visible
	competences.visible = not _elevage and not _commerce.visible
	competences.text = Langues.texte("CARNET_RETOUR" if arbre != null else "COMP_OUVRIR")
	if arbre != null:
		_page.text = Langues.texte("COMP_TITRE", [partie.competences.disponibles(mon)])
		arbre.actualiser(uid)
	else:
		_page.text = Langues.texte("ONGLET_NURSERIE" if _elevage else ("ONGLET_ATELIER" if _fabrication else "ONGLET_VILLAGE"))
	village.tout_auto.visible = village.visible
	atelier.file.visible = atelier.visible
	retour_equipe.text = Langues.texte("TENUE_RETOUR")
	nurserie.parents.visible = nurserie.visible
	propriete.text = Langues.texte("CARNET_RETOUR" if _commerce.visible else "STEAM_FICHE")


func _reprendre_jouable() -> void:
	choisir(_dernier_jouable if not partie.trouver(_dernier_jouable).is_empty() else partie.creatures[0].uid)


## Un achat en attente est consultable mais ne peut pas être affecté ou équipé.
func retour() -> bool:
	if arbre != null:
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
	_erreur_lien = false
	rafraichir()


func actualiser_propriete() -> void:
	if partie.fiche(nurserie.a).is_empty():
		nurserie.a = 0
	if partie.fiche(nurserie.b).is_empty():
		nurserie.b = 0
	rafraichir()


func _ouvrir(vers_marche: bool) -> void:
	_erreur_lien = service == null or not service.ouvrir_page(vers_marche)
	rafraichir()


func _informations(c: Dictionary) -> void:
	var confirme := partie.steam.confirmee(c.uid)
	var lie := partie.steam.liee(c.uid)
	var jouable := not partie.trouver(c.uid).is_empty()
	garanties.visible = not lie or confirme
	_echange.visible = confirme
	_local.visible = confirme
	_conditions.visible = confirme or _erreur_lien
	if confirme:
		var etat := Langues.texte("STEAM_JOUABLE" if jouable else "STEAM_BOSS")
		statut.text = Langues.texte("STEAM_CONFIRME", [c.objet_steam]) + "\n" + etat
	elif lie:
		statut.text = Langues.texte("STEAM_ATTENTE")
	else:
		statut.text = Langues.texte("STEAM_DEMO" if c.get("demo", false) else "STEAM_LOCAL")
	garanties.text = Langues.texte("STEAM_SANS_GARANTIE")
	if confirme or c.get("demo", false):
		var metier := partie.metier(c)
		garanties.text = Langues.texte("STEAM_GARANTIES", [Village.nom("combat"), c.potentiel.combat,
			Village.nom(metier), c.potentiel[metier]])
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


func _nom(c: Dictionary) -> String:
	return "%s #%d" % [Langues.nom_espece(partie.especes[c.espece], c.stade), c.uid]


func _role(c: Dictionary) -> String:
	if partie.steam.liee(c.uid) and partie.trouver(c.uid).is_empty():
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
		bouton.tooltip_text = "%s · %s" % [_nom(c), Langues.texte("INFOBULLE_NIVEAU", [c.niveau])]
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
	if nurserie.visible:
		nurserie.actualiser(uid)
		return
	var c := partie.fiche(uid)
	if _commerce.visible:
		_informations(c)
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
	_detail.text = "%s   ·   %s" % [specialite, atelier.objet_porte(c)]
	var complement := ""
	if atelier.visible:
		complement = Langues.texte("FICHE_PARCOURS", [village.temps(partie.duree_parcours())])
	elif c.variante > 0:
		complement = Langues.texte("SHINY_TYPE", [["I", "II", "III"][c.variante - 1]])
		if not partie.steam.liee(c.uid):
			complement += " · " + Langues.texte("SHINY_DEMO" if c.get("demo", false) else "STEAM_SUR_PC")
	elif c.has("ascendance"):
		complement = Langues.texte("NUR_PARENTS", [c.ascendance.a.uid, c.ascendance.b.uid])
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
		var valeur := "%.1f" % float(valeurs[cle])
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
	if atelier.visible:
		atelier.actualiser(uid)
