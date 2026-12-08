#define _GNU_SOURCE
#include <dlfcn.h>
#include <gio/gio.h>
#include <string.h>

typedef guint (*p_gtk_get_major_version)(void);
typedef gpointer (*p_gdk_display_get_default)(void);
typedef gpointer (*p_gtk_css_provider_new)(void);
typedef void (*p_gtk_css_provider_load_from_path)(gpointer, const char *);
typedef void (*p_gtk_style_context_add_provider_for_display)(gpointer, gpointer, guint);

static p_gdk_display_get_default fn_display_get_default = NULL;
static p_gtk_css_provider_new fn_css_provider_new = NULL;
static p_gtk_css_provider_load_from_path fn_css_load_path = NULL;
static p_gtk_style_context_add_provider_for_display fn_add_provider = NULL;

static gpointer g_display = NULL;
static gpointer g_provider = NULL;
static GFileMonitor *g_dir_monitor = NULL;
static char *g_css_dir = NULL;
static char *g_css_path = NULL;
static guint g_reload_source = 0;
static int g_tries = 0;

static void reload_css_now(void) {
    if (!g_display || !g_css_path)
        return;
    if (!g_file_test(g_css_path, G_FILE_TEST_IS_REGULAR))
        return;
    if (!g_provider) {
        g_provider = fn_css_provider_new();
        /* Priority 801: just above GTK_STYLE_PROVIDER_PRIORITY_USER (800). */
        fn_add_provider(g_display, g_provider, 801);
    }
    fn_css_load_path(g_provider, g_css_path);
}

static gboolean do_reload_css(gpointer user_data) {
    (void)user_data;
    g_reload_source = 0;
    reload_css_now();
    return G_SOURCE_REMOVE;
}

static void on_dir_changed(GFileMonitor *monitor, GFile *file, GFile *other_file,
                           GFileMonitorEvent event_type, gpointer user_data) {
    (void)monitor;
    (void)user_data;
    (void)event_type;
    char *base1 = file ? g_file_get_basename(file) : NULL;
    char *base2 = other_file ? g_file_get_basename(other_file) : NULL;
    gboolean relevant = (base1 && strcmp(base1, "veyra.css") == 0) ||
                        (base2 && strcmp(base2, "veyra.css") == 0);
    g_free(base1);
    g_free(base2);
    if (relevant && !g_reload_source) {
        g_reload_source = g_timeout_add(25, do_reload_css, NULL);
    }
}

static gboolean resolve_gtk4_symbols(void) {
    if (fn_display_get_default)
        return TRUE;
    void *h = dlopen("libgtk-4.so.1", RTLD_LAZY | RTLD_NOLOAD);
    if (!h)
        return FALSE;
    p_gtk_get_major_version fn_ver =
        (p_gtk_get_major_version)dlsym(h, "gtk_get_major_version");
    if (!fn_ver || fn_ver() != 4) {
        dlclose(h);
        return FALSE;
    }
    fn_display_get_default =
        (p_gdk_display_get_default)dlsym(h, "gdk_display_get_default");
    fn_css_provider_new =
        (p_gtk_css_provider_new)dlsym(h, "gtk_css_provider_new");
    fn_css_load_path =
        (p_gtk_css_provider_load_from_path)dlsym(h, "gtk_css_provider_load_from_path");
    fn_add_provider = (p_gtk_style_context_add_provider_for_display)dlsym(
        h, "gtk_style_context_add_provider_for_display");
    dlclose(h);
    return (fn_display_get_default && fn_css_provider_new &&
            fn_css_load_path && fn_add_provider);
}

static gboolean try_attach_gtk4(gpointer user_data) {
    (void)user_data;
    if (!resolve_gtk4_symbols()) {
        if (++g_tries >= 40)
            return G_SOURCE_REMOVE;
        return G_SOURCE_CONTINUE;
    }
    gpointer display = fn_display_get_default();
    if (!display) {
        if (++g_tries >= 40)
            return G_SOURCE_REMOVE;
        return G_SOURCE_CONTINUE;
    }
    if (!g_display) {
        g_display = display;
        g_css_dir = g_build_filename(g_get_user_config_dir(), "gtk-4.0", NULL);
        g_mkdir_with_parents(g_css_dir, 0755);
        g_css_path = g_build_filename(g_css_dir, "veyra.css", NULL);
        reload_css_now();
        GFile *dir = g_file_new_for_path(g_css_dir);
        g_dir_monitor = g_file_monitor_directory(dir, G_FILE_MONITOR_NONE, NULL, NULL);
        if (g_dir_monitor) {
            g_signal_connect(g_dir_monitor, "changed", G_CALLBACK(on_dir_changed), NULL);
        }
        g_object_unref(dir);
    }
    return G_SOURCE_REMOVE;
}

void g_io_module_load(GIOModule *module) {
    /* GTK 3 apps use colorreload-gtk-module; skip immediately if GTK 3 is loaded. */
    void *h3 = dlopen("libgtk-3.so.0", RTLD_LAZY | RTLD_NOLOAD);
    if (h3) {
        dlclose(h3);
        return;
    }
    g_type_module_use(G_TYPE_MODULE(module));
    g_timeout_add(50, try_attach_gtk4, NULL);
}

void g_io_module_unload(GIOModule *module) {
    (void)module;
}

char **g_io_module_query(void) {
    return g_new0(char *, 1);
}
