#!/bin/bash -e

# Downloads the sources depinfo.sh pins into deps/: all of them, or only the ones named as arguments.
# A folder that is already there is kept, but its commit is checked again.

. ./include/depinfo.sh
. ./include/fetch.sh

only=" $* "
wanted () { [ -z "${only// /}" ] || [[ "$only" == *" $1 "* ]]; }

# One try. A clone that broke off (a submodule host down, too) is thrown away before the next one.
try_clone () { # <folder> <git clone arguments…>
	local dir=$1
	shift
	rm -rf "$dir"
	git -c advice.detachedHead=false clone "$@" "$dir"
}

check_commit () { # <folder> <commit>
	local have
	have=$(git -C "$1" rev-parse HEAD) || exit 1
	if [ "$have" != "$2" ]; then
		echo >&2 "ERROR: deps/${1%.part} is not the source depinfo.sh pins"
		echo >&2 "  pinned commit: $2"
		echo >&2 "  found:         $have"
		echo >&2 "A fresh download: the tag was moved, or only the version line was bumped."
		echo >&2 "An older folder: delete deps/${1%.part} and run this again."
		exit 1
	fi
}

clone () { # <folder> <commit> <git clone arguments…>
	local dir=$1 commit=$2
	shift 2
	wanted "$dir" || return 0
	if [ ! -d "$dir" ]; then
		retry try_clone "$dir.part" "$@" || exit 1
		# mpv is a commit on master, not a tag; with the tags the commit is already checked out.
		if [ "$dir" = mpv ]; then
			retry git -C "$dir.part" checkout -q "$commit" || exit 1
		fi
		check_commit "$dir.part" "$commit"
		mv "$dir.part" "$dir"
	fi
	check_commit "$dir" "$commit"
	# In CI the folder may come out of the cache: it must hold the pinned commit and nothing else. A
	# local folder carries patches and build output.
	if [ "$IN_CI" = 1 ] && [ -n "$(git -C "$dir" status --porcelain --ignored)" ]; then
		echo >&2 "ERROR: deps/$dir has changes on top of the pinned commit:"
		git -C "$dir" status --porcelain --ignored | head >&2
		exit 1
	fi
}

mkdir -p deps && cd deps

clone mbedtls $c_mbedtls --depth 1 --branch v$v_mbedtls --recurse-submodules https://github.com/Mbed-TLS/mbedtls.git
clone dav1d $c_dav1d --depth 1 --branch $v_dav1d https://code.videolan.org/videolan/dav1d.git
clone zvbi $c_zvbi --depth 1 --branch v$v_zvbi https://github.com/zapping-vbi/zvbi.git
clone ffmpeg $c_ffmpeg --depth 1 --branch n$v_ffmpeg https://github.com/FFmpeg/FFmpeg.git
clone freetype $c_freetype --depth 1 --branch VER-$v_freetype https://gitlab.freedesktop.org/freetype/freetype.git
clone fribidi $c_fribidi --depth 1 --branch v$v_fribidi https://github.com/fribidi/fribidi.git
clone harfbuzz $c_harfbuzz --depth 1 --branch $v_harfbuzz https://github.com/harfbuzz/harfbuzz.git
clone libxml2 $c_libxml2 --depth 1 --branch v$v_libxml2 https://gitlab.gnome.org/GNOME/libxml2.git
clone fontconfig $c_fontconfig --depth 1 --branch $v_fontconfig https://gitlab.freedesktop.org/fontconfig/fontconfig.git
clone libass $c_libass --depth 1 --branch $v_libass https://github.com/libass/libass.git
clone libplacebo $c_libplacebo --depth 1 --branch v$v_libplacebo --recurse-submodules https://code.videolan.org/videolan/libplacebo.git
# Blobless rather than shallow, so the tags come along and mpv's version string reads
# "v0.41.0-1072-g2a4eb8067" instead of a bare hash.
clone mpv $v_mpv --filter=blob:none https://github.com/mpv-player/mpv.git

# libunibreak: a release tarball. It is kept next to the folder and checked every time; in CI the
# folder is always unpacked again, so a cached one is never trusted.
if wanted libunibreak; then
	fetch_file https://github.com/adah1972/libunibreak/releases/download/libunibreak_${v_libunibreak}/libunibreak-${v_libunibreak//_/.}.tar.gz \
		$sha256_libunibreak libunibreak.tar.gz
	[ "$IN_CI" = 1 ] && rm -rf libunibreak
	if [ ! -d libunibreak ]; then
		mkdir libunibreak
		tar -xzf libunibreak.tar.gz -C libunibreak --strip-components=1
	fi
fi

cd ..
