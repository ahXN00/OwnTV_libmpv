#include <jni.h>

#include <mpv/client.h>

#include "jni_utils.h"
#include "log.h"
#include "globals.h"

extern "C" {
    jni_func(jboolean, nativeAttachSurface, jlong instance, jobject surface);
    jni_func(void, nativeDetachSurface, jlong instance);
}

// Returns whether mpv now renders to `surface`. False when mpv refused it (it refuses `wid` on a core
// that is shutting down): the caller must not treat the surface as attached, or the picture stays black
// with nothing reporting it.
//
// One surface is replaced by another in a single step, never through `wid` 0: a running direct video
// output asserts that it has a window, so the moment without one ended the whole app.
jni_func(jboolean, nativeAttachSurface, jlong instance, jobject surface) {
    auto mpv_instance = reinterpret_cast<MPVInstance*>(instance);

    jobject new_surface = env->NewGlobalRef(surface);
    if (!new_surface) {
        die(env, "invalid surface provided");
        return JNI_FALSE;
    }

    int64_t wid = reinterpret_cast<intptr_t>(new_surface);
    int result = mpv_set_option(mpv_instance->mpv, "wid", MPV_FORMAT_INT64, &wid);
    if (result < 0) {
        ALOGE("mpv_set_option(wid) returned error %s", mpv_error_string(result));
        // The player keeps the surface it had, and may still draw on it.
        env->DeleteGlobalRef(new_surface);
        return JNI_FALSE;
    }

    if (mpv_instance->surface) env->DeleteGlobalRef(mpv_instance->surface);
    mpv_instance->surface = new_surface;
    return JNI_TRUE;
}

jni_func(void, nativeDetachSurface, jlong instance) {
    auto mpv_instance = reinterpret_cast<MPVInstance*>(instance);
    int64_t wid = 0;
    int result = mpv_set_option(mpv_instance->mpv, "wid", MPV_FORMAT_INT64, &wid);
    if (result < 0) {
        ALOGE("mpv_set_option(wid) returned error %s", mpv_error_string(result));
        // The player may still use the old window until shutdown.
        return;
    }

    env->DeleteGlobalRef(mpv_instance->surface);
    mpv_instance->surface = nullptr;
}
