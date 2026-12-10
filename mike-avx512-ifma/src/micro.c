// Included in a separate executable, so instrumentation cannot change the timed exchange.
#include "ifma.c"
#include <rng.h>
#include <encoded_sizes.h>
#include <time.h>

static double ns(void)
{
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC_RAW,&t)) abort();
    return (double)t.tv_sec*1e9+t.tv_nsec;
}
static void run_micro(void)
{
    theta_point_dim4_t point,actual,expected;
    theta_struct_weil_precomp_t precomp;
    fp_t *sets[]={point,precomp.inv_HS_null_point_DBL,precomp.inv_null_point_DBL};
    for (int group=0;group<3;++group) {
        int count=group ? 10 : 16;
        for (int i=0;i<count;++i) {
            unsigned char bytes[2*FP_ENCODED_BYTES];
            randombytes(bytes,sizeof bytes);
            fp_decode_reduce(sets[group]+i,bytes,sizeof bytes);
        }
    }
    const unsigned int repeats=2000;
    Field acc,factor;
    pack(&acc,point,stride(NWORDS_FIELD));
    pack(&factor,point+8,stride(NWORDS_FIELD));
    memcpy(expected,point,sizeof point);
    double t0=ns();
    for (unsigned int i=0;i<repeats;++i) mul(&acc,&acc,&factor);
    double t1=ns();
    for (unsigned int i=0;i<repeats;++i)
        for (int lane=0;lane<8;++lane)
            fp_mul(expected+lane,expected+lane,point+lane+8);
    double t2=ns();
    unpack(actual,acc,stride(NWORDS_FIELD));
    if (memcmp(actual,expected,8*sizeof(fp_t))) abort();

    Point x,hs,null;
    load_point(&x,point);
    load_weil(&hs,precomp.inv_HS_null_point_DBL);
    load_weil(&null,precomp.inv_null_point_DBL);
    double t3=ns();
    dbl_iter(&x,&hs,&null,repeats);
    double t4=ns();
    theta_DBL_iter_weil(&expected,&point,&precomp,repeats);
    double t5=ns();
    store_point(actual,&x);
    if (memcmp(actual,expected,sizeof actual)) abort();
    printf("%.3f,%.3f,%.3f,%.3f\n",(t1-t0)/repeats,(t2-t1)/repeats,
           (t4-t3)/repeats,(t5-t4)/repeats);
}
int main(int argc,char **argv)
{
    if (argc!=2) return 2;
    (void)argv;
    run_micro();
    return 0;
}
