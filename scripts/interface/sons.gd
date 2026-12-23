## Carillon du village. Le premier événement audible fabrique son motif une fois,
## sans fichier audio externe ni synthèse continue quand la bande est au repos.
extends AudioStreamPlayer

const FREQUENCE := 22050
const AMPLITUDE := 6400.0
const MOTIFS := {
	"activation": {"notes": [659.26, 880.0], "duree": 0.32, "pas": 0.105, "gain": 1.0, "harmonique": 0.18},
	"naissance": {"notes": [523.25, 659.26, 783.99, 1046.50], "duree": 0.32, "pas": 0.105, "gain": 1.0, "harmonique": 0.18},
	"capture": {"notes": [783.99, 659.26, 987.77], "duree": 0.32, "pas": 0.105, "gain": 1.0, "harmonique": 0.18},
	"evolution": {"notes": [587.33, 880.0, 1174.66], "duree": 0.34, "pas": 0.11, "gain": 1.0, "harmonique": 0.22},
	"caresse": {"notes": [659.26, 880.0, 1046.50], "duree": 0.18, "pas": 0.055, "gain": 0.72, "harmonique": 0.12},
	"recolte": {"notes": [523.25, 783.99], "duree": 0.16, "pas": 0.05, "gain": 0.72, "harmonique": 0.15},
	"speciale": {"notes": [440.0, 659.26, 880.0, 1174.66], "duree": 0.20, "pas": 0.048, "gain": 0.68, "harmonique": 0.24},
	"craft": {"notes": [523.25, 659.26, 1046.50], "duree": 0.26, "pas": 0.075, "gain": 0.85, "harmonique": 0.20},
	"fusion": {"notes": [440.0, 554.37, 659.26, 880.0, 1108.73], "duree": 0.28, "pas": 0.065, "gain": 0.90, "harmonique": 0.22},
	"rare": {"notes": [523.25, 659.26, 783.99, 1046.50, 1318.51, 1567.98], "duree": 0.40, "pas": 0.085, "gain": 1.0, "harmonique": 0.24},
	"palier": {"notes": [523.25, 659.26, 783.99, 1046.50, 783.99, 1046.50, 1318.51], "duree": 0.38, "pas": 0.10, "gain": 1.0, "harmonique": 0.22},
	"clic": {"notes": [783.99], "duree": 0.065, "pas": 0.0, "gain": 0.42, "harmonique": 0.08},
}

var actif := false
var volume: int = 60
var dernier_motif := ""
var _sons: Dictionary[String, AudioStreamWAV] = {}


func regler(audible: bool, confirmer := false, niveau: int = -1) -> void:
	if niveau >= 0:
		volume = clampi(niveau, 0, 100)
	actif = audible and volume > 0
	if not actif:
		stop()
	elif confirmer:
		jouer("activation")


func arrivee(mon: Dictionary, origine: String) -> void:
	if int(mon.get("variante", 0)) > 0 or origine == "rare":
		jouer("rare")
	elif origine in ["eclosion", "reproduction", "combinaison"]:
		jouer("naissance")
	elif origine in ["boss", "capture"]:
		jouer("capture")


func jouer(motif: String) -> void:
	if not actif or volume <= 0 or not MOTIFS.has(motif):
		return
	# Ne pas couper la fanfare d'une rare avec un effet bref de fond ou d'interface.
	if playing and dernier_motif == "rare" and motif in ["clic", "speciale", "recolte"]:
		return
	if not _sons.has(motif):
		_sons[motif] = _carillon(MOTIFS[motif])
	dernier_motif = motif
	stream = _sons[motif]
	play()


static func _carillon(reglage: Dictionary) -> AudioStreamWAV:
	var notes: Array = reglage["notes"]
	var duree := maxi(1, roundi(FREQUENCE * float(reglage.get("duree", 0.32))))
	var pas := roundi(FREQUENCE * float(reglage.get("pas", 0.105)))
	var gain: float = float(reglage.get("gain", 1.0))
	var harmonique: float = float(reglage.get("harmonique", 0.18))
	var piste := PackedFloat32Array()
	piste.resize(duree + pas * maxi(0, notes.size() - 1))
	for i: int in notes.size():
		var phase: float = TAU * float(notes[i]) / FREQUENCE
		for j: int in duree:
			var t := float(j) / duree
			var enveloppe := minf(1.0, t * 50.0) * pow(1.0 - t, 3.0)
			piste[i * pas + j] += enveloppe * (sin(phase * j) + harmonique * sin(phase * 2.01 * j))
	var donnees := PackedByteArray()
	donnees.resize(piste.size() * 2)
	for i: int in piste.size():
		donnees.encode_s16(2 * i, clampi(roundi(piste[i] * AMPLITUDE * gain), -32767, 32767))
	var son := AudioStreamWAV.new()
	son.format = AudioStreamWAV.FORMAT_16_BITS
	son.mix_rate = FREQUENCE
	son.data = donnees
	return son
