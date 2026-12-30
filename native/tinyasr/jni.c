// JNI glue between com.dannstone.notelink.TinyAsr and the tinyasr C API.
// Results are UTF-8 JSON in a byte[] (NewStringUTF only takes "modified" UTF-8).
#define _GNU_SOURCE
#include <jni.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "tinyasr.h"

#define FN(ret, name) JNIEXPORT ret JNICALL Java_com_dannstone_notelink_TinyAsr_##name

// From tinyasr.h: pins the calling thread to the big cores, returns how many.
static int pin_to_big_cores(void) {
    int cap[CPU_SETSIZE], n = 0, max = 0, big = 0;
    for (; n < CPU_SETSIZE; n++) {
        char path[64];
        snprintf(path, sizeof path, "/sys/devices/system/cpu/cpu%d/cpu_capacity", n);
        FILE *f = fopen(path, "r");
        if (f == NULL) break;
        if (fscanf(f, "%d", &cap[n]) != 1) cap[n] = 0;
        fclose(f);
        if (cap[n] > max) max = cap[n];
    }
    cpu_set_t set;
    CPU_ZERO(&set);
    for (int i = 0; i < n; i++)
        if (max > 0 && cap[i] * 10 >= max * 9) {
            CPU_SET(i, &set);
            big++;
        }
    if (big > 0) sched_setaffinity(0, sizeof set, &set);
    return big;
}

static jbyteArray bytes(JNIEnv *env, const char *s) {
    if (s == NULL) return NULL;
    jsize n = (jsize)strlen(s);
    jbyteArray out = (*env)->NewByteArray(env, n);
    if (out != NULL) (*env)->SetByteArrayRegion(env, out, 0, n, (const jbyte *)s);
    return out;
}

static void fail(JNIEnv *env, const char *why) {
    jclass c = (*env)->FindClass(env, "java/lang/IllegalStateException");
    if (c != NULL) (*env)->ThrowNew(env, c, why);
}

FN(jlong, nativeLoad)(JNIEnv *env, jobject self, jstring asr, jstring vad) {
    const char *a = (*env)->GetStringUTFChars(env, asr, NULL);
    const char *v = (*env)->GetStringUTFChars(env, vad, NULL);
    char err[512] = "out of memory";
    tinyasr_models *m = a != NULL && v != NULL ? tinyasr_load_file(a, v, err, sizeof err) : NULL;
    if (a != NULL) (*env)->ReleaseStringUTFChars(env, asr, a);
    if (v != NULL) (*env)->ReleaseStringUTFChars(env, vad, v);
    if (m == NULL) {
        fail(env, err);
        return 0;
    }
    int big = pin_to_big_cores();
    tinyasr_set_threads(m, big > 4 ? 4 : big > 0 ? (uint32_t)big : 1);
    return (jlong)(intptr_t)m;
}

FN(void, nativeFree)(JNIEnv *env, jobject self, jlong m) { tinyasr_free((tinyasr_models *)(intptr_t)m); }

FN(jlong, nativeSession)(JNIEnv *env, jobject self, jlong m, jstring lang) {
    const char *l = (*env)->GetStringUTFChars(env, lang, NULL);
    char err[512] = "out of memory";
    tinyasr_session *s = l != NULL ? tinyasr_session_new((tinyasr_models *)(intptr_t)m, l, NULL, 0, 1, err, sizeof err) : NULL;
    if (l != NULL) (*env)->ReleaseStringUTFChars(env, lang, l);
    if (s == NULL) fail(env, err);
    return (jlong)(intptr_t)s;
}

FN(jbyteArray, nativePush)(JNIEnv *env, jobject self, jlong s, jfloatArray pcm, jint n) {
    jfloat *x = (*env)->GetFloatArrayElements(env, pcm, NULL);
    if (x == NULL) return NULL;
    const char *r = tinyasr_session_push((tinyasr_session *)(intptr_t)s, x, (size_t)n);
    (*env)->ReleaseFloatArrayElements(env, pcm, x, JNI_ABORT);
    return bytes(env, r);
}

FN(void, nativeSessionFree)(JNIEnv *env, jobject self, jlong s) { tinyasr_session_free((tinyasr_session *)(intptr_t)s); }

// The full-context pass over a whole dictation: [{"words":[...],"alts":[...]}, ...].
FN(jbyteArray, nativeTranscribe)(JNIEnv *env, jobject self, jlong m, jstring lang, jfloatArray pcm, jint n) {
    const char *l = (*env)->GetStringUTFChars(env, lang, NULL);
    char err[512] = "out of memory";
    tinyasr_file *f = l != NULL ? tinyasr_file_new((tinyasr_models *)(intptr_t)m, l, 0, err, sizeof err) : NULL;
    if (l != NULL) (*env)->ReleaseStringUTFChars(env, lang, l);
    if (f == NULL) {
        fail(env, err);
        return NULL;
    }
    jfloat *x = (*env)->GetFloatArrayElements(env, pcm, NULL);
    if (x != NULL) {
        tinyasr_file_push(f, x, (size_t)n);
        (*env)->ReleaseFloatArrayElements(env, pcm, x, JNI_ABORT);
    }
    tinyasr_file_finish(f);
    char *out = NULL;
    size_t len = 0;
    FILE *w = open_memstream(&out, &len);
    if (w == NULL) {
        tinyasr_file_free(f);
        fail(env, "out of memory");
        return NULL;
    }
    fputc('[', w);
    const char *r;
    for (int i = 0; (r = tinyasr_file_next(f)) != NULL; i++) {
        fprintf(w, "%s{\"words\":%s", i > 0 ? "," : "", r); // r is only valid until the next call
        const char *alts = tinyasr_file_alternatives(f);
        fprintf(w, ",\"alts\":%s}", alts != NULL ? alts : "[]");
    }
    fputc(']', w);
    fclose(w);
    tinyasr_file_free(f);
    jbyteArray res = bytes(env, out);
    free(out);
    return res;
}
