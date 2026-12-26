/* Runs the stock retry loop against a stand-in libaap_interface.so (-DSTANDIN) with the library
 * preloaded. usage: aa_retry_test <failures> <code> <expected calls> <expected result> */
#ifdef STANDIN
int calls, failures, code;
int aap_create_session(void *cfg, void *flags, void *callbacks, void *session)
{
    if (cfg != (void *)1 || flags != (void *)2 || callbacks != (void *)3 || session != (void *)4)
        return -1;
    return calls++ < failures ? code : 0;
}
#else
#include <stdio.h>
#include <stdlib.h>
extern int calls, failures, code;
int aap_create_session(void *, void *, void *, void *);

int main(int argc, char **argv)
{
    if (argc != 5)
        return 2;
    failures = atoi(argv[1]);
    code = atoi(argv[2]);
    int rc;
    do
        rc = aap_create_session((void *)1, (void *)2, (void *)3, (void *)4);
    while (rc == 260 || rc == 269);
    printf("%s x %s: %d calls, result %d\n", argv[1], argv[2], calls, rc);
    return calls != atoi(argv[3]) || rc != atoi(argv[4]);
}
#endif
