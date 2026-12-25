## Le panneau du joueur : Aventure, Mon équipe, Inventaire, Expédition, Collection, Village, Fabrication, Ressources, Réglages (son,
## démarrage avec Windows, bande masquée, langue). Construit par le code ; scripts/interface/interface.gd le pose dans
## une fenêtre au-dessus de la bande, scripts/interface/apercu_panneau.gd seul dans l'image des captures.
##
## Le jeu reste maître des règles. L'interface enregistre les choix acceptés.
extends PanelContainer

signal fermeture_demandee
signal quitter_demande
signal retour_consulte
signal revelation_lue(uid: int)
## "son", "volume_son", "demarrage", "bande_masquee", "langue", "vue", "au_dessus" ou "objectif".
signal reglage_change(cle: String)
signal son_demande(motif: String)

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Guide := preload("res://scripts/interface/guide.gd")
const BilanRetour := preload("res://scripts/interface/bilan_retour.gd")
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
const Aventure := preload("res://scripts/interface/aventure.gd")
const Pancarte := preload("res://scripts/interface/pancarte.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const DemarrageWindows := preload("res://scripts/interface/demarrage_windows.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Carte := preload("res://scripts/interface/carte_mon.gd")
const Vignette := Carte.Vignette
const Etoiles := Carte.Etoiles
const Etat := Carte.Etat
## Toute forme passe par le dessin lissé : jamais de bord en escalier (AGENTS.md, Style).
const Lisse := preload("res://scripts/dessin_lisse.gd")

const TAILLE := Vector2i(1200, 602)
## Le rail d'onglets, à gauche sur toute la hauteur.
const ZONE_RAIL := Rect2(12, 12, 84, 578)
## La place d'une page, à droite du rail. Une page refaite reçoit le panneau entier (1200 × 602, repère des images
## cibles) et pose son contenu ici ; elle le dit par `var page_refaite := true` dans son script.
const ZONE_PAGE := Rect2(112, 12, 1074, 578)
## « ? » et « × » : aucune page n'y pose rien.
const ZONE_BOUTONS := Rect2(1098, 14, 88, 36)
## Les pages pas encore refaites gardent leur repère de 1176 × 541, réduit pour tenir sous les deux boutons.
const TAILLE_ANCIENNE := Vector2(1176, 541)
const ANCIENNE := Rect2(110, 64, 1078, 496)
const COLONNES := 5
## Les quantités et rythmes de l'onglet Ressources se relisent à ce pas (secondes), panneau ouvert seulement.
const PERIODE_RESSOURCES := 1.0

enum Onglet { COLLECTION, VILLAGE, ATELIER, RESSOURCES, REGLAGES, EXPEDITION, EQUIPE, INVENTAIRE }
## Ce que montre le cadre à droite de la grille : le Mon choisi, les trois places du combinateur ou les deux parents.
enum Vue { STATS, COMBINATEUR, NURSERIE }

const CLES_ONGLETS := ["ONGLET_COLLECTION", "ONGLET_VILLAGE", "ONGLET_ATELIER", "ONGLET_RESSOURCES",
	"ONGLET_REGLAGES", "ONGLET_EXPEDITION", "ONGLET_EQUIPE", "ONGLET_INVENTAIRE"]
## Ce que dit la pancarte de chaque onglet qui s'ouvre en cours de partie (scripts/jeu/onglets.gd).
const CLES_PANCARTES := {"village": "PANCARTE_VILLAGE", "collection": "PANCARTE_COLLECTION",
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
var expedition: Expedition
var mon_equipe: MonEquipe
var duels: HistoriqueDuels
var inventaire: Inventaire
var atelier: Atelier
var aventure: Aventure
var fiche_mon: FicheMon
var combinateur: Combinateur
var nurserie: Nurserie
var bilan_retour: BilanRetour
var revelation: RevelationRare
var _fond: StyleBoxTexture = Style.fond_panneau().duplicate()
var _contenu := Control.new()
## Toutes les pages ; dedans, l'hôte réduit de celles qui ne sont pas encore refaites.
var _zone_pages := Control.new()
var _hote := Control.new()
var _rail := VBoxContainer.new()
var _repere_retour: Panel

var _direct := Button.new()
var _aide := Button.new()
var _guide: Guide
var _focus_avant_guide: Control
var _titres: Dictionary = {}
var _feuille := Panel.new()
var _boutons_onglets: Array[Button] = []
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
var _stats_collection := Control.new()
var _nom := Label.new()
var _puce := Style.Puce.new("", 30)
var _niveau_fiche := Label.new()
var _statut := Label.new()
var _ouvrir := Button.new()
var _variantes := Label.new()
var _etoiles_fiche := Etoiles.new([] as Array[bool], 12.0)
## Ressource → {nom, quantite, rythme} (Labels).
var _lignes_ressources: Dictionary = {}
var _oeuf: Label = null
## Bas de l'onglet Ressources (AGENTS.md, Économie) : Essences de biome, couveuses et carburant automatique.
## Essence → Label du stock.
var essences: Dictionary = {}
## Une entrée par place de couveuse : {etat: Label, barre: ProgressBar}.
var couveuses: Array[Dictionary] = []
var debloquer_couveuse := Button.new()
var _cout_couveuse := HBoxContainer.new()
var festin := CheckButton.new()
var etat_festin := Label.new()
## ×1, ×2, ×3 : un seul enfoncé.
var surchauffes: Array[Button] = []
var _debit_surchauffe := HBoxContainer.new()
var _etat_surchauffe := Label.new()
## [Label, clé] des titres de l'onglet Ressources à retraduire.
var _titres_ressources: Array = []
var _case_son: CheckButton = null
var _rangee_volume := HBoxContainer.new()
var _titre_volume := Label.new()
var _volume_moins := Button.new()
var _curseur_volume := HSlider.new()
var _volume_plus := Button.new()
var _valeur_volume := Label.new()
var _case_demarrage: CheckButton = null
var _case_masquer: CheckButton = null
var _case_dessus := CheckButton.new()
var _vues: Array[Button] = []
var _aide_bande := Label.new()
var _quitter := Button.new()
var _licences := Button.new()
var _options := Panel.new()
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
func montrer_onglet(nouvel_onglet: Onglet, direct := false) -> void:
	if _guide != null and _guide.visible:
		_basculer_guide()
	if duels != null:
		duels.set_process(false)
		duels.hide()
	onglet = nouvel_onglet
	aventure.visible = direct and onglet == Onglet.EXPEDITION
	_direct.set_pressed_no_signal(aventure.visible)
	for i: int in _pages.size():
		_pages[i].visible = not aventure.visible and _pages[i] == _pages[onglet]
		_boutons_onglets[i].set_pressed_no_signal(not aventure.visible and i == onglet)
	_suivre_clavier_du_rail()
	_feuille.visible = expedition.visible and expedition.get_parent() == _hote
	if not aventure.visible:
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
		elif fiche_mon.is_visible_in_tree():
			var origine := fiche_mon.competences if fiche_mon.arbre != null else fiche_mon.propriete
			if fiche_mon.retour():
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


func ouvrir_fiche(uid: int) -> void:
	montrer_onglet(Onglet.VILLAGE)
	fiche_mon.choisir(uid)


func _ouvrir_inventaire(uid: int, place: String) -> void:
	montrer_onglet(Onglet.INVENTAIRE)
	inventaire.ouvrir(uid, place)
	inventaire.places[place].grab_focus()


func _voir_piece(id: int) -> void:
	montrer_onglet(Onglet.INVENTAIRE)
	inventaire.montrer_piece(id)


func _actualiser_groupe() -> void:
	mon_equipe.actualiser()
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
	_direct.text = Langues.texte("BANDE_AVENTURE")
	for i: int in _boutons_onglets.size():
		_boutons_onglets[i].text = Langues.texte(CLES_ONGLETS[i])
		if _titres.has(i):
			_titres[i].text = _boutons_onglets[i].text
	_ecrire_pancarte()
	_fermer.tooltip_text = Langues.texte("PANNEAU_FERMER")
	_aide.tooltip_text = Langues.texte("GUIDE_AIDE") + " (F1)"
	_aide.accessibility_name = _aide.tooltip_text
	if _guide != null and _guide.visible:
		_guide.actualiser(partie, reglages.objectif)
	if bilan_retour != null:
		_titres[Onglet.RESSOURCES].text = Langues.texte("RETOUR_STOCK")
		_boutons_onglets[Onglet.RESSOURCES].tooltip_text = Langues.texte("RETOUR_TITRE")
		bilan_retour.traduire()
	for i: int in _vues_collection.size():
		_vues_collection[i].text = Langues.texte(CLES_COLLECTION[i])
	combinateur.actualiser()
	nurserie.actualiser()
	for cle: String in Partie.Caracteristiques.APTITUDES:
		(_stats_collection.get_node("Nom_" + cle) as Label).text = FicheMon.Village.nom(cle)
	_remplir_collection()
	_remplir_ressources()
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
	if fiche_mon != null and fiche_mon.visible:
		fiche_mon.rafraichir()
	_case_son.text = Langues.texte("REGLAGE_SON")
	_case_son.set_pressed_no_signal(reglages.son)
	_actualiser_volume()
	_case_demarrage.text = Langues.texte("REGLAGE_DEMARRAGE")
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
		elif onglet == Onglet.COLLECTION:
			_suivre_machine()
		else:
			fiche_mon.rafraichir()


func _construire() -> void:
	add_child(_contenu)
	_zone_pages.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_zone_pages.mouse_filter = MOUSE_FILTER_IGNORE
	_contenu.add_child(_zone_pages)
	_placer_ancienne(_hote)
	_zone_pages.add_child(_hote)
	_construire_rail()
	_feuille.add_theme_stylebox_override("panel", Style.boite(Style.CREME, Style.OR, 2, 16, 0, 0))
	_feuille.position = Vector2(158, -4)
	_feuille.size = Vector2(860, 549)
	_hote.add_child(_feuille)
	aventure = Aventure.new(partie)
	aventure.voir_carnet.connect(_ouvrir_carnet)
	_loger(aventure)
	fiche_mon = FicheMon.new(partie)
	mon_equipe = MonEquipe.new(partie)
	mon_equipe.voir_duels.connect(_ouvrir_duels)
	fiche_mon.detaillee.collection = collection
	fiche_mon.voir_inventaire.connect(_ouvrir_inventaire)
	mon_equipe.voir_fiche.connect(func(uid: int) -> void:
		ouvrir_fiche(uid)
		fiche_mon.montrer_propriete())
	mon_equipe.voir_competences.connect(func(uid: int) -> void:
		ouvrir_fiche(uid)
		fiche_mon.competences.pressed.emit())
	mon_equipe.voir_expedition.connect(func() -> void:
		montrer_onglet(Onglet.EXPEDITION)
		expedition.montrer_preparation())
	mon_equipe.voir_inventaire.connect(_ouvrir_inventaire)
	inventaire = Inventaire.new(partie)
	inventaire.fabrication.connect(montrer_onglet.bind(Onglet.ATELIER))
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
	nurserie = Nurserie.new(partie)
	nurserie.modification.connect(_mons_occupes)
	nurserie.ouvrir_fiche.connect(ouvrir_fiche)
	for machine: CadreCollection in [combinateur, nurserie]:
		machine.selection_changee.connect(_marquer_choisies)
	for page: Control in [_page_collection(), fiche_mon, atelier, _page_ressources(), _page_reglages(),
			expedition, mon_equipe, inventaire]:
		if page.get_parent() == null:
			_loger(page)
			if page == expedition and page.get_parent() == _hote:
				page.set_anchors_preset(PRESET_TOP_LEFT)
				page.position = Vector2(168, 0)
				page.size = Vector2(840, 540)
		_pages.append(page)
	pancarte.pressed.connect(func() -> void:
		_son_clic()
		montrer_onglet(Onglet[pancarte.noms[0].to_upper()]))
	pancarte.finie.connect(func() -> void:
		partie.onglets.annonces.append_array(pancarte.noms)
		_suivre_onglets())
	aventure.get_parent().add_child(pancarte)


## Une page refaite occupe le panneau entier ; les autres entrent, réduites, à droite du rail.
func _loger(page: Control) -> void:
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var refaite := page == _page_de_collection or "page_refaite" in page
	(_zone_pages if refaite else _hote).add_child(page)


static func _placer_ancienne(cadre: Control) -> void:
	cadre.position = ANCIENNE.position
	cadre.size = TAILLE_ANCIENNE
	# Arrondie au 1/128 : une échelle exacte en binaire ne fait pas déborder une ligne d'une fraction de pixel.
	var echelle := minf(ANCIENNE.size.x / TAILLE_ANCIENNE.x, ANCIENNE.size.y / TAILLE_ANCIENNE.y)
	cadre.scale = Vector2.ONE * floorf(echelle * 128) / 128
	cadre.mouse_filter = MOUSE_FILTER_IGNORE


func _construire_rail() -> void:
	var fond := Panel.new()
	fond.name = "Rail"
	fond.position = ZONE_RAIL.position
	fond.size = ZONE_RAIL.size
	fond.add_theme_stylebox_override("panel", Style.rail())
	_contenu.add_child(fond)
	_rail.position = Vector2(5, 5)
	_rail.size = ZONE_RAIL.size - Vector2(10, 10)
	_rail.add_theme_constant_override("separation", 1)
	fond.add_child(_rail)
	var groupe := ButtonGroup.new()
	_ajouter_onglet(_direct, "aventure", groupe, montrer_onglet.bind(Onglet.EXPEDITION, true))
	for i: int in CLES_ONGLETS.size():
		var bouton := Button.new()
		_ajouter_onglet(bouton, _nom_onglet(i), groupe, montrer_onglet.bind(i))
		_boutons_onglets.append(bouton)
	_rail.move_child(_boutons_onglets[Onglet.EQUIPE], 1)
	_rail.move_child(_boutons_onglets[Onglet.INVENTAIRE], 2)
	_rail.move_child(_boutons_onglets[Onglet.EXPEDITION], 3)
	_place_libre.name = "PlaceLibre"
	_place_libre.mouse_filter = MOUSE_FILTER_IGNORE
	_place_libre.size_flags_vertical = SIZE_EXPAND_FILL
	_rail.add_child(_place_libre)
	_rail.move_child(_place_libre, _boutons_onglets[Onglet.REGLAGES].get_index())
	for nom: String in CLES_PANCARTES:
		var bouton := _boutons_onglets[Onglet[nom.to_upper()]]
		var anneau := Panel.new()
		anneau.mouse_filter = MOUSE_FILTER_IGNORE
		anneau.add_theme_stylebox_override("panel", Style.boite(Color.TRANSPARENT, Style.REUSSITE, 3, 17, 0, 0))
		bouton.add_child(anneau)
		anneau.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_point_vert(anneau, 3)
		_anneaux[nom] = anneau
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


func _ajouter_onglet(bouton: Button, icone: String, groupe: ButtonGroup, ouvrir: Callable) -> void:
	Style.onglet_rail(bouton)
	bouton.icon = Style.icone(icone)
	bouton.custom_minimum_size = Vector2(74, 62)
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
		if not "page_refaite" in _guide:
			_placer_ancienne(_guide)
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


func _texte_clair(label: Label, taille: int) -> void:
	label.add_theme_font_override("font", theme.get_font("font", "Button"))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", Style.CREME)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _pastille(taille: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Style.police("Segoe UI"))
	label.add_theme_font_size_override("font_size", taille)
	var fond := Style.dore().duplicate() as StyleBoxTexture
	fond.content_margin_left = 18
	fond.content_margin_right = 18
	label.add_theme_stylebox_override("normal", fond)
	label.custom_minimum_size.y = 40
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	label.size_flags_horizontal = SIZE_SHRINK_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _page(id: Onglet, infos: Array[Label]) -> Control:
	var page := Control.new()
	var entete := Panel.new()
	entete.position = Vector2(138, 22)
	entete.size = Vector2(900, 72)
	entete.add_theme_stylebox_override("panel", Style.cuir())
	page.add_child(entete)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 20)
	ligne.position = Vector2(29, 0)
	ligne.size = Vector2(842, 72)
	entete.add_child(ligne)
	var titre := Label.new()
	_texte_clair(titre, 36)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	titre.size_flags_horizontal = SIZE_EXPAND_FILL
	ligne.add_child(titre)
	_titres[id] = titre
	for info: Label in infos:
		ligne.add_child(info)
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
	Style.barre(_avancement, Color("ffe45c"), Color(Style.BLANC, 0.33))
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
	var socle := Style.Socle.new()
	socle.position = Vector2(10, 200)
	socle.size = Vector2(352, 108)
	_cadre_portrait.add_child(socle)
	_portrait.position = Vector2(56, 6)
	_portrait.size = Vector2(262, 262)
	_portrait.pivot_offset = Vector2(131, 262)
	_portrait.cadrer(262, Vector2(131, 262))
	_portrait.avec_ombre = false
	_cadre_portrait.add_child(_portrait)
	var carte := Panel.new()
	carte.position = Vector2(12, 290)
	carte.size = Vector2(350, 242)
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
	_stats_collection.position = Vector2(18, 68)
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
	_ouvrir.position = Vector2(18, 183)
	_ouvrir.size = Vector2(314, 38)
	_ouvrir.pressed.connect(_ouvrir_active)
	carte.add_child(_ouvrir)


## Le point est dans le bouton existant. Il ne prend ni place ni clic.
func signaler_retour() -> void:
	_repere_retour = _point_vert(_boutons_onglets[Onglet.RESSOURCES])


## Dans le coin de l'onglet, à la même place pour un retour à lire et pour un onglet neuf.
static func _point_vert(parent: Control, bord := 0) -> Panel:
	var point := Panel.new()
	point.mouse_filter = MOUSE_FILTER_IGNORE
	point.add_theme_stylebox_override("panel", Style.boite(Style.VERT, Style.CONTOUR, 1, 5, 0, 0))
	parent.add_child(point)
	point.set_anchors_preset(PRESET_TOP_RIGHT)
	point.offset_left = -14 - bord
	point.offset_right = -4 - bord
	point.offset_top = 4 + bord
	point.offset_bottom = 14 + bord
	return point


func _suivre_bilan() -> void:
	if bilan_retour.poste.is_empty():
		_ouvrir_carnet(0)
	else:
		_voir_batiment(bilan_retour.poste)


func _page_ressources() -> Control:
	_oeuf = _pastille(22)
	var page := _page(Onglet.RESSOURCES, [_oeuf])
	var avec_recu := bilan_retour != null
	if avec_recu:
		page.add_child(bilan_retour)
	# Avec le reçu du retour (en bas, y = 337), les cartes perdent leur dessin pour laisser la place aux brûleurs.
	var haut := 102.0
	var hauteur := 126.0 if avec_recu else 246.0
	var x := BilanRetour.MARGE
	for poste: Dictionary in partie.postes():
		var cadre := Panel.new()
		cadre.position = Vector2(x, haut)
		cadre.size = Vector2(BilanRetour.LARGEUR, hauteur)
		cadre.add_theme_stylebox_override("panel", Style.cuir())
		page.add_child(cadre)
		var colonne := VBoxContainer.new()
		colonne.position = Vector2(10, 6 if avec_recu else 12)
		colonne.size = cadre.size - Vector2(20, 18 if avec_recu else 24)
		colonne.alignment = BoxContainer.ALIGNMENT_CENTER
		colonne.add_theme_constant_override("separation", 2 if avec_recu else 5)
		cadre.add_child(colonne)
		if not avec_recu:
			var illustration := TextureRect.new()
			illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			illustration.texture = Style.illustration(poste.id)
			illustration.custom_minimum_size.y = 96
			colonne.add_child(illustration)
		var nom := Label.new()
		_texte_clair(nom, 22 if avec_recu else 27)
		colonne.add_child(nom)
		var quantite := _pastille(24)
		colonne.add_child(quantite)
		var bas := HBoxContainer.new()
		bas.alignment = BoxContainer.ALIGNMENT_CENTER
		bas.add_theme_constant_override("separation", 10)
		colonne.add_child(bas)
		var rythme := Label.new()
		_texte_clair(rythme, 18 if avec_recu else 21)
		bas.add_child(rythme)
		var plafond := Label.new()
		_texte_clair(plafond, 14)
		plafond.add_theme_color_override("font_color", Style.OR)
		bas.add_child(plafond)
		_lignes_ressources[poste.ressource] = {"nom": nom, "quantite": quantite, "rythme": rythme, "plafond": plafond,
			"poste": poste.id}
		x += BilanRetour.PAS
	var bande := HBoxContainer.new()
	bande.position = Vector2(BilanRetour.MARGE, haut + hauteur + 8)
	bande.size = Vector2(BilanRetour.PAS * partie.postes().size() - BilanRetour.ECART, 98 if avec_recu else 140)
	bande.add_theme_constant_override("separation", BilanRetour.ECART)
	page.add_child(bande)
	_bloc_essences(bande)
	_bloc_couveuses(bande)
	_bloc_carburant(bande)
	return page


## Essences, couveuses, carburant : 1102 + 2 écarts = la largeur des quatre cartes (4 × 283 - 10).
const LARGEURS_BAS := [262, 400, 440]


## Un cadre de la bande du bas : son titre, puis ses rangées.
func _bloc(bande: HBoxContainer, cle: String, largeur: float) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = cle
	cadre.custom_minimum_size.x = largeur
	cadre.add_theme_stylebox_override("panel", FicheMon.Village.cuir(12, 5))
	bande.add_child(cadre)
	var colonne := VBoxContainer.new()
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_theme_constant_override("separation", 3)
	cadre.add_child(colonne)
	var titre := Label.new()
	_texte_clair(titre, 15)
	titre.add_theme_color_override("font_color", Style.OR)
	colonne.add_child(titre)
	_titres_ressources.append([titre, cle])
	return colonne


static func _icone(id: String, cote: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = Objets.illustration(id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(cote, cote)
	image.size_flags_vertical = SIZE_SHRINK_CENTER
	return image


func _petit(label: Label, taille := 14) -> Label:
	label.add_theme_font_override("font", theme.get_font("font", "Button"))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", Style.CREME)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _bouton_compact(bouton: Button) -> Button:
	bouton.add_theme_font_size_override("font_size", 14)
	bouton.custom_minimum_size.y = 28
	bouton.size_flags_vertical = SIZE_SHRINK_CENTER
	return bouton


## Montants avec l'icône vectorielle de chaque ressource (« 40 » à côté du minerai…).
func _montants(boite: HBoxContainer, montants: Dictionary, prefixe := "") -> void:
	for enfant: Node in boite.get_children():
		enfant.free()
	for id: String in montants:
		boite.add_child(_icone(id, 16))
		var nombre := _petit(Label.new(), 12)
		nombre.text = prefixe + str(roundi(float(montants[id])))
		nombre.tooltip_text = Langues.ressource(id)
		nombre.mouse_filter = MOUSE_FILTER_PASS
		boite.add_child(nombre)


## Liées au compte, jamais sur le marché Steam (AGENTS.md, Économie, point 2).
func _bloc_essences(bande: HBoxContainer) -> void:
	var colonne := _bloc(bande, "RESSOURCES_ESSENCES", LARGEURS_BAS[0])
	var ligne := HBoxContainer.new()
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", 4)
	colonne.add_child(ligne)
	for essence: String in partie.aventure.essences():
		var icone := _icone(essence, 36)
		icone.mouse_filter = MOUSE_FILTER_PASS
		ligne.add_child(icone)
		var nombre := _petit(Label.new(), 18)
		nombre.custom_minimum_size.x = 30
		nombre.mouse_filter = MOUSE_FILTER_PASS
		ligne.add_child(nombre)
		essences[essence] = nombre


func _bloc_couveuses(bande: HBoxContainer) -> void:
	var colonne := _bloc(bande, "RESSOURCES_COUVEUSES", LARGEURS_BAS[1])
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	colonne.add_child(ligne)
	for place: int in 2:
		var case := VBoxContainer.new()
		case.size_flags_horizontal = SIZE_EXPAND_FILL
		case.alignment = BoxContainer.ALIGNMENT_CENTER
		case.add_theme_constant_override("separation", 3)
		ligne.add_child(case)
		var etat := _petit(Label.new())
		etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		case.add_child(etat)
		var barre := ProgressBar.new()
		FicheMon.Village.jauge(barre)
		barre.max_value = 1.0
		barre.step = 0.0
		case.add_child(barre)
		couveuses.append({"etat": etat, "barre": barre})
		if place == 1:
			_bouton_compact(debloquer_couveuse)
			debloquer_couveuse.name = "DebloquerCouveuse"
			debloquer_couveuse.add_theme_stylebox_override("normal", Style.dore())
			debloquer_couveuse.pressed.connect(_debloquer_couveuse)
			case.add_child(debloquer_couveuse)
			_cout_couveuse.alignment = BoxContainer.ALIGNMENT_CENTER
			_cout_couveuse.add_theme_constant_override("separation", 2)
			case.add_child(_cout_couveuse)


## Festin (interrupteur) et Surchauffe (×1 à ×3) : une fois réglés, ils tournent seuls et attendent sans stock.
func _bloc_carburant(bande: HBoxContainer) -> void:
	var colonne := _bloc(bande, "CARBURANT_TITRE", LARGEURS_BAS[2])
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 8)
	colonne.add_child(ligne)
	festin.name = "Festin"
	_bouton_compact(festin)
	for couleur: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		festin.add_theme_color_override(couleur, Style.CREME)
	for couleur: String in ["font_hover_color", "font_hover_pressed_color"]:
		festin.add_theme_color_override(couleur, Style.OR)
	festin.toggled.connect(_basculer_festin)
	ligne.add_child(festin)
	ligne.add_child(_petit(etat_festin, 13))
	var reglage := HBoxContainer.new()
	reglage.add_theme_constant_override("separation", 4)
	colonne.add_child(reglage)
	var titre := _petit(Label.new())
	reglage.add_child(titre)
	_titres_ressources.append([titre, "CARBURANT_SURCHAUFFE"])
	var groupe := ButtonGroup.new()
	for niveau: int in range(1, partie.carburant.niveaux_surchauffe() + 1):
		var bouton := _bouton_compact(Button.new())
		bouton.name = "Surchauffe%d" % niveau
		bouton.text = "×%d" % niveau
		bouton.toggle_mode = true
		bouton.button_group = groupe
		bouton.custom_minimum_size.x = 36
		bouton.pressed.connect(_choisir_surchauffe.bind(niveau))
		reglage.add_child(bouton)
		surchauffes.append(bouton)
	var espace := Control.new()
	espace.custom_minimum_size.x = 4
	reglage.add_child(espace)
	_debit_surchauffe.add_theme_constant_override("separation", 2)
	reglage.add_child(_debit_surchauffe)
	reglage.add_child(_petit(_etat_surchauffe, 13))


func _basculer_festin(actif: bool) -> void:
	partie.activer_festin(actif)
	_remplir_ressources()


func _choisir_surchauffe(niveau: int) -> void:
	partie.choisir_surchauffe(niveau)
	_remplir_ressources()


func _debloquer_couveuse() -> void:
	if partie.debloquer_couveuse_2():
		_remplir_ressources()


func _page_reglages() -> Control:
	var fond := _page(Onglet.REGLAGES, [])
	_licences.name = "Licences"
	_licences.pressed.connect(_basculer_licences)
	_quitter.name = "Quitter"
	_quitter.pressed.connect(quitter_demande.emit)
	tout_ouvrir.name = "ToutOuvrir"
	tout_ouvrir.pressed.connect(func() -> void:
		_son_clic()
		partie.onglets.tout_ouvrir())
	var ligne: HBoxContainer = _titres[Onglet.REGLAGES].get_parent()
	for bouton: Button in [tout_ouvrir, _licences, _quitter]:
		bouton.size_flags_vertical = SIZE_SHRINK_CENTER
		bouton.custom_minimum_size = Vector2(126, 40)
		bouton.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		bouton.add_theme_font_size_override("font_size", 17)
		ligne.add_child(bouton)
	_options.position = Vector2(138, 104)
	_options.size = Vector2(900, 429)
	_options.add_theme_stylebox_override("panel", Style.cuir())
	fond.add_child(_options)
	var page := VBoxContainer.new()
	page.position = Vector2(30, 14)
	page.size = Vector2(840, 401)
	page.add_theme_constant_override("separation", 4)
	_options.add_child(page)
	var vues := HBoxContainer.new()
	vues.custom_minimum_size.y = 36
	page.add_child(vues)
	var selection := ButtonGroup.new()
	for vue: String in Reglages.VUES:
		var bouton := Button.new()
		Style.onglet(bouton)
		bouton.button_group = selection
		bouton.pressed.connect(_sur_vue.bind(vue))
		_vues.append(bouton)
		vues.add_child(bouton)
	_aide_bande.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte_clair(_aide_bande, 14)
	# Le calcul de hauteur du texte replié précède le premier rangement du VBox.
	_aide_bande.size = Vector2(page.size.x, 42)
	_aide_bande.custom_minimum_size.y = 42
	page.add_child(_aide_bande)
	_case_dessus.toggled.connect(_sur_dessus)
	page.add_child(_case_dessus)
	_case_son = CheckButton.new()
	_case_son.toggled.connect(_sur_son)
	page.add_child(_case_son)
	_rangee_volume.name = "RangeeVolume"
	_rangee_volume.custom_minimum_size.y = 32
	_rangee_volume.add_theme_constant_override("separation", 12)
	page.add_child(_rangee_volume)
	_texte_clair(_titre_volume, 17)
	_titre_volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_titre_volume.custom_minimum_size.x = 120
	_rangee_volume.add_child(_titre_volume)
	for paire: Array in [[_volume_moins, "-", -10, "VolumeMoins"], [_volume_plus, "+", 10, "VolumePlus"]]:
		var b: Button = paire[0]
		b.name = paire[3]
		b.text = paire[1]
		b.custom_minimum_size = Vector2(30, 26)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 16)
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.pressed.connect(_pas_volume.bind(paire[2]))
	_rangee_volume.add_child(_volume_moins)
	_curseur_volume.name = "CurseurVolume"
	_curseur_volume.min_value = 0
	_curseur_volume.max_value = 100
	_curseur_volume.step = 1
	_curseur_volume.focus_mode = FOCUS_CLICK
	_curseur_volume.size_flags_horizontal = SIZE_EXPAND_FILL
	_curseur_volume.size_flags_vertical = SIZE_SHRINK_CENTER
	_curseur_volume.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_styliser_curseur(_curseur_volume)
	_curseur_volume.value_changed.connect(_sur_volume)
	_curseur_volume.drag_ended.connect(_sur_fin_volume)
	_rangee_volume.add_child(_curseur_volume)
	_rangee_volume.add_child(_volume_plus)
	_valeur_volume.name = "ValeurVolume"
	_texte_clair(_valeur_volume, 17)
	_valeur_volume.add_theme_color_override("font_color", Style.OR)
	_valeur_volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_valeur_volume.custom_minimum_size.x = 60
	_rangee_volume.add_child(_valeur_volume)
	_case_demarrage = CheckButton.new()
	Style.desactiver(_case_demarrage, demarrage == null or not DemarrageWindows.disponible())
	_case_demarrage.toggled.connect(_sur_demarrage)
	page.add_child(_case_demarrage)
	_case_masquer = CheckButton.new()
	_case_masquer.toggled.connect(_sur_masquer)
	page.add_child(_case_masquer)
	for case_option: CheckButton in [_case_dessus, _case_son, _case_demarrage, _case_masquer]:
		case_option.custom_minimum_size.y = 38
	for ancre: Control in [_case_dessus, _rangee_volume, _case_demarrage, _case_masquer]:
		var filet := ColorRect.new()
		filet.color = Color(Style.CREME, 0.28)
		filet.custom_minimum_size.y = 1
		filet.mouse_filter = MOUSE_FILTER_IGNORE
		page.add_child(filet)
		page.move_child(filet, ancre.get_index() + 1)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 6)
	page.add_child(rangee)
	_titre_langue = Label.new()
	_texte_clair(_titre_langue, 21)
	_titre_langue.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_titre_langue.custom_minimum_size.y = 38
	_titre_langue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rangee.add_child(_titre_langue)
	var groupe := ButtonGroup.new()
	for code: String in Langues.CODES:
		var bouton := Button.new()
		bouton.button_group = groupe
		bouton.custom_minimum_size.x = 116
		Style.onglet(bouton)
		bouton.size_flags_horizontal = SIZE_SHRINK_CENTER
		bouton.pressed.connect(_sur_langue.bind(code))
		rangee.add_child(bouton)
		_boutons_langues[code] = bouton
	_texte_clair(_etat_sauvegarde, 15)
	_etat_sauvegarde.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(_etat_sauvegarde)
	return fond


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
	_etat_sauvegarde.add_theme_color_override("font_color", Style.ORANGE if alerte else Style.OR)
	_quitter.text = Langues.texte("JEU_QUITTER" if partie.sans_ecriture() else "JEU_SAUVER_QUITTER")
	_licences.text = Langues.texte("JEU_LICENCES" if _options.visible else "CARNET_RETOUR")
	_boutons_onglets[Onglet.REGLAGES].text = ("! " if alerte else "") + Langues.texte("ONGLET_REGLAGES")


func _basculer_licences() -> void:
	if _notices == null:
		_notices = TextEdit.new()
		_notices.name = "Notices"
		_notices.position = _options.position
		_notices.size = _options.size
		_notices.editable = false
		_notices.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		_notices.add_theme_stylebox_override("read_only", Style.boite(Style.CREME, Style.CONTOUR, 3, 10, 20, 12))
		_notices.add_theme_color_override("font_readonly_color", Style.CONTOUR)
		_notices.add_theme_font_size_override("font_size", 16)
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


func _remplir_collection(reprendre_clavier := false) -> void:
	if _grille == null:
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
		else 130 + Style.fonte(800).get_string_size(_titres[Onglet.COLLECTION].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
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
		if partie.steam.liee(uid):
			fiche_mon.montrer_propriete()


func _remplir_ressources() -> void:
	if partie == null:
		return
	if bilan_retour != null:
		bilan_retour.actualiser_conseil(reglages.objectif)
	var gains := partie.revenus()
	var brule := partie.consommation_par_heure()
	for ressource: String in _lignes_ressources:
		var ligne: Dictionary = _lignes_ressources[ressource]
		(ligne["nom"] as Label).text = Langues.ressource(ressource)
		(ligne["quantite"] as Label).text = FicheMon.Village.stock(partie.ressources[ressource])
		# Débit net : la production du village moins ce que brûlent le Festin et la Surchauffe.
		var carburant := float(brule.get(ressource, 0.0))
		var net: float = float(gains[ligne.poste]) - carburant
		var rythme := ligne["rythme"] as Label
		rythme.text = Langues.texte("RESSOURCES_PAR_HEURE" if net >= 0.0 else "RESSOURCES_PERTE_HEURE", [Langues.taux(absf(net))])
		rythme.tooltip_text = Langues.texte("RESSOURCES_DEBIT", [Langues.taux(float(gains[ligne.poste])),
			Langues.taux(-carburant if carburant > 0.0 else 0.0)])
		rythme.mouse_filter = MOUSE_FILTER_STOP
		rythme.add_theme_color_override("font_color", Style.CREME if net >= 0.0 else Style.ROSE.lightened(0.5))
		(ligne["plafond"] as Label).text = Langues.texte("RESSOURCES_PLAFOND", [roundi(partie.plafond_ressource(ressource))])
	var taux := partie.avancement_oeuf()
	_oeuf.text = Langues.texte("RESSOURCES_COUVEUSE_VIDE") if taux < 0 else Langues.texte("RESSOURCES_OEUF", [int(taux * 100)])
	_oeuf.tooltip_text = Langues.texte("NUR_AUTO", [_oeuf.text])
	_oeuf.mouse_filter = MOUSE_FILTER_STOP
	_remplir_economie()


func _remplir_economie() -> void:
	for pair: Array in _titres_ressources:
		(pair[0] as Label).text = Langues.texte(pair[1])
	for essence: String in essences:
		var nombre := essences[essence] as Label
		nombre.text = str(floori(float(partie.ressources.get(essence, 0.0))))
		nombre.tooltip_text = "%s · %s" % [Langues.ressource(essence), Langues.texte("RESSOURCES_LIEES")]
	var avancements := partie.avancement_oeufs()
	var ouverte := partie.places_couveuse() > 1
	for place: int in couveuses.size():
		var etat := couveuses[place].etat as Label
		var barre := couveuses[place].barre as ProgressBar
		var avance: float = avancements[place] if place < avancements.size() else -1.0
		var libre := place < partie.places_couveuse()
		etat.visible = libre
		barre.visible = libre
		etat.text = Langues.texte("COUVEUSE_PLACE", [place + 1, Langues.texte("RESSOURCES_COUVEUSE_VIDE") if avance < 0
			else Langues.texte("RESSOURCES_OEUF", [int(avance * 100)])])
		barre.value = maxf(avance, 0.0)
	debloquer_couveuse.visible = not ouverte
	_cout_couveuse.visible = not ouverte
	if not ouverte:
		debloquer_couveuse.text = Langues.texte("COUVEUSE_DEBLOQUER")
		Style.desactiver(debloquer_couveuse, not partie.peut_debloquer_couveuse_2())
		_montants(_cout_couveuse, partie.cout_couveuse_2())
		debloquer_couveuse.tooltip_text = Langues.texte("COUVEUSE_AIDE")
	var c := partie.carburant
	festin.text = Langues.texte("CARBURANT_FESTIN")
	festin.set_pressed_no_signal(c.festin)
	festin.tooltip_text = Langues.texte("CARBURANT_FESTIN_AIDE")
	var niveau := int(partie.village.niveaux.get("cuisine", 1))
	var bonus := [roundi(c.plats_par_heure(niveau)), roundi(c.bonus_xp_festin(niveau, partie.village.niveau_max()) * 100),
		roundi(c.bonus_aventure_festin(niveau, partie.village.niveau_max()) * 100)]
	if c.festin and not partie.festin_actif():
		etat_festin.text = Langues.texte("CARBURANT_PAUSE")
		etat_festin.add_theme_color_override("font_color", Style.ROSE.lightened(0.5))
	else:
		etat_festin.text = Langues.texte("CARBURANT_FESTIN_DEBIT", bonus)
		etat_festin.add_theme_color_override("font_color", Style.VERT.lightened(0.45) if c.festin else Style.CREME.darkened(0.25))
	for i: int in surchauffes.size():
		surchauffes[i].set_pressed_no_signal(c.surchauffe == i + 1)
		surchauffes[i].tooltip_text = Langues.texte("CARBURANT_SURCHAUFFE_AIDE", [i + 1])
	var cout := c.cout_surchauffe_par_heure()
	_montants(_debit_surchauffe, cout, "-")
	_etat_surchauffe.text = Langues.texte("CARBURANT_GRATUIT" if cout.is_empty() else "CARBURANT_PAR_OEUF")


func _relire_demarrage() -> void:
	if _case_demarrage != null and demarrage != null and not _case_demarrage.disabled:
		_case_demarrage.set_pressed_no_signal(demarrage.est_actif())


# --- Réglages ----------------------------------------------------------------------------------------------------

func _actualiser_aide_bande() -> void:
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


static func _styliser_curseur(curseur: HSlider) -> void:
	var rail := Style.boite(Color(Style.NUIT, 0.55), Color(Style.OR, 0.45), 1, 5, 0, 5)
	var rempli := Style.boite(Style.VERT, Style.OR, 1, 5, 0, 5)
	var survol := Style.boite(Style.OR, Style.CREME, 1, 5, 0, 5)
	curseur.add_theme_stylebox_override("slider", rail)
	curseur.add_theme_stylebox_override("grabber_area", rempli)
	curseur.add_theme_stylebox_override("grabber_area_highlight", survol)
	var icone := _poignee_volume(Style.CREME, Style.CONTOUR)
	var icone_survol := _poignee_volume(Style.OR, Style.CONTOUR)
	curseur.add_theme_icon_override("grabber", icone)
	curseur.add_theme_icon_override("grabber_highlight", icone_survol)
	curseur.add_theme_icon_override("grabber_disabled", icone)


static func _poignee_volume(centre: Color, bord: Color) -> ImageTexture:
	var image := Image.create_empty(20, 20, false, Image.FORMAT_RGBA8)
	var milieu := Vector2(10.0, 10.0)
	for y: int in 20:
		for x: int in 20:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(milieu)
			if d > 9.8:
				continue
			var couleur := centre.lerp(bord, clampf(d - 6.8, 0.0, 1.0))
			couleur.a = clampf(9.6 - d, 0.0, 1.0)
			image.set_pixel(x, y, couleur)
	return ImageTexture.create_from_image(image)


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


func _sur_langue(code: String) -> void:
	reglages.langue = code
	_son_clic()
	reglage_change.emit("langue")
