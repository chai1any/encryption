// Field-level differential harness for an IFMA kernel (default: ../src/ifma.c).
// Reads binary test records produced by stress.py, runs the kernel's own static functions on the
// raw limb vectors and writes the raw results back; all judging is done with Python big integers.
// Build:  cc <upstream flags> -mavx512ifma -mavx512dq -mavx512vl -DKERNEL='"/path/kernel.c"' stress.c <upstream .a> -lcrypto
// The kernel must provide: N, Field{V d[N]}, Point{Field half[2]}, mul, square, convert, to_simd,
// to_sat64, pack, unpack, stride, hadamard, load_point, store_point, load_weil, dbl_iter, eval,
// vec_fp2_mul.  Define STRESS_NO_<OP> to compile an op out for kernels that lack it.
#ifndef KERNEL
#define KERNEL "../src/ifma.c"
#endif
#include KERNEL
#include <stdio.h>
#include <fp2.h>

enum { OP_MUL = 1, OP_SQR, OP_CONV_SIMD, OP_CONV_SAT, OP_HAD, OP_PACK, OP_UNPACK, OP_MULFP,
       OP_FP2MUL, OP_DBL, OP_EVAL, OP_SQRFP, OP_INFO, OP_CHAIN };

#ifndef STRESS_NO_CHAIN
// Upstream's isogeny_chain_weil (theta/ref/lvlx/isogeny_chain_weil.c at the pinned commit), verbatim
// minus asserts/debug, built from upstream's own scalar pieces.  The kernel replaces the symbol
// isogeny_chain_weil, so the reference needs another name.
static void ref_chain(theta_struct_weil_t *codomain, theta_struct_weil_precomp_t *codomain_precomp,
                      const theta_point_dim4_t *T1, const theta_point_dim4_t *T2, const unsigned int len)
{
    int space = 1, step = 0, dbl_loop = 0, j;
    for (unsigned int i = 1; i < len; i *= 2) ++space;
    uint16_t orders[space];
    orders[0] = len;
    int current = 0;
    uint16_t num_dbls;
    theta_point_dim4_t ker[space][2];
    theta_copy_theta_dim4(&ker[0][0], T1);
    theta_copy_theta_dim4(&ker[0][1], T2);
    while (current >= 0 && orders[current]) {
        while (orders[current] != 1) {
            if ((dbl_loop == 0) & (step != 0))
                theta_struct_weil_arith_precomp(codomain_precomp, codomain);
            dbl_loop++;
            ++current;
            num_dbls = orders[current - 1] / 2;
            theta_DBL_iter_weil(&ker[current][0], &ker[current - 1][0], codomain_precomp, num_dbls);
            theta_DBL_iter_weil(&ker[current][1], &ker[current - 1][1], codomain_precomp, num_dbls);
            orders[current] = orders[current - 1] - num_dbls;
        }
        dbl_loop = 0;
        isogeny_weil_compute_codomain(codomain, ker[current], step != 0);
        for (j = 0; j < current; ++j) {
            isogeny_weil_eval(&ker[j][0], &ker[j][0], codomain, step != 0);
            isogeny_weil_eval(&ker[j][1], &ker[j][1], codomain, step != 0);
            --orders[j];
        }
        --current;
        step++;
    }
}
#endif

static FILE *in, *out;
static void rd(void *p, size_t n) { if (fread(p, 1, n, in) != n) { fprintf(stderr, "short read\n"); exit(3); } }
static void wr(const void *p, size_t n) { if (fwrite(p, 1, n, out) != n) abort(); }

// raw limb transport: [lane][limb]
static void rd_field(Field *f)
{
    uint64_t raw[8][N];
    rd(raw, sizeof raw);
    for (int i = 0; i < N; ++i) {
        uint64_t lane[8];
        for (int k = 0; k < 8; ++k) lane[k] = raw[k][i];
        f->d[i] = _mm512_loadu_si512(lane);
    }
}
static void wr_field(const Field *f)
{
    uint64_t raw[8][N];
    for (int i = 0; i < N; ++i) {
        uint64_t lane[8];
        _mm512_storeu_si512(lane, f->d[i]);
        for (int k = 0; k < 8; ++k) raw[k][i] = lane[k];
    }
    wr(raw, sizeof raw);
}

int main(int argc, char **argv)
{
    if (argc != 3) return 2;
    in = fopen(argv[1], "rb");
    out = fopen(argv[2], "wb");
    if (!in || !out) return 2;
    uint32_t hdr[2];
    while (fread(hdr, 1, sizeof hdr, in) == sizeof hdr) {
        uint32_t op = hdr[0], aux = hdr[1];
        Field a, b, r;
        Point x;
        fp_t fa[16], fb[16], fc[16], fr[16], fe[16];
        fp2_t za[8], zb[8], zr[8], ze[8];
        switch (op) {
        case OP_INFO: {
            uint64_t info[4] = {N, NWORDS_FIELD, TOP, sizeof(fp_t)};
            wr(info, sizeof info);
            break;
        }
        case OP_MUL:
            rd_field(&a); rd_field(&b);
            mul(&r, &a, &b);
            wr_field(&r);
            // aliasing exactly as used by mul_point(): out == a
            mul(&a, &a, &b);
            wr_field(&a);
            break;
        case OP_SQR:
            rd_field(&a);
            square(&r, &a);
            wr_field(&r);
            square(&a, &a);
            wr_field(&a);
            break;
        case OP_CONV_SIMD:
        case OP_CONV_SAT:
            rd_field(&a);
            convert(&a, op == OP_CONV_SIMD ? to_simd : to_sat64);
            wr_field(&a);
            break;
        case OP_HAD:
            rd_field(&x.half[0]); rd_field(&x.half[1]);
            hadamard(&x);
            wr_field(&x.half[0]); wr_field(&x.half[1]);
            break;
        case OP_PACK:
            rd(fa, 8 * sizeof(fp_t));
            pack(&r, fa, stride(NWORDS_FIELD));
            wr_field(&r);
            break;
        case OP_UNPACK:
            rd_field(&a);
            memset(fr, 0xa5, sizeof fr);
            unpack(fr, a, stride(NWORDS_FIELD));
            wr(fr, 8 * sizeof(fp_t));
            break;
        case OP_MULFP:
        case OP_SQRFP:
            rd(fa, 8 * sizeof(fp_t));
            if (op == OP_MULFP) rd(fb, 8 * sizeof(fp_t));
            pack(&a, fa, stride(NWORDS_FIELD));
            if (op == OP_MULFP) {
                pack(&b, fb, stride(NWORDS_FIELD));
                mul(&r, &a, &b);
            } else
                square(&r, &a);
            unpack(fr, r, stride(NWORDS_FIELD));
            for (int k = 0; k < 8; ++k) {
                if (op == OP_MULFP) fp_mul(fe + k, fa + k, fb + k);
                else fp_sqr(fe + k, fa + k);
            }
            wr(fr, 8 * sizeof(fp_t));
            wr(fe, 8 * sizeof(fp_t));
            break;
#ifndef STRESS_NO_FP2MUL
        case OP_FP2MUL:
            rd(za, sizeof za); rd(zb, sizeof zb);
            vec_fp2_mul(zr, za, zb);
            for (int k = 0; k < 8; ++k) fp2_mul(ze + k, za + k, zb + k);
            wr(zr, sizeof zr);
            wr(ze, sizeof ze);
            break;
#endif
#ifndef STRESS_NO_DBL
        case OP_DBL: {
            theta_struct_weil_precomp_t pc;
            theta_point_dim4_t pt, expect, got;
            Point hs, null;
            rd(pt, sizeof pt);
            rd(pc.inv_HS_null_point_DBL, sizeof(theta_point_weil_t));
            rd(pc.inv_null_point_DBL, sizeof(theta_point_weil_t));
            load_point(&x, pt);
            load_weil(&hs, pc.inv_HS_null_point_DBL);
            load_weil(&null, pc.inv_null_point_DBL);
            dbl_iter(&x, &hs, &null, (int)aux);
            store_point(got, &x);
            theta_DBL_iter_weil(&expect, &pt, &pc, (int)aux);
            wr(got, sizeof got);
            wr(expect, sizeof expect);
            break;
        }
#endif
#ifndef STRESS_NO_EVAL
        case OP_EVAL: {
            theta_struct_weil_t cod;
            theta_point_dim4_t pt, expect, got;
            Point null;
            rd(pt, sizeof pt);
            rd(cod.inv_dual_null_point, sizeof(theta_point_weil_t));
            load_point(&x, pt);
            load_weil(&null, cod.inv_dual_null_point);
            eval(&x, &null, aux != 0);
            store_point(got, &x);
            isogeny_weil_eval(&expect, &pt, &cod, aux != 0);
            wr(got, sizeof got);
            wr(expect, sizeof expect);
            break;
        }
#endif
#ifndef STRESS_NO_CHAIN
        case OP_CHAIN: {
            theta_point_dim4_t t1, t2;
            theta_struct_weil_t cod, cod2;
            theta_struct_weil_precomp_t pc, pc2;
            rd(t1, sizeof t1); rd(t2, sizeof t2);
            rd(&cod, sizeof cod); rd(&pc, sizeof pc);
            cod2 = cod; pc2 = pc;
            isogeny_chain_weil(&cod, &pc, &t1, &t2, aux);
            ref_chain(&cod2, &pc2, &t1, &t2, aux);
            wr(&cod, sizeof cod); wr(&pc, sizeof pc);
            wr(&cod2, sizeof cod2); wr(&pc2, sizeof pc2);
            break;
        }
#endif
        default:
            fprintf(stderr, "unknown op %u\n", op);
            return 4;
        }
        (void)fc;
    }
    return fclose(out) != 0;
}
