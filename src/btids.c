/*
 * Bluetooth service ids for the device manager, independent of the start order.
 *
 * The device manager loads its Bluetooth transport from acBTLibPath (stock:
 * /jci/lib/libjcibcacomm.so). At start-up the transport asks the Bluetooth
 * connection service (BCA) once, through BCA_GetServiceId, for the ids of the
 * hands-free, audio and iAP services, and it never asks again. When BCA is not
 * running yet the reply is an error and every id stays 0. The transport then
 * never recognises the iAP service of a connecting iPhone, so the iAP session
 * over Bluetooth never starts and Bluetooth audio from the iPhone stays silent.
 *
 * This library is loaded in place of the transport (it depends on the stock
 * transport, so the device manager finds every transport function through it)
 * and wraps BCA_GetServiceId: a reply of 0 for one of the three requests the
 * transport makes is replaced by the id that service has in the stock
 * /jci/bds/BdsConfiguration.xml. A non-zero reply is passed through unchanged.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>

#include "btids.h"

/* Request masks the transport passes as user data, and the matching stock service ids. */
int btids_fallback(int mask)
{
    switch (mask) {
    case 0x01: return 1; /* hands-free */
    case 0x08: return 2; /* audio sink (request type 4) */
    case 0x40: return 8; /* Wireless iAP (request type 7) */
    default:   return 0;
    }
}

#ifndef BTIDS_TEST
typedef void (*svcid_cb)(void *conn, int id, int user);
typedef int (*get_svcid_fn)(void *proxy, unsigned type, svcid_cb cb, int user);

/* One slot is enough: the transport passes the same callback for all three requests. */
static svcid_cb transport_cb;

static void wrapped_cb(void *conn, int id, int user)
{
    if (id == 0)
        id = btids_fallback(user);
    transport_cb(conn, id, user);
}

static get_svcid_fn real_get_svcid(void)
{
    static get_svcid_fn real;
    if (!real) {
        real = (get_svcid_fn)dlsym(RTLD_NEXT, "BCA_GetServiceId");
        if (!real) {
            void *h = dlopen("libjcibca_client.so", RTLD_LAZY | RTLD_NOLOAD);
            if (h)
                real = (get_svcid_fn)dlsym(h, "BCA_GetServiceId");
        }
    }
    return real;
}

/* Only the transport's own callback is wrapped; any other caller goes straight through. */
static int from_transport(void *cb)
{
    Dl_info info;
    if (!dladdr(cb, &info) || !info.dli_fname)
        return 0;
    const char *s = info.dli_fname, *base = s;
    for (; *s; s++)
        if (*s == '/')
            base = s + 1;
    const char *want = "libjcibcacomm.so";
    for (s = base; *s && *s == *want; s++, want++)
        ;
    return *s == '\0' && *want == '\0';
}

__attribute__((visibility("default")))
int BCA_GetServiceId(void *proxy, unsigned type, svcid_cb cb, int user)
{
    get_svcid_fn real = real_get_svcid();
    if (!real)
        return -1;
    if (cb && btids_fallback(user) && from_transport((void *)cb)) {
        transport_cb = cb;
        cb = wrapped_cb;
    }
    return real(proxy, type, cb, user);
}
#endif
