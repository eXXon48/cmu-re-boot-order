/*
 * Android Auto session retry, preloaded into the stock Android Auto service (jciAAPA).
 *
 * The service creates its session with the Android Auto receiver (aap_service) once, at
 * start-up. The receiver deletes and re-creates its message queues when it starts, so a request
 * sent too early is lost. The service has a retry loop (one second pause) for "not responding"
 * (260) and "not running" (269), but aap_create_session reports the lost request as 262. The
 * service then runs without a session, and Android Auto cannot start until the next reboot.
 *
 * This library reports 262 as 260, so the stock loop tries again. The stock function has already
 * freed the failed session at that point. Every other result is passed through.
 */
#include <dlfcn.h>
#include <stddef.h>

#define NO_RESPONSE 262
#define NOT_RESPONDING 260
/* A failed attempt takes 6 s and the service manager resets the unit when the service does not
 * answer for 30 s: three attempts (20 s) stay below that. */
#define RETRIES 2

typedef int (*create_fn)(void *cfg, void *flags, void *callbacks, void *session);

static create_fn find(const char *lib, int mode)
{
    void *h = dlopen(lib, mode);
    return h ? (create_fn)dlsym(h, "aap_create_session") : NULL;
}

/* cmu-re-aa-hud preloads its own wrapper of the same function, and the service manager keeps only
 * the last LD_PRELOAD value. When that package is installed, call through its wrapper. */
static create_fn next_create(void)
{
    static create_fn next;
    if (!next)
        next = find("/data_persist/cmu-re/pkg/cmu-re-aa-hud/lib/libaahud.so", RTLD_LAZY);
    if (!next)
        next = find("libaap_interface.so", RTLD_LAZY);
    return next;
}

__attribute__((visibility("default")))
int aap_create_session(void *cfg, void *flags, void *callbacks, void *session)
{
    static int attempts;
    create_fn next = next_create();
    if (!next)
        return NO_RESPONSE;
    int rc = next(cfg, flags, callbacks, session);
    /* The wrapper of cmu-re-aa-hud may have converted the result already: count those attempts
     * too, or the two limits add up to more than 30 s. */
    if ((rc == NO_RESPONSE || rc == NOT_RESPONDING) && attempts < RETRIES) {
        attempts++;
        return NOT_RESPONDING;
    }
    return rc;
}
