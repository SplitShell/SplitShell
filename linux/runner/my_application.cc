#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  // SplitShell: last button press whose release has not arrived yet.
  GdkEvent* pending_press;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  // SplitShell: with --hidden (automatic start) the window stays hidden and the
  // app is opened from the tray icon.
  if (self->dart_entrypoint_arguments != nullptr &&
      g_strv_contains(self->dart_entrypoint_arguments, "--hidden")) {
    return;
  }
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// SplitShell: while the window is moved or resized the window manager takes the
// pointer and the button release never reaches Flutter, which would then ignore
// the next click. When the button turns out to be up, the release is sent here.
static gboolean pointer_event_cb(GtkWidget* widget, GdkEvent* event,
                                 MyApplication* self) {
  GdkModifierType state = static_cast<GdkModifierType>(0);
  switch (event->type) {
    case GDK_BUTTON_RELEASE:
      g_clear_pointer(&self->pending_press, gdk_event_free);
      return FALSE;
    case GDK_BUTTON_PRESS:
    case GDK_MOTION_NOTIFY:
    case GDK_ENTER_NOTIFY:
      gdk_event_get_state(event, &state);
      break;
    default:
      return FALSE;
  }

  if (self->pending_press != nullptr && !(state & GDK_BUTTON1_MASK)) {
    GdkEvent* release = self->pending_press;
    self->pending_press = nullptr;
    release->type = GDK_BUTTON_RELEASE;
    release->button.state |= GDK_BUTTON1_MASK;
    release->button.time = gdk_event_get_time(event);
    gtk_widget_event(widget, release);
    gdk_event_free(release);
  }
  if (event->type == GDK_BUTTON_PRESS &&
      event->button.button == GDK_BUTTON_PRIMARY) {
    g_clear_pointer(&self->pending_press, gdk_event_free);
    self->pending_press = gdk_event_copy(event);
  }
  return FALSE;
}

// The widget inside FlView that receives the pointer events.
static void find_event_box(GtkWidget* widget, gpointer result) {
  GtkWidget** found = static_cast<GtkWidget**>(result);
  if (*found != nullptr) return;
  if (GTK_IS_EVENT_BOX(widget)) {
    *found = widget;
  } else if (GTK_IS_CONTAINER(widget)) {
    gtk_container_forall(GTK_CONTAINER(widget), find_event_box, result);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // SplitShell: the title bar is drawn by the app, so the window has no frame.
  // window_manager's hidden title bar is not used on Linux: it reserves a wide
  // margin for its shadow, opaque on X11 desktops other than GNOME.
  gtk_window_set_title(window, "SplitShell");
  gtk_window_set_decorated(window, FALSE);
  gtk_window_set_position(window, GTK_WIN_POS_CENTER);

  gtk_window_set_default_size(window, 1360, 820);

  // SplitShell: window icon (Flutter has no default icon on Linux).
  g_autofree gchar* exe_path = g_file_read_link("/proc/self/exe", nullptr);
  if (exe_path != nullptr) {
    g_autofree gchar* exe_dir = g_path_get_dirname(exe_path);
    g_autofree gchar* icon_path =
        g_build_filename(exe_dir, "data", "flutter_assets", "assets",
                         "app", "logo.png", nullptr);
    gtk_window_set_icon_from_file(window, icon_path, nullptr);
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  GtkWidget* event_box = nullptr;
  find_event_box(GTK_WIDGET(view), &event_box);
  if (event_box != nullptr) {
    g_signal_connect(event_box, "event", G_CALLBACK(pointer_event_cb), self);
  } else {
    g_warning("Flutter event box not found: a click may be lost after a drag");
  }

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_pointer(&self->pending_press, gdk_event_free);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
