#!/bin/bash

# Sourced by the download scripts: downloads that survive a source host answering 5xx for a while,
# and that end the script when what arrived is not what depinfo.sh pins.

[ -z "$WGET" ] && WGET=wget # possibility of calling wget differently

# retry <command…>: five tries with growing pauses. The command must clean up after its own failed try.
retry () {
	local try
	for try in 1 2 3 4 5; do
		"$@" && return 0
		[ $try -eq 5 ] && break
		echo >&2 "Try $try of 5 failed: $*"
		sleep "$((${RETRY_PAUSE:-10} * 2 ** (try - 1)))"
	done
	echo >&2 "ERROR: gave up after 5 tries: $*"
	return 1
}

# fetch_file <url> <sha256> <file>: keeps a file that is already there and right.
fetch_file () {
	local url=$1 want=$2 file=$3 have
	if [ -f "$file" ] && [ "$(sha256sum "$file" | cut -d' ' -f1)" = "$want" ]; then
		return 0
	fi
	retry $WGET -nv -O "$file.part" "$url" || exit 1
	have=$(sha256sum "$file.part" | cut -d' ' -f1)
	if [ "$have" != "$want" ]; then
		rm -f "$file.part"
		echo >&2 "ERROR: wrong SHA-256 for $url"
		echo >&2 "  pinned in depinfo.sh: $want"
		echo >&2 "  downloaded:           $have"
		exit 1
	fi
	mv -f "$file.part" "$file"
}
