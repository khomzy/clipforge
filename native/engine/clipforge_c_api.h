#ifndef CLIPFORGE_C_API_H
#define CLIPFORGE_C_API_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define CF_OK                0
#define CF_ERR_INVALID_ARG  -1
#define CF_ERR_OPEN         -2
#define CF_ERR_PROBE        -3

typedef struct {
    int64_t duration_us;
    int64_t file_size;
    int32_t width;
    int32_t height;
    double  fps;
    int32_t has_video;
    int32_t has_audio;
    char*   format_name;
    char*   video_codec;
    char*   audio_codec;
} CFMediaMetadata;

typedef struct {
    uint8_t* pixels;
    int32_t  width;
    int32_t  height;
} CFImageBuffer;

typedef struct CFDecoderSession CFDecoderSession;
typedef struct CFPlaybackSession CFPlaybackSession;

const char* cf_engine_version();
void cf_free_string(char* ptr);

int cf_media_probe(const char* path, CFMediaMetadata* out);
void cf_free_metadata(CFMediaMetadata* meta);

int cf_thumbnail_generate(const char* path, int64_t time_us,
                          int target_width, CFImageBuffer* out);
void cf_free_image(CFImageBuffer* buf);

CFDecoderSession* cf_decoder_open(const char* path, int target_width);
void cf_decoder_close(CFDecoderSession* session);
int64_t cf_decoder_duration_us(CFDecoderSession* session);
int cf_decoder_frame_at(CFDecoderSession* session, int64_t time_us,
                        CFImageBuffer* out);
int cf_decoder_set_filters(CFDecoderSession* session, const char* filter_desc);

CFPlaybackSession* cf_playback_open(const char* path);
void cf_playback_close(CFPlaybackSession* session);
int cf_playback_start(CFPlaybackSession* session);
void cf_playback_pause(CFPlaybackSession* session);
void cf_playback_seek(CFPlaybackSession* session, int64_t time_us);
int64_t cf_playback_position_us(CFPlaybackSession* session);

typedef struct {
    float* peaks;
    int32_t count;
} CFWaveformBuffer;

int cf_waveform_generate(const char* path, int buckets, CFWaveformBuffer* out);
void cf_free_waveform(CFWaveformBuffer* buf);

typedef struct CFExportSession CFExportSession;

CFExportSession* cf_export_start(const char* plan, const char* out_path,
                                 int width, int height, int fps,
                                 int video_bitrate_kbps);
float cf_export_progress(CFExportSession* session);
int cf_export_status(CFExportSession* session);
void cf_export_cancel(CFExportSession* session);
void cf_export_free(CFExportSession* session);

#ifdef __cplusplus
}
#endif
#endif
