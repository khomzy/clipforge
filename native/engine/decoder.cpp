#include "clipforge_c_api.h"

#include <cstring>
#include <cstdlib>
#include <cstdio>

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
#include <libavutil/imgutils.h>
#include <libswscale/swscale.h>
#include <libavfilter/avfilter.h>
#include <libavfilter/buffersrc.h>
#include <libavfilter/buffersink.h>
}

struct CFDecoderSession {
    AVFormatContext* fmt = nullptr;
    AVCodecContext* dec = nullptr;
    SwsContext* sws = nullptr;
    int swsW = 0;
    int swsH = 0;
    AVFrame* frame = nullptr;
    AVFrame* fframe = nullptr;
    AVPacket* pkt = nullptr;
    int video_idx = -1;
    int srcW = 0;
    int srcH = 0;
    AVPixelFormat srcFmt = AV_PIX_FMT_NONE;
    AVRational tb = {1, 1000000};
    AVRational fr = {30, 1};
    int dstW = 0;
    int64_t last_pts_us = -1;
    int64_t duration_us = 0;

    AVFilterGraph* fgraph = nullptr;
    AVFilterContext* fsrc = nullptr;
    AVFilterContext* fsink = nullptr;
    bool has_filters = false;
};

static int64_t frame_pts_us(AVFrame* f, AVRational tb) {
    int64_t ts = f->best_effort_timestamp;
    if (ts == AV_NOPTS_VALUE) return -1;
    AVRational micro = {1, 1000000};
    return av_rescale_q(ts, tb, micro);
}

static int ensure_sws(CFDecoderSession* s, int w, int h, AVPixelFormat fmt) {
    if (s->sws != nullptr && s->swsW == w && s->swsH == h) return CF_OK;
    if (s->sws != nullptr) {
        sws_freeContext(s->sws);
        s->sws = nullptr;
    }
    int dstH = (int)(((int64_t)h * s->dstW) / w);
    if (dstH <= 0) dstH = 1;
    s->sws = sws_getContext(w, h, fmt, s->dstW, dstH, AV_PIX_FMT_RGBA,
                            SWS_BILINEAR, nullptr, nullptr, nullptr);
    if (s->sws == nullptr) return CF_ERR_PROBE;
    s->swsW = w;
    s->swsH = h;
    return CF_OK;
}

static int scale_current_frame(CFDecoderSession* s, AVFrame* in,
                               CFImageBuffer* out) {
    AVFrame* src = in;
    bool filtered = false;

    if (s->has_filters && s->fgraph != nullptr) {
        if (av_buffersrc_add_frame_flags(s->fsrc, in,
                                         AV_BUFFERSRC_FLAG_KEEP_REF) >= 0) {
            if (av_buffersink_get_frame(s->fsink, s->fframe) >= 0) {
                src = s->fframe;
                filtered = true;
            }
        }
    }

    int rc = ensure_sws(s, src->width, src->height,
                        (AVPixelFormat)src->format);
    if (rc != CF_OK) {
        if (filtered) av_frame_unref(s->fframe);
        return rc;
    }

    int dstH = (int)(((int64_t)src->height * s->dstW) / src->width);
    if (dstH <= 0) dstH = 1;

    size_t byte_count = (size_t)s->dstW * dstH * 4;
    uint8_t* pixels = (uint8_t*)malloc(byte_count);
    uint8_t* dstData[1] = { pixels };
    int dstLinesize[1] = { s->dstW * 4 };
    sws_scale(s->sws, src->data, src->linesize, 0, src->height, dstData,
              dstLinesize);
    out->pixels = pixels;
    out->width = s->dstW;
    out->height = dstH;

    if (filtered) av_frame_unref(s->fframe);
    return CF_OK;
}

extern "C" {

void cf_decoder_close(CFDecoderSession* s) {
    if (s == nullptr) return;
    if (s->fgraph != nullptr) avfilter_graph_free(&s->fgraph);
    if (s->sws != nullptr) sws_freeContext(s->sws);
    if (s->frame != nullptr) av_frame_free(&s->frame);
    if (s->fframe != nullptr) av_frame_free(&s->fframe);
    if (s->pkt != nullptr) av_packet_free(&s->pkt);
    if (s->dec != nullptr) avcodec_free_context(&s->dec);
    if (s->fmt != nullptr) avformat_close_input(&s->fmt);
    delete s;
}

CFDecoderSession* cf_decoder_open(const char* path, int target_width) {
    if (path == nullptr || target_width <= 0) return nullptr;

    CFDecoderSession* s = new CFDecoderSession();

    if (avformat_open_input(&s->fmt, path, nullptr, nullptr) != 0) {
        cf_decoder_close(s);
        return nullptr;
    }
    if (avformat_find_stream_info(s->fmt, nullptr) < 0) {
        cf_decoder_close(s);
        return nullptr;
    }

    s->video_idx = av_find_best_stream(s->fmt, AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    if (s->video_idx < 0) {
        cf_decoder_close(s);
        return nullptr;
    }

    AVCodecParameters* par = s->fmt->streams[s->video_idx]->codecpar;
    const AVCodec* codec = avcodec_find_decoder(par->codec_id);
    if (codec == nullptr) {
        cf_decoder_close(s);
        return nullptr;
    }

    s->dec = avcodec_alloc_context3(codec);
    avcodec_parameters_to_context(s->dec, par);
    if (avcodec_open2(s->dec, codec, nullptr) < 0) {
        cf_decoder_close(s);
        return nullptr;
    }

    s->srcW = par->width;
    s->srcH = par->height;
    s->srcFmt = (AVPixelFormat)par->format;
    s->tb = s->fmt->streams[s->video_idx]->time_base;
    AVRational fr = s->fmt->streams[s->video_idx]->avg_frame_rate;
    if (fr.num > 0 && fr.den > 0) s->fr = fr;
    s->dstW = target_width;

    s->frame = av_frame_alloc();
    s->fframe = av_frame_alloc();
    s->pkt = av_packet_alloc();
    s->duration_us = (s->fmt->duration != AV_NOPTS_VALUE) ? s->fmt->duration : 0;
    return s;
}

int64_t cf_decoder_duration_us(CFDecoderSession* s) {
    return s != nullptr ? s->duration_us : 0;
}

int cf_decoder_set_filters(CFDecoderSession* s, const char* filter_desc) {
    if (s == nullptr) return CF_ERR_INVALID_ARG;

    if (s->fgraph != nullptr) {
        avfilter_graph_free(&s->fgraph);
        s->fgraph = nullptr;
        s->fsrc = nullptr;
        s->fsink = nullptr;
        s->has_filters = false;
    }
    if (filter_desc == nullptr || filter_desc[0] == '\0') return CF_OK;

    AVFilterGraph* g = avfilter_graph_alloc();
    if (g == nullptr) return CF_ERR_PROBE;

    char args[256];
    snprintf(args, sizeof(args),
             "video_size=%dx%d:pix_fmt=%d:time_base=%d/%d:frame_rate=%d/%d",
             s->srcW, s->srcH, (int)s->srcFmt, s->tb.num, s->tb.den,
             s->fr.num, s->fr.den);

    if (avfilter_graph_create_filter(&s->fsrc, avfilter_get_by_name("buffer"),
                                     "in", args, nullptr, g) < 0) {
        avfilter_graph_free(&g);
        return CF_ERR_PROBE;
    }
    if (avfilter_graph_create_filter(&s->fsink,
                                     avfilter_get_by_name("buffersink"),
                                     "out", nullptr, nullptr, g) < 0) {
        avfilter_graph_free(&g);
        return CF_ERR_PROBE;
    }

    AVFilterInOut* outputs = avfilter_inout_alloc();
    AVFilterInOut* inputs = avfilter_inout_alloc();
    outputs->name = av_strdup("in");
    outputs->filter_ctx = s->fsrc;
    outputs->pad_idx = 0;
    outputs->next = nullptr;
    inputs->name = av_strdup("out");
    inputs->filter_ctx = s->fsink;
    inputs->pad_idx = 0;
    inputs->next = nullptr;

    if (avfilter_graph_parse2(g, filter_desc, &inputs, &outputs) < 0 ||
        avfilter_graph_config(g, nullptr) < 0) {
        avfilter_inout_free(&inputs);
        avfilter_inout_free(&outputs);
        avfilter_graph_free(&g);
        s->fsrc = nullptr;
        s->fsink = nullptr;
        return CF_ERR_PROBE;
    }
    avfilter_inout_free(&inputs);
    avfilter_inout_free(&outputs);

    s->fgraph = g;
    s->has_filters = true;
    return CF_OK;
}

int cf_decoder_frame_at(CFDecoderSession* s, int64_t time_us, CFImageBuffer* out) {
    if (s == nullptr || out == nullptr) return CF_ERR_INVALID_ARG;
    memset(out, 0, sizeof(CFImageBuffer));

    if (s->duration_us > 0 && time_us > s->duration_us - 1) {
        time_us = s->duration_us - 1;
    }
    if (time_us < 0) time_us = 0;

    if (time_us < s->last_pts_us) {
        int64_t ts = av_rescale_q(time_us, AVRational{1, 1000000}, s->tb);
        av_seek_frame(s->fmt, s->video_idx, ts, AVSEEK_FLAG_BACKWARD);
        avcodec_flush_buffers(s->dec);
        s->last_pts_us = -1;
    }

    while (true) {
        while (avcodec_receive_frame(s->dec, s->frame) == 0) {
            int64_t pts = frame_pts_us(s->frame, s->tb);
            if (pts >= 0) s->last_pts_us = pts;
            if (pts >= time_us) return scale_current_frame(s, s->frame, out);
        }

        if (av_read_frame(s->fmt, s->pkt) < 0) {
            avcodec_send_packet(s->dec, nullptr);
            int got = 0;
            while (avcodec_receive_frame(s->dec, s->frame) == 0) {
                got = 1;
                int64_t pts = frame_pts_us(s->frame, s->tb);
                if (pts >= 0) s->last_pts_us = pts;
                if (pts >= time_us) return scale_current_frame(s, s->frame, out);
            }
            if (got) return scale_current_frame(s, s->frame, out);
            return CF_ERR_PROBE;
        }

        if (s->pkt->stream_index == s->video_idx) {
            avcodec_send_packet(s->dec, s->pkt);
        }
        av_packet_unref(s->pkt);
    }
}

}
