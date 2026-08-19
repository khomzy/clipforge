#include "clipforge_c_api.h"

#include <algorithm>
#include <atomic>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
#include <libavutil/imgutils.h>
#include <libavutil/opt.h>
#include <libavutil/channel_layout.h>
#include <libswscale/swscale.h>
#include <libswresample/swresample.h>
#include <libavfilter/avfilter.h>
#include <libavfilter/buffersrc.h>
#include <libavfilter/buffersink.h>
}

struct Span {
    std::string kind; // V G A S X XA
    std::string path, path2, desc;
    int64_t in_us = 0, dur_us = 0, in2_us = 0;
};

struct CFExportSession {
    std::thread thr;
    std::atomic<int> status{0};
    std::atomic<float> progress{0};
    std::atomic<bool> cancel{false};
};

static std::vector<Span> parse_plan(const char* plan) {
    std::vector<Span> spans;
    std::string s(plan);
    size_t pos = 0;
    while (pos < s.size()) {
        size_t nl = s.find('\n', pos);
        if (nl == std::string::npos) nl = s.size();
        std::string line = s.substr(pos, nl - pos);
        pos = nl + 1;
        if (line.size() < 3) continue;
        std::vector<std::string> f;
        size_t start = 0;
        while (true) {
            size_t bar = line.find('|', start);
            if (bar == std::string::npos) { f.push_back(line.substr(start)); break; }
            f.push_back(line.substr(start, bar - start));
            start = bar + 1;
        }
        Span sp;
        sp.kind = f[0];
        if (sp.kind == "V" || sp.kind == "A") {
            if (f.size() < 4) continue;
            sp.path = f[1]; sp.in_us = atoll(f[2].c_str());
            sp.dur_us = atoll(f[3].c_str());
            if (f.size() >= 5) sp.desc = f[4];
        } else if (sp.kind == "X" || sp.kind == "XA") {
            if (f.size() < 6) continue;
            sp.path = f[1]; sp.in_us = atoll(f[2].c_str());
            sp.path2 = f[3]; sp.in2_us = atoll(f[4].c_str());
            sp.dur_us = atoll(f[5].c_str());
        } else if (sp.kind == "G" || sp.kind == "S") {
            sp.dur_us = atoll(f[1].c_str());
            if (f.size() >= 3) sp.desc = f[2];
        } else continue;
        spans.push_back(sp);
    }
    return spans;
}

static AVFilterGraph* build_graph(const std::string& desc, int w, int h,
                                  AVPixelFormat fmt, AVRational tb,
                                  AVRational fr, AVFilterContext** src,
                                  AVFilterContext** sink) {
    AVFilterGraph* g = avfilter_graph_alloc();
    char args[256];
    snprintf(args, sizeof(args),
             "video_size=%dx%d:pix_fmt=%d:time_base=%d/%d:frame_rate=%d/%d",
             w, h, (int)fmt, tb.num, tb.den, fr.num, fr.den);
    if (avfilter_graph_create_filter(src, avfilter_get_by_name("buffer"),
                                     "in", args, nullptr, g) < 0 ||
        avfilter_graph_create_filter(sink, avfilter_get_by_name("buffersink"),
                                     "out", nullptr, nullptr, g) < 0) {
        avfilter_graph_free(&g); return nullptr;
    }
    AVFilterInOut* outs = avfilter_inout_alloc();
    AVFilterInOut* ins = avfilter_inout_alloc();
    outs->name = av_strdup("in"); outs->filter_ctx = *src; outs->pad_idx = 0; outs->next = nullptr;
    ins->name = av_strdup("out"); ins->filter_ctx = *sink; ins->pad_idx = 0; ins->next = nullptr;
    if (avfilter_graph_parse2(g, desc.c_str(), &ins, &outs) < 0 ||
        avfilter_graph_config(g, nullptr) < 0) {
        avfilter_inout_free(&ins); avfilter_inout_free(&outs);
        avfilter_graph_free(&g); return nullptr;
    }
    avfilter_inout_free(&ins); avfilter_inout_free(&outs);
    return g;
}

struct VideoSink {
    AVFormatContext* out = nullptr;
    AVCodecContext* venc = nullptr; AVStream* vst = nullptr;
    AVCodecContext* aenc = nullptr; AVStream* ast = nullptr;
    AVFrame* vframe = nullptr; AVFrame* black = nullptr;
    int64_t vc = 0, ac = 0;
};

static bool open_output(VideoSink& k, const char* path, int W, int H, int FPS, int vkbps) {
    if (avformat_alloc_output_context2(&k.out, nullptr, "mp4", path) < 0) return false;
    const AVCodec* vcodec = avcodec_find_encoder_by_name("libx264");
    if (!vcodec) vcodec = avcodec_find_encoder(AV_CODEC_ID_MPEG4);
    if (!vcodec) return false;
    k.venc = avcodec_alloc_context3(vcodec);
    k.venc->width = W; k.venc->height = H;
    k.venc->time_base = {1, FPS}; k.venc->framerate = {FPS, 1};
    k.venc->pix_fmt = AV_PIX_FMT_YUV420P;
    k.venc->bit_rate = (int64_t)vkbps * 1000;
    if (k.out->oformat->flags & AVFMT_GLOBALHEADER) k.venc->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
    if (vcodec->id == AV_CODEC_ID_H264) {
        av_opt_set(k.venc->priv_data, "preset", "veryfast", 0);
        av_opt_set(k.venc->priv_data, "tune", "zerolatency", 0);
    }
    if (avcodec_open2(k.venc, vcodec, nullptr) < 0) return false;
    k.vst = avformat_new_stream(k.out, nullptr);
    avcodec_parameters_from_context(k.vst->codecpar, k.venc);
    k.vst->time_base = {1, FPS};

    const AVCodec* acodec = avcodec_find_encoder(AV_CODEC_ID_AAC);
    if (acodec) {
        k.aenc = avcodec_alloc_context3(acodec);
        k.aenc->sample_rate = 48000;
        av_channel_layout_default(&k.aenc->ch_layout, 2);
        k.aenc->sample_fmt = acodec->sample_fmts[0];
        k.aenc->bit_rate = 128000;
        k.aenc->time_base = {1, 48000};
        if (k.out->oformat->flags & AVFMT_GLOBALHEADER) k.aenc->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
        if (avcodec_open2(k.aenc, acodec, nullptr) < 0) { avcodec_free_context(&k.aenc); k.aenc = nullptr; }
        else {
            k.ast = avformat_new_stream(k.out, nullptr);
            avcodec_parameters_from_context(k.ast->codecpar, k.aenc);
            k.ast->time_base = {1, 48000};
        }
    }
    if (!(k.out->oformat->flags & AVFMT_NOFILE))
        if (avio_open(&k.out->pb, path, AVIO_FLAG_WRITE) < 0) return false;
    if (avformat_write_header(k.out, nullptr) < 0) return false;

    k.vframe = av_frame_alloc();
    k.vframe->width = W; k.vframe->height = H; k.vframe->format = AV_PIX_FMT_YUV420P;
    av_frame_get_buffer(k.vframe, 0);
    k.black = av_frame_alloc();
    k.black->width = W; k.black->height = H; k.black->format = AV_PIX_FMT_YUV420P;
    av_frame_get_buffer(k.black, 0);
    for (int y = 0; y < H; y++) memset(k.black->data[0] + y * k.black->linesize[0], 16, W);
    for (int y = 0; y < H / 2; y++) {
        memset(k.black->data[1] + y * k.black->linesize[1], 128, W / 2);
        memset(k.black->data[2] + y * k.black->linesize[2], 128, W / 2);
    }
    return true;
}

static void mux_packet(VideoSink& k, AVCodecContext* enc, AVStream* st, AVPacket* pkt) {
    av_packet_rescale_ts(pkt, enc->time_base, st->time_base);
    pkt->stream_index = st->index;
    av_interleaved_write_frame(k.out, pkt);
}

static void encode_video(VideoSink& k) {
    k.vframe->pts = k.vc++;
    avcodec_send_frame(k.venc, k.vframe);
    AVPacket* pkt = av_packet_alloc();
    while (avcodec_receive_packet(k.venc, pkt) == 0) { mux_packet(k, k.venc, k.vst, pkt); av_packet_unref(pkt); }
    av_packet_free(&pkt);
}

static void encode_audio_frame(VideoSink& k, AVFrame* fr) {
    fr->pts = k.ac; k.ac += fr->nb_samples;
    avcodec_send_frame(k.aenc, fr);
    AVPacket* pkt = av_packet_alloc();
    while (avcodec_receive_packet(k.aenc, pkt) == 0) { mux_packet(k, k.aenc, k.ast, pkt); av_packet_unref(pkt); }
    av_packet_free(&pkt);
}

struct SpanDecoder {
    AVFormatContext* fmt = nullptr; AVCodecContext* dec = nullptr;
    AVFrame* frame = nullptr; AVPacket* pkt = nullptr; int idx = -1;
    bool open(const std::string& path, int64_t in_us, AVMediaType type) {
        if (avformat_open_input(&fmt, path.c_str(), nullptr, nullptr) != 0) return false;
        if (avformat_find_stream_info(fmt, nullptr) < 0) return false;
        idx = av_find_best_stream(fmt, type, -1, -1, nullptr, 0);
        if (idx < 0) return false;
        const AVCodec* c = avcodec_find_decoder(fmt->streams[idx]->codecpar->codec_id);
        if (!c) return false;
        dec = avcodec_alloc_context3(c);
        avcodec_parameters_to_context(dec, fmt->streams[idx]->codecpar);
        if (avcodec_open2(dec, c, nullptr) < 0) return false;
        frame = av_frame_alloc(); pkt = av_packet_alloc();
        AVRational micro = {1, 1000000};
        av_seek_frame(fmt, idx, av_rescale_q(in_us, micro, fmt->streams[idx]->time_base), AVSEEK_FLAG_BACKWARD);
        avcodec_flush_buffers(dec);
        return true;
    }
    void close() {
        if (frame) av_frame_free(&frame);
        if (pkt) av_packet_free(&pkt);
        if (dec) avcodec_free_context(&dec);
        if (fmt) avformat_close_input(&fmt);
    }
};

// RGBA source used by crossfades
struct RgbaSource {
    SpanDecoder d; SwsContext* sws = nullptr;
    bool open(const std::string& p, int64_t in) { return d.open(p, in, AVMEDIA_TYPE_VIDEO); }
    bool next(int W, int H, std::vector<uint8_t>& buf) {
        bool got = false;
        while (!got) {
            if (avcodec_receive_frame(d.dec, d.frame) == 0) { got = true; break; }
            if (av_read_frame(d.fmt, d.pkt) < 0) return false;
            if (d.pkt->stream_index == d.idx) avcodec_send_packet(d.dec, d.pkt);
            av_packet_unref(d.pkt);
        }
        if (!sws)
            sws = sws_getContext(d.frame->width, d.frame->height,
                                 (AVPixelFormat)d.frame->format, W, H,
                                 AV_PIX_FMT_RGBA, SWS_BILINEAR, nullptr, nullptr, nullptr);
        buf.resize((size_t)W * H * 4);
        uint8_t* dst[1] = {buf.data()}; int ls[1] = {W * 4};
        sws_scale(sws, d.frame->data, d.frame->linesize, 0, d.frame->height, dst, ls);
        return true;
    }
    void close() { if (sws) sws_freeContext(sws); d.close(); }
};

// S16 stereo 48k audio source
struct AudioSrc {
    SpanDecoder d; SwrContext* swr = nullptr; std::vector<int16_t> tmp;
    bool open(const std::string& p, int64_t in) {
        if (!d.open(p, in, AVMEDIA_TYPE_AUDIO)) return false;
        AVChannelLayout stereo; av_channel_layout_default(&stereo, 2);
        swr_alloc_set_opts2(&swr, &stereo, AV_SAMPLE_FMT_S16, 48000,
                            &d.dec->ch_layout, d.dec->sample_fmt, d.dec->sample_rate, 0, nullptr);
        if (swr_init(swr) < 0) return false;
        tmp.resize(65536 * 2);
        return true;
    }
    size_t fill(std::vector<int16_t>& pool, size_t wantFrames) {
        size_t added = 0;
        while (added < wantFrames) {
            if (avcodec_receive_frame(d.dec, d.frame) == 0) {
                uint8_t* tb[1] = {(uint8_t*)tmp.data()};
                int n = swr_convert(swr, tb, 65536,
                                    (const uint8_t**)d.frame->extended_data,
                                    d.frame->nb_samples);
                if (n > 0) {
                    size_t take = std::min((size_t)n, wantFrames - added);
                    pool.insert(pool.end(), tmp.begin(), tmp.begin() + take * 2);
                    added += take;
                }
                continue;
            }
            if (av_read_frame(d.fmt, d.pkt) < 0) break;
            if (d.pkt->stream_index == d.idx) avcodec_send_packet(d.dec, d.pkt);
            av_packet_unref(d.pkt);
        }
        return added;
    }
    void close() { if (swr) swr_free(&swr); d.close(); }
};

static void run_export(CFExportSession* ses, std::string plan,
                       std::string out_path, int W, int H, int FPS, int vkbps) {
    std::vector<Span> spans = parse_plan(plan.c_str());
    int64_t total_us = 0;
    for (const Span& s : spans)
        if (s.kind == "V" || s.kind == "G" || s.kind == "X") total_us += s.dur_us;
    if (total_us <= 0) total_us = 1;

    VideoSink k;
    if (!open_output(k, out_path.c_str(), W, H, FPS, vkbps)) { ses->status = -1; return; }

    AVRational out_tb = {1, FPS}, out_fr = {FPS, 1};
    int64_t done_us = 0;
    bool failed = false;

    // ============ VIDEO ============
    for (const Span& sp : spans) {
        if (ses->cancel) break;
        if (sp.kind == "X") {
            RgbaSource A, B;
            if (!A.open(sp.path, sp.in_us) || !B.open(sp.path2, sp.in2_us)) { failed = true; break; }
            SwsContext* toYuv = sws_getContext(W, H, AV_PIX_FMT_RGBA, W, H,
                                               AV_PIX_FMT_YUV420P, SWS_BILINEAR,
                                               nullptr, nullptr, nullptr);
            std::vector<uint8_t> ra, rb, ro((size_t)W * H * 4);
            int64_t n = sp.dur_us * FPS / 1000000;
            for (int64_t i = 0; i < n && !ses->cancel; i++) {
                if (!A.next(W, H, ra) || !B.next(W, H, rb)) break;
                const double kk = (double)i / (double)std::max<int64_t>(n, 1);
                for (size_t j = 0; j < ro.size(); j++)
                    ro[j] = (uint8_t)(ra[j] * (1 - kk) + rb[j] * kk);
                const uint8_t* src[1] = {ro.data()}; int ls[1] = {W * 4};
                av_frame_make_writable(k.vframe);
                sws_scale(toYuv, src, ls, 0, H, k.vframe->data, k.vframe->linesize);
                encode_video(k);
            }
            sws_freeContext(toYuv); A.close(); B.close();
            done_us += sp.dur_us;
            ses->progress = (float)((double)done_us / (double)total_us);
            continue;
        }
        if (sp.kind != "V" && sp.kind != "G") continue;

        SpanDecoder d;
        SwsContext* sws = nullptr;
        AVFilterGraph* graph = nullptr;
        AVFilterContext* gsrc = nullptr; AVFilterContext* gsink = nullptr;
        AVFrame* filtered = av_frame_alloc();

        if (sp.kind == "V" && !d.open(sp.path, sp.in_us, AVMEDIA_TYPE_VIDEO)) {
            failed = true; av_frame_free(&filtered); break;
        }
        if (sp.kind == "G" && !sp.desc.empty())
            graph = build_graph(sp.desc, W, H, AV_PIX_FMT_YUV420P, out_tb, out_fr, &gsrc, &gsink);

        if (sp.kind == "G") {
            int64_t n = sp.dur_us * FPS / 1000000;
            for (int64_t i = 0; i < n && !ses->cancel; i++) {
                AVFrame* srcf = k.black;
                if (graph) {
                    if (av_buffersrc_add_frame_flags(gsrc, k.black, AV_BUFFERSRC_FLAG_KEEP_REF) >= 0 &&
                        av_buffersink_get_frame(gsink, filtered) >= 0) srcf = filtered;
                }
                if (!sws) sws = sws_getContext(srcf->width, srcf->height,
                                               (AVPixelFormat)srcf->format, W, H,
                                               AV_PIX_FMT_YUV420P, SWS_BILINEAR,
                                               nullptr, nullptr, nullptr);
                av_frame_make_writable(k.vframe);
                sws_scale(sws, srcf->data, srcf->linesize, 0, srcf->height,
                          k.vframe->data, k.vframe->linesize);
                encode_video(k);
                if (srcf == filtered) av_frame_unref(filtered);
            }
        } else {
            int64_t got_us = 0; bool eof = false;
            while (got_us < sp.dur_us && !eof && !ses->cancel) {
                if (avcodec_receive_frame(d.dec, d.frame) == 0) {
                    AVRational micro = {1, 1000000};
                    int64_t pts = av_rescale_q(d.frame->best_effort_timestamp,
                                               d.fmt->streams[d.idx]->time_base, micro);
                    if (pts < sp.in_us) continue;
                    got_us = pts - sp.in_us;
                    if (got_us >= sp.dur_us) break;
                    AVFrame* srcf = d.frame;
                    if (!sp.desc.empty()) {
                        if (!graph) {
                            AVRational tb = {1, 1000000};
                            graph = build_graph(sp.desc, d.frame->width, d.frame->height,
                                                (AVPixelFormat)d.frame->format, tb, out_fr,
                                                &gsrc, &gsink);
                        }
                        if (graph &&
                            av_buffersrc_add_frame_flags(gsrc, d.frame, AV_BUFFERSRC_FLAG_KEEP_REF) >= 0 &&
                            av_buffersink_get_frame(gsink, filtered) >= 0) srcf = filtered;
                    }
                    if (!sws) sws = sws_getContext(srcf->width, srcf->height,
                                                   (AVPixelFormat)srcf->format, W, H,
                                                   AV_PIX_FMT_YUV420P, SWS_BILINEAR,
                                                   nullptr, nullptr, nullptr);
                    av_frame_make_writable(k.vframe);
                    sws_scale(sws, srcf->data, srcf->linesize, 0, srcf->height,
                              k.vframe->data, k.vframe->linesize);
                    encode_video(k);
                    if (srcf == filtered) av_frame_unref(filtered);
                    continue;
                }
                if (av_read_frame(d.fmt, d.pkt) < 0) { eof = true; break; }
                if (d.pkt->stream_index == d.idx) avcodec_send_packet(d.dec, d.pkt);
                av_packet_unref(d.pkt);
            }
        }
        done_us += sp.dur_us;
        ses->progress = (float)((double)done_us / (double)total_us);
        if (graph) avfilter_graph_free(&graph);
        if (sws) sws_freeContext(sws);
        av_frame_free(&filtered);
        d.close();
    }

    if (!failed) {
        avcodec_send_frame(k.venc, nullptr);
        AVPacket* pkt = av_packet_alloc();
        while (avcodec_receive_packet(k.venc, pkt) == 0) { mux_packet(k, k.venc, k.vst, pkt); av_packet_unref(pkt); }
        av_packet_free(&pkt);
    }

    // ============ AUDIO ============
    if (k.aenc && !failed && !ses->cancel) {
        std::vector<int16_t> pool;
        AVFrame* afr = av_frame_alloc();
        afr->nb_samples = k.aenc->frame_size > 0 ? k.aenc->frame_size : 1024;
        afr->format = k.aenc->sample_fmt;
        av_channel_layout_default(&afr->ch_layout, 2);
        av_frame_get_buffer(afr, 0);
        SwrContext* s2 = nullptr;
        if (k.aenc->sample_fmt != AV_SAMPLE_FMT_S16) {
            AVChannelLayout stereo; av_channel_layout_default(&stereo, 2);
            swr_alloc_set_opts2(&s2, &stereo, k.aenc->sample_fmt, 48000,
                                &stereo, AV_SAMPLE_FMT_S16, 48000, 0, nullptr);
            swr_init(s2);
        }
        auto flush_pool = [&](bool pad) {
            size_t need = (size_t)afr->nb_samples * 2;
            while (pool.size() >= need) {
                if (s2) {
                    const uint8_t* inbuf[1] = {(const uint8_t*)pool.data()};
                    swr_convert(s2, afr->data, afr->nb_samples, inbuf, afr->nb_samples);
                } else {
                    memcpy(afr->data[0], pool.data(), need * sizeof(int16_t));
                }
                pool.erase(pool.begin(), pool.begin() + need);
                encode_audio_frame(k, afr);
            }
            (void)pad;
        };

        for (const Span& sp : spans) {
            if (ses->cancel) break;
            if (sp.kind == "S") {
                pool.insert(pool.end(), (size_t)sp.dur_us * 48 / 1000000 * 2, 0);
                flush_pool(false);
                continue;
            }
            if (sp.kind == "XA") {
                AudioSrc A, B;
                A.open(sp.path, sp.in_us); B.open(sp.path2, sp.in2_us);
                int64_t need = sp.dur_us * 48 / 1000000;
                std::vector<int16_t> pA, pB;
                int64_t produced = 0;
                while (produced < need && !ses->cancel) {
                    A.fill(pA, 4096); B.fill(pB, 4096);
                    size_t m = std::min({pA.size() / 2, pB.size() / 2,
                                         (size_t)(need - produced), (size_t)4096});
                    if (m == 0) break;
                    for (size_t j = 0; j < m; j++) {
                        const double kk = (double)(produced + j) / (double)need;
                        for (int ch = 0; ch < 2; ch++) {
                            double va = pA[j * 2 + ch], vb = pB[j * 2 + ch];
                            pool.push_back((int16_t)(va * (1 - kk) + vb * kk));
                        }
                    }
                    pA.erase(pA.begin(), pA.begin() + m * 2);
                    pB.erase(pB.begin(), pB.begin() + m * 2);
                    produced += m;
                    flush_pool(false);
                }
                A.close(); B.close();
                continue;
            }
            if (sp.kind != "A") continue;
            AudioSrc src;
            if (!src.open(sp.path, sp.in_us)) continue;
            src.fill(pool, (size_t)sp.dur_us * 48 / 1000000);
            src.close();
            flush_pool(false);
        }
        flush_pool(true);
        avcodec_send_frame(k.aenc, nullptr);
        AVPacket* pkt = av_packet_alloc();
        while (avcodec_receive_packet(k.aenc, pkt) == 0) { mux_packet(k, k.aenc, k.ast, pkt); av_packet_unref(pkt); }
        av_packet_free(&pkt);
        if (s2) swr_free(&s2);
        av_frame_free(&afr);
    }

    if (!failed && !ses->cancel) {
        av_write_trailer(k.out);
        ses->progress = 1.0f;
        ses->status = 1;
    } else ses->status = -1;

    if (k.vframe) av_frame_free(&k.vframe);
    if (k.black) av_frame_free(&k.black);
    if (k.venc) avcodec_free_context(&k.venc);
    if (k.aenc) avcodec_free_context(&k.aenc);
    if (k.out) {
        if (!(k.out->oformat->flags & AVFMT_NOFILE)) avio_closep(&k.out->pb);
        avformat_free_context(k.out);
    }
}

extern "C" {

CFExportSession* cf_export_start(const char* plan, const char* out_path,
                                 int width, int height, int fps, int vkbps) {
    if (!plan || !out_path || width <= 0 || height <= 0 || fps <= 0) return nullptr;
    CFExportSession* ses = new CFExportSession();
    std::string p(plan), o(out_path);
    ses->thr = std::thread([ses, p, o, width, height, fps, vkbps]() {
        run_export(ses, p, o, width, height, fps, vkbps);
    });
    return ses;
}

float cf_export_progress(CFExportSession* s) { return s ? s->progress.load() : 0.f; }
int cf_export_status(CFExportSession* s) { return s ? s->status.load() : -1; }
void cf_export_cancel(CFExportSession* s) { if (s) s->cancel = true; }
void cf_export_free(CFExportSession* s) {
    if (!s) return;
    if (s->thr.joinable()) s->thr.join();
    delete s;
}

}
