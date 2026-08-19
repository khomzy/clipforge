#include "clipforge_c_api.h"

#include <cstring>
#include <cstdlib>
#include <sys/stat.h>

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
}

extern "C" {

int cf_media_probe(const char* path, CFMediaMetadata* out) {
    if (path == nullptr || out == nullptr) return CF_ERR_INVALID_ARG;
    memset(out, 0, sizeof(CFMediaMetadata));

    struct stat st;
    if (stat(path, &st) == 0) out->file_size = (int64_t)st.st_size;

    AVFormatContext* fmt = nullptr;
    if (avformat_open_input(&fmt, path, nullptr, nullptr) != 0) return CF_ERR_OPEN;
    if (avformat_find_stream_info(fmt, nullptr) < 0) {
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    if (fmt->iformat != nullptr && fmt->iformat->name != nullptr) {
        out->format_name = strdup(fmt->iformat->name);
    }
    out->duration_us = (fmt->duration != AV_NOPTS_VALUE) ? fmt->duration : 0;

    int video_idx = av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    int audio_idx = av_find_best_stream(fmt, AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
    out->has_video = (video_idx >= 0) ? 1 : 0;
    out->has_audio = (audio_idx >= 0) ? 1 : 0;

    if (video_idx >= 0) {
        AVStream* vs = fmt->streams[video_idx];
        out->width  = vs->codecpar->width;
        out->height = vs->codecpar->height;

        const AVCodec* codec = avcodec_find_decoder(vs->codecpar->codec_id);
        out->video_codec = strdup(codec != nullptr ? codec->name : "unknown");

        AVRational fr = vs->avg_frame_rate;
        out->fps = (fr.num > 0 && fr.den > 0) ? av_q2d(fr) : 0.0;
    }

    if (audio_idx >= 0) {
        const AVCodec* codec = avcodec_find_decoder(fmt->streams[audio_idx]->codecpar->codec_id);
        out->audio_codec = strdup(codec != nullptr ? codec->name : "unknown");
    }

    avformat_close_input(&fmt);
    return CF_OK;
}

void cf_free_metadata(CFMediaMetadata* meta) {
    if (meta == nullptr) return;
    free(meta->format_name);  meta->format_name  = nullptr;
    free(meta->video_codec);  meta->video_codec  = nullptr;
    free(meta->audio_codec);  meta->audio_codec  = nullptr;
}

}
