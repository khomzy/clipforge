#include "clipforge_c_api.h"

#include <cmath>
#include <cstring>
#include <cstdlib>
#include <vector>

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
#include <libswresample/swresample.h>
}

extern "C" {

void cf_free_waveform(CFWaveformBuffer* buf) {
    if (buf == nullptr) return;
    free(buf->peaks);
    buf->peaks = nullptr;
    buf->count = 0;
}

int cf_waveform_generate(const char* path, int buckets, CFWaveformBuffer* out) {
    if (path == nullptr || out == nullptr || buckets <= 0) return CF_ERR_INVALID_ARG;
    memset(out, 0, sizeof(CFWaveformBuffer));

    AVFormatContext* fmt = nullptr;
    if (avformat_open_input(&fmt, path, nullptr, nullptr) != 0) return CF_ERR_OPEN;
    if (avformat_find_stream_info(fmt, nullptr) < 0) {
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    int64_t total_us = (fmt->duration != AV_NOPTS_VALUE) ? fmt->duration : 0;
    int audio_idx = av_find_best_stream(fmt, AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
    if (audio_idx < 0 || total_us <= 0) {
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    AVCodecParameters* par = fmt->streams[audio_idx]->codecpar;
    const AVCodec* codec = avcodec_find_decoder(par->codec_id);
    if (codec == nullptr) {
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    AVCodecContext* dec = avcodec_alloc_context3(codec);
    avcodec_parameters_to_context(dec, par);
    if (avcodec_open2(dec, codec, nullptr) < 0) {
        avcodec_free_context(&dec);
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    SwrContext* swr = nullptr;
    AVChannelLayout mono = AV_CHANNEL_LAYOUT_MONO;
    if (swr_alloc_set_opts2(&swr, &mono, AV_SAMPLE_FMT_FLT, 48000,
                            &dec->ch_layout, dec->sample_fmt,
                            dec->sample_rate, 0, nullptr) < 0 ||
        swr_init(swr) < 0) {
        if (swr != nullptr) swr_free(&swr);
        avcodec_free_context(&dec);
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    std::vector<float> peaks(buckets, 0.0f);
    double total_samples = 48000.0 * (double)total_us / 1000000.0;
    int64_t sample_index = 0;

    std::vector<float> tmp(65536);
    uint8_t* outbuf[1] = {(uint8_t*)tmp.data()};

    AVFrame* frame = av_frame_alloc();
    AVPacket* pkt = av_packet_alloc();

    while (av_read_frame(fmt, pkt) >= 0) {
        if (pkt->stream_index == audio_idx) {
            if (avcodec_send_packet(dec, pkt) == 0) {
                while (avcodec_receive_frame(dec, frame) == 0) {
                    int n = swr_convert(swr, outbuf, 65536,
                                        (const uint8_t**)frame->extended_data,
                                        frame->nb_samples);
                    for (int i = 0; i < n; i++) {
                        int64_t b = (int64_t)((double)(sample_index + i) *
                                              buckets / total_samples);
                        if (b < 0) b = 0;
                        if (b >= buckets) b = buckets - 1;
                        float v = std::fabs(tmp[i]);
                        if (v > peaks[b]) peaks[b] = v;
                    }
                    sample_index += n;
                }
            }
        }
        av_packet_unref(pkt);
    }

    av_frame_free(&frame);
    av_packet_free(&pkt);
    swr_free(&swr);
    avcodec_free_context(&dec);
    avformat_close_input(&fmt);

    float maxv = 0.001f;
    for (float p : peaks) if (p > maxv) maxv = p;

    float* result = (float*)malloc((size_t)buckets * sizeof(float));
    for (int i = 0; i < buckets; i++) result[i] = peaks[i] / maxv;

    out->peaks = result;
    out->count = buckets;
    return CF_OK;
}

}
