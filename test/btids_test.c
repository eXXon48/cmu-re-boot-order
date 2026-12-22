/* Host test of the request-mask to service-id rule. */
#include <assert.h>
#include <stdio.h>

#include "../src/btids.h"

int main(void)
{
    assert(btids_fallback(0x01) == 1);
    assert(btids_fallback(0x08) == 2);
    assert(btids_fallback(0x40) == 8);
    assert(btids_fallback(0x00) == 0);
    assert(btids_fallback(0x10) == 0);
    puts("btids ok");
    return 0;
}
