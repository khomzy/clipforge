#include "clipforge_c_api.h"

#include <cstring>
#include <cstdlib>

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
#include <libavutil/imgutils.h>
#include <libswscale/swscale.h>
}

extern "C" {

int cf_thumbnail_generate(
    const char* path,
    int64_t time_us,
    int target_width,
    CFImageBuffer* out
) {
    if (path == nullptr || out == nullptr || target_width <= 0) {
        return CF_ERR_INVALID_ARG;
    }
    memset(out, 0, sizeof(CFImageBuffer));

    AVFormatContext* fmt = nullptr;
    if (avformat_open_input(&fmt, path, nullptr, nullptr) != 0) return CF_ERR_OPEN;
    if (avformat_find_stream_info(fmt, nullptr) < 0) {
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    int video_idx = av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    if (video_idx < 0) {
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    AVCodecParameters* par = fmt->streams[video_idx]->codecpar;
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

    // Seek close to requested time (fallback: decode from start)
    AVRational micro = {1, 1000000};
    int64_t ts = av_rescale_q(time_us, micro, fmt->streams[video_idx]->time_base);
    if (av_seek_frame(fmt, video_idx, ts, AVSEEK_FLAG_BACKWARD) < 0) {
        av_seek_frame(fmt, video_idx, 0, AVSEEK_FLAG_BACKWARD);
    }
    avcodec_flush_buffers(dec);

    AVFrame* frame = av_frame_alloc();
    AVPacket* pkt = av_packet_alloc();
    bool got_frame = false;

    while (!got_frame && av_read_frame(fmt, pkt) >= 0) {
        if (pkt->stream_index == video_idx) {
            if (avcodec_send_packet(dec, pkt) == 0) {
                while (avcodec_receive_frame(dec, frame) == 0) {
                    got_frame = true;
                    break;
                }
            }
        }
        av_packet_unref(pkt);
    }

    if (!got_frame) {
        av_frame_free(&frame);
        av_packet_free(&pkt);
        avcodec_free_context(&dec);
        avformat_close_input(&fmt);
        return CF_ERR_PROBE;
    }

    int srcW = frame->width;
    int srcH = frame->height;
    int dstW = target_width;
    int dstH = (int)(((int64_t)srcH * dstW) / srcW);
    if (dstH <= 0) dstH = 1;

    SwsContext* sws = sws_getContext(
        srcW, srcH, (AVPixelFormat)frame->format,
        dstW, dstH, AV_PIX_FMT_RGBA,
        SWS_BILINEAR, nullptr, nullptr, nullptr
    );

    size_t byte_count = (size_t)dstW * dstH * 4;
    uint8_t* pixels = (uint8_t*)malloc(byte_count);

    uint8_t* dstData[1] = { pixels };
    int dstLinesize[1] = { dstW * 4 };
    sws_scale(sws, frame->data, frame->linesize, 0, srcH, dstData, dstLinesize);
    sws_freeContext(sws);

    out->pixels = pixels;
    out->width = dstW;
    out->height = dstH;

    av_frame_free(&frame);
    av_packet_free(&pkt);
    avcodec_free_context(&dec);
    avformat_close_input(&fmt);
    return CF_OK;
}

void cf_free_image(CFImageBuffer* buf) {
    if (buf == nullptr) return;
    free(buf->pixels);
    buf->pixels = nullptr;
}

}
