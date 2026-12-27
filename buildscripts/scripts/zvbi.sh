#!/bin/bash -e

. ../../include/depinfo.sh
. ../../include/path.sh

build=_build$ndk_suffix

if [ "$1" == "build" ]; then
	true
elif [ "$1" == "clean" ]; then
	rm -rf $build
	exit 0
else
	exit 255
fi

# Only the teletext decoder FFmpeg's libzvbi_teletextdec calls, compiled directly: zvbi's own build always
# takes in all of it (capture devices, a proxy daemon, exporters), needs iconv (Android has it from API 28)
# and links files that are GPLv2 only, which a GPLv3 binary may not contain (see patches/zvbi/).
# Every file here says "Library General Public License … version 2 … or any later version".
sources=(cache caption hamm lang misc packet tables teletext trigger vbi vps wss)

mkdir -p $build
cd $build

# What ./configure would have found out, as far as these files ask.
: > site_def.h
defines="-D_GNU_SOURCE -D_REENTRANT -DNDEBUG -DPACKAGE=\"zvbi\" -DVERSION=\"$v_zvbi\" \
	-DHAVE_STRLCPY -DHAVE_STRNDUP -DHAVE_VASPRINTF -DHAVE_ASPRINTF"

rm -f *.o libzvbi.a
for f in "${sources[@]}"; do
	# -MMD lists every file that went in, for the check below
	$CC $CPPFLAGS $defines -O2 -fPIC -MMD -I. -I../src -c ../src/$f.c -o $f.o
done
if grep -lE '/(packet-830|pdc|exp-vtx)\.' *.d; then
	echo >&2 "ERROR: a GPLv2-only zvbi file went into the build"
	exit 1
fi
$AR rcs libzvbi.a *.o

mkdir -p "$prefix_dir/lib/pkgconfig" "$prefix_dir/include"
cp libzvbi.a "$prefix_dir/lib/"
cp ../src/libzvbi.h "$prefix_dir/include/"
cat > "$prefix_dir/lib/pkgconfig/zvbi-0.2.pc" <<PC
prefix=/usr/local
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: zvbi
Description: teletext decoder
Version: $v_zvbi
Libs: -L\${libdir} -lzvbi -lm
Cflags: -I\${includedir}
PC
