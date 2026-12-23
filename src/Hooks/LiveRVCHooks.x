#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import "fishhook.h"
#import "FastLog.h"
#import "FakeCameraManager.h"

#define live_log(format, ...) NSLog(@"[InstaPlus-LiveRVC] " format, ##__VA_ARGS__)

// ==========================================================================
// [InstaPlus] Gerçek Zamanlı Canlı Yayın ve Arama RVC Ses Değiştirici
// ==========================================================================

static BOOL isLiveRVCEnabled = NO;
static BOOL liveRVCConnected = NO;
static BOOL liveRVCPlaybackStarted = NO;
static BOOL liveRVC_formatLogged = NO;
static NSUInteger liveRVCChunkBytes = 33600;
static uint64_t liveRVCChunkCounter = 0;

static NSURLSession *liveRVCSession = nil;
static NSURLSessionWebSocketTask *liveRVCWebSocket = nil;
static NSLock *liveRVCBufferLock = nil;
static NSMutableData *liveRVCCaptureBuffer = nil;
static NSMutableData *liveRVCPlaybackBuffer = nil;

static void liveRVC_receiveLoop(void);
static void hookLiveAudioVPIO(void);

#pragma mark - Yapılandırma ve WebSocket Yönetimi

void liveRVC_updateConfig(void) {
    if (!liveRVCConnected || !liveRVCWebSocket) return;
    
    NSString *savedModelID = [[NSUserDefaults standardUserDefaults] stringForKey:@"C2M_RVC_MODEL"];
    if (!savedModelID || savedModelID.length == 0 || [savedModelID isEqualToString:@"None"]) savedModelID = @"1";
    
    float savedPitch = 0.0f;
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_RVC_PITCH_ENABLED"]) {
        savedPitch = [[NSUserDefaults standardUserDefaults] floatForKey:@"C2M_RVC_PITCH"];
    }
    
    NSString *savedBg = [[NSUserDefaults standardUserDefaults] stringForKey:@"C2M_RVC_BG"];
    if (!savedBg || [savedBg isEqualToString:@"None"] || [savedBg isEqualToString:@"(Yok / Sessiz)"]) {
        savedBg = @"";
    }
    
    float savedBgVol = -15.0f;
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"C2M_RVC_BG_VOL"]) {
        savedBgVol = [[NSUserDefaults standardUserDefaults] floatForKey:@"C2M_RVC_BG_VOL"];
    }
    
    NSDictionary *configDict = @{
        @"type": @"config",
        @"model_id": savedModelID,
        @"pitch": @(savedPitch),
        @"bg_name": savedBg,
        @"bg_vol": @(savedBgVol)
    };
    
    NSData *configData = [NSJSONSerialization dataWithJSONObject:configDict options:0 error:nil];
    if (configData) {
        NSString *configStr = [[NSString alloc] initWithData:configData encoding:NSUTF8StringEncoding];
        NSURLSessionWebSocketMessage *configMsg = [[NSURLSessionWebSocketMessage alloc] initWithString:configStr];
        [liveRVCWebSocket sendMessage:configMsg completionHandler:^(NSError * _Nullable error) {
            if (error) {
                live_log(@"❌ Config gönderilemedi: %@", error);
            } else {
                live_log(@"⚙️ Sunucu yapılandırması güncellendi: Model Slot %@, Pitch %.1f, Bg: %@", savedModelID, savedPitch, savedBg);
            }
        }];
    }
}

static void liveRVC_connectWebSocket(void) {
    if (liveRVCConnected && liveRVCWebSocket) {
        return;
    }
    
    NSString *rvcUrl = [[NSUserDefaults standardUserDefaults] stringForKey:@"C2M_RVC_URL"];
    if (!rvcUrl || rvcUrl.length == 0) {
        live_log(@"RVC URL ayarlanmamış! Bağlantı kurulamıyor.");
        return;
    }
    
    NSString *wsUrl = [rvcUrl stringByReplacingOccurrencesOfString:@"https://" withString:@"wss://"];
    wsUrl = [wsUrl stringByReplacingOccurrencesOfString:@"http://" withString:@"ws://"];
    if ([wsUrl hasSuffix:@"/"]) wsUrl = [wsUrl substringToIndex:wsUrl.length - 1];
    wsUrl = [wsUrl stringByAppendingString:@"/ws/realtime_rvc"];
    
    live_log(@"WebSocket bağlantısı kuruluyor: %@", wsUrl);
    
    if (!liveRVCSession) {
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration defaultSessionConfiguration];
        config.timeoutIntervalForRequest = 30;
        liveRVCSession = [NSURLSession sessionWithConfiguration:config];
    }
    
    NSURL *url = [NSURL URLWithString:wsUrl];
    if (!url) {
        live_log(@"Geçersiz URL: %@", wsUrl);
        return;
    }
    
    if (liveRVCWebSocket) {
        [liveRVCWebSocket cancelWithCloseCode:NSURLSessionWebSocketCloseCodeNormalClosure reason:nil];
        liveRVCWebSocket = nil;
    }
    
    liveRVCWebSocket = [liveRVCSession webSocketTaskWithURL:url];
    [liveRVCWebSocket resume];
    
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        liveRVC_updateConfig();
        
        NSString *pingMsg = @"{\"type\":\"ping\"}";
        NSURLSessionWebSocketMessage *msg = [[NSURLSessionWebSocketMessage alloc] initWithString:pingMsg];
        [liveRVCWebSocket sendMessage:msg completionHandler:^(NSError *error) {
            if (error) {
                live_log(@"❌ Bağlantı BAŞARISIZ: %@", error.localizedDescription);
                liveRVCConnected = NO;
            } else {
                live_log(@"✅ Bağlantı başarılı! Canlı RVC hazır.");
                liveRVCConnected = YES;
                liveRVC_receiveLoop();
            }
        }];
    });
    
    if (!liveRVCBufferLock) liveRVCBufferLock = [[NSLock alloc] init];
    if (!liveRVCCaptureBuffer) liveRVCCaptureBuffer = [NSMutableData new];
    if (!liveRVCPlaybackBuffer) liveRVCPlaybackBuffer = [NSMutableData new];
    liveRVCChunkCounter = 0;
}

static void liveRVC_disconnectWebSocket(void) {
    if (liveRVCWebSocket) {
        [liveRVCWebSocket cancelWithCloseCode:NSURLSessionWebSocketCloseCodeNormalClosure reason:nil];
        liveRVCWebSocket = nil;
        live_log(@"WebSocket bağlantısı kapatıldı.");
    }
    liveRVCConnected = NO;
    liveRVCChunkCounter = 0;
    liveRVCPlaybackStarted = NO;
    liveRVC_formatLogged = NO;
    [liveRVCBufferLock lock];
    [liveRVCCaptureBuffer setLength:0];
    [liveRVCPlaybackBuffer setLength:0];
    [liveRVCBufferLock unlock];
}

void liveRVC_toggle(BOOL enable) {
    isLiveRVCEnabled = enable;
    [[NSUserDefaults standardUserDefaults] setBool:enable forKey:@"C2M_LiveRVC_Enabled"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    if (enable) {
        live_log(@"🔴 CANLI RVC AKTİF EDİLDİ");
        hookLiveAudioVPIO();
        liveRVC_connectWebSocket();
    } else {
        live_log(@"⬛ CANLI RVC KAPATILDI");
        liveRVC_disconnectWebSocket();
    }
}

#pragma mark - Ses Verisi İletimi

static void liveRVC_sendAudioChunk(NSData *pcmData) {
    if (!liveRVCConnected || !liveRVCWebSocket || !pcmData || pcmData.length == 0) return;
    
    NSString *base64 = [pcmData base64EncodedStringWithOptions:0];
    liveRVCChunkCounter++;
    
    NSDictionary *payload = @{
        @"type": @"audio",
        @"buffer": base64,
        @"timestamp": @(liveRVCChunkCounter)
    };
    
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    if (jsonData) {
        NSString *jsonStr = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
        NSURLSessionWebSocketMessage *msg = [[NSURLSessionWebSocketMessage alloc] initWithString:jsonStr];
        [liveRVCWebSocket sendMessage:msg completionHandler:^(NSError *error) {
            if (error) {
                live_log(@"Chunk gönderme hatası: %@", error.localizedDescription);
            }
        }];
    }
}

static void liveRVC_receiveLoop(void) {
    if (!liveRVCWebSocket) return;
    
    [liveRVCWebSocket receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *message, NSError *error) {
        if (error) {
            live_log(@"WebSocket alma hatası: %@", error.localizedDescription);
            liveRVCConnected = NO;
            return;
        }
        
        if (message.type == NSURLSessionWebSocketMessageTypeString) {
            NSData *data = [message.string dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            
            NSString *msgType = json[@"type"];
            
            if ([msgType isEqualToString:@"audio"]) {
                NSString *convertedB64 = json[@"buffer"];
                if (convertedB64) {
                    NSData *convertedPCM = [[NSData alloc] initWithBase64EncodedString:convertedB64 options:0];
                    if (convertedPCM && convertedPCM.length > 100) {
                        [liveRVCBufferLock lock];
                        [liveRVCPlaybackBuffer appendData:convertedPCM];
                        
                        if (liveRVCPlaybackBuffer.length > liveRVCChunkBytes * 2) {
                            NSUInteger excess = liveRVCPlaybackBuffer.length - liveRVCChunkBytes;
                            [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, excess) withBytes:NULL length:0];
                        }
                        [liveRVCBufferLock unlock];
                    }
                }
            } else if ([msgType isEqualToString:@"error"]) {
                live_log(@"Sunucu hatası: %@", json[@"message"]);
            } else if ([msgType isEqualToString:@"config"]) {
                if (json[@"chunk_bytes"]) {
                    liveRVCChunkBytes = [json[@"chunk_bytes"] unsignedIntegerValue];
                    live_log(@"Sunucudan Chunk güncellendi: %lu", (unsigned long)liveRVCChunkBytes);
                }
            }
        }
        
        liveRVC_receiveLoop();
    }];
}

#pragma mark - Tek Noktalı Ses Pipeline

static void liveRVC_processRecordedData(void *audioSamples, size_t nSamples, size_t nBytesPerSample, size_t nChannels, uint32_t samplesPerSec) {
    if (!audioSamples || nSamples == 0) return;
    
    size_t byteCount = nSamples * nBytesPerSample * nChannels;
    if (byteCount == 0) return;
    
    BOOL fakeCameraActive = [[FakeCameraManager shared] isEnabled] && [[FakeCameraManager shared] isPlaying];
    BOOL rvcActive = isLiveRVCEnabled && liveRVCConnected;
    
    // ==========================================
    // 1. RVC SERVER'A GERÇEK MİKROFON SESİNİ GÖNDER
    // ==========================================
    if (rvcActive) {
        if (!liveRVC_formatLogged) {
            liveRVC_formatLogged = YES;
            live_log(@"🎯 FORMAT: nFrames=%zu, mDataByteSize=%zu, nChannels=%zu, bytesPerSample=%zu",
                     nSamples, byteCount, nChannels, nBytesPerSample);
        }
        
        NSData *monoData;
        if (nChannels == 2 && nBytesPerSample == 2) {
            size_t monoSamples = nSamples;
            int16_t *stereo = (int16_t *)audioSamples;
            int16_t *monoTemp = (int16_t *)malloc(monoSamples * sizeof(int16_t));
            for (size_t i = 0; i < monoSamples; i++) {
                monoTemp[i] = (int16_t)(((int32_t)stereo[i*2] + (int32_t)stereo[i*2+1]) / 2);
            }
            monoData = [NSData dataWithBytesNoCopy:monoTemp length:monoSamples * 2 freeWhenDone:YES];
        } else if (nChannels == 1 && nBytesPerSample == 4) {
            size_t monoSamples = nSamples;
            float *floatSrc = (float *)audioSamples;
            int16_t *monoTemp = (int16_t *)malloc(monoSamples * sizeof(int16_t));
            for (size_t i = 0; i < monoSamples; i++) {
                float val = floatSrc[i];
                if (val > 1.0f) val = 1.0f;
                if (val < -1.0f) val = -1.0f;
                monoTemp[i] = (int16_t)(val * 32767.0f);
            }
            monoData = [NSData dataWithBytesNoCopy:monoTemp length:monoSamples * 2 freeWhenDone:YES];
        } else {
            monoData = [NSData dataWithBytes:audioSamples length:byteCount];
        }
        
        @try {
            [liveRVCBufferLock lock];
            [liveRVCCaptureBuffer appendData:monoData];
            if (liveRVCCaptureBuffer.length >= liveRVCChunkBytes) {
                NSData *chunk = [liveRVCCaptureBuffer subdataWithRange:NSMakeRange(0, liveRVCChunkBytes)];
                NSMutableData *rem = [NSMutableData dataWithData:[liveRVCCaptureBuffer subdataWithRange:NSMakeRange(liveRVCChunkBytes, liveRVCCaptureBuffer.length - liveRVCChunkBytes)]];
                [liveRVCCaptureBuffer setData:rem];
                [liveRVCBufferLock unlock];
                
                dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_HIGH, 0), ^{
                    liveRVC_sendAudioChunk(chunk);
                });
            } else {
                [liveRVCBufferLock unlock];
            }
        } @catch (id ex) {}
    } else if (isLiveRVCEnabled && !liveRVCConnected) {
        // Privacy Guard: RVC açık ama bağlanamadıysa sesi mute yap
        memset(audioSamples, 0, byteCount);
        // Sadece fake camera sesi eklenebilsin diye çıkmıyoruz
    }
    
    // ==========================================
    // 2. ÇIKIŞ SESİNİ HAZIRLA (MIXING VEYA DIRECT)
    // ==========================================
    if (fakeCameraActive && rvcActive) {
        // Durum 1: Hem Video Hem RVC -> Mixlenir
        void *videoAudio = malloc(byteCount);
        [[FakeCameraManager shared] fillAudioBuffer:videoAudio length:byteCount];
        
        [liveRVCBufferLock lock];
        BOOL hasRVCAudio = (liveRVCPlaybackStarted && liveRVCPlaybackBuffer && liveRVCPlaybackBuffer.length > 0) || 
                           (!liveRVCPlaybackStarted && liveRVCPlaybackBuffer && liveRVCPlaybackBuffer.length >= liveRVCChunkBytes);
                           
        if (!liveRVCPlaybackStarted && hasRVCAudio) {
            liveRVCPlaybackStarted = YES;
            live_log(@"🚀 Pre-buffering tamamlandı! RVC sesi akışı devrede.");
        }
        
        if (hasRVCAudio) {
            size_t rvcCopyLen = byteCount;
            if (nChannels == 1 && nBytesPerSample == 2) {
                if (liveRVCPlaybackBuffer.length < rvcCopyLen) rvcCopyLen = liveRVCPlaybackBuffer.length;
                const int16_t *videoSrc = (const int16_t *)videoAudio;
                const int16_t *rvcSrc = (const int16_t *)liveRVCPlaybackBuffer.bytes;
                int16_t *dst = (int16_t *)audioSamples;
                size_t rvcFrames = rvcCopyLen / 2;
                size_t totalFrames = byteCount / 2;
                for (size_t i = 0; i < totalFrames; i++) {
                    int32_t videoVal = videoSrc[i];
                    int32_t rvcVal = (i < rvcFrames) ? rvcSrc[i] : 0;
                    int32_t mixed = videoVal + rvcVal;
                    if (mixed > 32767) mixed = 32767;
                    if (mixed < -32768) mixed = -32768;
                    dst[i] = (int16_t)mixed;
                }
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, rvcCopyLen) withBytes:NULL length:0];
            } else if (nChannels == 1 && nBytesPerSample == 4) {
                size_t rvcMonoLen = nSamples * 2;
                if (liveRVCPlaybackBuffer.length < rvcMonoLen) rvcMonoLen = liveRVCPlaybackBuffer.length;
                const float *videoSrc = (const float *)videoAudio;
                const int16_t *rvcSrc = (const int16_t *)liveRVCPlaybackBuffer.bytes;
                float *dst = (float *)audioSamples;
                size_t rvcFrames = rvcMonoLen / 2;
                for (size_t i = 0; i < nSamples; i++) {
                    float videoVal = videoSrc[i];
                    float rvcVal = (i < rvcFrames) ? ((float)rvcSrc[i] / 32768.0f) : 0.0f;
                    float mixed = videoVal + rvcVal;
                    if (mixed > 1.0f) mixed = 1.0f;
                    if (mixed < -1.0f) mixed = -1.0f;
                    dst[i] = mixed;
                }
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, rvcMonoLen) withBytes:NULL length:0];
            } else if (nChannels == 2 && nBytesPerSample == 2) {
                size_t rvcMonoLen = nSamples * 2;
                if (liveRVCPlaybackBuffer.length < rvcMonoLen) rvcMonoLen = liveRVCPlaybackBuffer.length;
                const int16_t *videoSrc = (const int16_t *)videoAudio;
                const int16_t *rvcSrc = (const int16_t *)liveRVCPlaybackBuffer.bytes;
                int16_t *dst = (int16_t *)audioSamples;
                size_t rvcFrames = rvcMonoLen / 2;
                for (size_t i = 0; i < nSamples; i++) {
                    int32_t rvcVal = (i < rvcFrames) ? rvcSrc[i] : 0;
                    int32_t mixedL = (int32_t)videoSrc[i*2] + rvcVal;
                    int32_t mixedR = (int32_t)videoSrc[i*2+1] + rvcVal;
                    if (mixedL > 32767) mixedL = 32767; if (mixedL < -32768) mixedL = -32768;
                    if (mixedR > 32767) mixedR = 32767; if (mixedR < -32768) mixedR = -32768;
                    dst[i*2] = (int16_t)mixedL;
                    dst[i*2+1] = (int16_t)mixedR;
                }
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, rvcMonoLen) withBytes:NULL length:0];
            } else {
                memcpy(audioSamples, videoAudio, byteCount);
            }
        } else {
            memcpy(audioSamples, videoAudio, byteCount);
        }
        [liveRVCBufferLock unlock];
        free(videoAudio);
        return;
    } 
    
    if (fakeCameraActive) {
        // Durum 2: Sadece Video
        [[FakeCameraManager shared] fillAudioBuffer:audioSamples length:byteCount];
        return;
    }
    
    if (rvcActive) {
        // Durum 3: Sadece RVC
        [liveRVCBufferLock lock];
        if (!liveRVCPlaybackStarted) {
            if (liveRVCPlaybackBuffer && liveRVCPlaybackBuffer.length >= liveRVCChunkBytes) {
                liveRVCPlaybackStarted = YES;
                live_log(@"🚀 Pre-buffering tamamlandı! RVC sesi akışı devrede.");
            }
        }
        
        if (liveRVCPlaybackStarted && liveRVCPlaybackBuffer && liveRVCPlaybackBuffer.length > 0) {
            if (nChannels == 1 && nBytesPerSample == 2) {
                size_t copyLen = byteCount;
                if (liveRVCPlaybackBuffer.length < copyLen) copyLen = liveRVCPlaybackBuffer.length;
                memcpy(audioSamples, liveRVCPlaybackBuffer.bytes, copyLen);
                if (copyLen < byteCount) memset((char *)audioSamples + copyLen, 0, byteCount - copyLen);
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, copyLen) withBytes:NULL length:0];
            } else if (nChannels == 1 && nBytesPerSample == 4) {
                size_t copyLen = nSamples * 2;
                if (liveRVCPlaybackBuffer.length < copyLen) copyLen = liveRVCPlaybackBuffer.length;
                
                const int16_t *monoSrc = (const int16_t *)liveRVCPlaybackBuffer.bytes;
                float *floatDst = (float *)audioSamples;
                size_t copyFrames = copyLen / 2;
                
                for (size_t i = 0; i < copyFrames; i++) {
                    floatDst[i] = (float)monoSrc[i] / 32768.0f;
                }
                for (size_t i = copyFrames; i < nSamples; i++) {
                    floatDst[i] = 0.0f;
                }
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, copyLen) withBytes:NULL length:0];
            } else if (nChannels == 2 && nBytesPerSample == 2) {
                size_t copyLen = nSamples * 2;
                if (liveRVCPlaybackBuffer.length < copyLen) copyLen = liveRVCPlaybackBuffer.length;
                
                const int16_t *monoSrc = (const int16_t *)liveRVCPlaybackBuffer.bytes;
                int16_t *stereoDst = (int16_t *)audioSamples;
                size_t copyFrames = copyLen / 2;
                
                for (size_t i = 0; i < copyFrames; i++) {
                    stereoDst[i*2] = monoSrc[i];
                    stereoDst[i*2+1] = monoSrc[i];
                }
                for (size_t i = copyFrames; i < nSamples; i++) {
                    stereoDst[i*2] = 0;
                    stereoDst[i*2+1] = 0;
                }
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, copyLen) withBytes:NULL length:0];
            } else {
                size_t copyLen = byteCount;
                if (liveRVCPlaybackBuffer.length < copyLen) copyLen = liveRVCPlaybackBuffer.length;
                memcpy(audioSamples, liveRVCPlaybackBuffer.bytes, copyLen);
                if (copyLen < byteCount) memset((char *)audioSamples + copyLen, 0, byteCount - copyLen);
                [liveRVCPlaybackBuffer replaceBytesInRange:NSMakeRange(0, copyLen) withBytes:NULL length:0];
            }
        } else {
            memset(audioSamples, 0, byteCount);
        }
        [liveRVCBufferLock unlock];
        
        // Overflow koruması
        [liveRVCBufferLock lock];
        if (liveRVCPlaybackBuffer.length > liveRVCChunkBytes * 10) {
            live_log(@"⚠️ OVERFLOW KORUMASI: Buffer çok şişti, temizleniyor...");
            NSData *lastChunk = [liveRVCPlaybackBuffer subdataWithRange:NSMakeRange(liveRVCPlaybackBuffer.length - liveRVCChunkBytes * 4, liveRVCChunkBytes * 4)];
            [liveRVCPlaybackBuffer setData:[lastChunk mutableCopy]];
        }
        [liveRVCBufferLock unlock];
    }
}

#pragma mark - CoreAudio PostRender Callback & Fishhook

static OSStatus myRenderNotifyCallback(void *inRefCon,
                                       AudioUnitRenderActionFlags *ioActionFlags,
                                       const AudioTimeStamp *inTimeStamp,
                                       UInt32 inBusNumber,
                                       UInt32 inNumberFrames,
                                       AudioBufferList *ioData) {
    if ((*ioActionFlags & kAudioUnitRenderAction_PostRender) != 0) {
        if (inBusNumber == 1 && ioData && ioData->mNumberBuffers > 0) {
            AudioBuffer *firstBuf = &ioData->mBuffers[0];
            if (firstBuf->mData && firstBuf->mDataByteSize > 0 && inNumberFrames > 0) {
                size_t bytesPerFrame = firstBuf->mDataByteSize / inNumberFrames;
                size_t nChannels = 1;
                size_t nBytesPerSample = bytesPerFrame;
                if (bytesPerFrame == 4) {
                    nChannels = 1;
                    nBytesPerSample = bytesPerFrame;
                } else if (bytesPerFrame == 2) {
                    nChannels = 1;
                    nBytesPerSample = 2;
                }
                
                uint32_t sampleRate = 48000;
                liveRVC_processRecordedData(firstBuf->mData, inNumberFrames, nBytesPerSample, nChannels, sampleRate);
                
                // Çoklu kanal sızıntı koruması
                if (ioData->mNumberBuffers > 1) {
                    for (UInt32 i = 1; i < ioData->mNumberBuffers; i++) {
                        AudioBuffer *otherBuf = &ioData->mBuffers[i];
                        if (otherBuf->mData && otherBuf->mDataByteSize == firstBuf->mDataByteSize) {
                            memcpy(otherBuf->mData, firstBuf->mData, firstBuf->mDataByteSize);
                        }
                    }
                }
            }
        }
    }
    return noErr;
}

static OSStatus (*orig_AudioOutputUnitStart)(AudioUnit inUnit);
static OSStatus hook_AudioOutputUnitStart(AudioUnit inUnit) {
    AudioComponentDescription desc;
    if (AudioComponentGetDescription(AudioComponentInstanceGetComponent(inUnit), &desc) == noErr) {
        if (desc.componentSubType == kAudioUnitSubType_VoiceProcessingIO || desc.componentSubType == kAudioUnitSubType_RemoteIO) {
            live_log(@"🎯 AudioOutputUnitStart (Mikrofon) çağrıldı! RenderNotify ekleniyor...");
            AudioUnitRemoveRenderNotify(inUnit, myRenderNotifyCallback, inUnit);
            AudioUnitAddRenderNotify(inUnit, myRenderNotifyCallback, inUnit);
        }
    }
    return orig_AudioOutputUnitStart(inUnit);
}

static OSStatus (*orig_AudioComponentInstanceNew_fh)(AudioComponent inComponent, AudioComponentInstance *outInstance);
static OSStatus hook_AudioComponentInstanceNew_fh(AudioComponent inComponent, AudioComponentInstance *outInstance) {
    return orig_AudioComponentInstanceNew_fh(inComponent, outInstance);
}

static OSStatus (*orig_AudioUnitInitialize_fh)(AudioUnit inUnit);
static OSStatus hook_AudioUnitInitialize_fh(AudioUnit inUnit) {
    return orig_AudioUnitInitialize_fh(inUnit);
}

static OSStatus (*orig_AudioUnitSetProperty_fh)(AudioUnit inUnit, AudioUnitPropertyID inID, AudioUnitScope inScope, AudioUnitElement inElement, const void * inData, UInt32 inDataSize);
static OSStatus hook_AudioUnitSetProperty_fh(AudioUnit inUnit, AudioUnitPropertyID inID, AudioUnitScope inScope, AudioUnitElement inElement, const void * inData, UInt32 inDataSize) {
    return orig_AudioUnitSetProperty_fh(inUnit, inID, inScope, inElement, inData, inDataSize);
}

static OSStatus (*orig_AudioQueueStart)(AudioQueueRef inAQ, const AudioTimeStamp *inStartTime);
static OSStatus hook_AudioQueueStart(AudioQueueRef inAQ, const AudioTimeStamp *inStartTime) {
    return orig_AudioQueueStart(inAQ, inStartTime);
}

static void hookLiveAudioVPIO(void) {
    static BOOL alreadyHooked = NO;
    if (alreadyHooked) return;
    
    struct rebinding rebindings[] = {
        {"AudioOutputUnitStart", (void *)hook_AudioOutputUnitStart, (void **)&orig_AudioOutputUnitStart},
        {"AudioComponentInstanceNew", (void *)hook_AudioComponentInstanceNew_fh, (void **)&orig_AudioComponentInstanceNew_fh},
        {"AudioUnitInitialize", (void *)hook_AudioUnitInitialize_fh, (void **)&orig_AudioUnitInitialize_fh},
        {"AudioUnitSetProperty", (void *)hook_AudioUnitSetProperty_fh, (void **)&orig_AudioUnitSetProperty_fh},
        {"AudioQueueStart", (void *)hook_AudioQueueStart, (void **)&orig_AudioQueueStart},
    };
    
    rebind_symbols(rebindings, 5);
    live_log(@"✅ Fishhook CoreAudio Kancaları başarıyla kuruldu!");
    alreadyHooked = YES;
}

#pragma mark - AVAudioSession Hoparlör & Mikrofon Yönlendirme Kancaları

%hook AVAudioSession

- (BOOL)overrideOutputAudioPort:(AVAudioSessionPortOverride)portOverride error:(NSError **)outError {
    BOOL forceHeadphone = [[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_RVC_FORCE_HEADPHONE"];
    if (forceHeadphone && portOverride == AVAudioSessionPortOverrideSpeaker) {
        live_log(@"Tweak engelledi: Ses hoparlöre verilmek istendi, kulaklığa zorlanıyor.");
        return %orig(AVAudioSessionPortOverrideNone, outError);
    }
    return %orig;
}

- (BOOL)setCategory:(AVAudioSessionCategory)category mode:(AVAudioSessionMode)mode options:(AVAudioSessionCategoryOptions)options error:(NSError **)outError {
    BOOL forceHeadphone = [[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_RVC_FORCE_HEADPHONE"];
    if (forceHeadphone) {
        if (options & AVAudioSessionCategoryOptionDefaultToSpeaker) {
            options &= ~AVAudioSessionCategoryOptionDefaultToSpeaker;
            live_log(@"DefaultToSpeaker seçeneği engellendi.");
        }
    }

    // EKRAN KAYDI FIX: Canlı yayın ve aramalarda karşı tarafın sesinin (remote audio)
    // iOS yerleşik Ekran Kaydedici (Screen Recording) tarafından kaydedilebilmesi için
    // MixWithOthers seçeneğini zorla ekliyoruz.
    options |= AVAudioSessionCategoryOptionMixWithOthers;

    BOOL result = %orig(category, mode, options, outError);
    
    BOOL forceMic = [[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_RVC_FORCE_MIC"];
    if (forceMic && result) {
        AVAudioSession *session = [AVAudioSession sharedInstance];
        for (AVAudioSessionPortDescription *port in session.availableInputs) {
            if ([port.portType isEqualToString:AVAudioSessionPortBuiltInMic]) {
                [session setPreferredInput:port error:nil];
                live_log(@"Mikrofon telefonun kendi ana mikrofonuna zorlandı.");
                break;
            }
        }
    }
    return result;
}

- (BOOL)setPreferredInput:(AVAudioSessionPortDescription *)inPort error:(NSError **)outError {
    BOOL forceMic = [[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_RVC_FORCE_MIC"];
    if (forceMic && inPort) {
        if (![inPort.portType isEqualToString:AVAudioSessionPortBuiltInMic]) {
            live_log(@"Uygulama %@ seçmek istedi, telefon mikrofonu korunacak.", inPort.portType);
            AVAudioSession *session = [AVAudioSession sharedInstance];
            for (AVAudioSessionPortDescription *port in session.availableInputs) {
                if ([port.portType isEqualToString:AVAudioSessionPortBuiltInMic]) {
                    return %orig(port, outError);
                }
            }
        }
    }
    return %orig(inPort, outError);
}

%end

#pragma mark - Başlatıcı Yapıcı (%ctor)

%ctor {
    %init;
    @autoreleasepool {
        hookLiveAudioVPIO();
        
        if ([[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_LiveRVC_Enabled"]) {
            isLiveRVCEnabled = YES;
            live_log(@"🔴 Kayıtlı Canlı RVC aktif! Sunucuya bağlanılıyor...");
            liveRVC_connectWebSocket();
        }
        
        [[NSNotificationCenter defaultCenter] addObserverForName:AVAudioSessionRouteChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification * _Nonnull note) {
            BOOL forceMic = [[NSUserDefaults standardUserDefaults] boolForKey:@"C2M_RVC_FORCE_MIC"];
            if (forceMic) {
                AVAudioSession *session = [AVAudioSession sharedInstance];
                for (AVAudioSessionPortDescription *port in session.availableInputs) {
                    if ([port.portType isEqualToString:AVAudioSessionPortBuiltInMic]) {
                        [session setPreferredInput:port error:nil];
                        break;
                    }
                }
            }
        }];
    }
}
