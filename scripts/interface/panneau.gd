## Le panneau du joueur : Aventure, Mon équipe, Inventaire, Expédition, Collection, Village, Talents, Fabrication, Ressources,
## Réglages (son, démarrage avec Windows, bande masquée, langue). Construit par le code ; scripts/interface/interface.gd le pose dans
## une fenêtre au-dessus de la bande, scripts/interface/apercu_panneau.gd seul dans l'image des captures.
##
## Le jeu reste maître des règles. L'interface enregistre les choix acceptés.
extends PanelContainer

signal fermeture_demandee
signal quitter_demande
signal retour_consulte
signal revelation_lue(uid: int)
## "son", "volume_son", "demarrage", "bande_masquee", "flashs", "langue", "vue", "au_dessus" ou "objectif".
signal reglage_change(cle: String)
signal son_demande(motif: String)

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Guide := preload("res://scripts/interface/guide.gd")
const BilanRetour := preload("res://scripts/interface/bilan_retour.gd")
const PageRessources := preload("res://scripts/interface/page_ressources.gd")
const PageReglages := preload("res://scripts/interface/page_reglages.gd")
const RevelationRare := preload("res://scripts/interface/revelation_rare.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Collection := preload("res://scripts/interface/collection.gd")
const FicheMon := preload("res://scripts/interface/fiche_mon.gd")
const CadreCollection := preload("res://scripts/interface/cadre_collection.gd")
const Combinateur := preload("res://scripts/interface/combinateur.gd")
const Nurserie := preload("res://scripts/interface/nurserie.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Expedition := preload("res://scripts/interface/expedition.gd")
const HistoriqueDuels := preload("res://scripts/interface/historique_duels.gd")
const MonEquipe := preload("res://scripts/interface/mon_equipe.gd")
const Inventaire := preload("res://scripts/interface/inventaire.gd")
const Atelier := preload("res://scripts/interface/atelier.gd")
const TalentsVillage := preload("res://scripts/interface/talents_village.gd")
const Aventure := preload("res://scripts/interface/aventure.gd")
const Pancarte := preload("res://scripts/interface/pancarte.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Carte := preload("res://scripts/interface/carte_mon.gd")
const Vignette := Carte.Vignette
const Rail := preload("res://scripts/interface/rail.gd")
const OngletRail := Rail.OngletRail
const Etoiles := Carte.Etoiles
const Etat := Carte.Etat
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")

const TAILLE := Vector2i(1200, 602)
## Le rail d'onglets, à gauche sur toute la hauteur.
const ZONE_RAIL := Rect2(26, 12, 60, 578)
## La place d'une page, à droite du rail. Chaque page reçoit le panneau entier (1200 × 602, repère des images cibles)
## et pose son contenu ici.
const ZONE_PAGE := Rect2(112, 12, 1074, 578)
## « ? » et « × » : aucune page n'y pose rien.
const ZONE_BOUTONS := Rect2(1098, 14, 88, 36)
const COLONNES := 4
## Les quantités et rythmes de l'onglet Ressources se relisent à ce pas (secondes), panneau ouvert seulement.
const PERIODE_RESSOURCES := 1.0

enum Onglet { COLLECTION, VILLAGE, ATELIER, RESSOURCES, REGLAGES, EXPEDITION, EQUIPE, INVENTAIRE, TALENTS }
## Ce que montre le cadre à droite de la grille : le Mon choisi, les trois places du combinateur ou les deux parents.
enum Vue { STATS, COMBINATEUR, NURSERIE }

const CLES_ONGLETS := ["ONGLET_COLLECTION", "ONGLET_VILLAGE", "ONGLET_ATELIER", "ONGLET_RESSOURCES",
	"ONGLET_REGLAGES", "ONGLET_EXPEDITION", "ONGLET_EQUIPE", "ONGLET_INVENTAIRE", "ONGLET_TALENTS"]
## Ce que dit la pancarte de chaque onglet qui s'ouvre en cours de partie (scripts/jeu/onglets.gd).
const CLES_PANCARTES := {"village": "PANCARTE_VILLAGE", "talents": "PANCARTE_TALENTS", "collection": "PANCARTE_COLLECTION",
	"expedition": "PANCARTE_EXPEDITION", "atelier": "PANCARTE_ATELIER", "ressources": "PANCARTE_RESSOURCES",
	"inventaire": "PANCARTE_INVENTAIRE"}
const CLES_COLLECTION := ["COLLECTION_STATS", "COMBI_NOM", "ONGLET_NURSERIE"]
## Sur la carte d'un Mon qui ne peut pas entrer dans le cadre de droite.
const CLES_REFUS := {"rare": "INFOBULLE_RARE", "nurserie": "ONGLET_NURSERIE", "aventure": "ONGLET_EQUIPE",
	"duel": "COMBI_DUEL", "occupe": "NUR_ATTENDRE"}
const CLES_ETATS := ["COLLECTION_ETAT_INCONNUE", "COLLECTION_ETAT_VUE", "COLLECTION_ETAT_OBTENUE"]

var partie: Partie = null
var collection: Collection = null
var reglages: Reglages = null
var demarrage: DemarrageWindows = null
var onglet: Onglet = Onglet.EXPEDITION
## Le bouton du rail qui reste allumé pendant qu'une fiche recouvre sa page ; aucun hors d'une fiche.
var _origine_fiche: Button
var expedition: Expedition
var mon_equipe: MonEquipe
var duels: HistoriqueDuels
var inventaire: Inventaire
var atelier: Atelier
var talents: TalentsVillage
var aventure: Aventure
var fiche_mon: FicheMon
var combinateur: Combinateur
var nurserie: Nurserie
var bilan_retour: BilanRetour
var revelation: RevelationRare
var _fond: StyleBoxTexture = Style.fond_panneau().duplicate()
var _contenu := Control.new()
var _zone_pages := Control.new()
var _glissement: Tween
var _rail := Rail.new()
var _repere_retour: Panel

var _direct := OngletRail.new()
var _aide := Button.new()
var _guide: Guide
var _focus_avant_guide: Control
var _titres: Dictionary = {}
var _boutons_onglets: Array[OngletRail] = []
## Point rouge sur Réglages : la sauvegarde demande un regard.
var _alerte: Panel
## Anneau vert de chaque onglet ouvert mais jamais visité, par nom d'onglet.
var _anneaux: Dictionary[String, Panel] = {}
## Tient la place des onglets encore fermés : Réglages reste en bas du rail.
var _place_libre := Control.new()
var pancarte := Pancarte.new()
var tout_ouvrir := Button.new()
var _pages: Array[Control] = []
var _fermer: Button = null
## Vues, obtenues, rares, et le mot « Obtenues » après son compte.
var _resume: Array[Label] = []
var _avancement := ProgressBar.new()
var _grille: GridContainer = null
var _guide_collection := Label.new()
var _portee_talents := Label.new()
var _retour_collection := Button.new()
var _pile := ""
## La vitrine regroupe les Mons, mais deux exemplaires peuvent échanger leur disponibilité.
var _refus_affiches: Dictionary[int, String] = {}
var _selection := ""
var _active: Carte
## Cartes juste hors de l'écran, à préparer une par image pour que le défilement reste fluide.
var _a_charger: Array[Carte] = []
var _page_de_collection := Control.new()
var _cadre_portrait := Control.new()
var _cadre_combinateur := Control.new()
var _cadre_nurserie := Control.new()
## Où un clic sur une carte fait entrer le Mon, null devant les stats.
var _machine: CadreCollection
var _vues_collection: Array[Button] = []
var _portrait := Vignette.new()
var _vedette_collection := Style.Vedette.new(26.0)
var _medaille_collection := Style.Medaille.new(54.0)
var _stats_collection := Control.new()
var _nom := Label.new()
var _puce := Style.Puce.new("", 30)
var _niveau_fiche := Label.new()
var _statut := Label.new()
var _ouvrir := Button.new()
var _variantes := Label.new()
var _etoiles_fiche := Etoiles.new([] as Array[bool], 12.0)
## L'onglet Ressources tient ses propres nœuds ; le panneau et ses tests les lisent ici.
var page_ressources: PageRessources
var _lignes_ressources: Dictionary:
	get: return page_ressources.lignes
var _oeuf: Label:
	get: return page_ressources.oeuf
var essences: Dictionary:
	get: return page_ressources.essences
var couveuses: Array[Dictionary]:
	get: return page_ressources.couveuses
var debloquer_couveuse: Button:
	get: return page_ressources.debloquer_couveuse
var festin: CheckButton:
	get: return page_ressources.festin
var etat_festin: Label:
	get: return page_ressources.etat_festin
var surchauffes: Array[Button]:
	get: return page_ressources.surchauffes
var _etat_surchauffe: Label:
	get: return page_ressources.etat_surchauffe
var _page_des_reglages: PageReglages
var _case_son: CheckButton = null
var _rangee_volume := HBoxContainer.new()
var _titre_volume := Label.new()
var _volume_moins := Button.new()
var _curseur_volume := HSlider.new()
var _volume_plus := Button.new()
var _valeur_volume := Label.new()
var _case_demarrage: CheckButton = null
var _case_flashs := CheckButton.new()
var _case_masquer: CheckButton = null
var _case_dessus := CheckButton.new()
var _vues: Array[Button] = []
var _aide_bande := Label.new()
var _quitter := Button.new()
var _licences := Button.new()
var _options := Control.new()
var _notices: TextEdit
var _etat_sauvegarde := Label.new()
var _echec_sauvegarde := false
const CLES_VUES := ["BANDE_AVENTURE", "ONGLET_VILLAGE", "BANDE_DEUX", "BANDE_GRAND"]
var _titre_langue: Label = null
var _boutons_langues: Dictionary = {}
var _pret := false
var _attente: float = 0.0


func preparer(p_partie: Partie, p_collection: Collection, p_reglages: Reglages, p_demarrage: DemarrageWindows,
		bilan: Dictionary = {}) -> void:
	partie = p_partie
	collection = p_collection
	reglages = p_reglages
	demarrage = p_demarrage
	theme = Style.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel", _fond)
	# Les textes sont traduits ici (Langues.texte), pas une deuxième fois par le moteur.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size = TAILLE
	size = TAILLE
	if not bilan.is_empty():
		bilan_retour = BilanRetour.new(partie, bilan)
		bilan_retour.action.pressed.connect(_suivre_bilan)
	_construire()
	partie.onglets.change.connect(_suivre_onglets)
	collection.changee.connect(_remplir_collection)
	partie.niveau_gagne.connect(_niveau_collection)
	partie.propriete_changee.connect(fiche_mon.rafraichir.unbind(1))
	partie.propriete_changee.connect(nurserie.actualiser.unbind(1))
	partie.propriete_changee.connect(_actualiser_groupe.unbind(1))
	partie.propriete_changee.connect(inventaire.actualiser.unbind(1))
	montrer_onglet(Onglet.EXPEDITION, true)
	_pret = true


## L'expédition a deux vues. La patte ouvre le direct, les commandes
## d'Expédition ouvrent toujours la préparation avec ses choix en cours.
## `origine` : la page n'est qu'une fiche ouverte depuis ailleurs, ce n'est pas une visite de l'onglet.
func montrer_onglet(nouvel_onglet: Onglet, direct := false, origine: Button = null) -> void:
	if _guide != null and _guide.visible:
		_basculer_guide()
	if duels != null:
		duels.set_process(false)
		duels.hide()
	var avant := [onglet, aventure.visible]
	onglet = nouvel_onglet
	aventure.visible = direct and onglet == Onglet.EXPEDITION
	_origine_fiche = origine
	_direct.set_pressed_no_signal(_onglet_actif() == _direct)
	for i: int in _pages.size():
		_pages[i].visible = not aventure.visible and _pages[i] == _pages[onglet]
		_boutons_onglets[i].set_pressed_no_signal(_boutons_onglets[i] == _onglet_actif())
	_suivre_clavier_du_rail()
	if not aventure.visible and origine == null:
		partie.onglets.visiter(_nom_onglet(onglet))
	_suivre_onglets()
	if onglet == Onglet.RESSOURCES and _repere_retour != null and _repere_retour.visible:
		_repere_retour.hide()
		retour_consulte.emit()
	if _notices != null and _notices.visible:
		_basculer_licences()
	if onglet == Onglet.REGLAGES:
		_relire_demarrage()
	if onglet == Onglet.VILLAGE:
		fiche_mon.montrer()
	rafraichir(aventure.visible)
	_charger_cartes()
	if onglet == Onglet.COLLECTION:
		_faire_arriver()
	if avant != [onglet, aventure.visible]:
		_faire_glisser()


## La nouvelle page entre d'un petit glissement. Elle part invisible : sa place, elle, est juste dès le clic.
func _faire_glisser() -> void:
	if not is_visible_in_tree():
		return
	if _glissement != null:
		_glissement.kill()
	_zone_pages.modulate.a = 0.0
	_glissement = create_tween()
	_glissement.tween_method(func(avance: float) -> void:
		_zone_pages.modulate.a = avance
		_zone_pages.position.x = 18.0 * (1.0 - avance), 0.0, 1.0, Style.DUREE_PAGE) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func montrer_collection(vue: Vue) -> void:
	if onglet != Onglet.COLLECTION:
		montrer_onglet(Onglet.COLLECTION)
	_machine = [null, combinateur, nurserie][vue]
	var cadres: Array[Control] = [_cadre_portrait, _cadre_combinateur, _cadre_nurserie]
	for i: int in cadres.size():
		cadres[i].visible = i == vue
		_vues_collection[i].set_pressed_no_signal(i == vue)
	if _machine != null:
		_machine.actualiser()
	_remplir_collection()


func _ouvrir_carnet(numero: int) -> void:
	# Entrer directement dans le carnet ne constitue pas une visite de la préparation.
	expedition.ouvrir_carnet(numero)
	montrer_onglet(Onglet.EXPEDITION)


## Un clic droit sur un Mon, où qu'il soit dans le panneau, ouvre ses compétences.
func _input(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_RIGHT or not is_visible_in_tree():
		return
	var uid := Pousse.montre_par(get_viewport().gui_get_hovered_control())
	if not partie.trouver(uid).is_empty():
		get_viewport().set_input_as_handled()
		ouvrir_fiche(uid, true)


## Les onglets gardent Tab pour la première commande de la page, notamment le carnet.
func _unhandled_key_input(evt: InputEvent) -> void:
	var touche := evt as InputEventKey
	if touche == null or not touche.pressed:
		return
	var retour := touche.keycode in [KEY_ESCAPE, KEY_BACKSPACE]
	if revelation != null:
		if retour and not touche.echo:
			get_viewport().set_input_as_handled()
			_revelation_lue(0)
		return
	if touche.keycode == KEY_F1 or (retour and _guide != null and _guide.visible):
		if not touche.echo:
			_basculer_guide()
		get_viewport().set_input_as_handled()
		return
	if retour:
		if _notices != null and _notices.is_visible_in_tree():
			_basculer_licences()
		elif duels != null and duels.visible:
			montrer_onglet(Onglet.EQUIPE)
		elif onglet == Onglet.COLLECTION and not _pile.is_empty():
			_voir_pile("")
		elif fiche_mon.fermer_menu():
			pass
		elif fiche_mon.is_visible_in_tree():
			var origine := fiche_mon.competences if fiche_mon.arbre != null else fiche_mon.propriete
			if fiche_mon.retour():
				if origine.is_visible_in_tree():
					origine.grab_focus()
			else:
				return
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not touche.ctrl_pressed or touche.keycode not in [KEY_PAGEUP, KEY_PAGEDOWN]:
		return
	_onglet_voisin(1 if touche.keycode == KEY_PAGEDOWN else -1)
	get_viewport().set_input_as_handled()


func _onglet_actif() -> Button:
	if _origine_fiche != null:
		return _origine_fiche
	return _direct if aventure.visible else _boutons_onglets[onglet]


func _onglet_voisin(pas: int) -> void:
	var ouverts := _rail.get_children().filter(func(n: Node) -> bool: return n is Button and n.visible)
	(ouverts[posmod(ouverts.find(_onglet_actif()) + pas, ouverts.size())] as Button).pressed.emit()


## Dans le rail, les flèches haut et bas ouvrent l'onglet voisin.
func _clavier_du_rail(evenement: InputEvent) -> void:
	for geste: Array in [["ui_up", -1], ["ui_down", 1]]:
		if evenement.is_action_pressed(geste[0], true):
			accept_event()
			_onglet_voisin(geste[1])
			return


## Le rail est un seul arrêt de Tab, sur l'onglet ouvert. Tab reste sinon dans la page.
func _suivre_clavier_du_rail() -> void:
	var actif := _onglet_actif()
	var dans_le_rail := false
	for bouton: Node in _rail.get_children():
		if bouton is Button and bouton != actif:
			dans_le_rail = dans_le_rail or bouton.has_focus()
			bouton.focus_mode = FOCUS_NONE
	actif.focus_mode = FOCUS_ALL
	if dans_le_rail and actif.is_visible_in_tree():
		actif.grab_focus()


func reveler(decouverte: RevelationRare.Decouverte) -> void:
	_contenu.hide()
	# La découverte peint jusqu'à ses bords : elle reste dans les coins ronds du panneau.
	_marger(12, 10)
	revelation = RevelationRare.new(partie, decouverte)
	revelation.lue.connect(_revelation_lue)
	# L'image s'ouvre dans une autre fenêtre, que ce panneau toujours au-dessus cacherait.
	revelation.image_ouverte.connect(fermeture_demandee.emit)
	add_child(revelation)


func _revelation_lue(uid: int) -> void:
	revelation.hide()
	revelation.queue_free()
	revelation = null
	_marger(0, 0)
	_contenu.show()
	revelation_lue.emit(uid)


func _marger(cotes: float, hauts: float) -> void:
	_fond.content_margin_left = cotes
	_fond.content_margin_right = cotes
	_fond.content_margin_top = hauts
	_fond.content_margin_bottom = hauts


## Tous les boutons « fiche » passent ici : la fiche détaillée du Mon, ou sa branche de compétences.
## Son retour ramène à la page d'où l'on vient.
func ouvrir_fiche(uid: int, par_les_competences := false) -> void:
	var origine := _onglet_actif()
	var au_village := origine == _boutons_onglets[Onglet.VILLAGE]
	voir_au_village(uid, null if au_village else origine)
	fiche_mon.ouvrir_detail(par_les_competences, Callable() if au_village else _quitter_fiche)


func voir_au_village(uid: int, origine: Button = null) -> void:
	montrer_onglet(Onglet.VILLAGE, false, origine)
	fiche_mon.choisir(uid)


func _quitter_fiche() -> void:
	var origine := _origine_fiche
	if origine == _direct:
		montrer_onglet(Onglet.EXPEDITION, true)
	else:
		montrer_onglet(_boutons_onglets.find(origine) as Onglet)
	origine.grab_focus()


func _ouvrir_inventaire(uid: int, place: String) -> void:
	montrer_onglet(Onglet.INVENTAIRE)
	inventaire.ouvrir(uid, place)
	inventaire.places[place].grab_focus()


func _voir_piece(id: int) -> void:
	montrer_onglet(Onglet.INVENTAIRE)
	inventaire.montrer_piece(id)


## Une page cachée se met à jour quand on l'ouvre (`rafraichir`).
func _actualiser_groupe() -> void:
	if mon_equipe.visible:
		mon_equipe.actualiser()
	if expedition.visible:
		expedition.actualiser()


func _voir_batiment(poste: String) -> void:
	fiche_mon.village.objectif = poste
	if partie.trouver(fiche_mon.uid).is_empty() and not partie.creatures.is_empty():
		fiche_mon.choisir(partie.creatures[0].uid)
	montrer_onglet(Onglet.VILLAGE)


## Remet tous les textes et toutes les valeurs à jour (langue changée, panneau rouvert).
func rafraichir(reprise := false) -> void:
	if _grille == null:
		return
	_direct.nom = Langues.texte("BANDE_AVENTURE")
	for i: int in _boutons_onglets.size():
		_boutons_onglets[i].nom = Langues.texte(CLES_ONGLETS[i])
		if _titres.has(i):
			_titres[i].text = _boutons_onglets[i].nom
	_ecrire_pancarte()
	_fermer.tooltip_text = Langues.texte("PANNEAU_FERMER")
	_aide.tooltip_text = Langues.texte("GUIDE_AIDE") + " (F1)"
	_aide.accessibility_name = _aide.tooltip_text
	if _guide != null and _guide.visible:
		_guide.actualiser(partie, reglages.objectif)
	if bilan_retour != null:
		_titres[Onglet.RESSOURCES].text = Langues.texte("RETOUR_STOCK")
		_boutons_onglets[Onglet.RESSOURCES].precision = Langues.texte("RETOUR_TITRE")
		bilan_retour.traduire()
	for i: int in _vues_collection.size():
		_vues_collection[i].text = Langues.texte(CLES_COLLECTION[i])
	combinateur.actualiser()
	nurserie.actualiser()
	for cle: String in Partie.Caracteristiques.APTITUDES:
		(_stats_collection.get_node("Nom_" + cle) as Label).text = FicheMon.Village.nom(cle)
	_remplir_collection()
	_remplir_ressources()
	aventure.combat.flashs = reglages.flashs
	if aventure.visible:
		aventure.actualiser(reprise)
	if mon_equipe != null and mon_equipe.visible:
		mon_equipe.actualiser()
	if expedition != null and expedition.visible:
		expedition.actualiser()
	if inventaire != null and inventaire.visible:
		inventaire.actualiser()
	if atelier != null and atelier.visible:
		atelier.actualiser()
	_titres[Onglet.TALENTS].text = Langues.texte("TALENT_TITRE")
	_portee_talents.text = Langues.texte("TALENT_PORTEE")
	if talents.is_visible_in_tree():
		talents.actualiser()
	if fiche_mon != null and fiche_mon.visible:
		fiche_mon.rafraichir()
	_case_son.text = Langues.texte("REGLAGE_SON")
	_case_son.set_pressed_no_signal(reglages.son)
	_actualiser_volume()
	_case_demarrage.text = Langues.texte("REGLAGE_DEMARRAGE")
	_case_flashs.text = Langues.texte("REGLAGE_FLASHS")
	_case_flashs.set_pressed_no_signal(reglages.flashs)
	_case_masquer.text = Langues.texte("REGLAGE_MASQUER")
	_case_masquer.set_pressed_no_signal(reglages.bande_masquee)
	for i: int in _vues.size():
		_vues[i].text = Langues.texte(CLES_VUES[i])
		_vues[i].set_pressed_no_signal(Reglages.VUES[i] == reglages.vue)
	_case_dessus.text = Langues.texte("BANDE_DESSUS")
	Style.desactiver(_case_dessus, reglages.vue == "grand")
	_case_dessus.set_pressed_no_signal(reglages.vue == "grand" or reglages.au_dessus)
	_actualiser_aide_bande()
	_titre_langue.text = Langues.texte("REGLAGE_LANGUE")
	tout_ouvrir.text = Langues.texte("REGLAGE_TOUT_OUVRIR")
	etat_sauvegarde(_echec_sauvegarde)
	for code: String in _boutons_langues:
		(_boutons_langues[code] as Button).set_pressed_no_signal(code == reglages.langue)


## Le thème du panneau est en place avant le premier dessin. Sous Windows, rattacher
## le bouton avec « 简体中文 » déjà renseigné provoquait une allocation persistante.
func _ready() -> void:
	for code: String in _boutons_langues:
		(_boutons_langues[code] as Button).text = Langues.NOMS_NATIFS[code]


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_TRANSLATION_CHANGED:
		rafraichir()


func _process(delta: float) -> void:
	var guide_ouvert := _guide != null and _guide.visible
	var immobile := aventure.visible or (duels != null and duels.visible) or onglet == Onglet.REGLAGES \
		or (onglet == Onglet.COLLECTION and _machine == null)
	if not _a_charger.is_empty() and is_visible_in_tree():
		_a_charger.pop_front().charger()
	if not is_visible_in_tree() or (not guide_ouvert and immobile):
		return
	_attente -= delta
	if _attente <= 0.0:
		_attente = PERIODE_RESSOURCES
		if guide_ouvert:
			_guide.actualiser(partie, reglages.objectif)
		elif onglet == Onglet.RESSOURCES:
			_remplir_ressources()
		elif onglet == Onglet.EQUIPE:
			mon_equipe.actualiser()
		elif onglet == Onglet.EXPEDITION:
			expedition.actualiser()
		elif onglet == Onglet.INVENTAIRE:
			inventaire.actualiser()
		elif onglet == Onglet.ATELIER:
			atelier.actualiser()
		elif onglet == Onglet.TALENTS:
			talents.actualiser()
		elif onglet == Onglet.COLLECTION:
			_suivre_machine()
		else:
			fiche_mon.rafraichir()


func _construire() -> void:
	add_child(_contenu)
	_zone_pages.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_zone_pages.mouse_filter = MOUSE_FILTER_IGNORE
	_contenu.add_child(_zone_pages)
	_construire_rail()
	aventure = Aventure.new(partie)
	aventure.voir_carnet.connect(_ouvrir_carnet)
	aventure.voir_fiche.connect(ouvrir_fiche)
	_loger(aventure)
	fiche_mon = FicheMon.new(partie)
	mon_equipe = MonEquipe.new(partie)
	mon_equipe.voir_duels.connect(_ouvrir_duels)
	fiche_mon.detaillee.collection = collection
	fiche_mon.voir_inventaire.connect(_ouvrir_inventaire)
	fiche_mon.voir_fiche.connect(ouvrir_fiche)
	fiche_mon.voir_competences.connect(ouvrir_fiche.bind(true))
	mon_equipe.voir_fiche.connect(ouvrir_fiche)
	mon_equipe.voir_competences.connect(ouvrir_fiche.bind(true))
	mon_equipe.voir_expedition.connect(func() -> void:
		montrer_onglet(Onglet.EXPEDITION)
		expedition.montrer_preparation())
	mon_equipe.voir_inventaire.connect(_ouvrir_inventaire)
	inventaire = Inventaire.new(partie)
	inventaire.fabrication.connect(montrer_onglet.bind(Onglet.ATELIER))
	inventaire.voir_competences.connect(ouvrir_fiche.bind(true))
	atelier = Atelier.new(partie)
	atelier.voir_piece.connect(_voir_piece)
	atelier.voir_village.connect(_voir_batiment.bind("atelier"))
	expedition = Expedition.new(partie, reglages, mon_equipe)
	mon_equipe.modification.connect(expedition.actualiser)
	inventaire.modification.connect(_actualiser_groupe)
	expedition.voir_equipe.connect(montrer_onglet.bind(Onglet.EQUIPE))
	expedition.voir_batiment.connect(_voir_batiment)
	expedition.objectif_change.connect(reglage_change.emit.bind("objectif"))
	expedition.voir_fiche.connect(ouvrir_fiche)
	combinateur = Combinateur.new(partie)
	combinateur.modification.connect(_mons_combines)
	combinateur.voir_competences.connect(ouvrir_fiche.bind(true))
	nurserie = Nurserie.new(partie)
	nurserie.modification.connect(_mons_occupes)
	nurserie.ouvrir_fiche.connect(ouvrir_fiche)
	for machine: CadreCollection in [combinateur, nurserie]:
		machine.selection_changee.connect(_marquer_choisies)
	for page: Control in [_page_collection(), fiche_mon, atelier, _page_ressources(), _page_reglages(),
			expedition, mon_equipe, inventaire, _page_talents()]:
		if page.get_parent() == null:
			_loger(page)
		_pages.append(page)
	pancarte.pressed.connect(func() -> void:
		_son_clic()
		montrer_onglet(Onglet[pancarte.noms[0].to_upper()]))
	pancarte.finie.connect(func() -> void:
		partie.onglets.annonces.append_array(pancarte.noms)
		_suivre_onglets())
	aventure.get_parent().add_child(pancarte)


func _loger(page: Control) -> void:
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_zone_pages.add_child(page)


func _construire_rail() -> void:
	var fond := Panel.new()
	fond.name = "Rail"
	fond.position = ZONE_RAIL.position
	fond.size = ZONE_RAIL.size
	fond.add_theme_stylebox_override("panel", Style.rail())
	_contenu.add_child(fond)
	_rail.position = Vector2(2, 2)
	_rail.size = ZONE_RAIL.size - Vector2(4, 4)
	fond.add_child(_rail)
	var groupe := ButtonGroup.new()
	_ajouter_onglet(_direct, "aventure", groupe, montrer_onglet.bind(Onglet.EXPEDITION, true))
	for i: int in CLES_ONGLETS.size():
		var bouton := OngletRail.new()
		_ajouter_onglet(bouton, _nom_onglet(i), groupe, montrer_onglet.bind(i))
		_boutons_onglets.append(bouton)
	_rail.move_child(_boutons_onglets[Onglet.EQUIPE], 1)
	_rail.move_child(_boutons_onglets[Onglet.INVENTAIRE], 2)
	_rail.move_child(_boutons_onglets[Onglet.EXPEDITION], 3)
	_rail.move_child(_boutons_onglets[Onglet.TALENTS], _boutons_onglets[Onglet.VILLAGE].get_index() + 1)
	_place_libre.name = "PlaceLibre"
	_place_libre.mouse_filter = MOUSE_FILTER_IGNORE
	_place_libre.size_flags_vertical = SIZE_EXPAND_FILL
	_rail.add_child(_place_libre)
	_rail.move_child(_place_libre, _boutons_onglets[Onglet.REGLAGES].get_index())
	for nom: String in CLES_PANCARTES:
		var bouton := _boutons_onglets[Onglet[nom.to_upper()]]
		var anneau := Panel.new()
		anneau.mouse_filter = MOUSE_FILTER_IGNORE
		anneau.add_theme_stylebox_override("panel", Style.boite(Color.TRANSPARENT, Style.REUSSITE, 3, 28, 0, 0))
		bouton.add_child(anneau)
		anneau.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_point(anneau)
		_anneaux[nom] = anneau
	_alerte = _point(_boutons_onglets[Onglet.REGLAGES], Style.DANGER)
	_alerte.hide()
	_fermer = Button.new()
	_aide.name = "Guide"
	_aide.text = "?"
	_aide.pressed.connect(_basculer_guide)
	_fermer.text = "×"
	_fermer.pressed.connect(func() -> void:
		_son_clic()
		fermeture_demandee.emit())
	for bouton: Button in [_aide, _fermer]:
		Style.bouton_rond(bouton)
		bouton.focus_mode = Control.FOCUS_NONE
		bouton.position = Vector2(1106 if bouton == _aide else 1150, 14)
		bouton.size = Vector2(36, 36)
		_contenu.add_child(bouton)


func _ajouter_onglet(bouton: OngletRail, icone: String, groupe: ButtonGroup, ouvrir: Callable) -> void:
	bouton.icon = Style.icone(icone)
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.button_group = groupe
	bouton.pressed.connect(func() -> void:
		_son_clic()
		ouvrir.call())
	bouton.gui_input.connect(_clavier_du_rail)
	_rail.add_child(bouton)


static func _nom_onglet(id: int) -> String:
	return str(Onglet.keys()[id]).to_lower()


## La barre, la pancarte et le bouton des réglages suivent les onglets ouverts par la partie.
func _suivre_onglets() -> void:
	var o := partie.onglets
	for nom: String in _anneaux:
		_boutons_onglets[Onglet[nom.to_upper()]].visible = nom not in o.fermes
		_anneaux[nom].visible = nom in o.nouveaux
	_place_libre.visible = not o.fermes.is_empty()
	tout_ouvrir.visible = _place_libre.visible
	pancarte.annoncer(o.a_annoncer())
	pancarte.visible = aventure.visible and not pancarte.noms.is_empty()
	aventure.combat.gene = pancarte.visible
	_ecrire_pancarte()


func _ecrire_pancarte() -> void:
	var titres := PackedStringArray()
	for nom: String in pancarte.noms:
		titres.append(Langues.texte(CLES_ONGLETS[Onglet[nom.to_upper()]]))
	if titres.size() == 1:
		var boss: Dictionary = partie.especes[partie.aventure.niveaux[0].boss]
		var valeurs := [Langues.nom_espece(boss)] if pancarte.noms[0] == "village" else []
		pancarte.ecrire(titres[0], Langues.texte(CLES_PANCARTES[pancarte.noms[0]], valeurs))
	elif titres.size() > 1:
		# Deux lignes égales au-delà de trois noms : la planche n'en porte pas une troisième.
		var coupe := titres.size() if titres.size() <= 3 else ceili(titres.size() / 2.0)
		var lignes := " · ".join(titres.slice(0, coupe))
		if coupe < titres.size():
			lignes += "\n" + " · ".join(titres.slice(coupe))
		pancarte.ecrire(Langues.texte("PANCARTE_PLUSIEURS", [titres.size()]), lignes)


func _son_clic() -> void:
	if _pret:
		son_demande.emit("clic")


func _ouvrir_duels() -> void:
	if duels == null:
		duels = HistoriqueDuels.new(partie)
		duels.retour.connect(montrer_onglet.bind(Onglet.EQUIPE))
		_loger(duels)
	mon_equipe.hide()
	duels.ouvrir()


func _basculer_guide() -> void:
	_son_clic()
	if _guide == null:
		_guide = Guide.new()
		_guide.carnet.pressed.connect(_ouvrir_carnet.bind(0))
		_guide.village.pressed.connect(func() -> void: _voir_batiment(_guide.poste))
		_guide.ressources.pressed.connect(montrer_onglet.bind(Onglet.RESSOURCES))
		_contenu.add_child(_guide)
		_contenu.move_child(_guide, _zone_pages.get_index() + 1)
	if _zone_pages.visible:
		_focus_avant_guide = get_viewport().gui_get_focus_owner()
	_guide.visible = _zone_pages.visible
	_zone_pages.visible = not _guide.visible
	if _guide.visible:
		_guide.actualiser(partie, reglages.objectif)
		_guide.carnet.grab_focus()
	else:
		if is_instance_valid(_focus_avant_guide) and _focus_avant_guide.is_visible_in_tree():
			_focus_avant_guide.grab_focus()
		_focus_avant_guide = null


## Les talents valent pour tous les Mons : ils ont leur page, à côté du Village qui les paie.
func _page_talents() -> Control:
	var page := Control.new()
	page.mouse_filter = MOUSE_FILTER_IGNORE
	_titres[Onglet.TALENTS] = Style.titre_page(page)
	var rangee := HBoxContainer.new()
	rangee.position = Vector2(560, 18)
	rangee.size = Vector2(526, 28)
	rangee.alignment = BoxContainer.ALIGNMENT_END
	rangee.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(rangee)
	Style.pastille_sombre(_portee_talents, 13)
	rangee.add_child(_portee_talents)
	talents = TalentsVillage.new(partie)
	talents.position = Vector2(114, 64)
	talents.size = Vector2(1072, 526)
	talents.modification.connect(func() -> void:
		talents.actualiser()
		fiche_mon.modification.emit())
	page.add_child(talents)
	return page


## Conforme à art/cible/collection.png : les places sont celles de l'image.
func _page_collection() -> Control:
	var page := _page_de_collection
	page.mouse_filter = MOUSE_FILTER_IGNORE
	_titres[Onglet.COLLECTION] = Style.titre_page(page)
	_resume = [Label.new(), Label.new(), Label.new(), Label.new()]
	var ligne := HBoxContainer.new()
	ligne.position = Vector2(114, 60)
	ligne.size = Vector2(684, 32)
	ligne.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", 14)
	page.add_child(ligne)
	for info: Label in _resume:
		Style.texte_clair(info, 14)
	Style.texte_clair(_resume[1], 20, 800)
	Style.barre(_avancement, Style.JAUNE, Color(Style.BLANC, 0.33))
	_avancement.size_flags_horizontal = SIZE_EXPAND_FILL
	_avancement.size_flags_vertical = SIZE_SHRINK_CENTER
	for element: Control in [_resume[1], _resume[3], _avancement, _resume[0], _resume[2]]:
		ligne.add_child(element)
	var defilement := ScrollContainer.new()
	defilement.position = Vector2(107, 106)
	defilement.size = Vector2(711, 496)
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	var barre := defilement.get_v_scroll_bar()
	Style.defilement(barre)
	# Le défilement réserve la largeur du fond de la barre : dix pixels vides la séparent des cartes.
	(barre.get_theme_stylebox("scroll") as StyleBoxFlat).content_margin_left = 16
	(barre.get_theme_stylebox("scroll") as StyleBoxFlat).content_margin_right = 0
	for etat: String in ["scroll", "grabber"]:
		(barre.get_theme_stylebox(etat) as StyleBoxFlat).expand_margin_left = -10
	barre.value_changed.connect(_charger_cartes)
	page.add_child(defilement)
	_grille = GridContainer.new()
	_grille.add_theme_constant_override("h_separation", 0)
	_grille.add_theme_constant_override("v_separation", 0)
	_grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defilement.add_child(_grille)
	for machine: CadreCollection in [combinateur, nurserie]:
		var cadre := _cadre_combinateur if machine == combinateur else _cadre_nurserie
		cadre.position = Vector2(836, 62)
		cadre.size = CadreCollection.TAILLE
		cadre.mouse_filter = MOUSE_FILTER_IGNORE
		cadre.add_child(machine)
		cadre.hide()
		page.add_child(cadre)
	_construire_fiche_collection()
	page.add_child(_cadre_portrait)
	Style.texte_clair(_guide_collection, 13)
	_guide_collection.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_guide_collection.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page.add_child(_guide_collection)
	_retour_collection.name = "ToutesEspeces"
	_retour_collection.position = Vector2(114, 13)
	Style.bouton_secondaire(_retour_collection, 14)
	for etat: String in ["normal", "hover", "pressed"]:
		var fond := _retour_collection.get_theme_stylebox(etat)
		fond.content_margin_left = 14
		fond.content_margin_right = 14
	_retour_collection.custom_minimum_size.y = 32
	_retour_collection.pressed.connect(_voir_pile.bind(""))
	page.add_child(_retour_collection)
	var vues := Style.Capsule.new()
	vues.position = Vector2(836, 14)
	vues.size = Vector2(252, 36)
	page.add_child(vues)
	for i: int in CLES_COLLECTION.size():
		_vues_collection.append(vues.ajouter("", montrer_collection.bind(i)))
	return page


## À droite de la grille : le Mon choisi en grand sur son socle, puis sa carte.
func _construire_fiche_collection() -> void:
	_cadre_portrait.position = Vector2(824, 56)
	_cadre_portrait.size = Vector2(364, 534)
	_cadre_portrait.gui_input.connect(_clic_portrait)
	Pousse.relier(_cadre_portrait, func() -> int: return _active.uid if _active != null else 0)
	_vedette_collection.position = Vector2(12, 34)
	_vedette_collection.size = Vector2(350, 262)
	_vedette_collection.poser(Vector2(175, 238), 118)
	_cadre_portrait.add_child(_vedette_collection)
	_portrait.position = Vector2(37, -20)
	_portrait.size = Vector2(300, 296)
	_portrait.pivot_offset = Vector2(150, 296)
	_portrait.cadrer(296, Vector2(150, 296))
	_portrait.avec_ombre = false
	_cadre_portrait.add_child(_portrait)
	_medaille_collection.position = Vector2(298, 46)
	_cadre_portrait.add_child(_medaille_collection)
	var carte := Panel.new()
	carte.position = Vector2(12, 304)
	carte.size = Vector2(350, 228)
	carte.mouse_filter = MOUSE_FILTER_IGNORE
	carte.add_theme_stylebox_override("panel", Style.carte())
	_cadre_portrait.add_child(carte)
	_puce.position = Vector2(18, 12)
	carte.add_child(_puce)
	for element: Array in [[_nom, 57, 10, 34, 23, 900, Style.ENCRE], [_niveau_fiche, 280, 16, 22, 14, 700, Style.SECONDAIRE],
			[_variantes, 18, 43, 22, 14, 600, Style.SECONDAIRE], [_statut, 18, 96, 48, 14, 700, Style.SECONDAIRE]]:
		var label := element[0] as Label
		label.position = Vector2(element[1], element[2])
		label.size = Vector2(314, element[3])
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", Style.fonte(element[5]))
		label.add_theme_font_size_override("font_size", element[4])
		label.add_theme_color_override("font_color", element[6])
		carte.add_child(label)
	_statut.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_statut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etoiles_fiche.position = Vector2(170, 43)
	_etoiles_fiche.size = Vector2(38, 22)
	carte.add_child(_etoiles_fiche)
	_stats_collection.name = "StatsCollection"
	_stats_collection.position = Vector2(18, 66)
	_stats_collection.size = Vector2(314, 108)
	_stats_collection.mouse_filter = MOUSE_FILTER_IGNORE
	carte.add_child(_stats_collection)
	for i: int in Partie.Caracteristiques.APTITUDES.size():
		var cle: String = Partie.Caracteristiques.APTITUDES[i]
		var nom := Pose.texte(_stats_collection, Rect2(0, 21 * i, 68, 21), 14, Style.ENCRE, false, HORIZONTAL_ALIGNMENT_LEFT)
		nom.name = "Nom_" + cle
		var barre := ProgressBar.new()
		barre.name = "Barre_" + cle
		Style.barre(barre, Style.METIERS.get(cle, Style.COMBAT))
		barre.position = Vector2(74, 21 * i + 7)
		barre.size = Vector2(194, 8)
		_stats_collection.add_child(barre)
		var valeur := Pose.texte(_stats_collection, Rect2(270, 21 * i, 44, 21), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
		valeur.name = cle
	_ouvrir.name = "OuvrirFiche"
	# Sans focus : le clavier reste sur la carte, où Entrée ouvre déjà la fiche.
	_ouvrir.focus_mode = FOCUS_NONE
	Style.bouton_principal(_ouvrir)
	_ouvrir.position = Vector2(18, 177)
	_ouvrir.size = Vector2(314, 42)
	_ouvrir.pressed.connect(_ouvrir_active)
	carte.add_child(_ouvrir)


## Le point est dans le bouton existant. Il ne prend ni place ni clic.
func signaler_retour() -> void:
	_repere_retour = _point(_boutons_onglets[Onglet.RESSOURCES])


## Dans le coin de l'onglet, à la même place pour un retour à lire et pour un onglet neuf.
## Un repère posé au coin de l'icône d'un onglet.
static func _point(parent: Control, couleur := Style.REUSSITE) -> Panel:
	var point := Panel.new()
	point.mouse_filter = MOUSE_FILTER_IGNORE
	point.add_theme_stylebox_override("panel", Style.boite(couleur, Style.RAIL, 2, 6, 0, 0))
	parent.add_child(point)
	point.set_anchors_preset(PRESET_TOP_RIGHT)
	point.offset_left = -22
	point.offset_right = -10
	point.offset_top = 10
	point.offset_bottom = 22
	return point


func _suivre_bilan() -> void:
	if bilan_retour.poste.is_empty():
		_ouvrir_carnet(0)
	else:
		_voir_batiment(bilan_retour.poste)


func _page_ressources() -> Control:
	page_ressources = PageRessources.new(partie, bilan_retour)
	_titres[Onglet.RESSOURCES] = page_ressources.titre
	return page_ressources


func _page_reglages() -> Control:
	var page := PageReglages.new(_options)
	_page_des_reglages = page
	_titres[Onglet.REGLAGES] = page.titre
	_licences.name = "Licences"
	_licences.pressed.connect(_basculer_licences)
	_quitter.name = "Quitter"
	_quitter.pressed.connect(quitter_demande.emit)
	tout_ouvrir.name = "ToutOuvrir"
	tout_ouvrir.pressed.connect(func() -> void:
		_son_clic()
		partie.onglets.tout_ouvrir())
	for bouton: Button in [tout_ouvrir, _licences, _quitter]:
		Style.bouton_secondaire(bouton, 15)
		bouton.custom_minimum_size.y = 44
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		page.actions.add_child(bouton)
	_reglages_bande(page)
	_reglages_son(page.son)
	_titre_langue = _titre_reglage(page.langue)
	var groupe := ButtonGroup.new()
	for code: String in Langues.CODES:
		var bouton := Button.new()
		Style.bouton_choix(bouton, 15)
		bouton.button_group = groupe
		bouton.custom_minimum_size.y = 46
		bouton.pressed.connect(_sur_langue.bind(code))
		page.langue.add_child(bouton)
		_boutons_langues[code] = bouton
	_case_demarrage = CheckButton.new()
	Style.interrupteur(_case_demarrage)
	Style.desactiver(_case_demarrage, demarrage == null or not DemarrageWindows.disponible())
	_case_demarrage.toggled.connect(_sur_demarrage)
	page.windows.add_child(_case_demarrage)
	Style.interrupteur(_case_flashs)
	_case_flashs.toggled.connect(_sur_flashs)
	for option: CheckButton in [_case_demarrage, _case_flashs]:
		option.custom_minimum_size.y = 36
	page.windows.add_child(_case_flashs)
	Style.texte_carte(_etat_sauvegarde, 14, 700)
	_etat_sauvegarde.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etat_sauvegarde.size = page.sauvegarde.size
	page.sauvegarde.add_child(_etat_sauvegarde)
	return page


func _titre_reglage(colonne: VBoxContainer) -> Label:
	var titre := Label.new()
	Style.texte_carte(titre, 16, 800)
	titre.custom_minimum_size.y = 28
	colonne.add_child(titre)
	return titre


## Les quatre dispositions en miniature, ce que fait la bande choisie, puis ses deux interrupteurs.
func _reglages_bande(page: PageReglages) -> void:
	var vues := HBoxContainer.new()
	vues.add_theme_constant_override("separation", 10)
	page.bande.add_child(vues)
	var selection := ButtonGroup.new()
	for vue: String in Reglages.VUES:
		var bouton := page.ajouter_vue(vues, vue, partie)
		bouton.button_group = selection
		bouton.pressed.connect(_sur_vue.bind(vue))
		_vues.append(bouton)
	Style.texte_carte(_aide_bande, 13, 600, Style.SECONDAIRE)
	_aide_bande.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Le calcul de hauteur du texte replié précède le premier rangement du VBox.
	_aide_bande.size = Vector2(page.bande.size.x, 40)
	_aide_bande.custom_minimum_size.y = 40
	page.bande.add_child(_aide_bande)
	_case_masquer = CheckButton.new()
	for paire: Array in [[_case_dessus, _sur_dessus], [_case_masquer, _sur_masquer]]:
		var option: CheckButton = paire[0]
		PageReglages.filet(page.bande)
		Style.interrupteur(option)
		option.custom_minimum_size.y = 36
		option.toggled.connect(paire[1])
		page.bande.add_child(option)


func _reglages_son(colonne: VBoxContainer) -> void:
	_case_son = CheckButton.new()
	Style.interrupteur(_case_son)
	_case_son.toggled.connect(_sur_son)
	colonne.add_child(_case_son)
	PageReglages.filet(colonne)
	_rangee_volume.name = "RangeeVolume"
	_rangee_volume.custom_minimum_size.y = 36
	_rangee_volume.add_theme_constant_override("separation", 12)
	colonne.add_child(_rangee_volume)
	Style.texte_carte(_titre_volume, 15, 700)
	_titre_volume.custom_minimum_size.x = 90
	_rangee_volume.add_child(_titre_volume)
	for paire: Array in [[_volume_moins, "-", -10, "VolumeMoins"], [_volume_plus, "+", 10, "VolumePlus"]]:
		var b: Button = paire[0]
		b.name = paire[3]
		b.text = paire[1]
		Style.bouton_secondaire(b, 16)
		b.custom_minimum_size = Vector2(34, 30)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.pressed.connect(_pas_volume.bind(paire[2]))
	_rangee_volume.add_child(_volume_moins)
	_curseur_volume.name = "CurseurVolume"
	_curseur_volume.min_value = 0
	_curseur_volume.max_value = 100
	_curseur_volume.step = 1
	_curseur_volume.focus_mode = FOCUS_CLICK
	_curseur_volume.size_flags_horizontal = SIZE_EXPAND_FILL
	_curseur_volume.size_flags_vertical = SIZE_SHRINK_CENTER
	Style.curseur(_curseur_volume)
	_curseur_volume.value_changed.connect(_sur_volume)
	_curseur_volume.drag_ended.connect(_sur_fin_volume)
	_rangee_volume.add_child(_curseur_volume)
	_rangee_volume.add_child(_volume_plus)
	_valeur_volume.name = "ValeurVolume"
	Style.texte_carte(_valeur_volume, 15, 800)
	_valeur_volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_valeur_volume.custom_minimum_size.x = 60
	_rangee_volume.add_child(_valeur_volume)


func etat_sauvegarde(echec: bool) -> void:
	_echec_sauvegarde = echec
	var alerte := partie.version_future or partie.conflit_sauvegarde or echec
	var cle := "SAUVEGARDE_AUTO"
	if partie.version_future:
		cle = "SAUVEGARDE_FUTURE"
	elif partie.conflit_sauvegarde:
		cle = "SAUVEGARDE_CONFLIT"
	elif echec:
		cle = "SAUVEGARDE_ECHEC"
	elif partie.demonstration:
		cle = "SAUVEGARDE_DEMO"
	_etat_sauvegarde.text = Langues.texte(cle)
	_etat_sauvegarde.add_theme_color_override("font_color", Style.DANGER_TEXTE if alerte else Style.SECONDAIRE)
	_quitter.text = Langues.texte("JEU_QUITTER" if partie.sans_ecriture() else "JEU_SAUVER_QUITTER")
	_licences.text = Langues.texte("JEU_LICENCES" if _options.visible else "CARNET_RETOUR")
	_alerte.visible = alerte


func _basculer_licences() -> void:
	if _notices == null:
		_notices = TextEdit.new()
		_notices.name = "Notices"
		_notices.position = PageReglages.NOTICES.position
		_notices.size = PageReglages.NOTICES.size
		_notices.editable = false
		_notices.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		_notices.add_theme_stylebox_override("read_only", Style.boite(Style.BLANC, Color.TRANSPARENT, 0, 20, 22, 16))
		_notices.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, 20, 0, 0))
		_notices.add_theme_color_override("font_readonly_color", Style.ENCRE)
		_notices.add_theme_font_size_override("font_size", 15)
		_notices.text = _textes_licences()
		_options.get_parent().add_child(_notices)
	_options.visible = not _options.visible
	_notices.visible = not _options.visible
	etat_sauvegarde(_echec_sauvegarde)
	if _notices.visible:
		_notices.grab_focus()
	elif _licences.is_visible_in_tree():
		_licences.grab_focus()


## Utiliser les notices de la version embarquée, assemblées seulement à l'ouverture.
## https://docs.godotengine.org/en/stable/about/complying_with_licenses.html
static func _textes_licences() -> String:
	var textes := PackedStringArray(["Godot Engine", Engine.get_license_text(), "GodotSteam",
		FileAccess.get_file_as_string("res://addons/godotsteam/license.md"),
		# Mention du fichier NotoSansSC-Regular.otf, table name, entrée 0.
		"Noto Sans SC · © 2014-2021 Adobe (http://www.adobe.com/).",
		FileAccess.get_file_as_string("res://assets/polices/OFL.txt"),
		"Nunito · © 2014 The Nunito Project Authors (https://github.com/googlefonts/nunito)",
		FileAccess.get_file_as_string("res://assets/polices/OFL-nunito.txt")])
	for composant: Dictionary in Engine.get_copyright_info():
		textes.append(composant.name)
		for bloc: Dictionary in composant.parts:
			textes.append("%s\n%s" % ["\n".join(bloc.copyright), bloc.license])
	var licences := Engine.get_license_info()
	for nom: String in licences:
		textes.append(nom + "\n" + licences[nom])
	return "\n\n".join(textes)


# --- Contenu ---------------------------------------------------------------------------------------------------

func _voir_pile(id: String) -> void:
	_pile = id
	(_grille.get_parent() as ScrollContainer).scroll_vertical = 0
	_remplir_collection(true)
	_faire_arriver()


func _niveau_collection(c: Dictionary) -> void:
	if onglet != Onglet.COLLECTION:
		return
	var carte := _grille.get_node_or_null("Carte_" + (str(c.espece) if _pile.is_empty() else str(c.uid))) as Carte
	if carte == null or carte.uid != c.uid:
		return
	carte.actualiser_niveau(c)
	if carte == _active:
		_ecrire_rang(carte)
		_actualiser_stats_collection(c)


## Page fermée, rien à refaire : l'ouvrir passe par `rafraichir`, qui remplit tout.
func _remplir_collection(reprendre_clavier := false) -> void:
	if _grille == null or onglet != Onglet.COLLECTION:
		return
	# Les apparences ont leur propre fiche et ne comptent pas parmi les Mons libres.
	var groupes := {}
	var nombre_steam := 0
	for c: Dictionary in partie.fiches():
		if not groupes.has(c.espece):
			groupes[c.espece] = []
		groupes[c.espece].append(c)
		if partie.steam.confirmee(c.uid):
			nombre_steam += 1
	var ids := collection.ids()
	var rares := 0
	for id: String in ids:
		for variante: int in range(1, Collection.NOMBRE_VARIANTES + 1):
			rares += 1 if collection.a_la_rare(id, variante) else 0
	_resume[0].text = Langues.texte("COLLECTION_VUES", [collection.vues.size(), collection.nombre_especes()])
	_resume[1].text = "%d/%d" % [collection.obtenues.size(), collection.nombre_especes()]
	_resume[3].text = Langues.texte("COLLECTION_OBTENUES")
	_avancement.value = 100.0 * collection.obtenues.size() / collection.nombre_especes()
	_resume[2].text = Langues.texte("COLLECTION_RARES", [rares, collection.nombre_rares_possibles()])

	var uid := _active.uid if _active != null else 0
	# Une naissance ou une évolution peut remplacer les cartes sous le guide ouvert.
	var sous_guide := is_instance_valid(_focus_avant_guide) and _focus_avant_guide is Carte
	if sous_guide:
		uid = _focus_avant_guide.uid
		_selection = _focus_avant_guide.fiche.id
	_active = null
	for ancienne: Carte in _grille.get_children():
		# Le portrait survolé peut différer de la carte choisie au clavier.
		# Ne reprendre le clavier que s'il était dans la grille.
		if not reprendre_clavier and ancienne.has_focus():
			uid = ancienne.uid
			_selection = ancienne.fiche.id
			reprendre_clavier = true
		_grille.remove_child(ancienne)
		ancienne.queue_free()
	var exemplaires: Array = groupes.get(_pile, [])
	if not _pile.is_empty() and exemplaires.size() < (Combinateur.MONS if _machine == combinateur else 2):
		_pile = ""
		(_grille.get_parent() as ScrollContainer).scroll_vertical = 0
	_retour_collection.visible = not _pile.is_empty()
	_retour_collection.text = Langues.texte("COLLECTION_RETOUR")
	(_titres[Onglet.COLLECTION] as Label).visible = _pile.is_empty()
	# La consigne finit la ligne du titre, ou celle du retour qui le remplace dans une pile.
	_retour_collection.reset_size()
	var gauche := _retour_collection.position.x + _retour_collection.size.x + 16 if not _pile.is_empty() \
		else 130 + Style.fonte(900).get_string_size(_titres[Onglet.COLLECTION].text, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.TAILLE_TITRE).x
	_guide_collection.position = Vector2(gauche, 14)
	_guide_collection.size = Vector2(798 - gauche, 32)
	combinateur.espece = _pile
	_refus_affiches.clear()
	if _pile.is_empty():
		_remplir_vitrine(ids, groupes, nombre_steam)
	else:
		_remplir_pile(exemplaires)
	Pose.ajuster(_guide_collection, 13)
	# Une marge sous la dernière rangée.
	_grille.custom_minimum_size.y = ceili(_grille.get_child_count() / float(COLONNES)) * Carte.CELLULE.y + 8
	_charger_cartes()
	var cle := _selection if _pile.is_empty() else str(uid)
	var carte := _grille.get_node_or_null("Carte_" + cle) as Carte
	if carte != null:
		_agrandir(carte)
	elif _grille.get_child_count() > 0:
		_agrandir(_grille.get_child(0))
	if sous_guide:
		_focus_avant_guide = _active
	elif reprendre_clavier and _active != null and _active.is_visible_in_tree():
		if _active.focus_mode != FOCUS_NONE:
			_active.grab_focus()
		elif _machine != null:
			# Un duel vient de bloquer la carte. Ne pas déplacer Entrée sur un autre Mon.
			_vues_collection[Vue.COMBINATEUR if _machine == combinateur else Vue.NURSERIE].grab_focus()


func _remplir_vitrine(ids: Array[String], groupes: Dictionary, nombre_steam: int) -> void:
	_guide_collection.text = Langues.texte("FICHE_GUIDE", [nombre_steam]) if partie.steam.fiable \
		else Langues.texte("COLLECTION_HISTORIQUE")
	if _machine != null:
		_guide_collection.text = _machine.consigne("")
	_grille.columns = COLONNES
	for id: String in ids:
		var groupe: Array = groupes.get(id, [])
		var fiche := collection.fiche(id)
		if not groupe.is_empty() and not fiche.has("portrait"):
			fiche = collection.fiche_exemplaire(groupe[0])
		var duellistes := 0
		if _machine != null:
			var libres: Array[Dictionary] = []
			for c: Dictionary in groupe:
				match _relever_refus(c.uid):
					"":
						libres.append(c)
					"duel":
						duellistes += 1
			groupe = libres
			# Un seul Mon libre : la carte est la sienne, un clic le fait entrer.
			if groupe.size() == 1:
				fiche = collection.fiche_exemplaire(groupe[0])
		var carte := _carte(fiche, groupe.size())
		if _machine == null:
			_espece_en_vitrine(carte, _nombre_aspects(groupe))
		else:
			_libres_en_vitrine(carte, duellistes)
		_grille.add_child(carte)
		if _selection.is_empty() and collection.est_obtenue(id):
			_selection = id
	_marquer_choisies()


## Les cartes à l'écran ont leurs images tout de suite, la rangée suivante peu après ; les autres les rendent. Rien ne
## reste chargé quand la page est fermée.
func _charger_cartes(_position := 0.0) -> void:
	_a_charger.clear()
	var defilement := _grille.get_parent() as ScrollContainer
	var haut := float(defilement.scroll_vertical)
	var bas := haut + defilement.size.y
	for i: int in _grille.get_child_count():
		var carte := _grille.get_child(i) as Carte
		@warning_ignore("integer_division")
		var y := (i / COLONNES) * Carte.CELLULE.y
		var ecart := maxf(haut - y - Carte.CELLULE.y, y - bas) if onglet == Onglet.COLLECTION and not aventure.visible else INF
		if ecart < 0.0:
			carte.charger()
		elif ecart <= Carte.CELLULE.y:
			_a_charger.append(carte)
		elif ecart > 2.0 * Carte.CELLULE.y:
			carte.liberer()


func _faire_arriver() -> void:
	var rang := 0
	for carte: Carte in _grille.get_children():
		if carte.vignette.chargee():
			carte.arriver(0.015 * rang)
			rang += 1


func _remplir_pile(exemplaires: Array) -> void:
	_guide_collection.text = Langues.texte("COLLECTION_CHOISIR",
		[Langues.nom_espece(partie.especes[_pile]), exemplaires.size()])
	if _machine != null:
		_guide_collection.text = _machine.consigne(_pile)
	else:
		var aspects := _nombre_aspects(exemplaires)
		if aspects > 0:
			_guide_collection.text = Langues.texte("ASPECT_PILE", [Langues.nom_espece(partie.especes[_pile]),
				exemplaires.size() - aspects, aspects])
	_grille.columns = COLONNES
	for c: Dictionary in exemplaires:
		var carte := _carte(collection.fiche_exemplaire(c), 1)
		var aspect := partie.steam.liee(c.uid)
		if not aspect:
			if c.has("surnom"):
				carte.titre = c.surnom
				carte.nom.text = c.surnom
			carte.titre += " #%d" % c.uid
		carte.niveau = carte.etiqueter("", "Niveau")
		if _machine != null:
			carte.refus = _relever_refus(c.uid)
			if carte.refus != "":
				carte.bloquer(_motif(carte))
		carte.actualiser_niveau(c)
		_grille.add_child(carte)
	_marquer_choisies()


## Une apparence se consulte sans être un parent ni un ingrédient.
func _motif(carte: Carte) -> String:
	if carte.refus == "absent":
		return Langues.texte("STEAM_VERROU" if partie.steam.confirmee(carte.uid) else "STEAM_DOUTE")
	return Langues.texte(CLES_REFUS[carte.refus])


## Devant toutes les espèces, la marque reste sur celle d'un Mon déjà entré.
func _marquer_choisies() -> void:
	if _machine == null:
		return
	var especes := _machine.choix.map(func(uid: int) -> String: return partie.fiche(uid).get("espece", ""))
	for carte: Carte in _grille.get_children():
		carte.choisie = especes.has(carte.fiche.id) if _pile.is_empty() else _machine.choix.has(carte.uid)


func _relever_refus(uid: int) -> String:
	var refus := _machine.refus(uid)
	_refus_affiches[uid] = refus
	return refus


## Comparer chaque exemplaire, même ceux cachés par le filtre de la vitrine.
func _suivre_machine() -> void:
	_machine.actualiser()
	for uid: int in _refus_affiches:
		if _refus_affiches[uid] != _machine.refus(uid):
			# Le suivi du clavier remonterait au début avant la mise en page des nouvelles cartes.
			var defilement := _grille.get_parent() as ScrollContainer
			var position_y := defilement.scroll_vertical
			_remplir_collection()
			defilement.scroll_vertical = position_y
			return
	_marquer_choisies()


## Les trois Mons n'existent plus.
func _mons_combines() -> void:
	_remplir_collection()
	var carte := _grille.get_node_or_null("Carte_%d" % combinateur.sorti.uid) as Carte
	if carte != null:
		_agrandir(carte)
		(_grille.get_parent() as ScrollContainer).ensure_control_visible.call_deferred(carte)
	_relire_autres_pages()


func _mons_occupes() -> void:
	_remplir_collection()
	_relire_autres_pages()


## Chaque page qui pouvait montrer ces Mons, ou leur poste, relit la partie.
func _relire_autres_pages() -> void:
	_actualiser_groupe()
	inventaire.actualiser()
	fiche_mon.rafraichir()


func _etat(id: String) -> Etat:
	if collection.est_obtenue(id):
		return Etat.OBTENUE
	return Etat.VUE if collection.est_vue(id) else Etat.INCONNUE


func _agrandir(carte: Carte) -> void:
	if _active != null:
		_active.activer(false)
	_active = carte
	_selection = carte.fiche.id
	carte.activer(true)
	_portrait.montrer(carte.fiche, carte.etat)
	var connue := carte.etat != Etat.INCONNUE
	_medaille_collection.variante = carte.fiche.get("portrait", {}).get("variante", 0) if connue else 0
	_vedette_collection.montrer(carte.fiche.metier if connue else "", _medaille_collection.variante)
	_nom.text = carte.titre
	_puce.metier = carte.fiche.metier if carte.etat != Etat.INCONNUE else ""
	_ecrire_rang(carte)
	_statut.text = carte.statut
	_statut.visible = carte.uid == 0
	_ouvrir.text = Langues.texte("STEAM_FICHE" if partie.steam.liee(carte.uid) else "FICHE_OUVRIR")
	_ouvrir.visible = carte.uid != 0
	_actualiser_stats_collection(partie.fiche(carte.uid) if carte.uid != 0 else {})
	_portrait.get_parent().mouse_default_cursor_shape = carte.mouse_default_cursor_shape
	if _machine != null:
		_machine.survoler(carte.uid if carte.nombre == 1 and carte.motif.is_empty() else 0)


## Le niveau à droite du nom, puis les rares de l'espèce ; dans une pile, ce qui rend cet exemplaire rare.
func _ecrire_rang(carte: Carte) -> void:
	_niveau_fiche.text = carte.rang
	var obtenues: Array[bool] = []
	for variante: int in range(1, Collection.NOMBRE_VARIANTES + 1):
		obtenues.append(collection.a_la_rare(carte.fiche.id, variante))
	_etoiles_fiche.obtenues = obtenues
	_variantes.text = carte.precision if not carte.precision.is_empty() \
		else Langues.texte("COLLECTION_VARIANTES", [obtenues.count(true), obtenues.size()])
	_variantes.reset_size()
	_etoiles_fiche.position.x = _variantes.position.x + _variantes.size.x + 4
	_niveau_fiche.reset_size()
	_niveau_fiche.position.x = 332 - _niveau_fiche.size.x
	# Le nom garde toute la place que le niveau lui laisse.
	_nom.position.x = 57 if not _puce.metier.is_empty() else 18
	_nom.size.x = _niveau_fiche.position.x - 8 - _nom.position.x
	Carte._ajuster(_nom, 23, 14)


## Le portrait peut rester dans l'historique après la vente du dernier exemplaire.
func _actualiser_stats_collection(c: Dictionary) -> void:
	_stats_collection.visible = not c.is_empty() and not partie.steam.liee(c.uid)
	if not _stats_collection.visible:
		return
	var valeurs := partie.stats(c)
	for cle: String in Partie.Caracteristiques.APTITUDES:
		(_stats_collection.get_node(cle) as Label).text = Langues.nombre(valeurs[cle], 1)
		# La plus forte n'emplit pas la barre : elles se comparent entre elles, pas à un maximum.
		(_stats_collection.get_node("Barre_" + cle) as ProgressBar).value = 100.0 * valeurs[cle] / maxf(0.1, 1.5 * valeurs.values().max())


func _clic_portrait(evenement: InputEvent) -> void:
	var clic := evenement as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		_ouvrir_active()


func _ouvrir_active() -> void:
	if _active != null:
		_ouvrir_exemplaire(_active.uid)


## Le survol n'est qu'un aperçu. En quittant une carte, le portrait revient au Mon choisi au clic ou au clavier,
## sinon les cartes traversées jusqu'au bouton de la fiche prendraient sa place.
func _revenir_au_choix() -> void:
	var choix := get_viewport().gui_get_focus_owner() as Carte if is_inside_tree() else null
	if choix != null:
		_agrandir(choix)
	elif _machine != null:
		_machine.survoler(0)


## Une carte par espèce dans la vitrine, une par numéro dans la pile.
func _carte(fiche: Dictionary, nombre: int) -> Carte:
	var numero := "%03d" % (collection.ids().find(fiche.id) + 1)
	if not _pile.is_empty():
		numero = "Steam" if partie.steam.liee(fiche.portrait.uid) else "#%d" % fiche.portrait.uid
	var carte := Carte.new(fiche, _etat(fiche.id), nombre, numero)
	carte.name = "Carte_%s" % (str(fiche.id) if _pile.is_empty() else str(carte.uid))
	carte.mouse_entered.connect(_agrandir.bind(carte))
	carte.mouse_exited.connect(_revenir_au_choix)
	carte.focus_entered.connect(_agrandir.bind(carte))
	carte.gui_input.connect(_clic_carte.bind(carte))
	Pousse.relier(carte, func() -> int: return carte.uid)
	if carte.uid != 0:
		carte.focus_mode = Control.FOCUS_ALL
		carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return carte


func _nombre_aspects(groupe: Array) -> int:
	return groupe.filter(func(c: Dictionary) -> bool: return partie.steam.liee(c.uid)).size()


func _espece_en_vitrine(carte: Carte, aspects: int) -> void:
	var obtenues: Array[bool] = []
	for variante: int in range(1, Collection.NOMBRE_VARIANTES + 1):
		obtenues.append(collection.a_la_rare(carte.fiche.id, variante))
	carte.etoiler(obtenues)
	carte.variantes = Langues.texte("COLLECTION_VARIANTES", [obtenues.count(true), obtenues.size()])
	carte.detail = carte.variantes
	carte.precision = carte.variantes
	carte.statut = Langues.texte(CLES_ETATS[carte.etat])
	# Où aller la chercher : une sauvage ne passe que dans son décor.
	if carte.etat != Etat.OBTENUE and carte.fiche.has("habitat"):
		var cartes: PackedStringArray = []
		for numero: int in partie.aventure.cartes_du_biome(carte.fiche.habitat):
			cartes.append(str(numero))
		carte.statut += "\n" + Langues.texte("COLLECTION_HABITAT",
			[Langues.texte("BIOME_" + str(carte.fiche.habitat).to_upper()), ", ".join(cartes)])
	if aspects > 0:
		var mons := carte.nombre - aspects
		var texte := "Steam ×%d" % aspects
		if mons > 0:
			texte = "×%d · " % mons + texte
		carte.etiqueter(texte, "Quantite")
		carte.statut = Langues.texte("ASPECT_PILE", [carte.titre, mons, aspects])
	elif carte.nombre > 1:
		carte.etiqueter("×%d" % carte.nombre, "Quantite")
		carte.statut = Langues.texte("COLLECTION_PILE", [carte.nombre])
	carte.tooltip_text = "%s\n%s\n%s" % [carte.titre, carte.variantes, carte.statut]
	if not partie.trouver(carte.uid).is_empty():
		carte.tooltip_text = Pousse.aide(carte.tooltip_text)
	if carte.uid != 0:
		carte.actualiser_niveau(partie.fiche(carte.uid))


func _libres_en_vitrine(carte: Carte, duellistes: int) -> void:
	var libres := _machine.etiquette(carte.nombre)
	if duellistes > 0:
		libres += "\n%s ×%d" % [Langues.texte("COMBI_DUEL"), duellistes]
	carte.etiqueter(libres, "Libres")
	carte.tooltip_text = "%s\n%s" % [carte.nom.text, libres]
	if carte.nombre < _machine.minimum:
		if duellistes > 0:
			carte.refus = "duel"
		carte.bloquer(libres)


## Un clic choisit le Mon et montre ses stats à côté. Au clavier, la flèche l'a déjà choisi : Entrée ouvre sa fiche.
func _clic_carte(evenement: InputEvent, carte: Carte) -> void:
	var clic := evenement as InputEventMouseButton
	var entree := evenement.is_action_pressed("ui_accept")
	if not entree and (clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT):
		return
	carte.accept_event()
	_agrandir(carte)
	if not carte.motif.is_empty():
		return
	if carte.nombre > 1:
		_voir_pile(carte.fiche.id)
	elif _machine != null:
		_machine.basculer(carte.uid)
	elif entree:
		_ouvrir_exemplaire(carte.uid)


func _ouvrir_exemplaire(uid: int) -> void:
	if uid != 0 and not partie.fiche(uid).is_empty():
		ouvrir_fiche(uid)


func _remplir_ressources() -> void:
	if partie == null:
		return
	if bilan_retour != null:
		bilan_retour.actualiser_conseil(reglages.objectif)
	page_ressources.actualiser()


func _relire_demarrage() -> void:
	if _case_demarrage != null and demarrage != null and not _case_demarrage.disabled:
		_case_demarrage.set_pressed_no_signal(demarrage.est_actif())


# --- Réglages ----------------------------------------------------------------------------------------------------

func _actualiser_aide_bande() -> void:
	for apercu: PageReglages.ApercuBande in _page_des_reglages.apercus:
		apercu.au_dessus = reglages.au_dessus
	if reglages.bande_masquee:
		_aide_bande.text = Langues.texte("BANDE_AIDE_MASQUEE")
	elif reglages.vue == "grand":
		_aide_bande.text = Langues.texte("BANDE_AIDE_GRAND")
	else:
		_aide_bande.text = Langues.texte("BANDE_AIDE")
		if not reglages.au_dessus:
			_aide_bande.text += "\n" + Langues.texte("BANDE_PLACEMENT")


func _sur_vue(vue: String) -> void:
	reglages.vue = vue
	_son_clic()
	reglage_change.emit("vue")


func _sur_dessus(actif: bool) -> void:
	reglages.au_dessus = actif
	_actualiser_aide_bande()
	_son_clic()
	reglage_change.emit("au_dessus")


func _sur_son(actif: bool) -> void:
	reglages.son = actif
	_actualiser_volume()
	reglage_change.emit("son")


func _sur_volume(valeur: float) -> void:
	reglages.volume_son = roundi(valeur)
	_actualiser_volume()
	reglage_change.emit("volume_son")


func _sur_fin_volume(modifie: bool) -> void:
	if modifie and reglages.son and reglages.volume_son > 0:
		son_demande.emit("activation")


func _pas_volume(delta: int) -> void:
	var nouveau := clampi(reglages.volume_son + delta, 0, 100)
	if nouveau == reglages.volume_son:
		return
	reglages.volume_son = nouveau
	_actualiser_volume()
	reglage_change.emit("volume_son")
	if reglages.son and reglages.volume_son > 0:
		son_demande.emit("activation")


func _actualiser_volume() -> void:
	_titre_volume.text = Langues.texte("REGLAGE_VOLUME")
	_curseur_volume.set_value_no_signal(reglages.volume_son)
	_curseur_volume.accessibility_name = _titre_volume.text
	_volume_moins.accessibility_name = _titre_volume.text + " -10%"
	_volume_plus.accessibility_name = _titre_volume.text + " +10%"
	Style.desactiver(_volume_moins, reglages.volume_son <= 0)
	Style.desactiver(_volume_plus, reglages.volume_son >= 100)
	_valeur_volume.text = Langues.texte("ATELIER_POURCENT", [reglages.volume_son])
	_rangee_volume.modulate.a = 1.0 if reglages.son else 0.62


func _sur_demarrage(actif: bool) -> void:
	demarrage.activer(actif)
	_relire_demarrage()
	_son_clic()
	reglage_change.emit("demarrage")


func _sur_masquer(actif: bool) -> void:
	reglages.bande_masquee = actif
	_actualiser_aide_bande()
	_son_clic()
	reglage_change.emit("bande_masquee")


func _sur_flashs(actif: bool) -> void:
	reglages.flashs = actif
	aventure.combat.flashs = actif
	_son_clic()
	reglage_change.emit("flashs")


func _sur_langue(code: String) -> void:
	reglages.langue = code
	_son_clic()
	reglage_change.emit("langue")
