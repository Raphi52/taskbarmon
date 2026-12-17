## Relecture locale. Seules les données des manches enregistrées font avancer les jauges.
extends Control

signal retour

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Village := preload("res://scripts/interface/village.gd")
const DUREE := 0.85
const ISSUES := {"joueur": "CROISEMENT_VICTOIRE", "fantome": "CROISEMENT_DEFAITE", "egalite": "CROISEMENT_EGALITE"}

var partie: Partie
var lignes: Array[Button] = []
var camps := {}
var manche := 0
var duel := {}
var lecture: Button
var precedent: Button
var suivant: Button
var fermer: Button
var _titre: Label
var _vide: Label
var _scene := Control.new()
var _issue: Label
var _compteur: Label
var _butin: Label
var _temps := 0.0
var _frappe: Tween


func _init(p: Partie) -> void:
	partie = p
	set_process(false)
	fermer = Pose.bouton(self, Rect2(24, 18, 123, 43), retour.emit, 15)
	_titre = Pose.texte(self, Rect2(147, 16, 212, 47), 19, Style.OR)
	for i: int in Partie.JournalDuels.LIMITE:
		var b := Pose.bouton(self, Rect2(24, 75 + i * 89, 324, 80), _choisir.bind(i), 17)
		b.toggle_mode = true
		for etat: String in ["normal", "pressed", "hover", "hover_pressed"]:
			b.get_theme_stylebox(etat).content_margin_left = 82
		_portrait(b, Vector2(49, 70), 1.65)
		lignes.append(b)
	_vide = Pose.texte(self, Rect2(430, 210, 660, 90), 22, Style.CREME)
	_vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vide.add_theme_stylebox_override("normal", Style.cuir())
	add_child(_scene)
	_scene.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	_issue = Pose.texte(_scene, Rect2(469, 11, 590, 54), 23, Style.CREME)
	_issue.add_theme_stylebox_override("normal", Style.capsule())
	_camp("joueur", 567)
	_camp("fantome", 964)
	var vs := Pose.texte(_scene, Rect2(724, 193, 84, 56), 24, Style.CONTOUR)
	vs.add_theme_stylebox_override("normal", Style.dore())
	vs.text = Langues.texte("CROISEMENT_VS")
	_butin = Pose.texte(_scene, Rect2(391, 388, 750, 49), 17, Style.CONTOUR)
	_butin.add_theme_stylebox_override("normal", Style.dore())
	_compteur = Pose.texte(_scene, Rect2(405, 459, 225, 48), 19, Style.OR)
	precedent = Pose.bouton(_scene, Rect2(650, 457, 72, 51), _pas.bind(-1), 23)
	precedent.text = "←"
	lecture = Pose.bouton(_scene, Rect2(734, 457, 262, 51), _lire, 19, Style.OR)
	suivant = Pose.bouton(_scene, Rect2(1008, 457, 72, 51), _pas.bind(1), 23)
	suivant.text = "→"
	partie.duels.ajoute.connect(_ajout)


func _draw() -> void:
	draw_style_box(Style.cuir(), Rect2(10, 7, 352, 524))
	if _scene.visible:
		draw_style_box(Style.cuir(), Rect2(374, 371, 785, 160))


func _portrait(parent: Control, pied: Vector2, taille: float) -> Portrait:
	var v := Portrait.new()
	v.process_mode = PROCESS_MODE_DISABLED
	v.sauvage = true
	v.position = pied
	v.scale = Vector2.ONE * taille
	parent.add_child(v)
	return v


func _camp(id: String, x: int) -> void:
	var nom := Pose.texte(_scene, Rect2(x - 160, 76, 320, 38), 18, Style.CREME)
	nom.add_theme_stylebox_override("normal", Style.cuir())
	var vie := ProgressBar.new()
	Village.jauge(vie)
	vie.position = Vector2(x - 148, 116)
	vie.size = Vector2(296, 15)
	_scene.add_child(vie)
	Pose.image(_scene, Rect2(x - 129, 274, 258, 69), Style.illustration("socle"))
	var v := _portrait(_scene, Vector2(x, 309), 4.1)
	var degats := Pose.texte(_scene, Rect2(x + 76, 158, 66, 42), 21, Style.CREME)
	degats.add_theme_stylebox_override("normal", Style.boite(Style.ROSE, Style.CONTOUR, 2, 16, 0, 0))
	var mon := Pose.texte(_scene, Rect2(x - 155, 322, 310, 39), 17, Style.CONTOUR)
	mon.add_theme_stylebox_override("normal", Style.dore())
	camps[id] = {"nom": nom, "vie": vie, "portrait": v, "degats": degats, "mon": mon, "x": x}


func _habiller(v: Portrait, membre: Dictionary, seuil: int) -> void:
	var fiche: Dictionary = partie.especes[membre.espece]
	var taille := v.scale
	v.configurer(fiche, {"stade": 2 if membre.niveau >= seuil else 1, "variante": membre.variante},
		partie.decalage_teinte(fiche, membre.variante), false)
	v.scale = taille


func ouvrir() -> void:
	show()
	fermer.text = Langues.texte("CARNET_RETOUR")
	_titre.text = Langues.texte("DUELS_TITRE")
	_vide.text = Langues.texte("DUELS_VIDE")
	precedent.tooltip_text = Langues.texte("DUELS_AVANT")
	suivant.tooltip_text = Langues.texte("DUELS_APRES")
	_scene.visible = not partie.duels.entrees.is_empty()
	_vide.visible = not _scene.visible
	if _scene.visible:
		_choisir(0)
		lecture.grab_focus()
	else:
		_liste()
		fermer.grab_focus()
	queue_redraw()


func _ajout() -> void:
	if not visible:
		return
	if duel.is_empty() or not partie.duels.entrees.any(func(d: Dictionary) -> bool: return is_same(d, duel)):
		ouvrir()
	else:
		_liste()


func _liste() -> void:
	for i: int in lignes.size():
		var b := lignes[i]
		b.visible = i < partie.duels.entrees.size()
		if b.visible:
			var d := partie.duels.entrees[i]
			b.set_pressed_no_signal(is_same(duel, d))
			b.text = "%s\n%s" % [d.nom, Langues.texte(ISSUES[d.vainqueur])]
			b.clip_text = true
			b.tooltip_text = d.nom
			_habiller(b.get_child(0), d.fantome[d.manches[0].fantome], d.seuil)


func _choisir(index: int) -> void:
	set_process(false)
	duel = partie.duels.entrees[index]
	_liste()
	var gains: PackedStringArray = [Langues.texte("DUELS_GAINS")]
	for id: String in duel.gains:
		gains.append("+%s %s" % [str(duel.gains[id]).trim_suffix(".0"), Langues.ressource(id)])
	_butin.text = "   ·   ".join(gains)
	Pose.ajuster(_butin, 17)
	_montrer(0)


func _lire() -> void:
	_temps = 0.0
	set_process(not is_processing())
	_montrer(0 if manche == duel.manches.size() else manche)


func _pas(sens: int) -> void:
	set_process(false)
	_montrer(clampi(manche + sens, 0, duel.manches.size()))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_processing():
		return
	_temps += delta
	if _temps >= DUREE:
		_temps = 0.0
		_montrer(manche + 1)
		_frappe = create_tween()
		_frappe.tween_method(_animer_coup, 0.0, 1.0, 0.32)


## Le coup appartient aux deux portraits de la manche affichée, même pour le dernier K.-O.
func _animer_coup(t: float) -> void:
	var choc := sin(PI * t)
	for id: String in camps:
		var vue: Dictionary = camps[id]
		vue.portrait.position = Vector2(vue.x + (28 if id == "joueur" else -28) * choc, 309 - 13 * choc)


func _montrer(numero: int) -> void:
	if _frappe != null:
		_frappe.kill()
	manche = numero
	var fin: bool = manche == duel.manches.size()
	if fin:
		set_process(false)
	var m: Dictionary = duel.manches[maxi(0, manche - 1)]
	for id: String in camps:
		var vue: Dictionary = camps[id]
		var c: Dictionary = duel[id][m[id]]
		var equipe := Langues.texte("CROISEMENT_TOI") if id == "joueur" else str(duel.nom)
		var total: int = duel["pv_max_" + id]
		var pv: int = total if manche == 0 else m["pv_" + id]
		vue.nom.text = "%s   ·   %d/%d" % [equipe, pv, total]
		Pose.ajuster(vue.nom, 18)
		vue.vie.max_value = total
		vue.vie.value = pv
		vue.portrait.position = Vector2(vue.x, 309)
		_habiller(vue.portrait, c, duel.seuil)
		vue.mon.text = "%s   ·   %s" % [Langues.nom_espece(partie.especes[c.espece], vue.portrait.stade),
			Langues.texte("FICHE_NIVEAU", [c.niveau])]
		vue.degats.visible = manche > 0
		vue.degats.text = "−%d" % m["degats_au_" + id]
	_issue.text = Langues.texte(ISSUES[duel.vainqueur]) if fin or manche == 0 else Langues.texte("DUELS_TITRE")
	_compteur.text = Langues.texte("DUELS_MANCHE", [manche, duel.manches.size()])
	lecture.text = Langues.texte("DUELS_PAUSE" if is_processing() else
		("DUELS_REVOIR" if manche == 0 or fin else "DUELS_REPRENDRE"))
	Style.desactiver(precedent, manche == 0)
	Style.desactiver(suivant, fin)
