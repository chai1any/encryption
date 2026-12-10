"""Make instrumented copies of the pinned source for separate, inclusive phase timings."""
from pathlib import Path
import re

def sources(src,build,vector):
    files = {
        'nike/ref/lvlx/exchange.c': {
            'ec_jac_basis_2f':'basis', 'mike_compute_basis':'secret_basis',
            'ec_jac_dbl_iter':'glue_prepare_dbl','gluing_basis_compute':'glue_basis',
            'mike_isogeny_chain_dim4':'dim4_total'},
        'weil/ref/lvlx/mike_dim4_chain.c': {
            'gluing_mike_compute':'glue_compute','gluing_mike_eval':'glue_eval',
            'isogeny_chain_weil':'weil_chain','mike_absolute_invariants':'invariants'}
    }
    if not vector:
        files.update({
            'theta/ref/lvlx/isogeny_chain_weil.c': {
                'theta_DBL_iter_weil':'iter_dbl','isogeny_weil_eval':'eval',
                'isogeny_weil_compute_codomain':'codomain','theta_struct_weil_arith_precomp':'precomp'},
            'theta/ref/lvlx/theta_struct_dim4.c': {
                'theta_hadamard_dim4':'dbl_hadamard','theta_squared_dim4':'dbl_square',
                'theta_dot_prod_weil':'dbl_multiply'},
            'theta/ref/lvlx/isogeny_dim4.c': {
                'theta_hadamard_dim4':'iso_hadamard','theta_squared_dim4':'iso_square',
                'theta_dot_prod_weil':'iso_multiply'},
        })
    labels=[label for groups in files.values() for label in groups.values()]
    header='#include <stdint.h>\n#include <time.h>\nextern uint64_t totals[], calls[];\n'
    header+='static inline uint64_t tick(void){struct timespec t; clock_gettime(CLOCK_MONOTONIC_RAW,&t); return 1000000000ULL*t.tv_sec+t.tv_nsec;}\n'
    header+='#define TIME(i,code) do {uint64_t start=tick(); code; totals[i]+=tick()-start; ++calls[i];} while(0)\n'
    output=[]
    for filename, functions in files.items():
        code=(src/'src'/filename).read_text()
        for name,label in functions.items():
            # Match single-line calls including optional assignment. Preserve unbraced conditions.
            pattern=r'^(\s*)((?:\w+\s*[&]?=\s*)?'+name+r'\([^;\n]*\));'
            code,n=re.subn(pattern,rf'\1TIME({labels.index(label)}, \2);',code,flags=re.M)
            assert n,(name,filename)
        path=build/('profile_'+Path(filename).name)
        path.write_text(header+code)
        output.append(str(path))
    path=build/'profile_report.c'
    path.write_text('#include <stdio.h>\n#include <stdint.h>\nuint64_t totals[64],calls[64];\n'
                    +'void phase_report(void){\n'
                    +''.join(f'printf("{name},%llu,%.6f\\n",(unsigned long long)calls[{i}],totals[{i}]/1.e6);\n'
                             for i,name in enumerate(labels))+'}\n')
    return [*output,str(path)]
