# Monthly update — how OwnTV stays on the newest mpv

**Once a month, early in the month.** The goal is that OwnTV's mpv is never more than about a month
behind official mpv master, and FFmpeg never misses a point release. Each step says how it is checked.
Nothing here is released without a device test on the TV and the phone.

## 0. What moves, and who notices

| Source | Pinned in `depinfo.sh` as | Noticed by |
|---|---|---|
| mpv master | `v_mpv` (commit) | **`monthly-update.yaml`**, 1st of the month, 06:00 UTC — opens a PR, or a draft PR / issue when it fails |
| FFmpeg releases (`n9.1.x`, later `n10`) | `v_ffmpeg` + `c_ffmpeg` | Renovate PR (the Renovate app is installed on this repo only, in Interactive mode) |
| libplacebo, libass, dav1d, zvbi, mbedTLS, freetype, fribidi, harfbuzz, libunibreak, libxml2, fontconfig | `v_*` + `c_*` (the tag's commit); libunibreak: `sha256_libunibreak` | Renovate PR |
| meson, pyelftools | `v_meson`, `v_pyelftools` | Renovate PR |
| GitHub Actions | a commit in `.github/workflows/`, the version as a comment | Renovate PR, all in one |
| Gradle / AGP | `gradle/` | Renovate PR |
| NDK, SDK command-line tools, build-tools, CMake, gas-preprocessor | `v_ndk`, `v_sdk`, `v_sdk_build_tools`, `v_cmake`, `v_gas_preprocessor` | **by hand, step 2** — Renovate has no source matching `sdkmanager`'s package versions |
| the upstream wrapper (jdtech) | the `upstream` remote | step 6 |

## 1. The mpv pull request

On the 1st, **Actions → Monthly mpv update** runs by itself (or run it by hand: *Run workflow*).

- **A PR "Monthly mpv update (…)" appeared.** The pin is bumped, the carried patches apply, the full build and the contract check
  have already passed in that run, and the PR body lists every new entry in mpv's
  `DOCS/interface-changes` since the old pin. Go to step 3.
- **No PR, run green.** mpv master has not moved. Nothing to do for mpv this month.
- **A draft PR, run red.** Its title says what failed.
  - *a carried patch does not apply*: the PR body names each one; the native build was not started. Refresh
    or drop it (step 3, *Carried patches*) on the update branch and push; the push builds it.
    `buildscripts/patch.sh --check` tries all of them in seconds, after
    `include/download-deps.sh ffmpeg mpv zvbi` (both run from `buildscripts/`, on Linux).
  - *the patch check did not finish*: usually a source host that was down. Run the workflow again.
  - *the build failed*: open the failed *Build the bump* job: usually a new minimum version of a
    dependency (raise it in `depinfo.sh` on the update branch and push) or a meson option renamed in
    `buildscripts/scripts/mpv.sh`.
- **An issue "Monthly mpv update failed (…)", run red.** There was no branch to open a PR from, or the PR
  could not be opened. The issue links the run.

Running the workflow again in the same month goes on with the open PR's branch, fixes included, and
updates that PR. To start over on a newer mpv, close the PR first.

## 2. The other dependencies

Merge Renovate's PRs if they are green. It changes a version and the commit under it together
(`v_x` / `c_x` in `depinfo.sh`), and the build refuses a source whose commit is another one. What it
cannot fill in:

- **libunibreak** comes as a tarball: its PR fails with *wrong SHA-256* until `sha256_libunibreak` is
  changed on the PR's branch. Compare the "downloaded" value in that log with the digest GitHub shows for
  the file on the release page.
- **A version bumped by hand**, or a PR that changed only the version line, needs the new commit:
  `git ls-remote <url> 'refs/tags/<tag>*'` — the line ending in `^{}` when there is one (`<url>` and the
  tag's form are in `include/download-deps.sh`).

*"… is not the source depinfo.sh pins"* on a version nobody bumped means the tag was moved. Find out why
at the project before pinning the new commit; Renovate is told not to follow such a move. In the WSL
build, a new `v_meson` or `v_pyelftools` needs the one-time root run of `wsl_build.sh` again.

- **zvbi** is not built as a whole: `buildscripts/scripts/zvbi.sh` compiles only the files FFmpeg's teletext
  decoder needs, and `patches/zvbi/0001` keeps out two that are **GPLv2 only** (`packet-830`, `pdc`), which our
  GPLv3 binaries may not contain. On its PR, check that the header of every file in the script's `sources`
  list still ends in "or (at your option) any later version".

If Renovate is ever removed, check by hand and bump in `depinfo.sh`:

- FFmpeg: newest `n9.1.x` tag at https://github.com/FFmpeg/FFmpeg/tags. A point release is always taken
  (security fixes). A new major (`n10.0`) is taken only once mpv master builds against it —
  the build proves it.
- The rest: their release pages (`renovate.json` names each source).

Always by hand, since Renovate cannot see them: the newest NDK, build-tools and CMake that
`sdkmanager --list` offers, the newest command-line tools build (developer.android.com/studio,
"Command line tools only"; `sha256_sdk` is the `sha256sum` of the Linux zip — first compare
its `sha1sum` with the one Google lists in https://dl.google.com/android/repository/repository2-3.xml), and
gas-preprocessor's newest commit (`gh api repos/FFmpeg/gas-preprocessor/commits/master --jq .sha`;
`sha256_gas_preprocessor` is the `sha256sum` of `gas-preprocessor.pl` at that commit). `v_ndk` is the only NDK pin —
`libmpv/build.gradle.kts` reads it from `depinfo.sh`.

Every bump goes through a PR so `build.yaml` runs the build and the contract on it.

## 3. Review the mpv changes against what OwnTV sets

OwnTV configures mpv in exactly one file: `OwnTV_Core/player-core/src/main/java/tv/own/owntv/player/OwnTVPlayer.kt`.
List what it uses:

```sh
grep -ohE '(setOptionString|setProperty[A-Za-z]*|getProperty[A-Za-z]*|observeProperty)\("[^"]+"' OwnTVPlayer.kt | sort -u
```

For every interface-change entry in the PR body, ask: does it rename, remove, or change the default of
anything in that list? Known sensitive areas, with the setting OwnTV pins today to keep its behaviour:

| mpv area | Why it matters | OwnTV sets |
|---|---|---|
| network backend (`--curl-*`) | curl ignores FFmpeg's `reconnect_*` options and never retries a live (non-seekable) stream | `curl-enabled=no` — and this build has no libcurl anyway |
| TLS (`--tls-verify`) | master defaults to `yes`; IPTV panels often have bad certificates | `tls-verify=no` |
| editions / programs | `track-list` filtered to one HLS variant or TS program — breaks the Quality menu | `flatten-editions=yes` |
| `hwdec*`, `vd-lavc-*` | hardware decoding on Realtek / Amlogic | `hwdec-codecs` list, `vd-lavc-*` on the software rung |
| `demuxer-*`, `cache-*`, `stream-lavf-o` | live buffering and reconnects | the `PlayerBudget` values |
| `deinterlace`, `af`, `vf` | need the filter allowlist | `deinterlace=auto` off the direct path |

Also look at whether the two files OwnTV's main TV path depends on changed — they had not between 0.41.0
and `2a4eb8067`:

```sh
git -C <mpv clone> log --oneline <old>..<new> -- video/out/vo_mediacodec_embed.c audio/out/ao_audiotrack.c
```

Anything that needs a new setting in OwnTV goes into core in the same update, never into an app.

### Carried patches

`buildscripts/patches/mpv/`, `buildscripts/patches/ffmpeg/` and `buildscripts/patches/zvbi/` hold changes
OwnTV keeps on top of mpv, FFmpeg and zvbi. A bump on which one does not apply means upstream changed those lines: read the new upstream code — if mpv fixed the problem
itself, delete the patch; otherwise refresh it (`git revert --no-commit <commit>` in a clone, then
`git diff`). Each patch file starts with why it exists and how it was found.

- `0001-revert-hls-manifest-through-stream.patch` — mpv `13a4bfbc1` lets mpv fetch the HLS/DASH
  playlist itself; panels that bind segment access to that response then answer **403** on every
  segment. mpv `3c1e06e0b` (in our pin) fixed only the redirect half: segments now resolve against the
  redirected address. A segment that needs the **cookie from the playlist response** still gets 403
  without this patch (device test with the patch removed), so it stays. Drop it only when an HLS stream
  whose segments ask for such a cookie plays on mpv without it; a panel that answers with TS, or one that
  only redirects, does not show the fault.
- `0002-audiotrack-no-spin-on-underrun.patch` — on an audio underrun `ao_audiotrack` wrote zero bytes
  in a loop, burning a whole CPU core until audio arrived. Drop it only once upstream `ao_thread`
  waits on a zero-sample read itself; test: during a catch-up open on the TCL, `ao/audiotrack` in
  `/proc/<pid>/task` stays in state S.
- `ffmpeg/0001-mediacodec-never-pass-a-dequeue-timeout.patch` + `ffmpeg/0002-mediacodec-fail-a-stalled-decoder.patch`
  — a Realtek MediaCodec decoder that stalls after the first frames used to lock mpv's core thread in
  FFmpeg's receive loop forever (the TCL's catch-up first-frame freeze). 0001 makes every dequeue
  return, 0002 fails the decode after 3 s without progress so mpv falls back to software. Drop them
  only together, and only once FFmpeg bounds that loop itself; test: 10+ catch-up opens of an NPO 1
  programme (Stalker, Junior) on the TCL — none may freeze, and `MediaCodec stalled` may appear.
  The 3 s count one unbroken stall: every frame out, input slot and flush restarts it.
- `mpv/0003-estimated-vf-fps-from-timestamp-gaps.patch` — on the direct MediaCodec path mpv keeps no
  frame durations, so a file with no frame rate left `estimated-vf-fps` empty and Auto frame rate idle.
  Drop it once mpv estimates the rate there itself; test: a Matroska film without DefaultDuration on
  mpv logs `measured fps: est-vf-fps=… (no container-fps)`.
- `mpv/0004-no-wait-keyframe-on-a-software-decoder.patch` — mpv applies `--vd-lavc-o` to every decoder,
  including the software one it falls back to by itself mid-load; `wait_keyframe` (ffmpeg 0006) exists
  only on the MediaCodec decoders, so each such fallback logged `AVOption 'wait_keyframe' not found` as
  an error. vd_lavc now leaves just that key out for a software decoder. Drop it if core stops passing
  `wait_keyframe` through `--vd-lavc-o`; test: the patch applies and mpv builds (the fallback itself is
  rare since catch-ups open on the direct path).
- `mpv/0005-no-second-decoder-for-dolby-vision.patch` — mpv opened a second decoder for the enhancement
  layer of a Dolby Vision profile 7 file; the TCL then showed 7-8 pictures a second. Drop it if mpv gets an
  option not to pair the layers; test: a profile 7 .mkv plays at its full rate and the log shows one
  `MediaCodec started`.
- `mpv/0006-caption-track-only-for-real-captions.patch` — with `--sub-create-cc-track` (core sets it) mpv
  listed a caption track for every video; now it looks for CEA-608 data in the packets and adds the track
  when there is some. Drop it if mpv does that itself; test: a channel with captions lists the track on
  the hardware decoder, one without lists none.
- `mpv/0007-teletext-as-text-one-track-per-subtitle.patch` — mpv drew teletext as pictures and made one track of
  a whole teletext stream, with a language like `dan,swe,nor` that `--slang` never matches. Now it is text (the
  zvbi build here has no picture renderer), one track per subtitle page of the PMT's teletext descriptor, none
  for a stream without one. Drop a part once mpv does it itself; test: a channel with several teletext languages
  lists each one, and each shows only its own text.
- `mpv/0008-an-empty-teletext-page-ends-the-subtitle.patch` — an empty page means "take the subtitle away", and
  mpv kept the last line on screen. Drop it once mpv ends the line itself; test: the subtitle goes in a pause.
- `ffmpeg/0003-http-a-finished-chunked-body-is-not-premature.patch` — with `reconnect_streamed=1` a
  complete chunked HLS playlist was re-fetched until the open timed out. Fixed upstream after 9.1: on
  master (`6865eb18f`) and on `release/9.1` (`19aaa5e6f`; a clean EOF of unknown length is the end). The
  next FFmpeg bump, 9.1.1 or later, carries it: drop the patch in that bump, where it no longer applies. Test: `https://c.mjh.nz/abc-nsw.m3u8`
  opens on mpv.
- `ffmpeg/0004-mediacodec-open-the-decoder-adaptive.patch` — the decoder is opened with max-width /
  max-height (adaptive), as ExoPlayer does; without them the Realtek decoder showed H.264 above 30 fps
  at 30 fps. Test: an H.264 1080p50 channel on mpv presents ~50 fps on the TCL.
- `ffmpeg/0005-mediacodec-hevc-without-extradata.patch` — an HEVC stream with no extradata aborted the
  process in FFmpeg's HEVC parser. Drop it once upstream checks for the empty buffer; test: an HEVC
  catch-up archive opens on mpv without a crash.
- `ffmpeg/0006-mediacodec-wait-for-the-first-keyframe.patch` — decoder option `wait_keyframe` (off by
  default; core sets it for archives only) drops packets before the first keyframe. Test: 3 catch-up
  opens of an H.264 programme that starts mid-GOP on the TCL stay on hardware (no `MediaCodec stalled`).
- `ffmpeg/0007-mediacodec-dolby-vision-profile-5.patch` — an HEVC stream whose Dolby Vision record says
  profile 5 opens as `video/dolby-vision` (profile DvheStn) when the device lists a decoder for it;
  a plain HEVC decoder shows profile 5 green and purple. Drop it once FFmpeg picks the Dolby Vision
  decoder itself; test: a profile 5 film on mpv on the TCL logs `c2.realtek.video.dvhe.stn.decoder`,
  shows correct colours and the TV's Dolby Vision badge; HDR10 HEVC still opens on the HEVC decoder.
- `ffmpeg/0008-mediacodec-mpeg4-without-a-size.patch` — an MPEG-4 stream whose container states no size
  opened MediaCodec with 0x0, which gave no picture for 7-9 s. It is refused now, so mpv decodes in software
  at once. Drop it once FFmpeg refuses it itself; test: such a file shows a picture within about 2 s.
- `zvbi/0001-teletext-decoder-without-gplv2-only-files.patch` — takes the two GPLv2-only files out of the
  teletext decoder and replaces its page renderers, which need iconv (Android has it from API 28), with
  stand-ins; mpv has the subtitles written as text (`txt_format=ass`) and uses neither. Drop the licence half once
  those files allow a later GPL version; test: a channel with teletext subtitles shows them on mpv.

### ExoPlayer's FFmpeg audio decoder (`libowntvffmpeg.so`)

`libmpv/src/main/cpp/ffmpeg_jni.cc` is Media3's `decoder_ffmpeg` JNI (tag 1.11.2), built on this
library's FFmpeg; OwnTV_Core's `:player-core` holds the Java half and binds to it by class name. An
FFmpeg bump that breaks it fails the build (it calls `avcodec`/`swresample` directly) — fix the C++
here, keeping the class names. The contract (`inspect_aar.py`) checks the library, its links and
`JNI_OnLoad`. When core bumps Media3, compare this file with that tag's copy.

## 4. Release this library

Merge the PR(s) into `main`, then tag: `git tag vYYYY.MM.0 && git push origin vYYYY.MM.0`.
`publish.yaml` builds, checks, publishes `tv.own.owntv:libmpv:YYYY.MM.0` and creates the release.
Add a section to [CHANGELOG.md](CHANGELOG.md) first: mpv commit + describe, FFmpeg version, what changed.
Update the README's "Versions compared" table too: the "ours" column always, the other two columns
whenever official mpv or the upstream library has released since.

## 5. Take it into OwnTV

The publish opened a **"Pin libmpv YYYY.MM.N" pull request on OwnTV_Core** (it changes
`libmpv = "YYYY.MM.N"` in `gradle/libs.versions.toml`, and core's CI builds it). It never merges itself.
In `OwnTV_Core`, on that branch:

1. Any new mpv option OwnTV needs (step 3) goes onto the same branch.
2. Core builds: `./gradlew :core:assembleRelease :player-core:assembleRelease`, unit tests, and both
   apps' `assembleStandardRelease` against core's source.
3. **Device test** on the TCL TV and the phone (release APKs, `adb install -r`, data kept) — the `mpv ready`
   log line shows the mpv and FFmpeg versions and the active audio filters (`af=`):
   - VOD 4K HDR (direct path) and an old Xvid / MPEG-2 file (copy rung)
   - live on mpv: an **Xtream HLS channel** (the 403 check — see Carried patches), a raw TS channel, one that
     drops (reconnect), an HTTPS panel
   - Stream info's **Interlacing** row on mpv with hardware decoding off (progressive / deinterlaced by the player)
   - catch-up, ExoPlayer ⇄ mpv handover both ways, Multiview
   - image, text and teletext subtitles, surround and stereo, Night mode on mpv (by ear)
   - Quality menu on a multi-variant HLS channel
   - ExoPlayer: `OwnTV-FfmpegAudio: available=true` in logcat, and a normal AAC/AC3 channel still on
     the device decoder (`AudioOutputPolicy: audio decoder: c2.…`), not `ffmpeg…`
4. Core changelog under the next `core-<version>`; the core release carries it into both apps through
   the usual pin-bump PRs.

**A regression found in step 3 means no core bump this month.** Keep the old version pinned in core, write
what broke in this repo's CHANGELOG under the unreleased version, and either pin mpv one commit earlier or
wait for next month. The library release itself can stay — core decides what it ships.

## 6. Upstream wrapper changes (a few times a year)

```sh
git fetch upstream
git log --oneline main..upstream/main
git merge upstream/main
```

Conflicts can only be in the files listed in the README's "Differences from upstream" table. Keep ours
for the version pins and publishing, take theirs for JNI/Kotlin fixes. Upstream's own version bumps are
ignored: `depinfo.sh` here is the source of truth.

## 7. Record it

One line per month in [CHANGELOG.md](CHANGELOG.md), even for "no change": the date, what was checked,
and what was released or why not.
