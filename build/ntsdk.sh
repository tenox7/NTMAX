#!/bin/sh
#
#  ntsdk.sh -- build a program of your own for NTMAX on this machine, with
#  the MIPS compiler of Visual C++ 2.0 in the Docker image tenox7/ntsdk
#  (github.com/tenox7/ntsdk), without a MIPS machine:
#
#	build/ntsdk.sh [-w] PROGRAM.exe FILE...
#
#  Run it in the folder of the sources.  A FILE is a C source (.c), a
#  resource script (.rc), an object (.obj) or a library (.lib).  -w makes a
#  Windows program (WinMain, with gdi32.lib and user32.lib), else it is a
#  console program (main).  CFLAGS adds options of the compiler (-DNAME,
#  -Ifolder).
#
#  The compiler makes R3000 code with its hidden switch /QMR3000, as C900
#  does for the rest of NTMAX; tools/ntsdk/winbase.h keeps it from putting
#  ll and sc (MIPS II) in place of the calls of InterlockedIncrement,
#  InterlockedDecrement and InterlockedExchange.  The program links with the C library
#  (libc.lib) and the import libraries of the NTMAX build, not with those of
#  the SDK (R4000 code): build-crt.sh and build-image.sh put them in
#  $SHARE/out (vm.sh).  LIB=FOLDER takes them from FOLDER instead.  A
#  library FILE that is not in this folder (comdlg32.lib) is looked for
#  there too.  They are copied to obj/ntsdk/lib, which the container gets
#  as /ntmaxlib.  Then tools/r3kcheck.pl checks the program, and
#  tools/r3kmark.pl marks it as an R3000 program: the linker writes R4000,
#  and the NTMAX kernel starts only R3000 programs.  Copy PROGRAM.exe to the
#  NTMAX disk and run it there.

set -e
here=$(cd "$(dirname "$0")/.." && pwd)	# 3MAX
image=${NTSDK_IMAGE:-tenox7/ntsdk}
share=${SHARE:-/Volumes/NTOS/3MAX}
libdir=$here/obj/ntsdk/lib

usage() { echo "usage: build/ntsdk.sh [-w] PROGRAM.exe FILE..." >&2; exit 2; }
sub=console
entry=mainCRTStartup
syslibs="libc advapi32 kernel32"
if [ "$1" = -w ]; then
	sub=windows
	entry=WinMainCRTStartup
	syslibs="$syslibs gdi32 user32"
	shift
fi
[ $# -ge 2 ] || usage
out=$1
shift
case $out in *.exe|*.EXE) ;; *) usage ;; esac
docker image inspect "$image" > /dev/null 2>&1 ||
	{ echo "ntsdk.sh: no Docker image $image here (docker pull $image)" >&2; exit 1; }

# ntlib NAME: copy the library NAME.lib of the NTMAX build to obj/ntsdk/lib.
ntlib() {
	for f in ${LIB:+"$LIB/$1.lib"} "$share/out/img/$1/$1.lib" "$share/out/$1/$1.lib"; do
		[ -f "$f" ] || continue
		cmp -s "$f" "$libdir/$1.lib" || cp "$f" "$libdir/$1.lib"
		return
	done
	echo "ntsdk.sh: no $1.lib of the NTMAX build (${LIB:-$share/out})" >&2
	exit 1
}

# sdk TOOL ARGS: run a tool of Visual C++ 2.0 for MIPS in the container,
# offline; its output without the CRs, and its exit status.
sdk() {
	log=$(mktemp)
	st=0
	docker run --rm --pull never --network none -v "$PWD":/src -v "$libdir":/ntmaxlib:ro \
		-v "$here/tools/ntsdk":/ntmaxinc:ro "$image" nt35 mips "$@" > "$log" 2>&1 || st=$?
	tr -d '\r' < "$log" | grep -v '^[^ ]*\.c$' || true
	rm -f "$log"
	return $st
}

mkdir -p "$libdir"
inputs=
for f in "$@"; do
	case $f in
	*.c|*.C)
		sdk cl -nologo -c -Ox -W3 -DWIN32 /QMR3000 -I/ntmaxinc $CFLAGS "$f"
		inputs="$inputs ${f%.*}.obj" ;;
	*.rc|*.RC)
		sdk rc -r -fo "${f%.*}.res" "$f"
		inputs="$inputs ${f%.*}.res" ;;
	*.obj|*.OBJ|*.res|*.RES)
		inputs="$inputs $f" ;;
	*.lib|*.LIB)
		if [ -f "$f" ]; then
			inputs="$inputs $f"
		else
			n=$(basename "$f" | sed 's/\.[lL][iI][bB]$//' | tr A-Z a-z)
			ntlib "$n"
			inputs="$inputs /ntmaxlib/$n.lib"
		fi ;;
	*)	echo "ntsdk.sh: $f is not a .c, .rc, .obj, .res or .lib file" >&2; exit 1 ;;
	esac
done
for n in $syslibs; do
	ntlib "$n"
	inputs="$inputs /ntmaxlib/$n.lib"
done
sdk link -nologo -subsystem:$sub -entry:$entry -NODEFAULTLIB -machine:mips -out:"$out" $inputs
perl "$here/tools/r3kcheck.pl" "$out"
perl "$here/tools/r3kmark.pl" "$out"
