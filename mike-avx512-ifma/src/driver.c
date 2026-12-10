#define _GNU_SOURCE
#include <stdint.h>
#include <stdlib.h>
#include <time.h>
#include <openssl/hmac.h>
#include "fo.h"
#ifdef IFMA
void vec_fp2_mul(fp2_t *,const fp2_t *,const fp2_t *);
#endif
// Only the benchmark executable provides this reproducible test RNG.
static uint64_t counter,seed;
int randombytes(unsigned char *buf,unsigned long long len)
{
    uint64_t input[2]={seed,counter++};
    shake256(buf,len,(unsigned char *)input,sizeof(input));
    return 0;
}
static double now(void)
{
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC_RAW,&t)) abort();
    return t.tv_sec*1e3+t.tv_nsec*1e-6;
}

// RFC 9180 sections 4 and 4.1 with a locally selected, unregistered KEM ID.
// MIKE supplies the byte string dh via its upstream 32-byte NIKE output.
static void dhkdf(unsigned char key[64],const unsigned char dh[SHARED_BYTES],
                  const unsigned char enc[PUBLICKEY_BYTES],const unsigned char pk[PUBLICKEY_BYTES])
{
    const unsigned char suite[]={'H','P','K','E','-','v','1','K','E','M',0xff,
                                 PUBLICKEY_BYTES==160 ? 0x51 : 0x52};
    unsigned char extract[sizeof suite+7+SHARED_BYTES], prk[64], salt[64]={0};
    unsigned char expand[2+sizeof suite+13+2*PUBLICKEY_BYTES+1];
    memcpy(extract,suite,sizeof suite);
    memcpy(extract+sizeof suite,"eae_prk",7);
    memcpy(extract+sizeof suite+7,dh,SHARED_BYTES);
    unsigned int n=0;
    if (!HMAC(EVP_sha512(),salt,sizeof salt,extract,sizeof extract,prk,&n) || n!=64) abort();
    expand[0]=0; expand[1]=64;
    memcpy(expand+2,suite,sizeof suite);
    memcpy(expand+2+sizeof suite,"shared_secret",13);
    memcpy(expand+15+sizeof suite,enc,PUBLICKEY_BYTES);
    memcpy(expand+15+sizeof suite+PUBLICKEY_BYTES,pk,PUBLICKEY_BYTES);
    expand[sizeof expand-1]=1;
    if (!HMAC(EVP_sha512(),prk,sizeof prk,expand,sizeof expand,key,&n) || n!=64) abort();
}
static void record(FILE *f,const void *bytes,size_t len)
{
    if (fwrite(bytes,1,len,f)!=len) abort();
}
static void trial(FILE *f,int id)
{
    unsigned char pk[PUBLICKEY_BYTES],sk[SECRETKEY_BYTES],epk[PUBLICKEY_BYTES],esk[SECRETKEY_BYTES];
    unsigned char send[SHARED_BYTES],recv[SHARED_BYTES],k1[64],k2[64];
    unsigned char ct[CiphertextBytes],msg[MessageBytes],fallback[MessageBytes],fo1[MessageBytes],fo2[MessageBytes];
    double t0=now();
    if (!mike_keypair(pk,sk)) abort();
    double t1=now();
    if (!mike_keypair(epk,esk)) abort();
    double before_exchange=now();
    if (!mike_exchange(send,pk,esk)) abort();
    double after_exchange=now();
    dhkdf(k1,send,epk,pk);
    double t2=now();
    if (!mike_exchange(recv,epk,sk)) abort();
    dhkdf(k2,recv,epk,pk);
    double t3=now();
    if (memcmp(send,recv,sizeof send) || memcmp(k1,k2,sizeof k1)) abort();
    randombytes(fallback,sizeof fallback);
    double t4=now();
    randombytes(msg,sizeof msg);
    if (!seal(pk,msg,ct)) abort();
    derive(KeyDomain,msg,sizeof msg,ct,sizeof ct,fo1,sizeof fo1);
    double t5=now();
    if (!open_for_test(pk,sk,fallback,ct,fo2)) abort();
    double t6=now();
    if (memcmp(fo1,fo2,sizeof fo1)) abort();
    record(f,pk,sizeof pk); record(f,sk,sizeof sk); record(f,epk,sizeof epk);
    record(f,esk,sizeof esk); record(f,send,sizeof send); record(f,k1,sizeof k1);
    record(f,ct,sizeof ct); record(f,fo1,sizeof fo1);
    if (id>=0)
        printf("%d,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f\n",id,t1-t0,after_exchange-before_exchange,
               t2-t1,t3-t2,t3-t1,t5-t4,t6-t5);
}
#ifdef IFMA
static void field_test(void)
{
    fp2_t a[8],b[8],out[8],expect[8];
    for (int k=0;k<100;++k) {
        for (int i=0;i<8;++i) {
            unsigned char buf[2*FP_ENCODED_BYTES];
            fp_t *parts[]={&a[i].re,&a[i].im,&b[i].re,&b[i].im};
            for (int j=0;j<4;++j) {
                randombytes(buf,sizeof buf);
                fp_decode_reduce(parts[j],buf,sizeof buf);
                if (k==0 || k==1) {
                    fp_set_small(parts[j],(i+j)%3);
                    if (k==1) fp_neg(parts[j],parts[j]);
                }
            }
            fp2_mul(expect+i,a+i,b+i);
        }
        vec_fp2_mul(out,a,b);
        if (memcmp(out,expect,sizeof out)) abort();
    }
    memcpy(expect,a,sizeof a);
    double t0=now();
    for (int k=0;k<2000;++k) vec_fp2_mul(a,a,b);
    double t1=now();
    for (int k=0;k<2000;++k)
        for (int i=0;i<8;++i) fp2_mul(expect+i,expect+i,b+i);
    double t2=now();
    if (memcmp(a,expect,sizeof a)) abort();
    printf("%.3f,%.3f\n",(t1-t0)*500,(t2-t1)*500);
}
#endif
#ifdef PROFILE
void phase_report(void);
#endif
int main(int argc,char **argv)
{
    if (argc!=4) return 2;
    seed=strtoul(argv[1],NULL,10);
    if (getenv("FIELD_TEST")) {
#ifdef IFMA
        field_test();
#endif
        return 0;
    }
    FILE *f=fopen(argv[3],"wb");
    if (!f) return 2;
#ifdef PROFILE
    unsigned char pk[PUBLICKEY_BYTES],sk[SECRETKEY_BYTES],ep[PUBLICKEY_BYTES],es[SECRETKEY_BYTES];
    unsigned char x[SHARED_BYTES],y[SHARED_BYTES];
    for (int i=0;i<atoi(argv[2]);++i) {
        if (!mike_keypair(pk,sk) || !mike_keypair(ep,es) ||
            !mike_exchange(x,ep,sk) || !mike_exchange(y,pk,es) || memcmp(x,y,sizeof x)) abort();
    }
    phase_report();
#else
    trial(f,-1);
    for (int i=0;i<atoi(argv[2]);++i) trial(f,i);
#endif
#ifdef CHECK_CHAIN
    extern void check_report(void);
    check_report();
#endif
    return fclose(f)!=0;
}
