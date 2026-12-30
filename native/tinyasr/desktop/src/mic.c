// Microphone of the Windows and Mac apps: 16 kHz mono floats, kept in memory
// until the app reads them. miniaudio talks to WASAPI and Core Audio.
#define MA_NO_ENCODING
#define MA_NO_DECODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
// Its fake device would record silence on a computer without microphone.
#define MA_NO_NULL
#ifdef __APPLE__
#define MA_NO_RUNTIME_LINKING
#endif
#define MINIAUDIO_IMPLEMENTATION
#include "miniaudio.h"

#define RATE 16000

typedef struct {
    ma_device device;
    ma_pcm_rb buffer;
} mic;

static void on_audio(ma_device *device, void *out, const void *in, ma_uint32 frames) {
    mic *m = (mic *)device->pUserData;
    const float *from = (const float *)in;
    (void)out;
    while (from != NULL && frames > 0) {
        ma_uint32 n = frames;
        void *to;
        if (ma_pcm_rb_acquire_write(&m->buffer, &n, &to) != MA_SUCCESS || n == 0) break; // full: drop
        memcpy(to, from, n * sizeof(float));
        ma_pcm_rb_commit_write(&m->buffer, n);
        from += n;
        frames -= n;
    }
}

// NULL when there is no microphone or the system does not allow it.
void *mic_open(void) {
    mic *m = (mic *)calloc(1, sizeof(mic));
    if (m == NULL) return NULL;
    if (ma_pcm_rb_init(ma_format_f32, 1, RATE * 10, NULL, NULL, &m->buffer) != MA_SUCCESS) {
        free(m);
        return NULL;
    }
    ma_device_config config = ma_device_config_init(ma_device_type_capture);
    config.capture.format = ma_format_f32;
    config.capture.channels = 1;
    config.sampleRate = RATE;
    config.dataCallback = on_audio;
    config.pUserData = m;
    if (ma_device_init(NULL, &config, &m->device) != MA_SUCCESS) {
        ma_pcm_rb_uninit(&m->buffer);
        free(m);
        return NULL;
    }
    if (ma_device_start(&m->device) != MA_SUCCESS) {
        ma_device_uninit(&m->device);
        ma_pcm_rb_uninit(&m->buffer);
        free(m);
        return NULL;
    }
    return m;
}

// How many samples were copied to out; -1 when the microphone went away.
int mic_read(void *handle, float *out, int max) {
    mic *m = (mic *)handle;
    int done = 0;
    while (done < max) {
        ma_uint32 n = (ma_uint32)(max - done);
        void *from;
        if (ma_pcm_rb_acquire_read(&m->buffer, &n, &from) != MA_SUCCESS || n == 0) break;
        memcpy(out + done, from, n * sizeof(float));
        ma_pcm_rb_commit_read(&m->buffer, n);
        done += (int)n;
    }
    if (done == 0 && !ma_device_is_started(&m->device)) return -1;
    return done;
}

void mic_close(void *handle) {
    mic *m = (mic *)handle;
    ma_device_uninit(&m->device);
    ma_pcm_rb_uninit(&m->buffer);
    free(m);
}
