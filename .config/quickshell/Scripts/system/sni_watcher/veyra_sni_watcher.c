#define _GNU_SOURCE

#include <errno.h>
#include <inttypes.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <systemd/sd-bus.h>
#include <systemd/sd-event.h>

#define SNI_BUS_NAME "org.kde.StatusNotifierWatcher"
#define SNI_OBJ_PATH "/StatusNotifierWatcher"
#define SNI_IFACE "org.kde.StatusNotifierWatcher"
#define MAX_ITEMS 256
#define MAX_HOSTS 64

typedef struct {
    char *full_id;
    char *owner_name;
    char *sender;
} SniItem;

typedef struct {
    char *owner_name;
    char *sender;
} SniHost;

typedef struct {
    sd_bus *bus;
    sd_event *event;
    sd_event_source *grace_timer;
    sd_event_source *sigterm_src;
    sd_event_source *sigint_src;
    sd_bus_slot *vtable_slot;
    sd_bus_slot *match_slot;
    SniItem items[MAX_ITEMS];
    size_t item_count;
    SniHost hosts[MAX_HOSTS];
    size_t host_count;
    bool host_registered_public;
    uint64_t grace_ms;
    const char *unique_name;
} WatcherState;

static void clear_grace_timer(WatcherState *state) {
    if (state->grace_timer) {
        (void)sd_event_source_set_enabled(state->grace_timer, SD_EVENT_OFF);
        state->grace_timer = sd_event_source_unref(state->grace_timer);
    }
}

static void free_item(SniItem *item) {
    free(item->full_id);
    free(item->owner_name);
    free(item->sender);
    item->full_id = NULL;
    item->owner_name = NULL;
    item->sender = NULL;
}

static void free_host(SniHost *host) {
    free(host->owner_name);
    free(host->sender);
    host->owner_name = NULL;
    host->sender = NULL;
}

static void watcher_cleanup(WatcherState *state) {
    clear_grace_timer(state);
    for (size_t i = 0; i < state->item_count; i++) {
        free_item(&state->items[i]);
    }
    state->item_count = 0;
    for (size_t i = 0; i < state->host_count; i++) {
        free_host(&state->hosts[i]);
    }
    state->host_count = 0;
    state->match_slot = sd_bus_slot_unref(state->match_slot);
    state->vtable_slot = sd_bus_slot_unref(state->vtable_slot);
    state->sigterm_src = sd_event_source_unref(state->sigterm_src);
    state->sigint_src = sd_event_source_unref(state->sigint_src);
    state->bus = sd_bus_flush_close_unref(state->bus);
    state->event = sd_event_unref(state->event);
}

static int on_signal(sd_event_source *s, const struct signalfd_siginfo *si, void *userdata) {
    WatcherState *state = userdata;
    (void)s;
    (void)si;
    return sd_event_exit(state->event, 0);
}

static int on_host_grace_timeout(sd_event_source *s, uint64_t usec, void *userdata) {
    WatcherState *state = userdata;
    (void)s;
    (void)usec;

    state->grace_timer = sd_event_source_unref(state->grace_timer);

    if (state->host_count == 0 && state->host_registered_public) {
        state->host_registered_public = false;
        (void)sd_bus_emit_signal(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                 "StatusNotifierHostUnregistered", "");
        (void)sd_bus_emit_properties_changed(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                             "IsStatusNotifierHostRegistered", NULL);
    }
    return 0;
}

static int method_register_item(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    WatcherState *state = userdata;
    const char *service = NULL;
    const char *sender = sd_bus_message_get_sender(m);
    char *owner_name = NULL;
    char *full_id = NULL;
    int r;

    r = sd_bus_message_read(m, "s", &service);
    if (r < 0) {
        return r;
    }
    if (!service || service[0] == '\0') {
        return sd_bus_error_set_const(ret_error, SD_BUS_ERROR_INVALID_ARGS,
                                      "Service must not be empty");
    }
    if (!sender || sender[0] == '\0') {
        return sd_bus_error_set_const(ret_error, SD_BUS_ERROR_FAILED,
                                      "Missing D-Bus sender");
    }

    if (service[0] == '/') {
        owner_name = strdup(sender);
        if (!owner_name || asprintf(&full_id, "%s%s", sender, service) < 0) {
            free(owner_name);
            return -ENOMEM;
        }
    } else {
        const char *slash = strchr(service, '/');
        if (slash != NULL) {
            size_t prefix_len = (size_t)(slash - service);
            if (prefix_len == 0) {
                return sd_bus_error_set_const(ret_error, SD_BUS_ERROR_INVALID_ARGS,
                                              "Service owner must not be empty");
            }
            owner_name = strndup(service, prefix_len);
            full_id = strdup(service);
            if (!owner_name || !full_id) {
                free(owner_name);
                free(full_id);
                return -ENOMEM;
            }
        } else {
            owner_name = strdup(service);
            if (!owner_name || asprintf(&full_id, "%s/StatusNotifierItem", service) < 0) {
                free(owner_name);
                return -ENOMEM;
            }
        }
    }

    for (size_t i = 0; i < state->item_count; i++) {
        if (strcmp(state->items[i].full_id, full_id) == 0) {
            free(owner_name);
            free(full_id);
            return sd_bus_reply_method_return(m, "");
        }
    }

    if (state->item_count >= MAX_ITEMS) {
        free(owner_name);
        free(full_id);
        return sd_bus_error_set_const(ret_error, SD_BUS_ERROR_LIMITS_EXCEEDED,
                                      "Maximum number of StatusNotifierItems reached");
    }

    char *sender_copy = strdup(sender);
    if (!sender_copy) {
        free(owner_name);
        free(full_id);
        return -ENOMEM;
    }

    state->items[state->item_count].full_id = full_id;
    state->items[state->item_count].owner_name = owner_name;
    state->items[state->item_count].sender = sender_copy;
    state->item_count++;

    (void)sd_bus_emit_signal(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                             "StatusNotifierItemRegistered", "s", full_id);
    (void)sd_bus_emit_properties_changed(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                         "RegisteredStatusNotifierItems", NULL);

    return sd_bus_reply_method_return(m, "");
}

static int method_register_host(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    WatcherState *state = userdata;
    const char *service = NULL;
    const char *sender = sd_bus_message_get_sender(m);
    int r;

    r = sd_bus_message_read(m, "s", &service);
    if (r < 0) {
        return r;
    }
    if (!sender || sender[0] == '\0') {
        return sd_bus_error_set_const(ret_error, SD_BUS_ERROR_FAILED,
                                      "Missing D-Bus sender");
    }

    const char *owner = (service && service[0] != '\0') ? service : sender;
    bool found = false;
    for (size_t i = 0; i < state->host_count; i++) {
        if (strcmp(state->hosts[i].owner_name, owner) == 0 &&
            strcmp(state->hosts[i].sender, sender) == 0) {
            found = true;
            break;
        }
    }

    if (!found) {
        if (state->host_count >= MAX_HOSTS) {
            return sd_bus_error_set_const(ret_error, SD_BUS_ERROR_LIMITS_EXCEEDED,
                                          "Maximum number of StatusNotifierHosts reached");
        }
        char *owner_copy = strdup(owner);
        char *sender_copy = strdup(sender);
        if (!owner_copy || !sender_copy) {
            free(owner_copy);
            free(sender_copy);
            return -ENOMEM;
        }
        state->hosts[state->host_count].owner_name = owner_copy;
        state->hosts[state->host_count].sender = sender_copy;
        state->host_count++;
    }

    clear_grace_timer(state);

    if (!state->host_registered_public) {
        state->host_registered_public = true;
        (void)sd_bus_emit_signal(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                 "StatusNotifierHostRegistered", "");
        (void)sd_bus_emit_properties_changed(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                             "IsStatusNotifierHostRegistered", NULL);
    }

    return sd_bus_reply_method_return(m, "");
}

static int prop_get_items(sd_bus *bus, const char *path, const char *interface,
                          const char *property, sd_bus_message *reply,
                          void *userdata, sd_bus_error *ret_error) {
    WatcherState *state = userdata;
    int r;
    (void)bus;
    (void)path;
    (void)interface;
    (void)property;
    (void)ret_error;

    r = sd_bus_message_open_container(reply, 'a', "s");
    if (r < 0) {
        return r;
    }
    for (size_t i = 0; i < state->item_count; i++) {
        r = sd_bus_message_append(reply, "s", state->items[i].full_id);
        if (r < 0) {
            return r;
        }
    }
    return sd_bus_message_close_container(reply);
}

static int prop_get_host_registered(sd_bus *bus, const char *path, const char *interface,
                                    const char *property, sd_bus_message *reply,
                                    void *userdata, sd_bus_error *ret_error) {
    WatcherState *state = userdata;
    int val = state->host_registered_public ? 1 : 0;
    (void)bus;
    (void)path;
    (void)interface;
    (void)property;
    (void)ret_error;
    return sd_bus_message_append(reply, "b", val);
}

static int prop_get_protocol_version(sd_bus *bus, const char *path, const char *interface,
                                     const char *property, sd_bus_message *reply,
                                     void *userdata, sd_bus_error *ret_error) {
    int32_t version = 0;
    (void)bus;
    (void)path;
    (void)interface;
    (void)property;
    (void)userdata;
    (void)ret_error;
    return sd_bus_message_append(reply, "i", version);
}

static const sd_bus_vtable watcher_vtable[] = {
    SD_BUS_VTABLE_START(0),
    SD_BUS_METHOD("RegisterStatusNotifierItem", "s", "", method_register_item, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RegisterStatusNotifierHost", "s", "", method_register_host, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_PROPERTY("RegisteredStatusNotifierItems", "as", prop_get_items, 0, SD_BUS_VTABLE_PROPERTY_EMITS_CHANGE),
    SD_BUS_PROPERTY("IsStatusNotifierHostRegistered", "b", prop_get_host_registered, 0, SD_BUS_VTABLE_PROPERTY_EMITS_CHANGE),
    SD_BUS_PROPERTY("ProtocolVersion", "i", prop_get_protocol_version, 0, SD_BUS_VTABLE_PROPERTY_CONST),
    SD_BUS_SIGNAL("StatusNotifierItemRegistered", "s", 0),
    SD_BUS_SIGNAL("StatusNotifierItemUnregistered", "s", 0),
    SD_BUS_SIGNAL("StatusNotifierHostRegistered", "", 0),
    SD_BUS_SIGNAL("StatusNotifierHostUnregistered", "", 0),
    SD_BUS_VTABLE_END
};

static int on_name_owner_changed(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    WatcherState *state = userdata;
    const char *name = NULL;
    const char *old_owner = NULL;
    const char *new_owner = NULL;
    int r;
    (void)ret_error;

    r = sd_bus_message_read(m, "sss", &name, &old_owner, &new_owner);
    if (r < 0 || !name || !new_owner) {
        return 0;
    }

    if (strcmp(name, SNI_BUS_NAME) == 0 && new_owner[0] != '\0' &&
        state->unique_name && strcmp(new_owner, state->unique_name) != 0) {
        (void)sd_event_exit(state->event, 0);
        return 0;
    }

    if (new_owner[0] != '\0') {
        return 0;
    }

    bool items_removed = false;
    size_t write_idx = 0;
    for (size_t i = 0; i < state->item_count; i++) {
        if (strcmp(state->items[i].owner_name, name) == 0 ||
            strcmp(state->items[i].sender, name) == 0) {
            (void)sd_bus_emit_signal(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                     "StatusNotifierItemUnregistered", "s",
                                     state->items[i].full_id);
            free_item(&state->items[i]);
            items_removed = true;
        } else {
            if (write_idx != i) {
                state->items[write_idx] = state->items[i];
                state->items[i].full_id = NULL;
                state->items[i].owner_name = NULL;
                state->items[i].sender = NULL;
            }
            write_idx++;
        }
    }
    state->item_count = write_idx;

    if (items_removed) {
        (void)sd_bus_emit_properties_changed(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                             "RegisteredStatusNotifierItems", NULL);
    }

    write_idx = 0;
    for (size_t i = 0; i < state->host_count; i++) {
        if (strcmp(state->hosts[i].owner_name, name) == 0 ||
            strcmp(state->hosts[i].sender, name) == 0) {
            free_host(&state->hosts[i]);
        } else {
            if (write_idx != i) {
                state->hosts[write_idx] = state->hosts[i];
                state->hosts[i].owner_name = NULL;
                state->hosts[i].sender = NULL;
            }
            write_idx++;
        }
    }
    state->host_count = write_idx;

    if (state->host_count == 0 && state->host_registered_public) {
        if (state->grace_ms == 0) {
            state->host_registered_public = false;
            (void)sd_bus_emit_signal(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                     "StatusNotifierHostUnregistered", "");
            (void)sd_bus_emit_properties_changed(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                                 "IsStatusNotifierHostRegistered", NULL);
        } else if (!state->grace_timer) {
            r = sd_event_add_time_relative(
                state->event,
                &state->grace_timer,
                CLOCK_MONOTONIC,
                state->grace_ms * 1000ULL,
                50000ULL,
                on_host_grace_timeout,
                state
            );
            if (r < 0) {
                fprintf(stderr, "veyra-sni-watcher: failed to arm grace timer: %s\n", strerror(-r));
                state->host_registered_public = false;
                (void)sd_bus_emit_signal(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                         "StatusNotifierHostUnregistered", "");
                (void)sd_bus_emit_properties_changed(state->bus, SNI_OBJ_PATH, SNI_IFACE,
                                                     "IsStatusNotifierHostRegistered", NULL);
            }
        }
    }

    return 0;
}

static int parse_grace_ms(const char *arg, uint64_t *out) {
    char *end = NULL;
    unsigned long long val;
    if (!arg || arg[0] == '\0' || arg[0] == '-') {
        return -EINVAL;
    }
    errno = 0;
    val = strtoull(arg, &end, 10);
    if (errno != 0 || !end || *end != '\0' || val > 3600000ULL) {
        return -EINVAL;
    }
    *out = (uint64_t)val;
    return 0;
}

int main(int argc, char **argv) {
    WatcherState state = { .grace_ms = 5000 };
    bool replace = false;
    sigset_t ss;
    int r;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--grace-ms") == 0) {
            if (i + 1 >= argc || parse_grace_ms(argv[i + 1], &state.grace_ms) < 0) {
                fprintf(stderr, "veyra-sni-watcher: invalid --grace-ms value\n");
                return 2;
            }
            i++;
        } else if (strcmp(argv[i], "--replace") == 0) {
            replace = true;
        } else {
            fprintf(stderr, "Usage: %s [--grace-ms N] [--replace]\n", argv[0]);
            return 2;
        }
    }

    sigemptyset(&ss);
    sigaddset(&ss, SIGTERM);
    sigaddset(&ss, SIGINT);
    if (sigprocmask(SIG_BLOCK, &ss, NULL) < 0) {
        fprintf(stderr, "veyra-sni-watcher: sigprocmask failed: %s\n", strerror(errno));
        return 1;
    }

    r = sd_event_default(&state.event);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_event_default failed: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_event_add_signal(state.event, &state.sigterm_src, SIGTERM, on_signal, &state);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: failed to watch SIGTERM: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_event_add_signal(state.event, &state.sigint_src, SIGINT, on_signal, &state);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: failed to watch SIGINT: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_bus_open_user(&state.bus);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_bus_open_user failed: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_bus_get_unique_name(state.bus, &state.unique_name);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_bus_get_unique_name failed: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_bus_add_object_vtable(state.bus, &state.vtable_slot,
                                 SNI_OBJ_PATH, SNI_IFACE, watcher_vtable, &state);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_bus_add_object_vtable failed: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_bus_add_match(
        state.bus,
        &state.match_slot,
        "type='signal',sender='org.freedesktop.DBus',path='/org/freedesktop/DBus',"
        "interface='org.freedesktop.DBus',member='NameOwnerChanged'",
        on_name_owner_changed,
        &state
    );
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_bus_add_match failed: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_bus_attach_event(state.bus, state.event, 0);
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_bus_attach_event failed: %s\n", strerror(-r));
        goto fail;
    }

    uint64_t name_flags = SD_BUS_NAME_ALLOW_REPLACEMENT | (replace ? SD_BUS_NAME_REPLACE_EXISTING : 0);
    r = sd_bus_request_name(state.bus, SNI_BUS_NAME, name_flags);
    if (r == -EEXIST) {
        fprintf(stderr, "veyra-sni-watcher: %s is already owned; exiting.\n", SNI_BUS_NAME);
        watcher_cleanup(&state);
        return 0;
    }
    if (r < 0) {
        fprintf(stderr, "veyra-sni-watcher: sd_bus_request_name failed: %s\n", strerror(-r));
        goto fail;
    }

    r = sd_event_loop(state.event);
    watcher_cleanup(&state);
    return r < 0 ? 1 : 0;

fail:
    watcher_cleanup(&state);
    return 1;
}
