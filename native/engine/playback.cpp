#include "clipforge_c_api.h"

#include <atomic>
#include <chrono>
#include <cstring>
#include <mutex>
#include <vector>

#define MINIAUDIO_IMPLEMENTATION
#include "miniaudio.h"

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
#include <libswresample/swresample.h>
}

struct CFPlaybackSession {
    ma_device device;
    bool device_ok = false;

    AVFormatContext* fmt = nullptr;
    AVCodecContext* dec = nullptr;
    SwrContext* swr = nullptr;
    AVFrame* frame = nullptr;
    AVPacket* pkt = nullptr;
    int audio_idx = -1;
    bool has_audio = false;

    std::mutex lock;
    std::vector<float> cache;
    size_t cache_pos = 0;

    std::atomic<int64_t> pos_us{0};
    std::atomic<bool> playing{false};

    int64_t clock_base_us = 0;
    int64_t clock_start_ms = 0;

    int64_t duration_us = 0;
};

static int64_t now_ms() {
    return std::chrono::duration_cast<std::chrono::milliseconds>(
               std::chrono::steady_clock::now().time_since_epoch())
        .count();
}

// Decode next audio chunk into cache. Returns false at EOF.
static bool decode_more(CFPlaybackSession* s) {
    s->cache.clear();
    s->cache_pos = 0;
    while (true) {
        while (avcodec_receive_frame(s->dec, s->frame) == 0) {
            int max_out = swr_get_out_samples(s->swr, s->frame->nb_samples);
            size_t old = s->cache.size();
            s->cache.resize(old + (size_t)max_out * 2);
            uint8_t* outbuf[1] = {(uint8_t*)(s->cache.data() + old)};
            int converted = swr_convert(s->swr, outbuf, max_out,
                                        (const uint8_t**)s->frame->extended_data,
                                        s->frame->nb_samples);
            if (converted > 0) {
                s->cache.resize(old + (size_t)converted * 2);
                return true;
            }
            s->cache.resize(old);
        }
        if (av_read_frame(s->fmt, s->pkt) < 0) return false;
        if (s->pkt->stream_index == s->audio_idx) {
            avcodec_send_packet(s->dec, s->pkt);
        }
        av_packet_unref(s->pkt);
    }
}

static void audio_cb(ma_device* dev, void* output, const void*, ma_uint32 frames) {
    CFPlaybackSession* s = (CFPlaybackSession*)dev->pUserData;
    float* dst = (float*)output;
    ma_uint32 remaining = frames;

    std::lock_guard<std::mutex> g(s->lock);
    while (remaining > 0) {
        if (s->cache_pos >= s->cache.size()) {
            if (!decode_more(s)) break;
        }
        size_t avail = s->cache.size() - s->cache_pos;
        size_t n = avail < (size_t)remaining * 2 ? avail : (size_t)remaining * 2;
        memcpy(dst, s->cache.data() + s->cache_pos, n * sizeof(float));
        s->cache_pos += n;
        dst += n;
        remaining -= (ma_uint32)(n / 2);
    }

    memset(dst, 0, (size_t)remaining * 2 * sizeof(float));
    ma_uint32 played = frames - remaining;
    s->pos_us.fetch_add((int64_t)played * 1000000LL / 48000);
}

extern "C" {

CFPlaybackSession* cf_playback_open(const char* path) {
    if (path == nullptr) return nullptr;
    CFPlaybackSession* s = new CFPlaybackSession();

    if (avformat_open_input(&s->fmt, path, nullptr, nullptr) != 0) {
        cf_playback_close(s);
        return nullptr;
    }
    if (avformat_find_stream_info(s->fmt, nullptr) < 0) {
        cf_playback_close(s);
        return nullptr;
    }
    s->duration_us = (s->fmt->duration != AV_NOPTS_VALUE) ? s->fmt->duration : 0;

    s->audio_idx = av_find_best_stream(s->fmt, AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
    if (s->audio_idx >= 0) {
        AVCodecParameters* par = s->fmt->streams[s->audio_idx]->codecpar;
        const AVCodec* codec = avcodec_find_decoder(par->codec_id);
        if (codec != nullptr) {
            s->dec = avcodec_alloc_context3(codec);
            avcodec_parameters_to_context(s->dec, par);
            if (avcodec_open2(s->dec, codec, nullptr) == 0) {
                AVChannelLayout out_layout = AV_CHANNEL_LAYOUT_STEREO;
                if (swr_alloc_set_opts2(&s->swr, &out_layout, AV_SAMPLE_FMT_FLT, 48000,
                                        &s->dec->ch_layout, s->dec->sample_fmt,
                                        s->dec->sample_rate, 0, nullptr) == 0 &&
                    swr_init(s->swr) == 0) {
                    s->frame = av_frame_alloc();
                    s->pkt = av_packet_alloc();

                    ma_device_config config =
                        ma_device_config_init(ma_device_type_playback);
                    config.playback.format = ma_format_f32;
                    config.playback.channels = 2;
                    config.sampleRate = 48000;
                    config.dataCallback = audio_cb;
                    config.pUserData = s;
                    if (ma_device_init(nullptr, &config, &s->device) == MA_SUCCESS) {
                        s->device_ok = true;
                        s->has_audio = true;
                    }
                }
            }
        }
    }
    return s;
}

void cf_playback_close(CFPlaybackSession* s) {
    if (s == nullptr) return;
    if (s->device_ok) ma_device_uninit(&s->device);
    if (s->swr) swr_free(&s->swr);
    if (s->frame) av_frame_free(&s->frame);
    if (s->pkt) av_packet_free(&s->pkt);
    if (s->dec) avcodec_free_context(&s->dec);
    if (s->fmt) avformat_close_input(&s->fmt);
    delete s;
}

int cf_playback_start(CFPlaybackSession* s) {
    if (s == nullptr) return CF_ERR_INVALID_ARG;
    if (s->has_audio) {
        if (ma_device_start(&s->device) != MA_SUCCESS) return CF_ERR_OPEN;
    } else {
        s->clock_base_us = s->pos_us.load();
        s->clock_start_ms = now_ms();
    }
    s->playing = true;
    return CF_OK;
}

void cf_playback_pause(CFPlaybackSession* s) {
    if (s == nullptr) return;
    if (s->has_audio) {
        ma_device_stop(&s->device);
    } else if (s->playing) {
        s->pos_us = s->clock_base_us + (now_ms() - s->clock_start_ms) * 1000;
    }
    s->playing = false;
}

void cf_playback_seek(CFPlaybackSession* s, int64_t time_us) {
    if (s == nullptr) return;
    std::lock_guard<std::mutex> g(s->lock);
    if (time_us < 0) time_us = 0;
    if (s->duration_us > 0 && time_us > s->duration_us) time_us = s->duration_us;
    s->pos_us = time_us;
    if (s->has_audio) {
        AVRational micro = {1, 1000000};
        AVRational tb = s->fmt->streams[s->audio_idx]->time_base;
        av_seek_frame(s->fmt, s->audio_idx, av_rescale_q(time_us, micro, tb),
                      AVSEEK_FLAG_BACKWARD);
        avcodec_flush_buffers(s->dec);
        s->cache.clear();
        s->cache_pos = 0;
    } else if (s->playing) {
        s->clock_base_us = time_us;
        s->clock_start_ms = now_ms();
    }
}

int64_t cf_playback_position_us(CFPlaybackSession* s) {
    if (s == nullptr) return 0;
    if (!s->has_audio && s->playing) {
        return s->clock_base_us + (now_ms() - s->clock_start_ms) * 1000;
    }
    return s->pos_us.load();
}

}
