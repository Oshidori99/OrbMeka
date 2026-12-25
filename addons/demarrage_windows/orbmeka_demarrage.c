// Petite bibliothèque Windows chargée par le jeu au tout début, avant le premier effet (shader).
//
// Pourquoi : au premier lancement sur un PC, Godot (4.7.2, et encore 4.8) prépare les effets sur plusieurs fils à la fois. Pour lire
// certains nombres, chaque fil change un instant la langue du programme entier (setlocale de msvcrt.dll) puis la remet.
// msvcrt.dll libère alors parfois deux fois la même mémoire : arrêt brutal c0000374, environ un premier lancement sur trois.
// Avec la langue « C » dès le départ, ces changements ne touchent plus la mémoire, et l'arrêt ne peut plus arriver.
// Le jeu n'en dépend pas : textes, nombres et chemins de Godot sont en Unicode, sans cette langue.
// Mêmes constats chez d'autres : github.com/godotengine/godot, #125036 et #124928. À enlever quand Godot sera corrigé.
//
// Refaire la DLL : .\construire.ps1 (Visual Studio avec C++). Aucune bibliothèque : seulement kernel32.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

// Ce que Godot attend d'une extension (GDExtensionInitialization de son interface C).
typedef struct {
	int minimum_level;
	void *userdata;
	void (*initialize)(void *userdata, int level);
	void (*deinitialize)(void *userdata, int level);
} Initialization;

static void nothing(void *userdata, int level) {
	(void)userdata;
	(void)level;
}

__declspec(dllexport) unsigned char orbmeka_demarrage(void *get_proc_address, void *library, Initialization *initialization) {
	(void)get_proc_address;
	(void)library;
	// La même msvcrt.dll que Godot, déjà chargée par lui ; absente (Godot construit autrement) : rien à faire.
	HMODULE runtime = GetModuleHandleW(L"msvcrt.dll");
	if (runtime != NULL) {
		char *(*set_locale)(int, const char *) = (char *(*)(int, const char *))GetProcAddress(runtime, "setlocale");
		if (set_locale != NULL) {
			set_locale(0 /* LC_ALL */, "C");
		}
	}
	initialization->minimum_level = 0;
	initialization->userdata = NULL;
	initialization->initialize = nothing;
	initialization->deinitialize = nothing;
	return 1;
}
