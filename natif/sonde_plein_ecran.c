/*
 * Sonde du plein écran de Taskbar Mon.
 *
 * Pourquoi un programme à part : Godot ne voit pas les fenêtres des autres programmes, et la bande doit se
 * masquer quand une application est en plein écran. Le jeu lance cette sonde avec OS.execute_with_pipe et lui
 * écrit une ligne par interrogation ; elle répond aussitôt par UNE ligne JSON qui décrit la fenêtre au premier
 * plan. La décision (plein écran ou non) reste dans le jeu : scripts/plein_ecran.gd, couverte par les tests.
 *
 * Réponse :
 *   {"quns":5,"fenetre":[x,y,l,h],"ecran":[x,y,l,h],"principal":true,"barre_titre":true,"classe":"...","dpi_principal":96,"barre":{...}}
 *   quns          : SHQueryUserNotificationState (3 = jeu Direct3D en plein écran exclusif, 4 = mode présentation)
 *   fenetre       : cadre visible de la fenêtre au premier plan (DWMWA_EXTENDED_FRAME_BOUNDS), pixels physiques
 *   ecran         : écran qui porte cette fenêtre (rcMonitor), pixels physiques
 *   principal     : cet écran est l'écran principal (celui de la bande)
 *   barre_titre   : la fenêtre a une barre de titre (une fenêtre agrandie en a une, un plein écran non)
 *   classe        : classe Windows de la fenêtre (le bureau et la barre des tâches sont exclus par le jeu)
 *   dpi_principal : échelle réelle (ppp) de l'écran principal (MDT_EFFECTIVE_DPI, PerMonitorV2)
 *
 * Ligne commençant par « m » (mémoire, une fois le jeu démarré) : Windows garde dans la mémoire de travail du jeu les
 * pages que seul son démarrage a touchées (moteur, pilote graphique ; mesuré sur le jeu exporté : 157 Mo, dont il ne
 * retouche ensuite qu'environ 36 Mo). La sonde les rend à Windows (SetProcessWorkingSetSize à -1, -1), pour le jeu
 * (son parent) et pour elle-même ; les pages encore utiles reviennent seules. Réponse :
 *   {"memoire_rendue":true,"avant":<octets>,"apres":<octets>}   (mémoire de travail du jeu, avant et après)
 *
 * Fin : stdin fermé (le jeu s'est arrêté) ou ligne commençant par « q ».
 * Construire : natif\construire.ps1 (MSVC), sans console : lancée par le jeu exporté (qui n'en a pas), une sonde
 * « console » ferait ouvrir à Windows une console cachée (conhost.exe, 7,2 Mo de mémoire de travail mesurés).
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <shellscalingapi.h>
#include <dwmapi.h>
#include <psapi.h>
#include <tlhelp32.h>
#include <fcntl.h>
#include <io.h>
#include <stdio.h>
#include <ole2.h>
#include <uiautomation.h>
#include <wrl/client.h>

using Microsoft::WRL::ComPtr;

/* La zone de travail seule ne dit rien des boutons. Lire uniquement les rectangles de la barre
   principale, sans libellé, action ni modification d'Explorer. Pas de réponse fiable => repli.
   https://learn.microsoft.com/windows/win32/winauto/uiauto-threading
   https://learn.microsoft.com/windows/win32/api/uiautomationclient/nf-uiautomationclient-iuiautomationelement-findallbuildcache */
struct Barre {
	ULONGLONG date;
	HWND fenetre;
	RECT cadre;
	UINT dpi;
	int nombre;
	RECT occupes[256];
};
static SRWLOCK verrou = SRWLOCK_INIT;
static Barre derniere;

static bool lire_barre(IUIAutomation *uia, IUIAutomationCacheRequest *cache, IUIAutomationCondition *condition, Barre &b) {
	b.fenetre = FindWindowW(L"Shell_TrayWnd", NULL);
	MONITORINFO ecran = {};
	ecran.cbSize = sizeof ecran;
	if (!b.fenetre || !IsWindowVisible(b.fenetre) || !GetWindowRect(b.fenetre, &b.cadre) ||
		!GetMonitorInfoW(MonitorFromWindow(b.fenetre, MONITOR_DEFAULTTONULL), &ecran) ||
		!(ecran.dwFlags & MONITORINFOF_PRIMARY) || b.cadre.top != ecran.rcWork.bottom ||
		b.cadre.bottom != ecran.rcMonitor.bottom || b.cadre.left != ecran.rcMonitor.left ||
		b.cadre.right != ecran.rcMonitor.right) return false;
	b.dpi = GetDpiForWindow(b.fenetre);
	b.date = GetTickCount64();
	ComPtr<IUIAutomationElement> racine;
	ComPtr<IUIAutomationElementArray> elements;
	int n = 0;
	if (FAILED(uia->ElementFromHandle(b.fenetre, &racine)) ||
		FAILED(racine->FindAllBuildCache(TreeScope_Descendants, condition, cache, &elements)) ||
		FAILED(elements->get_Length(&n))) return false;
	bool demarrer = false;
	for (int i = 0; i < n; ++i) {
		ComPtr<IUIAutomationElement> element;
		RECT rect, intersection;
		CONTROLTYPEID type;
		if (FAILED(elements->GetElement(i, &element)) || FAILED(element->get_CachedControlType(&type)) ||
			FAILED(element->get_CachedBoundingRectangle(&rect))) return false;
		if (!IntersectRect(&intersection, &rect, &b.cadre)) continue;
		/* Les conteneurs étirés englobent aussi l'espace vide. Leurs enfants restent examinés. */
		if ((type == UIA_PaneControlTypeId || type == UIA_ToolBarControlTypeId ||
			type == UIA_ListControlTypeId || type == UIA_GroupControlTypeId || type == UIA_WindowControlTypeId) &&
			rect.right - rect.left > (b.cadre.right - b.cadre.left) / 2) continue;
		if (b.nombre >= (int)ARRAYSIZE(b.occupes)) return false;
		b.occupes[b.nombre++] = intersection;
		/* Repère indépendant de la langue, sans deviner une position de Démarrer.
		   https://learn.microsoft.com/en-us/answers/questions/5974006/windows-11-ui-automation-reliable-way-to-locate-an */
		if (type == UIA_ButtonControlTypeId) {
			BSTR id = NULL;
			if (SUCCEEDED(element->get_CachedAutomationId(&id)) && id && !wcscmp(id, L"StartButton")) demarrer = true;
			SysFreeString(id);
		}
	}
	return demarrer && b.nombre >= 3;
}

/* Une réponse lente de l'accessibilité ne doit ni figer le jeu ni retarder le plein écran. */
static DWORD WINAPI observer_barre(void *) {
	if (FAILED(CoInitializeEx(NULL, COINIT_MULTITHREADED))) return 1;
	{
		ComPtr<IUIAutomation> uia;
		ComPtr<IUIAutomationCacheRequest> cache;
		ComPtr<IUIAutomationCondition> condition;
		if (SUCCEEDED(CoCreateInstance(__uuidof(CUIAutomation), NULL, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&uia))) &&
			SUCCEEDED(uia->CreateCacheRequest(&cache)) && SUCCEEDED(uia->get_ControlViewCondition(&condition)) &&
			SUCCEEDED(cache->AddProperty(UIA_ControlTypePropertyId)) &&
			SUCCEEDED(cache->AddProperty(UIA_BoundingRectanglePropertyId)) &&
			SUCCEEDED(cache->AddProperty(UIA_AutomationIdPropertyId))) {
			for (;;) {
				Barre b = {};
				if (!lire_barre(uia.Get(), cache.Get(), condition.Get(), b)) b.date = 0;
				AcquireSRWLockExclusive(&verrou);
				derniere = b;
				ReleaseSRWLockExclusive(&verrou);
				Sleep(900);
			}
		}
	}
	CoUninitialize();
	return 0;
}

static void ecrire_barre(void) {
	AcquireSRWLockShared(&verrou);
	Barre b = derniere;
	ReleaseSRWLockShared(&verrou);
	RECT actuel;
	if (!b.date || GetTickCount64() - b.date > 2000 || !GetWindowRect(b.fenetre, &actuel) ||
		!EqualRect(&actuel, &b.cadre) || GetDpiForWindow(b.fenetre) != b.dpi) {
		printf("{}");
		return;
	}
	printf("{\"dpi\":%u,\"hauteur\":%ld,\"largeur\":%ld,\"occupes\":[", b.dpi,
		b.cadre.bottom - b.cadre.top, b.cadre.right - b.cadre.left);
	for (int i = 0; i < b.nombre; ++i) {
		printf("%s[%ld,%ld]", i ? "," : "", b.occupes[i].left - b.cadre.left, b.occupes[i].right - b.cadre.left);
	}
	printf("]}");
}

static void nettoyer_classe(char *texte) {
	for (char *c = texte; *c; c++) {
		if (*c == '"' || *c == '\\' || (unsigned char)*c < 0x20 || (unsigned char)*c > 0x7e) {
			*c = '_';
		}
	}
}

static UINT lire_dpi_principal(void) {
	POINT origine = { 0, 0 };
	HMONITOR mon = MonitorFromPoint(origine, MONITOR_DEFAULTTOPRIMARY);
	UINT dpi_x = 0, dpi_y = 0;
	if (mon != NULL && SUCCEEDED(GetDpiForMonitor(mon, MDT_EFFECTIVE_DPI, &dpi_x, &dpi_y)) && dpi_x > 0) {
		(void)dpi_y;
		return dpi_x;
	}
	return GetDpiForSystem();
}

static void repondre(void) {
	QUERY_USER_NOTIFICATION_STATE quns = (QUERY_USER_NOTIFICATION_STATE)0;
	if (FAILED(SHQueryUserNotificationState(&quns))) {
		quns = (QUERY_USER_NOTIFICATION_STATE)0;
	}
	RECT fenetre = { 0, 0, 0, 0 };
	RECT ecran = { 0, 0, 0, 0 };
	int principal = 0;
	int barre_titre = 0;
	char classe[128] = "";
	HWND premier_plan = GetForegroundWindow();
	if (premier_plan != NULL) {
		if (FAILED(DwmGetWindowAttribute(premier_plan, DWMWA_EXTENDED_FRAME_BOUNDS, &fenetre, sizeof fenetre))) {
			GetWindowRect(premier_plan, &fenetre);
		}
		MONITORINFO infos;
		infos.cbSize = sizeof infos;
		if (GetMonitorInfoW(MonitorFromWindow(premier_plan, MONITOR_DEFAULTTONEAREST), &infos)) {
			ecran = infos.rcMonitor;
			principal = (infos.dwFlags & MONITORINFOF_PRIMARY) != 0;
		}
		barre_titre = (GetWindowLongW(premier_plan, GWL_STYLE) & WS_CAPTION) == WS_CAPTION;
		GetClassNameA(premier_plan, classe, (int)sizeof classe);
		nettoyer_classe(classe);
	}
	UINT dpi_principal = lire_dpi_principal();
	printf("{\"quns\":%d,\"fenetre\":[%ld,%ld,%ld,%ld],\"ecran\":[%ld,%ld,%ld,%ld],"
		"\"principal\":%s,\"barre_titre\":%s,\"classe\":\"%s\",\"dpi_principal\":%u,\"barre\":",
		(int)quns,
		fenetre.left, fenetre.top, fenetre.right - fenetre.left, fenetre.bottom - fenetre.top,
		ecran.left, ecran.top, ecran.right - ecran.left, ecran.bottom - ecran.top,
		principal ? "true" : "false", barre_titre ? "true" : "false", classe, dpi_principal);
	ecrire_barre();
	printf("}\n");
	fflush(stdout);
}

/* Le jeu = le processus parent, s'il vit encore : un numéro de processus réutilisé désignerait un processus plus récent
   que la sonde, refusé. 0 si introuvable. */
static HANDLE ouvrir_le_jeu(void) {
	DWORD moi = GetCurrentProcessId();
	DWORD parent = 0;
	HANDLE cliche = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
	if (cliche == INVALID_HANDLE_VALUE) {
		return NULL;
	}
	PROCESSENTRY32W entree;
	entree.dwSize = sizeof entree;
	for (BOOL suite = Process32FirstW(cliche, &entree); suite; suite = Process32NextW(cliche, &entree)) {
		if (entree.th32ProcessID == moi) {
			parent = entree.th32ParentProcessID;
			break;
		}
	}
	CloseHandle(cliche);
	if (parent == 0) {
		return NULL;
	}
	HANDLE jeu = OpenProcess(PROCESS_SET_QUOTA | PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ, FALSE, parent);
	if (jeu == NULL) {
		return NULL;
	}
	FILETIME ne_jeu, ne_sonde, fin, noyau, utilisateur;
	if (!GetProcessTimes(jeu, &ne_jeu, &fin, &noyau, &utilisateur) ||
		!GetProcessTimes(GetCurrentProcess(), &ne_sonde, &fin, &noyau, &utilisateur) ||
		CompareFileTime(&ne_jeu, &ne_sonde) > 0) {
		CloseHandle(jeu);
		return NULL;
	}
	return jeu;
}

/* fix-ok: jeu exporté à 157 Mo de mémoire de travail, dont ~36 Mo retouchés après un EmptyWorkingSet (mesuré le
   2026-12-02) ; conhost.exe de la sonde console : 7,2 Mo mesurés. */
static void rendre_memoire(void) {
	SIZE_T avant = 0;
	SIZE_T apres = 0;
	BOOL rendue = FALSE;
	HANDLE jeu = ouvrir_le_jeu();
	if (jeu != NULL) {
		PROCESS_MEMORY_COUNTERS compteurs;
		compteurs.cb = sizeof compteurs;
		if (GetProcessMemoryInfo(jeu, &compteurs, sizeof compteurs)) {
			avant = compteurs.WorkingSetSize;
		}
		rendue = SetProcessWorkingSetSize(jeu, (SIZE_T)-1, (SIZE_T)-1);
		if (GetProcessMemoryInfo(jeu, &compteurs, sizeof compteurs)) {
			apres = compteurs.WorkingSetSize;
		}
		CloseHandle(jeu);
	}
	SetProcessWorkingSetSize(GetCurrentProcess(), (SIZE_T)-1, (SIZE_T)-1);
	printf("{\"memoire_rendue\":%s,\"avant\":%llu,\"apres\":%llu}\n", rendue ? "true" : "false",
		(unsigned long long)avant, (unsigned long long)apres);
	fflush(stdout);
}

int main(void) {
	/* Mêmes pixels physiques que Godot (qui est « per-monitor DPI aware ») : sans cela, à 150 % d'échelle,
	   Windows rendrait des coordonnées réduites et un plein écran ne couvrirait plus l'écran mesuré. */
	SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
	HANDLE lecture = CreateThread(NULL, 0, observer_barre, NULL, 0, NULL);
	if (lecture) CloseHandle(lecture);
	/* « \n » seul : le jeu lit les lignes avec FileAccess.get_line. */
	_setmode(_fileno(stdout), _O_BINARY);
	char ligne[64];
	while (fgets(ligne, (int)sizeof ligne, stdin) != NULL) {
		if (ligne[0] == 'q') {
			break;
		}
		if (ligne[0] == 'm') {
			rendre_memoire();
			continue;
		}
		repondre();
	}
	return 0;
}
