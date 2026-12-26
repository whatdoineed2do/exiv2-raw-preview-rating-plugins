#ifdef HAVE_CONFIG_H
#include <config.h>
#endif

#include "eom-exiv2-rating.h"
#include <eom/eom-error-message-area.h>

#include <sstream>
#include <ExifProxy.h>

#define EOM_PLUGIN_RATE_TOGGLE  "EomPluginExiv2RatingToggle"
#define EOM_PLUGIN_RATE_UNSET   "EomPluginExiv2Rating0"
#define EOM_PLUGIN_RATE_1       "EomPluginExiv2Rating1"
#define EOM_PLUGIN_RATE_2       "EomPluginExiv2Rating2"
#define EOM_PLUGIN_RATE_3       "EomPluginExiv2Rating3"
#define EOM_PLUGIN_RATE_4       "EomPluginExiv2Rating4"
#define EOM_PLUGIN_RATE_5       "EomPluginExiv2Rating5"

#define G_LOG_DOMAIN_EOM_EXIV2 "eom:exiv2-rating"

extern "C" {

static void eom_window_activatable_iface_init (EomWindowActivatableInterface *iface);

G_DEFINE_DYNAMIC_TYPE_EXTENDED (EomExiv2RatingPlugin,
                                eom_exiv2_rating_plugin,
                                PEAS_TYPE_EXTENSION_BASE,
                                0,
                                G_IMPLEMENT_INTERFACE_DYNAMIC (EOM_TYPE_WINDOW_ACTIVATABLE,
                                                               eom_window_activatable_iface_init))
}

enum {
	PROP_0,
	PROP_WINDOW
};

static void
statusbar_set_rating(GtkStatusbar *statusbar,
                    EomThumbView *view,
		    ExifProxy& proxy, bool flipsuccess_)
{
    if (eom_thumb_view_get_n_selected (view) == 0) {
	return;
    }

    if (!proxy.valid()) {
	eom_debug_message(DEBUG_PLUGINS, "invalid underlying image %s", proxy.file().c_str());
	gtk_widget_hide (GTK_WIDGET(statusbar));
        return;
    }

    const char*  rating = proxy.rating();
    const char*  info =  flipsuccess_ ? (rating ? rating : "-/-") : "<error>";

    char  buf[ExifProxy::RATING_MAX_LEN +1] = { 0 };
    snprintf(buf, sizeof(buf), "%s", info);
    gtk_statusbar_pop (statusbar, 0);
    gtk_statusbar_push (statusbar, 0, buf);
    gtk_widget_show (GTK_WIDGET (statusbar));
}

extern "C" {
static void
exiv2rate_cb(GSimpleAction *action,
             GVariant      *parameter,
             gpointer       user_data)
{
    EomExiv2RatingPlugin *plugin = EOM_EXIV2_RATING_PLUGIN(user_data);

    // If no parameter is passed, we default to the toggle behavior
    const bool b = [&parameter, &plugin]() {
        if (parameter == NULL) {
            return plugin->exifproxy->fliprating();
        }

        // Safely extract the integer rating value (0 to 5)
        guint32 rating = g_variant_get_uint32(parameter);
        if (rating > 5) rating = 0;

        return plugin->exifproxy->rate(static_cast<unsigned short>(rating));
    }();

    if (b) {
        eom_debug_message(DEBUG_PLUGINS, "Rating action updated rating %s %s",
                           plugin->exifproxy->file().c_str(), plugin->exifproxy->rating());
    } else {
        eom_debug_message(DEBUG_PLUGINS, "Rating action invalid %s", plugin->exifproxy->file().c_str());
    }

    statusbar_set_rating(GTK_STATUSBAR(plugin->statusbar),
                         EOM_THUMB_VIEW(eom_window_get_thumb_view(plugin->window)),
                         *plugin->exifproxy, b);
}
}

static void
selection_changed_cb (EomThumbView         *view,
                      EomExiv2RatingPlugin *plugin);


static const GActionEntry  plugin_actions[] = {
    // { name, activate_callback, parameter_type, state, change_state_callback, padding }
    { "exiv2-toggle-rating", exiv2rate_cb, NULL, NULL, NULL, {0} },
    { "exiv2-set-rating",    exiv2rate_cb, "u",  NULL, NULL, {0} } // "u" stands for uint32 variant type
};

static void
eom_exiv2_rating_plugin_set_property (GObject      *object,
                                guint         prop_id,
                                const GValue *value,
                                GParamSpec   *pspec)
{
    EomExiv2RatingPlugin *plugin = EOM_EXIV2_RATING_PLUGIN (object);
    eom_debug(DEBUG_PLUGINS);

    switch (prop_id)
    {
	case PROP_WINDOW:
	    plugin->window = EOM_WINDOW (g_value_dup_object (value));
	    break;

	default:
	    G_OBJECT_WARN_INVALID_PROPERTY_ID (object, prop_id, pspec);
	    break;
    }
}

static void
eom_exiv2_rating_plugin_get_property (GObject    *object,
                                guint       prop_id,
                                GValue     *value,
                                GParamSpec *pspec)
{
    EomExiv2RatingPlugin *plugin = EOM_EXIV2_RATING_PLUGIN (object);
    eom_debug(DEBUG_PLUGINS);

    switch (prop_id)
    {
	case PROP_WINDOW:
	    g_value_set_object (value, plugin->window);
	    break;

	default:
	    G_OBJECT_WARN_INVALID_PROPERTY_ID (object, prop_id, pspec);
	    break;
    }
}

static void
eom_exiv2_rating_plugin_init (EomExiv2RatingPlugin *plugin)
{
    eom_debug(DEBUG_PLUGINS);
    plugin->exifproxy = new ExifProxy(G_LOG_DOMAIN_EOM_EXIV2);
}

static void
eom_exiv2_rating_plugin_dispose (GObject *object)
{
    EomExiv2RatingPlugin *plugin = EOM_EXIV2_RATING_PLUGIN (object);

    eom_debug(DEBUG_PLUGINS);

    if (plugin->window != NULL) {
	g_object_unref (plugin->window);
	plugin->window = NULL;

	if (plugin->exifproxy) {
	    const ExifProxy::History&  h = plugin->exifproxy->history();
	    std::ostringstream  os;
	    std::for_each(h.begin(), h.end(), [&os](const auto& e) {
		if (e.rating == e.finalRating) {
		    return;
		}
		os << e;
		g_log(G_LOG_DOMAIN_EOM_EXIV2, G_LOG_LEVEL_MESSAGE, "%s", os.str().c_str());
		os.str("");
		os.clear();
	    });
	}
	delete plugin->exifproxy;
	plugin->exifproxy = NULL;
    }

    G_OBJECT_CLASS (eom_exiv2_rating_plugin_parent_class)->dispose (object);
}

static void
eom_exiv2_rating_plugin_activate (EomWindowActivatable *activatable)
{
    EomExiv2RatingPlugin *plugin = EOM_EXIV2_RATING_PLUGIN (activatable);

    EomWindow *window = plugin->window;
    GtkWidget *thumbview = eom_window_get_thumb_view (window);
    GtkWidget *statusbar = eom_window_get_statusbar (window);

    eom_debug (DEBUG_PLUGINS);

    // Add actions to the window's action map
    g_action_map_add_action_entries (G_ACTION_MAP (window),
                                     plugin_actions,
                                     G_N_ELEMENTS (plugin_actions),
                                     plugin);

    //  Map global key shortcuts (Accelerators) via GtkApplication
    GtkApplication *app = GTK_APPLICATION (g_application_get_default ());
    if (app != NULL) {
        const gchar *accel_t[] = { "T", NULL };
        const gchar *accel_0[] = { "0", NULL };
        const gchar *accel_1[] = { "R", NULL };
        const gchar *accel_2[] = { "2", NULL };
        const gchar *accel_3[] = { "3", NULL };
        const gchar *accel_4[] = { "4", NULL };
        const gchar *accel_5[] = { "5", NULL };

        gtk_application_set_accels_for_action (app, "win.exiv2-toggle-rating", accel_t);

	gtk_application_set_accels_for_action (app, "win.exiv2-set-rating(uint32 0)", accel_0);
        gtk_application_set_accels_for_action (app, "win.exiv2-set-rating(uint32 1)", accel_1); // Triggers rating 1 when 'r' is pressed
        gtk_application_set_accels_for_action (app, "win.exiv2-set-rating(uint32 2)", accel_2);
        gtk_application_set_accels_for_action (app, "win.exiv2-set-rating(uint32 3)", accel_3);
        gtk_application_set_accels_for_action (app, "win.exiv2-set-rating(uint32 4)", accel_4);
        gtk_application_set_accels_for_action (app, "win.exiv2-set-rating(uint32 5)", accel_5);
    }

    plugin->statusbar = gtk_statusbar_new ();
    gint  minh, nath;
    gtk_widget_get_preferred_height(plugin->statusbar, &minh, &nath);
    gint  minw, natw;
    gtk_widget_get_preferred_width(plugin->statusbar, &minw, &natw);
    gtk_widget_set_size_request (plugin->statusbar, natw, nath);
    gtk_box_pack_end (GTK_BOX (statusbar), plugin->statusbar, FALSE, FALSE, 0);

    plugin->signal.selection = g_signal_connect_after (G_OBJECT (thumbview),
			    "selection-changed",
			    G_CALLBACK (selection_changed_cb), plugin);

    selection_changed_cb(EOM_THUMB_VIEW(eom_window_get_thumb_view(window)), plugin);
}

static void
eom_exiv2_rating_plugin_deactivate (EomWindowActivatable *activatable)
{
    EomExiv2RatingPlugin *plugin = EOM_EXIV2_RATING_PLUGIN (activatable);
    EomWindow *window = plugin->window;
    GtkWidget *statusbar = eom_window_get_statusbar (window);
    GtkWidget *view = eom_window_get_thumb_view (window);

    eom_debug (DEBUG_PLUGINS);

    for (guint i = 0; i < G_N_ELEMENTS (plugin_actions); i++) {
        g_action_map_remove_action (G_ACTION_MAP (window), plugin_actions[i].name);
    }

    GtkApplication *app = GTK_APPLICATION (g_application_get_default ());
    if (app != NULL) {
        const gchar *blob[] = {  NULL };

        gtk_application_set_accels_for_action (app, "win.exiv2-toggle-rating", blob);
        gtk_application_set_accels_for_action (app, "win.exiv2-set-rating", blob);
    }

#if GLIB_CHECK_VERSION(2,62,0)
    g_clear_signal_handler (&plugin->signal.selection, view);
#else
    if (plugin->signal.selection != 0) {
	g_signal_handler_disconnect (view, plugin->signal.selection);
	plugin->signal.selection = 0;
    }
#endif

    gtk_container_remove (GTK_CONTAINER (statusbar), plugin->statusbar);
}

static void
eom_exiv2_rating_plugin_class_init (EomExiv2RatingPluginClass *klass)
{
    eom_debug(DEBUG_PLUGINS);

    GObjectClass *object_class = G_OBJECT_CLASS (klass);

    object_class->dispose = eom_exiv2_rating_plugin_dispose;
    object_class->set_property = eom_exiv2_rating_plugin_set_property;
    object_class->get_property = eom_exiv2_rating_plugin_get_property;

    g_object_class_override_property (object_class, PROP_WINDOW, "window");
}

static void
eom_exiv2_rating_plugin_class_finalize (EomExiv2RatingPluginClass *klass)
{
    eom_debug(DEBUG_PLUGINS);
    /* dummy function - used by G_DEFINE_DYNAMIC_TYPE_EXTENDED */
}

extern "C" {

static void
eom_window_activatable_iface_init (EomWindowActivatableInterface *iface)
{
    eom_debug(DEBUG_PLUGINS);

    iface->activate = eom_exiv2_rating_plugin_activate;
    iface->deactivate = eom_exiv2_rating_plugin_deactivate;
}

G_MODULE_EXPORT void
peas_register_types (PeasObjectModule *module)
{
    eom_exiv2_rating_plugin_register_type (G_TYPE_MODULE (module));
    peas_object_module_register_extension_type (module,
	    EOM_TYPE_WINDOW_ACTIVATABLE,
	    EOM_TYPE_EXIV2_RATING_PLUGIN);
}
}


static void
selection_changed_cb (EomThumbView         *view,
                      EomExiv2RatingPlugin *plugin)
{
    if (eom_thumb_view_get_n_selected(view) == 0) {
	eom_debug_message (DEBUG_PLUGINS, "selection changed (exit previous)");
	return;
    }
    EomImage*  image = eom_thumb_view_get_first_selected_image (view);
    if (image == NULL) {
	return;
    }

    GFile* file = eom_image_get_file(image);
    if (file == NULL) {
	// ie a network path that has no underlying file
        g_object_unref(image);
        return;
    }

    char* path = g_file_get_path(file);
    if (path == NULL) {
        g_object_unref(file);
        g_object_unref(image);
        return;
    }

    plugin->exifproxy->ref(path);

    g_object_unref(file);
    eom_debug_message (DEBUG_PLUGINS, "selection changed to %s", path);

    g_free(path);
    g_object_unref(image);

    statusbar_set_rating(GTK_STATUSBAR(plugin->statusbar),
			 EOM_THUMB_VIEW(eom_window_get_thumb_view(plugin->window)),
			 *plugin->exifproxy, true);
}
