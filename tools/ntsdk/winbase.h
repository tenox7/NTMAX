/*
 *  winbase.h -- for build/ntsdk.sh, found before the one of Visual C++ 2.0.
 *
 *  On every MIPS, the winbase.h of Visual C++ 2.0 makes InterlockedIncrement,
 *  InterlockedDecrement and InterlockedExchange intrinsics of the compiler,
 *  which puts ll and sc in the code, also with /QMR3000.  The R3000 does not
 *  have these instructions.  So this file reads that winbase.h, and then
 *  makes the three functions calls to kernel32 again, as on an x86.
 */

#include <C:\msvc20\include\winbase.h>

#if defined(_M_MRX000) && _M_MRX000 < 4000 && !defined(RC_INVOKED) && !defined(NTMAX_INTERLOCKED)
#define NTMAX_INTERLOCKED
#undef InterlockedIncrement
#undef InterlockedDecrement
#undef InterlockedExchange
WINBASEAPI LONG WINAPI InterlockedIncrement(LPLONG lpAddend);
WINBASEAPI LONG WINAPI InterlockedDecrement(LPLONG lpAddend);
WINBASEAPI LONG WINAPI InterlockedExchange(LPLONG Target, LONG Value);
#endif
