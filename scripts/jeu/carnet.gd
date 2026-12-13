## Les captures locales font foi pour le boss, y compris avant l'existence du carnet.
## Seuls les deux records sont à conserver en plus. Ils peuvent venir de tours différents.
extends RefCounted

var _niveaux: Array
var _boss_vaincus: Dictionary
var _records: Dictionary = {}


func _init(niveaux: Array, boss_vaincus: Dictionary) -> void:
	_niveaux = niveaux
	_boss_vaincus = boss_vaincus


## Fiche détachée, numérotée à partir de 1. Zéro signifie qu'aucun tour entier n'a été mesuré.
func carte(numero: int) -> Dictionary:
	if numero < 1 or numero > _niveaux.size():
		return {}
	var niveau: Dictionary = _niveaux[numero - 1]
	var records: Dictionary = _records.get(niveau.boss, {})
	var temps := int(records.get("secondes", 0))
	var prise := int(records.get("recolte", 0))
	var boss := _boss_vaincus.has(niveau.boss)
	var vitesse := temps > 0 and temps <= int(niveau.seuil_secondes)
	var recolte := prise >= int(niveau.seuil_recolte)
	var objectif := ""
	if not boss:
		objectif = "boss"
	elif not vitesse:
		objectif = "vitesse"
	elif not recolte:
		objectif = "recolte"
	return {"numero": numero, "boss": boss, "vitesse": vitesse, "recolte": recolte,
		"tampons": int(boss) + int(vitesse) + int(recolte), "objectif": objectif,
		"record_secondes": temps, "record_recolte": prise,
		"seuil_secondes": int(niveau.seuil_secondes), "seuil_recolte": int(niveau.seuil_recolte)}


func total() -> int:
	var nombre := 0
	for numero: int in range(1, _niveaux.size() + 1):
		nombre += carte(numero).tampons
	return nombre


## Laisser la campagne aller jusqu'au dernier boss avant de suggérer les retours.
func prochain() -> Dictionary:
	var retour := {}
	for numero: int in range(1, _niveaux.size() + 1):
		var fiche := carte(numero)
		if not fiche.boss:
			return fiche
		if retour.is_empty() and fiche.objectif != "":
			retour = fiche
	return retour


## Appelé par la partie sur la victoire jouée, jamais par les comparaisons de rendement.
func enregistrer(gain: Dictionary) -> void:
	gain.nouveaux_tampons = ["boss"] if gain.capture else []
	if gain.temps_parcours == 0:
		return
	var avant := carte(gain.niveau)
	var temps: int = gain.temps_parcours
	if avant.record_secondes > 0:
		temps = mini(temps, avant.record_secondes)
	_records[gain.espece] = {"secondes": temps, "recolte": maxi(avant.record_recolte, gain.recolte_parcours)}
	var apres := carte(gain.niveau)
	for defi: String in ["vitesse", "recolte"]:
		if apres[defi] and not avant[defi]:
			gain.nouveaux_tampons.append(defi)


func vers_dict() -> Dictionary:
	return _records.duplicate(true)


func depuis_dict(donnees: Variant, mesure_possible: Callable) -> void:
	_records.clear()
	if not donnees is Dictionary:
		return
	for numero: int in range(1, _niveaux.size() + 1):
		var boss: String = _niveaux[numero - 1].boss
		var fiche: Variant = donnees.get(boss)
		if not _boss_vaincus.has(boss) or not fiche is Dictionary:
			continue
		if mesure_possible.call(numero, fiche.get("secondes"), fiche.get("recolte")):
			_records[boss] = {"secondes": int(fiche.secondes), "recolte": int(fiche.recolte)}
