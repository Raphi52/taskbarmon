## L'interface du joueur sur la bande (AGENTS.md : aucun clic obligatoire, un clic aide).
##
## Un bouton rond (une patte) au bout droit de la bande ouvre et ferme un petit panneau posé AU-DESSUS de la bande
## (scripts/interface/panneau.gd : collection, ressources, réglages) ; une infobulle suit la créature survolée
## (scripts/interface/infobulle.gd : nom, niveau, métier). Panneau et infobulle sont des fenêtres à part : la région
## de la bande (scripts/bande.gd) suit le contour de la patte ; hors du panneau, les clics vont
## aux fenêtres de dessous. La fenêtre du panneau n'existe que tant qu'il est ouvert.
## Réglages et collection s'écrivent à côté de la partie (rien en mode démo).
extends Node2D

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Style := preload("res://scripts/interface/style.gd")
const RevelationRare := preload("res://scripts/interface/revelation_rare.gd")
const PageSucces := preload("res://scripts/interface/succes.gd")
const Apparition := preload("res://scripts/interface/apparition.gd")
const Infobulle := preload("res://scripts/interface/infobulle.gd")
const Sons := preload("res://scripts/interface/sons.gd")
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")

const RAYON_BOUTON := 15.0
## Demi-largeur réservée au bouton et à sa marge pour aligner le panneau.
const DEMI_ZONE_BOUTON := 22.0
## Centre du bouton : à RETRAIT_BOUTON du bord droit de la bande, HAUT_BOUTON sous son haut.
const RETRAIT_BOUTON := 30.0
const HAUT_BOUTON := 34.0
## Écart entre la bande et le panneau ou l'infobulle (pixels).
const ECART := 6
## Cadence basse au repos (< 1 % CPU, project.godot), fluide à 60 FPS dès que le grand panneau s'ouvre.
const FPS_REPOS := 15
const FPS_PANNEAU := 60

@export var chemin_jeu: NodePath = ^"../Jeu"
@export var chemin_creatures: NodePath = ^"../Creatures"

var reglages: Reglages = Reglages.new()
var collection: Collection
var demarrage: DemarrageWindows = DemarrageWindows.new()
@onready var _sons := Sons.new()

var _jeu: Jeu = null
var _creatures: Node2D = null
var _largeur: float = 0.0
var _compacte := false
var _y := 0.0
var _geste := 0 # -1 déplacement, 1 largeur
var _depart := Rect2i()
var _souris := 0
var _largeur_avant_geste := 0
var _largeur_manuelle_avant_geste := false
var _decalage_avant_geste := 0
var _chemin_reglages: String = ""
var _fenetre_panneau: Window = null
var _panneau: Panneau = null
var _decouvertes: Array[RevelationRare.Decouverte] = []
## Les découvertes qui attendent leur scène au-dessus de la bande, et la fenêtre de celle en cours.
var _a_montrer: Array[RevelationRare.Decouverte] = []
var _fenetre_apparition: Window = null
## La fenêtre est détruite à chaque fermeture. Seule la destination non lancée
## attend dans la bande, le groupe est toujours relu depuis la partie.
var _carte_en_attente := -1
var _retour_a_lire := false
var _fenetre_infobulle: Window = null
var _infobulle: Infobulle = null
## Créature sous la souris (null : aucune).
var _survolee: CreatureJeu = null
var _point_survol := Vector2(-1, -1)
## Niveau de la dernière sauvage annoncée par la partie (une sauvage sur la bande n'a pas de fiche dans l'équipe).
var _niveau_sauvage: int = 1
var _stocks_objectif: Dictionary[String, float] = {}
var _rangs_atelier: Dictionary = {}
var _coups_sonores: Dictionary = {}
var _derniere_recolte_aventure: int = 0


func _ready() -> void:
	add_to_group(Bande.GROUPE_ZONES)
	_jeu = get_node_or_null(chemin_jeu) as Jeu
	_creatures = get_node_or_null(chemin_creatures) as Node2D
	var bande: Node = get_parent()
	if bande != null and bande.has_signal("place_changee"):
		bande.connect("place_changee", _sur_place_changee)
	_largeur = get_viewport_rect().size.x
	# Panneau et infobulle : de vraies fenêtres, au-dessus de la bande. Sans écran (banc de tests), le moteur n'en a
	# pas : elles restent alors dans la fenêtre de la bande.
	if DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
		get_tree().root.gui_embed_subwindows = false
	Langues.charger_traductions()
	var demo: bool = _jeu != null and _jeu.demo
	var dossier: String = _jeu.chemin_sauvegarde.get_base_dir() if _jeu != null else "user://"
	_chemin_reglages = "" if demo else dossier.path_join(Reglages.FICHIER)
	var lancement_normal: bool = not demo and not bool(ProjectSettings.get_setting("taskbar_mon/sans_steam", false)) \
		and DisplayServer.get_name() != "headless"
	reglages.charger(_chemin_reglages, lancement_normal)
	reglages.appliquer()
	_sons.name = "Sons"
	add_child(_sons)
	_sons.regler(reglages.son, false, reglages.volume_son)
	if _creatures != null:
		_creatures.child_entered_tree.connect(_suivre_creature_son)
		for enfant: Node in _creatures.get_children():
			_suivre_creature_son(enfant)
	if _jeu != null and _jeu.partie != null:
		_jeu.partie.creature_ajoutee.connect(_sons.arrivee)
		_jeu.partie.evolution.connect(_sons.jouer.bind("evolution").unbind(1))
		_jeu.partie.speciale_declenchee.connect(_sons.jouer.bind("speciale").unbind(1))
		_jeu.etat_sauvegarde_change.connect(_signaler_sauvegarde)
		if _jeu.partie.version_future:
			_chemin_reglages = ""
		_retour_a_lire = not _jeu.bilan_retour.is_empty()
		collection = _jeu.collection
		collection.relire("" if _chemin_reglages.is_empty() else dossier.path_join(Collection.FICHIER))
		# Consulter le carnet avant qu'il n'inscrive la nouvelle espèce.
		_jeu.partie.creature_ajoutee.connect(_naissance)
		_jeu.affichage.rare_revelee.connect(_annoncer)
		_jeu.affichage.amelioration_demandee.connect(_payer_objectif)
		_jeu.partie.propriete_changee.connect(_verifier_compte.unbind(1))
		collection.suivre(_jeu.partie)
		# Les découvertes du profil viennent d'être relues : une seule annonce avec celles de la partie.
		_jeu.partie.relever_succes()
		_jeu.partie.succes_gagnes.connect(queue_redraw)
		collection.etat_sauvegarde_change.connect(_signaler_sauvegarde)
		if _jeu.partie.version_future or _jeu.echec_sauvegarde:
			_signaler_sauvegarde.call_deferred()
		_jeu.partie.sauvage_apparue.connect(_sur_sauvage_apparue)
		_jeu.partie.niveau_gagne.connect(_sur_niveau_gagne)
		_memoriser_etat_sons()
	_appliquer_bande_masquee()
	_actualiser_objectif()


func _exit_tree() -> void:
	if panneau_ouvert() or _fenetre_apparition != null:
		Engine.max_fps = FPS_REPOS


func _actualiser_objectif() -> void:
	if _jeu == null or _jeu.partie == null:
		return
	var p := _jeu.partie
	var id := Panneau.Expedition.objectif(p, reglages.objectif)
	var offre := p.besoin_amelioration(id)
	var nom := Panneau.Expedition.Village.nom(id)
	_jeu.affichage.unite_objectif = ""
	_jeu.affichage.besoin_objectif.clear()
	_jeu.affichage.objectif_pret = not offre.is_empty() and p.peut_payer(offre.cout)
	_stocks_objectif.clear()
	if offre.is_empty():
		_jeu.affichage.objectif = nom + " · " + Langues.texte("VILLAGE_MAX")
	else:
		for res: String in offre.cout:
			_stocks_objectif[res] = p.ressources[res]
		var etat := Langues.texte("EXP_PRET")
		if not p.peut_payer(offre.cout):
			var res: String = offre.ressource
			etat = "%d/%d" % [offre.stock, offre.cout[res]]
			# Quand un reçu prend la place de l'unité facultative, le bâtiment
			# seul ne permet pas de deviner la ressource secondaire.
			if offre.cout.size() > 1:
				var unite := Langues.ressource(res)
				var suite := "…" if Langues.manques(offre.cout, p.ressources).size() > 1 else ""
				var manque := "−" + Langues.serrer(Panneau.Expedition._quantite(offre.manque, true))
				var rapport := etat
				etat += " " + unite + suite
				_jeu.affichage.besoin_objectif = PackedStringArray([
					etat, rapport + unite + suite, manque + " " + unite + suite, manque + unite.left(3) + suite
				])
			else:
				_jeu.affichage.unite_objectif = Langues.ressource(res)
		_jeu.affichage.objectif = "%s → %d · %s" % [nom, p.village.niveaux[id] + 1, etat]
	_jeu.affichage.queue_redraw()


## Le titre « Mine → 2 · Prêt » de la bande : un clic paie, comme le bouton du village.
func _payer_objectif() -> void:
	var p := _jeu.partie
	if p.ameliorer(Panneau.Expedition.objectif(p, reglages.objectif)):
		_sons.jouer("clic")
		_actualiser_objectif()


func _stock_objectif_change() -> bool:
	for res: String in _stocks_objectif:
		if _jeu.partie.ressources[res] != _stocks_objectif[res]:
			return true
	return false


func _process(_delta: float) -> void:
	# Le reçu et le stock changent sur la même image, même entre deux
	# rafraîchissements du panneau. Seuls les stocks du prix sont comparés.
	if _stock_objectif_change():
		_actualiser_objectif()
		if _panneau != null and _panneau.expedition.visible:
			_panneau.expedition.actualiser()
	_verifier_evenements_sonores()
	# Bande sortie de l'écran (une application en plein écran) : panneau et infobulle s'en vont avec elle.
	if get_parent()._masquee or get_window().position == Bande.POSITION_MASQUEE:
		fermer_panneau()
		_couper_apparitions()
		survoler(Vector2(-1.0, -1.0))
	elif _point_survol.x >= 0:
		# La souris peut rester immobile pendant que les Mons se déplacent.
		survoler(_point_survol)


func _unhandled_input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if get_parent()._masquee or clic == null or not clic.pressed:
		return
	if not sur_le_bouton(clic.position):
		if clic.button_index == MOUSE_BUTTON_RIGHT:
			_montrer_competences(creature_sous(clic.position))
		return
	if clic.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_sons.jouer("clic")
		basculer_panneau()
		if panneau_ouvert() and not _decouvertes.is_empty():
			_panneau.revelation_lue.connect(_acquitter)
			_panneau.reveler(_decouvertes.front())
	elif clic.button_index == MOUSE_BUTTON_RIGHT and not reglages.bande_masquee and _jeu != null and _jeu.croisement != null:
		get_viewport().set_input_as_handled()
		_jeu.croisement.montrer_classement()


## Un clic droit sur un Mon de la bande ouvre le panneau sur ses compétences. Le clic gauche reste la caresse.
func _montrer_competences(mon: CreatureJeu) -> void:
	if mon == null or mon.sauvage or _jeu.partie.trouver(mon.uid).is_empty():
		return
	get_viewport().set_input_as_handled()
	ouvrir_panneau()
	if panneau_ouvert():
		_sons.jouer("clic")
		_panneau.ouvrir_fiche(mon.uid, true)


func _naissance(mon: Dictionary, origine: String) -> void:
	if origine in ["eclosion", "reproduction"] and not collection.est_obtenue(mon.espece):
		if _jeu.eclosion_en_attente(mon.uid):
			# Le carnet enregistre la naissance tout de suite. Seule la toute
			# première annonce attend le résultat, pour ne jamais en montrer deux.
			_jeu.eclosion_resolue.connect(_premiere_eclosion.bind(mon), CONNECT_ONE_SHOT)
			return
		_annoncer(mon.espece, mon.variante, _jeu.demo, mon.uid, "")


func _premiere_eclosion(rare: bool, mon: Dictionary) -> void:
	if not rare and is_same(_jeu.partie.trouver(mon.uid), mon):
		_annoncer(mon.espece, 0, false, mon.uid, "")


func _annoncer(espece: String, variante: int, demo: bool, uid: int, objet: String) -> void:
	var nouvelle := RevelationRare.Decouverte.new()
	nouvelle.espece = espece
	nouvelle.variante = variante
	nouvelle.demo = demo
	nouvelle.uid = uid
	nouvelle.objet = objet
	nouvelle.compte = _jeu.partie.steam.compte
	_decouvertes.append(nouvelle)
	_a_montrer.append(nouvelle)
	# Après l'image en cours : la bande a posé son portrait, et une rafale de découvertes n'ouvre qu'une fenêtre.
	_montrer_apparition.call_deferred()
	if variante > 0:
		_sons.jouer("rare")
	queue_redraw()


## La découverte surgit en grand au-dessus de la bande, puis s'efface seule. Elle ne prend ni le focus ni les clics, et
## reste ensuite à lire sous la patte. Panneau ouvert ou bande cachée : seulement sous la patte.
func _montrer_apparition() -> void:
	if panneau_ouvert() or reglages.bande_masquee or get_parent()._masquee:
		_couper_apparitions()
		return
	if _fenetre_apparition != null or _a_montrer.is_empty():
		return
	var scene: Apparition = _a_montrer.pop_front().scene(_jeu.partie)
	_fenetre_apparition = Window.new()
	_fenetre_apparition.name = "FenetreApparition"
	_regler_fenetre(_fenetre_apparition)
	_fenetre_apparition.unfocusable = true
	_fenetre_apparition.mouse_passthrough = true
	# Même grossissement que la bande sur un écran agrandi par Windows.
	_fenetre_apparition.size = Vector2i(Apparition.TAILLE * _pixels(100) / 100.0)
	_fenetre_apparition.content_scale_size = Vector2i(Apparition.TAILLE)
	_fenetre_apparition.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	_fenetre_apparition.add_child(scene)
	add_child(_fenetre_apparition)
	var portrait := _jeu.affichage.revelation
	var x := portrait.global_position.x if portrait.is_visible_in_tree() else _largeur * 0.5
	_fenetre_apparition.position = _hors_de_la_bande(_pixels(x) - floori(_fenetre_apparition.size.x / 2.0), _fenetre_apparition.size)
	_fenetre_apparition.show()
	Engine.max_fps = FPS_PANNEAU
	scene.finie.connect(func() -> void:
		_fermer_apparition()
		_montrer_apparition())


func _fermer_apparition() -> void:
	if _fenetre_apparition == null:
		return
	_fenetre_apparition.hide()
	_fenetre_apparition.queue_free()
	_fenetre_apparition = null
	if not panneau_ouvert():
		Engine.max_fps = FPS_REPOS


func _couper_apparitions() -> void:
	_a_montrer.clear()
	_fermer_apparition()


func _verifier_compte() -> void:
	for annonce: RevelationRare.Decouverte in _decouvertes.duplicate():
		if annonce.objet != "" and annonce.compte != _jeu.partie.steam.compte:
			if annonce == _decouvertes.front() and panneau_ouvert() and _panneau.revelation != null:
				fermer_panneau()
			_decouvertes.erase(annonce)
			_a_montrer.erase(annonce)
			queue_redraw()


func _acquitter(uid: int) -> void:
	_decouvertes.pop_front()
	queue_redraw()
	if uid != 0:
		_panneau.ouvrir_fiche(uid)
	elif not _decouvertes.is_empty():
		_panneau.reveler(_decouvertes.front())
	else:
		fermer_panneau()


func _echelle_decalee() -> bool:
	var bande: Node = get_parent()
	return bande != null and bande.has_method("echelle_est_decalee") and bool(bande.call("echelle_est_decalee"))


func annuler_geste(enregistrer := true) -> void:
	if _geste != 0:
		_geste = 0
		if not enregistrer or _echelle_decalee():
			reglages.largeur = _largeur_avant_geste
			reglages.largeur_manuelle = _largeur_manuelle_avant_geste
			reglages.decalage = _decalage_avant_geste
		else:
			reglages.enregistrer(_chemin_reglages)
	survoler(Vector2(-1, -1))


func _input(evenement: InputEvent) -> void:
	if get_parent()._masquee:
		return
	var mouvement := evenement as InputEventMouseMotion
	if mouvement != null:
		if _geste != 0:
			_glisser(mouvement.position)
			get_viewport().set_input_as_handled()
		elif not panneau_ouvert():
			survoler(mouvement.position)
		return
	var clic := evenement as InputEventMouseButton
	if clic == null or reglages.bande_masquee:
		return
	# Le libellé sous la patte a sa propre destination, dans les deux formats.
	if clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and _cadre_equipe().has_point(clic.position):
		get_viewport().set_input_as_handled()
		_sons.jouer("clic")
		if panneau_ouvert() and _panneau.mon_equipe.visible:
			fermer_panneau()
		else:
			ouvrir_panneau()
			if panneau_ouvert():
				_panneau.montrer_onglet(Panneau.Onglet.EQUIPE)
		return
	if not _compacte:
		return
	if clic.button_index == MOUSE_BUTTON_LEFT:
		if not clic.pressed and _geste != 0:
			annuler_geste()
			get_viewport().set_input_as_handled()
		elif clic.pressed:
			if _echelle_decalee():
				return
			for droite: bool in [false, true]:
				if Bande.cadre_poignee(_largeur, droite, _y).has_point(clic.position):
					annuler_geste()
					_geste = 1 if droite else -1
					_depart = Rect2i(get_window().position, get_window().size)
					_souris = _depart.position.x + _pixels(clic.position.x)
					_largeur_avant_geste = reglages.largeur
					_largeur_manuelle_avant_geste = reglages.largeur_manuelle
					_decalage_avant_geste = reglages.decalage
					get_viewport().set_input_as_handled()
					return
	elif clic.pressed and clic.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		reglages.vue = "village" if reglages.vue == "aventure" else "aventure"
		_sur_reglage_change("vue")


func _pixels(x: float) -> int:
	return roundi(x * get_window().size.x / maxf(1, _largeur))


func _glisser(point: Vector2) -> void:
	if _echelle_decalee():
		annuler_geste(false)
		return
	var utile := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	var delta := get_window().position.x + _pixels(point.x) - _souris
	var x := _depart.position.x - utile.position.x
	var lignes := 2 if reglages.vue == "deux" else 1
	var facteur := maxf(1.0, float(_depart.size.y) / float(Bande.LIGNE * lignes))
	var largeur_phys := _depart.size.x
	if _geste == 1:
		var largeur_min_phys := roundi(Reglages.LARGEUR_MIN * facteur)
		largeur_phys = clampi(_depart.size.x + delta, largeur_min_phys, maxi(largeur_min_phys, utile.size.x - x))
		reglages.largeur = maxi(Reglages.LARGEUR_MIN, roundi(float(largeur_phys) / facteur))
	else:
		x += delta
	reglages.decalage = clampi(x, 0, maxi(0, utile.size.x - largeur_phys))
	get_parent().replacer()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_TRANSLATION_CHANGED:
		_actualiser_objectif()
		queue_redraw()
	if quoi == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _geste != 0:
		annuler_geste()
	if quoi == NOTIFICATION_WM_MOUSE_EXIT:
		survoler(Vector2(-1.0, -1.0))


# --- Le bouton ---------------------------------------------------------------------------------------------------

func centre_du_bouton() -> Vector2:
	if _compacte:
		return Vector2(_largeur - 33.0, _y + 24.0)
	return Vector2(_largeur - RETRAIT_BOUTON, HAUT_BOUTON)


## En compact, le décor des rangées et les contrôles ne dépendent pas du mouvement des Mons.
## En grand format, le jeu et les créatures déclarent séparément leurs intervalles mobiles.
func intervalles_clic() -> Array[Bande.ZoneArrondie]:
	var zones: Array[Bande.ZoneArrondie] = []
	if _compacte and not reglages.bande_masquee:
		zones.append(Bande.ZoneArrondie.new(Bande.cadre_jeu(_largeur), 9))
		if _y > 0:
			zones.append(Bande.ZoneArrondie.new(Bande.cadre_jeu(_largeur, _y), 9))
		for droite: bool in [true, false]:
			zones.append(Bande.ZoneArrondie.new(Bande.cadre_poignee(_largeur, droite, _y), 5))
	var rayon := RAYON_BOUTON + 2.0
	# Deux contours superposés se soustrairaient dans le polygone Windows.
	# Une seule enveloppe avant que la bande mesure les pixels du premier dessin.
	var patte := Rect2(centre_du_bouton(), Vector2.ZERO).grow(rayon)
	if not reglages.bande_masquee:
		patte = patte.merge(_cadre_equipe())
		rayon = 6.0
	zones.append(Bande.ZoneArrondie.new(patte, rayon))
	return zones


func _cadre_equipe() -> Rect2:
	var c := centre_du_bouton()
	return Rect2(c.x - 18, c.y + 5, 36, 14) if _compacte else Rect2(c.x - 25, c.y + 14, 50, 15)


func sur_le_bouton(point: Vector2) -> bool:
	return point.distance_to(centre_du_bouton()) <= RAYON_BOUTON + 2.0 \
		or (not reglages.bande_masquee and _cadre_equipe().has_point(point))


func _draw() -> void:
	if _largeur <= 0.0:
		return
	if _compacte and not reglages.bande_masquee:
		for droite: bool in [false, true]:
			var cadre := Bande.cadre_poignee(_largeur, droite, _y)
			var centre := cadre.get_center()
			Bande.carte(self, cadre, Style.RAIL)
			for i: int in [-1, 1]:
				if droite:
					Lisse.ligne(self, centre + Vector2(2 * i, -7), centre + Vector2(2 * i, 7), Style.BLANC, 1.6)
				else:
					for j: int in [-1, 0, 1]:
						Lisse.cercle(self, centre + Vector2(i * 2, j * 5), 1.35, Style.BLANC)
	# Le disque sombre du panneau (« ? », « × »). Il passe au jaune tant que le panneau est ouvert, comme un choix fait.
	var c: Vector2 = centre_du_bouton()
	var ouvert := panneau_ouvert()
	Lisse.cercle(self, c, RAYON_BOUTON + 2.0, Style.BLANC)
	Lisse.cercle(self, c, RAYON_BOUTON + 0.5, Style.JAUNE if ouvert else Style.RAIL)
	# La patte ouvre le direct, son libellé ouvre la composition du groupe.
	var trait_patte := Style.ENCRE if ouvert else Style.BLANC
	var p: Vector2 = c + Vector2(0.0, -1.0 if _compacte else 3.0)
	Lisse.ellipse(self, p + Vector2(0.0, 1.5), Vector2(5.4, 4.4), trait_patte)
	for doigt: Vector2 in [Vector2(-7.5, -3.2), Vector2(-2.8, -8.0), Vector2(2.8, -8.0), Vector2(7.5, -3.2)]:
		Lisse.cercle(self, p + doigt, 2.3, trait_patte)
	if _retour_a_lire:
		_pastille(c + Vector2(9, -9), 4.5, Style.REUSSITE)
	if not _decouvertes.is_empty():
		# Dans le contour cliquable de la patte, à l'opposé du point de retour.
		var badge := c + Vector2(-7, -7)
		_pastille(badge, 7.5, Style.JAUNE)
		Lisse.polygone(self, Panneau.Etoiles.etoile(badge, 5), Style.ENCRE)
	elif _jeu != null and _jeu.partie != null and not _jeu.partie.succes.a_lire.is_empty():
		var badge := c + Vector2(-7, -7)
		_pastille(badge, 7.5, Style.JAUNE)
		PageSucces.coupe(self, badge, 0.5, Style.ENCRE)
	if not reglages.bande_masquee:
		var etiquette := Langues.texte("BANDE_EQUIPE")
		var cadre := _cadre_equipe()
		Bande.carte(self, cadre, Style.BLANC, 7)
		var taille := 11
		while taille > 9 and Bande.police().get_string_size(etiquette, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > cadre.size.x - 4:
			taille -= 1
		draw_string(Bande.police(), cadre.position + Vector2(0, cadre.size.y - 4), etiquette,
			HORIZONTAL_ALIGNMENT_CENTER, cadre.size.x, taille, Style.ENCRE)


## Un repère sur la patte : un disque de couleur cerclé de blanc, net sur le sombre comme sur le jaune.
func _pastille(centre: Vector2, rayon: float, couleur: Color) -> void:
	Lisse.cercle(self, centre, rayon, Style.BLANC)
	Lisse.cercle(self, centre, rayon - 1.3, couleur)


func _sur_place_changee(taille: Vector2i) -> void:
	_largeur = float(taille.x)
	_compacte = taille.y != Bande.HAUTEUR
	_y = float(taille.y - Bande.LIGNE) if _compacte else 0.0
	survoler(Vector2(-1, -1))
	queue_redraw()
	if _fenetre_panneau != null:
		_fenetre_panneau.size = _taille_panneau()
		_fenetre_panneau.position = _position_panneau()


# --- Le panneau --------------------------------------------------------------------------------------------------

func panneau_ouvert() -> bool:
	return _fenetre_panneau != null


func panneau() -> Panneau:
	return _panneau


func fenetre_panneau() -> Window:
	return _fenetre_panneau


func basculer_panneau() -> void:
	if panneau_ouvert():
		fermer_panneau()
	else:
		ouvrir_panneau()


func ouvrir_panneau() -> void:
	if panneau_ouvert() or _jeu == null or _jeu.partie == null:
		return
	annuler_geste()
	_couper_apparitions()
	_fenetre_panneau = Window.new()
	_fenetre_panneau.name = "FenetrePanneau"
	_regler_fenetre(_fenetre_panneau)
	# Vraie fenêtre « surgissante » : un clic ailleurs sur la bande la referme (close_requested), et ce clic-là ne
	# fait rien d'autre. Intégrée à la bande (sans écran), elle reste une fenêtre simple, que seul le bouton ferme.
	_fenetre_panneau.popup_window = not get_tree().root.gui_embed_subwindows
	_fenetre_panneau.size = _taille_panneau()
	_fenetre_panneau.content_scale_size = Panneau.TAILLE
	_fenetre_panneau.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	_panneau = Panneau.new()
	var demarrage_disponible := demarrage if not _chemin_reglages.is_empty() else null
	_panneau.preparer(_jeu.partie, collection, reglages, demarrage_disponible, _jeu.bilan_retour)
	_panneau.quitter_demande.connect(_quitter)
	_panneau.etat_sauvegarde(_jeu.echec_sauvegarde)
	_panneau.expedition._destination = _carte_en_attente
	if _retour_a_lire:
		_panneau.signaler_retour()
		_panneau.retour_consulte.connect(_sur_retour_consulte)
	_panneau.fiche_mon.service = _jeu.service_inventaire()
	_panneau.fiche_mon.modification.connect(_jeu.enregistrer)
	_panneau.fiche_mon.modification.connect(_actualiser_objectif)
	_panneau.expedition.modification.connect(_jeu.enregistrer)
	_panneau.mon_equipe.modification.connect(_jeu.enregistrer)
	_panneau.inventaire.modification.connect(_jeu.enregistrer)
	_panneau.inventaire.modification.connect(_verifier_atelier_sons)
	_panneau.atelier.modification.connect(_jeu.enregistrer)
	_panneau.combinateur.modification.connect(_jeu.enregistrer)
	_panneau.nurserie.modification.connect(_jeu.enregistrer)
	_panneau.atelier.modification.connect(_actualiser_objectif)
	_panneau.fermeture_demandee.connect(fermer_panneau)
	_panneau.reglage_change.connect(_sur_reglage_change)
	_panneau.son_demande.connect(_sons.jouer)
	_fenetre_panneau.close_requested.connect(fermer_panneau)
	_fenetre_panneau.add_child(_panneau)
	add_child(_fenetre_panneau)
	_fenetre_panneau.position = _position_panneau()
	_fenetre_panneau.show()
	Engine.max_fps = FPS_PANNEAU
	if not get_tree().root.gui_embed_subwindows:
		_fenetre_panneau.size_changed.connect(_preparer_contour_panneau)
		_preparer_contour_panneau()
	queue_redraw()


## Le fond arrondi est commun à tous les onglets. Seul un changement de taille
## impose de remesurer les coins transparents après le premier dessin.
func _preparer_contour_panneau() -> void:
	if not RenderingServer.frame_post_draw.is_connected(_contour_panneau):
		RenderingServer.frame_post_draw.connect(_contour_panneau, CONNECT_ONE_SHOT)


func _contour_panneau() -> void:
	if _fenetre_panneau == null:
		return
	var image := _fenetre_panneau.get_texture().get_image()
	if image != null and image.get_size() == _fenetre_panneau.size:
		_fenetre_panneau.mouse_passthrough_polygon = Bande.contour_image(image)


func _sur_retour_consulte() -> void:
	_retour_a_lire = false
	queue_redraw()


func _signaler_sauvegarde() -> void:
	if not is_inside_tree():
		return
	if _jeu.partie.version_future or _jeu.echec_sauvegarde:
		if _panneau != null and _panneau.revelation != null:
			_detacher_panneau()
		ouvrir_panneau()
		_panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	if _panneau != null:
		_fenetre_panneau.gui_disable_input = _jeu.profil_suspendu
		_panneau.etat_sauvegarde(_jeu.echec_sauvegarde)


func _quitter() -> void:
	if _jeu.preparer_sortie():
		get_tree().quit()


func fermer_panneau() -> void:
	# Une fenêtre surgissante reçoit aussi close_requested hors du circuit des entrées.
	if _fenetre_panneau == null or _jeu.profil_suspendu:
		return
	_detacher_panneau()


func _detacher_panneau() -> void:
	_carte_en_attente = _panneau.expedition._destination
	_fenetre_panneau.hide()
	_fenetre_panneau.queue_free()
	_fenetre_panneau = null
	_panneau = null
	Engine.max_fps = FPS_REPOS
	queue_redraw()


func _taille_panneau() -> Vector2i:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
		return Panneau.TAILLE
	var bande := Rect2i(get_window().position, get_window().size)
	var utile := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	var disponible := _espace_hors_bande(bande, utile).size
	var facteur := minf(1.0, minf(float(disponible.x) / Panneau.TAILLE.x, float(disponible.y) / Panneau.TAILLE.y))
	return Vector2i(Vector2(Panneau.TAILLE) * facteur) if facteur > 0 else Panneau.TAILLE


## Coin haut-gauche du panneau, en coordonnées d'écran : calé à droite sur le bouton, au-dessus de la bande
## (en dessous si la barre des tâches est en haut de l'écran).
func _position_panneau() -> Vector2i:
	var droite: float = centre_du_bouton().x + DEMI_ZONE_BOUTON
	return _hors_de_la_bande(_pixels(droite) - _fenetre_panneau.size.x, _fenetre_panneau.size)


func _hors_de_la_bande(x_bande: int, taille: Vector2i) -> Vector2i:
	var fenetre: Window = get_window()
	var ecran: int = DisplayServer.get_primary_screen()
	return position_hors_bande(Rect2i(fenetre.position, fenetre.size),
		DisplayServer.screen_get_usable_rect(ecran), x_bande, taille)


## Coin haut-gauche (écran) d'une fenêtre de `taille` posée contre la bande `bande` (rectangle d'écran), à `x_bande`
## pixels de son bord gauche, dans les limites de la zone utile : au-dessus de la bande, ou en dessous si la bande est dans
## la moitié haute de l'écran (barre des tâches en haut). Jamais par-dessus la bande.
static func position_hors_bande(bande: Rect2i, ecran: Rect2i, x_bande: int, taille: Vector2i) -> Vector2i:
	var espace := _espace_hors_bande(bande, ecran)
	var x := clampi(bande.position.x + x_bande, espace.position.x, maxi(espace.position.x, espace.end.x - taille.x))
	var y := espace.position.y if bande.position.y < ecran.get_center().y else espace.end.y - taille.y
	return Vector2i(x, y)


## Une rangée posée dans la barre des tâches peut laisser toute la zone utile
## libre. Aux grandes échelles Windows, cette barre dépasse même la rangée.
static func _espace_hors_bande(bande: Rect2i, utile: Rect2i) -> Rect2i:
	if bande.position.y < utile.get_center().y:
		return utile.grow_side(SIDE_TOP, mini(0, utile.position.y - bande.end.y - ECART))
	return utile.grow_side(SIDE_BOTTOM, mini(0, bande.position.y - ECART - utile.end.y))


func _regler_fenetre(fenetre: Window) -> void:
	fenetre.visible = false
	fenetre.title = "Taskbar Mon"
	fenetre.borderless = true
	fenetre.transparent = true
	fenetre.transparent_bg = true
	fenetre.unresizable = true
	# Rattachée à la bande : pas de bouton à elle dans la barre des tâches, toujours au-dessus de la bande.
	fenetre.transient = true
	fenetre.wrap_controls = false


func _sur_reglage_change(cle: String) -> void:
	match cle:
		"son", "volume_son", "langue":
			reglages.appliquer()
			if cle == "son":
				_sons.regler(reglages.son, true, reglages.volume_son)
			elif cle == "volume_son":
				_sons.regler(reglages.son, false, reglages.volume_son)
		"bande_masquee":
			_appliquer_bande_masquee()
			get_parent()._mettre_a_jour_clics()
		"vue", "au_dessus":
			annuler_geste()
			get_parent().replacer(true)
			if _panneau != null:
				_panneau.rafraichir()
	if cle == "objectif":
		_actualiser_objectif()
		queue_redraw()
	reglages.enregistrer(_chemin_reglages)


func _suivre_creature_son(noeud: Node) -> void:
	var creature := noeud as CreatureJeu
	if creature != null and not creature.caressee.is_connected(_sur_caresse_son):
		creature.caressee.connect(_sur_caresse_son)


func _sur_caresse_son(uid: int) -> void:
	if _jeu == null:
		return
	var cle := "c%d" % uid
	if _jeu._derniers_coups.has(cle) and (not _coups_sonores.has(cle) or int(_coups_sonores[cle]) != int(_jeu._derniers_coups[cle])):
		_coups_sonores[cle] = _jeu._derniers_coups[cle]
		_sons.jouer("caresse")


func _memoriser_etat_sons() -> void:
	if _jeu == null or _jeu.partie == null:
		return
	_rangs_atelier.clear()
	var atelier := _jeu.partie.atelier
	for id: int in atelier.pieces:
		_rangs_atelier[id] = atelier.rang(id)
	_coups_sonores = _jeu._derniers_coups.duplicate()
	_derniere_recolte_aventure = int(_jeu.partie.aventure.dernier_gain.get("id_rencontre", 0))


func _verifier_evenements_sonores() -> void:
	if _jeu == null or _jeu.partie == null:
		return
	_verifier_atelier_sons()
	for cle: String in _jeu._derniers_coups:
		if _coups_sonores.has(cle) and int(_coups_sonores[cle]) == int(_jeu._derniers_coups[cle]):
			continue
		_coups_sonores[cle] = _jeu._derniers_coups[cle]
		if cle.begins_with("c"):
			_sons.jouer("caresse")
		elif cle.begins_with("p") or cle == "couveuse":
			_sons.jouer("recolte")
	var gain := _jeu.partie.aventure.dernier_gain
	var rencontre := int(gain.get("id_rencontre", 0))
	if rencontre != _derniere_recolte_aventure:
		_derniere_recolte_aventure = rencontre
		if gain.has("palier_debloque"):
			_sons.jouer("palier")
		if not gain.is_empty() and not bool(gain.get("defaite", false)) and str(gain.get("type", "")) == "ressource" \
				and panneau_ouvert() and _panneau != null and _panneau.aventure.visible:
			_sons.jouer("recolte")


func _verifier_atelier_sons() -> void:
	if _jeu == null or _jeu.partie == null:
		return
	var atelier := _jeu.partie.atelier
	var craft_termine := false
	var fusion_faite := false
	for id: int in atelier.pieces:
		var rang := atelier.rang(id)
		if not _rangs_atelier.has(id):
			craft_termine = true
		elif rang > int(_rangs_atelier[id]):
			fusion_faite = true
	_rangs_atelier.clear()
	for id: int in atelier.pieces:
		_rangs_atelier[id] = atelier.rang(id)
	if fusion_faite:
		_sons.jouer("fusion")
	elif craft_termine:
		_sons.jouer("craft")


## Bande masquée : créatures, postes et couveuse cachés, et leurs zones rendent les clics (scripts/bande.gd ne
## garde que ce qui est visible). Le jeu continue ; seul le bouton reste, pour revenir.
func _appliquer_bande_masquee() -> void:
	var visible_: bool = not reglages.bande_masquee
	if _jeu != null:
		_jeu.visible = visible_
	if _creatures != null:
		_creatures.visible = visible_
	if not visible_:
		annuler_geste()
		_couper_apparitions()
	queue_redraw()
	get_parent().queue_redraw()


# --- L'infobulle -------------------------------------------------------------------------------------------------

## La souris est en `point` (coordonnées de la bande ; x < 0 : elle est sortie).
func survoler(point: Vector2) -> void:
	_point_survol = point
	if _jeu != null:
		_jeu.affichage.survoler(point)
	var trouvee: CreatureJeu = creature_sous(point) if point.x >= 0.0 else null
	if trouvee != null and trouvee == _survolee:
		_placer_infobulle()
		return
	_survolee = trouvee
	if trouvee == null or not _montrer_infobulle(trouvee):
		_survolee = null
		if infobulle_visible():
			_fenetre_infobulle.hide()


## La créature (de l'équipe, ou la sauvage) sous ce point, la plus proche s'il y en a plusieurs.
func creature_sous(point: Vector2) -> CreatureJeu:
	if _compacte and fposmod(point.y, Bande.LIGNE) < 17.0:
		return null # Compteur, niveau ou message, jamais une caresse au travers.
	var meilleure: CreatureJeu = null
	var distance: float = INF
	for c: CreatureJeu in _creatures_visibles():
		var bas := c.global_position.y
		var hauteur := (CreatureJeu.HAUTEUR_IMAGE + 5.0) * c.scale.y
		var haut := bas - hauteur
		if not _compacte and _jeu.affichage.heros.has(c.uid):
			haut = maxf(18.0, haut) # Le titre du grand format occupe les 18 premiers pixels.
		if point.y < haut or point.y > bas + 3.0:
			continue
		if c.contient(point) and absf(c.global_position.x - point.x) < distance:
			meilleure = c
			distance = absf(c.global_position.x - point.x)
	return meilleure


func infobulle() -> Infobulle:
	return _infobulle


func infobulle_visible() -> bool:
	return _fenetre_infobulle != null and _fenetre_infobulle.visible


func _creatures_visibles() -> Array[CreatureJeu]:
	var liste: Array[CreatureJeu] = []
	for parent: Node in [_creatures, _jeu]:
		if parent == null or not (parent as CanvasItem).is_visible_in_tree():
			continue
		for enfant: Node in parent.get_children():
			if enfant is CreatureJeu and enfant.is_visible_in_tree() and not enfant.is_queued_for_deletion():
				liste.append(enfant as CreatureJeu)
	return liste


func _montrer_infobulle(c: CreatureJeu) -> bool:
	var fiche: Dictionary = _jeu.partie.especes.get(c.espece_id, {})
	if fiche.is_empty():
		return false
	var niveau: int = _niveau_sauvage
	var stade: int = c.stade
	var variante: int = c.variante
	var surnom := ""
	var vigoureuse: bool = c.sauvage and _jeu._sauvage_donnees.get("vigoureuse", false)
	if not c.sauvage:
		var creature: Dictionary = _jeu.partie.trouver(c.uid)
		if creature.is_empty():
			return false
		niveau = int(creature["niveau"])
		stade = int(creature["stade"])
		vigoureuse = creature.get("vigoureuse", false)
		surnom = creature.get("surnom", "")
	if _fenetre_infobulle == null:
		_fenetre_infobulle = Window.new()
		_fenetre_infobulle.name = "FenetreInfobulle"
		_regler_fenetre(_fenetre_infobulle)
		# Elle ne prend ni le focus ni les clics : la souris reste à la créature dessous.
		_fenetre_infobulle.unfocusable = true
		_fenetre_infobulle.mouse_passthrough = true
		_infobulle = Infobulle.new()
		_fenetre_infobulle.add_child(_infobulle)
		add_child(_fenetre_infobulle)
	_infobulle.montrer(fiche, niveau, stade, variante, c.sauvage, vigoureuse, surnom)
	_fenetre_infobulle.size = Vector2i(_infobulle.get_combined_minimum_size().ceil())
	_placer_infobulle()
	_fenetre_infobulle.show()
	return true


func _placer_infobulle() -> void:
	if _fenetre_infobulle == null or _survolee == null:
		return
	var taille: Vector2i = _fenetre_infobulle.size
	_fenetre_infobulle.position = _hors_de_la_bande(_pixels(_survolee.global_position.x) - floori(taille.x / 2.0), taille)


func _sur_niveau_gagne(creature: Dictionary) -> void:
	if is_instance_valid(_survolee) and not _survolee.sauvage and _survolee.uid == creature.uid:
		_montrer_infobulle(_survolee)


func _sur_sauvage_apparue(sauvage: Dictionary) -> void:
	_niveau_sauvage = int(sauvage.get("niveau", 1))
