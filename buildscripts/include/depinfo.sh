#!/bin/bash -e

## Dependency versions

v_platform=android-36
v_sdk=16111833_latest
# of commandlinetools-linux-$v_sdk.zip
sha256_sdk=0877a1d048fe4a24efe2eff536ca4223f7adeb58648bb81909d33c446918cfa8
v_ndk=30.0.16248370
v_sdk_build_tools=37.0.0
v_cmake=4.1.2
# a commit: the repo has no releases (checked by hand — UPDATING.md step 2)
v_gas_preprocessor=ac1836309c2e77023c228b7184485597286289d3
sha256_gas_preprocessor=7124d70cdecba7c5612f9a71fbf3f28514dd9c2ca3022f58ad793f88bb925fcf
# build tools from PyPI
v_meson=1.13.1
v_pyelftools=0.33

# A tag can be moved, so each one is followed by the commit it stood for when it was pinned (c_*, or
# the SHA-256 of a tarball); download-deps.sh refuses anything else. Renovate reads each v_/c_ pair as
# one block and updates both lines: keep them together (UPDATING.md step 2).
v_libunibreak=8_0_1
sha256_libunibreak=ac0dcc96c395bc86ff7f86f6b91d8b45bc8c39db775f3f1e73f947a11520737b
v_libass=0.17.5
c_libass=4a05d8127f525943ebf45fdc6497c9e665947f0d
v_harfbuzz=15.2.0
c_harfbuzz=ed51d202cfd0c29372d3ee056eb0dc715688a410
v_fribidi=1.0.18
c_fribidi=15393e4937aa95bcf865d92143735746aeb654fa
v_freetype=2-15-0
c_freetype=37515cf56ba3349656049edbed89ffc6f6466f2d
v_libxml2=2.15.4
c_libxml2=96498992efa48d52b0e8b83058bd88dbdaf153c1
v_fontconfig=2.19.0
c_fontconfig=bf88a6f08347bb60d08c13d4d445d5191f8b87fb
v_mbedtls=3.6.8
c_mbedtls=82e69999f91126589a28b70dd75b69fbcabe2711
v_libplacebo=7.387.0
c_libplacebo=275f7dea27924cdd34ab2e6c20e448b6bc4fab65
v_dav1d=1.6.0
c_dav1d=fea5342874fecce9020b0580073962b1e4999b15
v_zvbi=0.2.47
c_zvbi=a6d4b371440e1e43952b8cb2fab0050f1249e23a
v_ffmpeg=9.1
c_ffmpeg=74e4393595cf2b5857f0da925c4e0dd74ea306e5
# mpv is pinned to a commit on master, not a release tag: mpv makes no point releases, so every fix
# after a release reaches users only through master. Bumped monthly — see UPDATING.md.
v_mpv=d24e7fb002db473823f52312d5ab80d848cfde6c


## Dependency tree
# I would've used a dict but putting arrays in a dict is not a thing

dep_mbedtls=()
dep_dav1d=()
dep_zvbi=()
dep_ffmpeg=(mbedtls dav1d libxml2 zvbi)
dep_freetype2=()
dep_fontconfig=(libxml2 freetype)
dep_fribidi=()
dep_harfbuzz=()
dep_libunibreak=()
dep_libass=(freetype fontconfig fribidi harfbuzz libunibreak)
dep_libplacebo=()
dep_mpv=(ffmpeg libass libplacebo)
dep_mpv_android=(mpv)
