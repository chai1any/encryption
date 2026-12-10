// Eight independent field elements per vector, radix 2^52, little endian.
#include <immintrin.h>
#include <theta.h>
#include <fp2.h>
#ifdef CHECK_CHAIN
#include <stdio.h>
static unsigned long checks[3];
void check_report(void)
{
    fprintf(stderr,"Verified %lu iterated doublings, %lu evaluations, %lu codomains\n",
            checks[0],checks[1],checks[2]);
}
static void check_bytes(const void *a,const void *b,size_t len,int id)
{
    if (memcmp(a,b,len)) abort();
    ++checks[id];
}
#endif

#if NWORDS_FIELD == 10
#define N 13
#define TOP (317ULL << 4)
static const uint64_t to_simd[N] = {0xbb5b4169cab34, 0xcebcf8, [N-1]=0x9c0};
static const uint64_t to_sat64[N] = {12, [N-1]=0x1240};
#elif NWORDS_FIELD == 12
#define N 15
#define TOP (41ULL << 30)
static const uint64_t to_simd[N] = {0x18f9c18f, [N-1]=0x640000000};
static const uint64_t to_sat64[N] = {24, [N-1]=0xa00000000};
#else
#error unsupported prime
#endif
#define MASK ((1ULL << 52)-1)
typedef __m512i V;
typedef struct { V d[N]; } Field;
typedef struct { Field half[2]; } Point;
static inline V splat(uint64_t x) { return _mm512_set1_epi64(x); }

// REDC using p = TOP * B^(N-1) - 1. At each iteration adding q*p
// cancels the low digit q and adds one short product near the high end.
// The Comba columns contain at most 2N+O(1) 52-bit terms before carry.
static inline void reduce_product(Field *out, V t[2*N])
{
    for (int i=0; i<N; ++i) {
        V q = t[i] & splat(MASK);
        t[i+1] += _mm512_srli_epi64(t[i],52);
        t[i+N-1] = _mm512_madd52lo_epu64(t[i+N-1],q,splat(TOP));
        t[i+N] = _mm512_madd52hi_epu64(t[i+N],q,splat(TOP));
    }
    for (int i=N; i<2*N-1; ++i) {
        t[i+1] += _mm512_srli_epi64(t[i],52);
        out->d[i-N] = t[i] & splat(MASK);
    }
    out->d[N-1] = t[2*N-1];
}

static void mul(Field *out, const Field *a, const Field *b)
{
    V t[2*N] = {0};
    #pragma GCC unroll 16
    for (int i=0; i<N; ++i)
        #pragma GCC unroll 16
        for (int j=0; j<N; ++j) {
            t[i+j] = _mm512_madd52lo_epu64(t[i+j],a->d[i],b->d[j]);
            t[i+j+1] = _mm512_madd52hi_epu64(t[i+j+1],a->d[i],b->d[j]);
        }
    reduce_product(out,t);
}

static void square(Field *out, const Field *a)
{
    V t[2*N] = {0};
    #pragma GCC unroll 16
    for (int i=0; i<N; ++i)
        #pragma GCC unroll 16
        for (int j=i+1; j<N; ++j) {
            t[i+j] = _mm512_madd52lo_epu64(t[i+j],a->d[i],a->d[j]);
            t[i+j+1] = _mm512_madd52hi_epu64(t[i+j+1],a->d[i],a->d[j]);
        }
    for (int i=0; i<2*N; ++i) t[i] += t[i];
    for (int i=0; i<N; ++i) {
        t[2*i] = _mm512_madd52lo_epu64(t[2*i],a->d[i],a->d[i]);
        t[2*i+1] = _mm512_madd52hi_epu64(t[2*i+1],a->d[i],a->d[i]);
    }
    reduce_product(out,t);
}

// The conversion constants are R52^2/R64 and R64 modulo p.
// Both have at most three nonzero digits. Their positions are public.
static inline void convert(Field *a, const uint64_t coeff[N])
{
    V t[2*N] = {0};
    for (int j=0; j<N; ++j) if (coeff[j])
        for (int i=0; i<N; ++i) {
            t[i+j] = _mm512_madd52lo_epu64(t[i+j],a->d[i],splat(coeff[j]));
            t[i+j+1] = _mm512_madd52hi_epu64(t[i+j+1],a->d[i],splat(coeff[j]));
        }
    reduce_product(a,t);
}

static inline void pack(Field *out, const fp_t *a, V indices)
{
    for (int i=0; i<N; ++i) {
        int w=i*52/64, shift=i*52%64;
        V d = _mm512_i64gather_epi64(indices,&a->limb[w],8);
        d = _mm512_srli_epi64(d,shift);
        if (shift>12 && w+1<NWORDS_FIELD) {
            V high = _mm512_i64gather_epi64(indices,&a->limb[w+1],8);
            d |= _mm512_slli_epi64(high,64-shift);
        }
        out->d[i] = d & splat(MASK);
    }
    convert(out,to_simd);
}

static inline void unpack(fp_t *out, Field a, V indices)
{
    convert(&a,to_sat64);
    // Subtract p once if a+1 overflows the top radix-TOP digit.
    Field sub;
    V carry=splat(1);
    for (int i=0; i<N-1; ++i) {
        V d=a.d[i]+carry;
        sub.d[i]=d & splat(MASK);
        carry=_mm512_srli_epi64(d,52);
    }
    sub.d[N-1]=a.d[N-1]+carry-splat(TOP);
    __mmask8 take=_mm512_cmpge_epi64_mask(sub.d[N-1],splat(0));
    for (int i=0; i<N; ++i)
        a.d[i]=_mm512_mask_mov_epi64(a.d[i],take,sub.d[i]);
    for (int w=0; w<NWORDS_FIELD; ++w) {
        int j=w*64/52, shift=w*64%52;
        V d=_mm512_srli_epi64(a.d[j],shift);
        if (j+1<N) d |= _mm512_slli_epi64(a.d[j+1],52-shift);
        if (shift>40 && j+2<N) d |= _mm512_slli_epi64(a.d[j+2],104-shift);
        _mm512_i64scatter_epi64(&out->limb[w],indices,d,8);
    }
}

static inline V stride(int words)
{
    return _mm512_setr_epi64(0,1,2,3,4,5,6,7)*splat(words);
}
static void load_point(Point *x, const fp_t a[16])
{
    for (int h=0; h<2; ++h) pack(&x->half[h],a+8*h,stride(NWORDS_FIELD));
}
static void store_point(fp_t a[16], const Point *x)
{
    for (int h=0; h<2; ++h) unpack(a+8*h,x->half[h],stride(NWORDS_FIELD));
}
static void load_weil(Point *x, const fp_t a[10])
{
    for (int h=0; h<2; ++h) {
        V indices=_mm512_cvtepu8_epi64(_mm_loadl_epi64((const __m128i *)(theta_to_weil+8*h)));
        pack(&x->half[h],a,indices*splat(NWORDS_FIELD));
    }
}

static inline V butterfly(V x, V index, __mmask8 odd)
{
    V other=_mm512_permutexvar_epi64(index,x);
    return _mm512_mask_sub_epi64(x+other,odd,other,x);
}

// A normalized product is <2p. A signed Walsh sum is in (-32p,32p).
// Adding 32p before carrying leaves [0,64p). Even (64p)^2/R52 < p
// for both primes. Hence each subsequent REDC produces a value <2p.
static void hadamard(Point *x)
{
    V carry[2]={0};
    for (int i=0; i<N; ++i) {
        V v[2];
        for (int h=0; h<2; ++h) {
            V s=x->half[h].d[i];
            s=butterfly(s,_mm512_setr_epi64(1,0,3,2,5,4,7,6),0xaa);
            s=butterfly(s,_mm512_setr_epi64(2,3,0,1,6,7,4,5),0xcc);
            v[h]=butterfly(s,_mm512_setr_epi64(4,5,6,7,0,1,2,3),0xf0);
        }
        V sum[2]={v[0]+v[1],v[0]-v[1]};
        for (int h=0; h<2; ++h) {
            V d=sum[h]+carry[h]+splat(32*(i==N-1 ? TOP-1 : MASK));
            x->half[h].d[i]=d & splat(MASK);
            carry[h]=_mm512_srai_epi64(d,52);
        }
    }
}

static void sq_point(Point *x)
{
    for (int h=0; h<2; ++h) square(&x->half[h],&x->half[h]);
}
static void mul_point(Point *x,const Point *factor)
{
    for (int h=0; h<2; ++h) mul(&x->half[h],&x->half[h],&factor->half[h]);
}
static void dbl_iter(Point *x,const Point *hs,const Point *null,int count)
{
    for (int i=0;i<count;++i) {
        sq_point(x);
        hadamard(x);
        sq_point(x);
        mul_point(x,hs);
        hadamard(x);
        mul_point(x,null);
    }
}
static void eval(Point *x,const Point *null,bool dual)
{
    if (dual) hadamard(x);
    sq_point(x);
    hadamard(x);
    mul_point(x,null);
}
#include "hiip.h"  // Unmodified solve_HIIP_weil from upstream isogeny_dim4.c.

// Same binary strategy as upstream. Keep all live stack points in R52 form.
// Cross the sat64 boundary only for the ten-coordinate codomain/precomputation.
void isogeny_chain_weil(theta_struct_weil_t *codomain,theta_struct_weil_precomp_t *pc,
                        const theta_point_dim4_t *t1,const theta_point_dim4_t *t2,
                        const unsigned int len)
{
    int space=1;
    for (unsigned int i=1;i<len;i*=2) ++space;
    Point ker[space][2], hs,null;
    unsigned int orders[space], current=0;
    orders[0]=len;
    load_point(&ker[0][0],*t1);
    load_point(&ker[0][1],*t2);
    for (unsigned int step=0;step<len;++step) {
        if (orders[current]>1) {
            if (step) theta_struct_weil_arith_precomp(pc,codomain);
            load_weil(&hs,pc->inv_HS_null_point_DBL);
            load_weil(&null,pc->inv_null_point_DBL);
        }
        while (orders[current]>1) {
            unsigned int count=orders[current]/2;
            orders[current+1]=orders[current]-count;
            for (int j=0;j<2;++j) {
#ifdef CHECK_CHAIN
                theta_point_dim4_t expected,actual;
                store_point(expected,&ker[current][j]);
                theta_DBL_iter_weil(&expected,&expected,pc,count);
#endif
                ker[current+1][j]=ker[current][j];
                dbl_iter(&ker[current+1][j],&hs,&null,count);
#ifdef CHECK_CHAIN
                store_point(actual,&ker[current+1][j]);
                check_bytes(actual,expected,sizeof actual,0);
#endif
            }
            ++current;
        }
#ifdef CHECK_CHAIN
        theta_point_dim4_t kernel[2];
        theta_struct_weil_t expected_codomain;
        for (int j=0;j<2;++j) store_point(kernel[j],&ker[current][j]);
        isogeny_weil_compute_codomain(&expected_codomain,kernel,step!=0);
#endif
        theta_point_dim4_t transformed[2];
        for (int j=0;j<2;++j) {
            Point *k=&ker[current][j];
            if (step) hadamard(k);
            sq_point(k);
            hadamard(k);
            store_point(transformed[j],k);
        }
        solve_HIIP_weil(&codomain->inv_dual_null_point,transformed);
#ifdef CHECK_CHAIN
        check_bytes(codomain,&expected_codomain,sizeof *codomain,2);
#endif
        load_weil(&null,codomain->inv_dual_null_point);
        for (unsigned int depth=0;depth<current;++depth) {
            for (int j=0;j<2;++j) {
#ifdef CHECK_CHAIN
                theta_point_dim4_t expected,actual;
                store_point(expected,&ker[depth][j]);
                isogeny_weil_eval(&expected,&expected,codomain,step!=0);
#endif
                eval(&ker[depth][j],&null,step!=0);
#ifdef CHECK_CHAIN
                store_point(actual,&ker[depth][j]);
                check_bytes(actual,expected,sizeof actual,1);
#endif
            }
            --orders[depth];
        }
        if (current) --current;
    }
}

// Three base-field products in Fp[i]/(i^2+1). The real and imaginary
// components of each of eight independent Fp2 elements occupy separate vectors.
static Field combine(const Field *a, const Field *b, int sign, const Field *minus)
{
    Field out;
    V carry=splat(0);
    for (int i=0;i<N;++i) {
        V d=(sign==1 ? a->d[i]+b->d[i] : a->d[i]-b->d[i]);
        if (minus) d-=minus->d[i];
        d+=carry+splat(4*(i==N-1 ? TOP-1 : MASK));
        carry=_mm512_srai_epi64(d,52);
        out.d[i]=d & splat(MASK);
    }
    return out;
}
__attribute__((noinline))
void vec_fp2_mul(fp2_t out[8], const fp2_t a[8], const fp2_t b[8])
{
    Field ar,ai,br,bi,rr,ii,cross;
    V idx=stride(2*NWORDS_FIELD);
    pack(&ar,&a[0].re,idx); pack(&ai,&a[0].im,idx);
    pack(&br,&b[0].re,idx); pack(&bi,&b[0].im,idx);
    Field sa=combine(&ar,&ai,1,NULL), sb=combine(&br,&bi,1,NULL);
    mul(&rr,&ar,&br); mul(&ii,&ai,&bi); mul(&cross,&sa,&sb);
    Field re=combine(&rr,&ii,-1,NULL), im=combine(&cross,&rr,-1,&ii);
    unpack(&out[0].re,re,idx); unpack(&out[0].im,im,idx);
}
