// FakeCameraManager.m
// [InstaPlus] Canlı Yayında Sahte Kamera - Hazır Video Oynatma
//
// Bu modül, canlı yayın sırasında kameradan gelen görüntüleri
// önceden seçilmiş bir video dosyasından okunan karelerle değiştirir.
// Video sonsuz döngüde (loop) oynar ve kare kare CVPixelBuffer üretir.

#import "FakeCameraManager.h"
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>

@interface FakeCameraManager () <UIImagePickerControllerDelegate, UINavigationControllerDelegate>

@property (nonatomic, strong) AVAssetReader *assetReader;
@property (nonatomic, strong) AVAssetReaderTrackOutput *trackOutput;
@property (nonatomic, strong) AVAsset *videoAsset;
@property (nonatomic, strong) NSLock *frameLock;
@property (nonatomic, assign) CVPixelBufferRef latestPixelBuffer;
@property (nonatomic, strong) dispatch_queue_t decoderQueue;
@property (nonatomic, assign) BOOL decoderRunning;
@property (nonatomic, assign) Float64 videoFPS;
@property (nonatomic, strong) AVAssetReaderTrackOutput *audioTrackOutput;
@property (nonatomic, strong) NSMutableData *audioBuffer;
@property (nonatomic, strong) NSLock *audioBufferLock;

@end

@implementation FakeCameraManager

+ (instancetype)shared {
    static FakeCameraManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[FakeCameraManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _isEnabled = NO;
        _isPlaying = NO;
        _frameLock = [[NSLock alloc] init];
        _audioBufferLock = [[NSLock alloc] init];
        _audioBuffer = [[NSMutableData alloc] init];
        _decoderQueue = dispatch_queue_create("com.instaplus.fakecamera.decoder", DISPATCH_QUEUE_SERIAL);
        _videoFPS = 30.0;
        
        // Kayıtlı video yolunu yükle
        NSString *savedPath = [[NSUserDefaults standardUserDefaults] stringForKey:@"InstaPlus_FakeCamera_VideoPath"];
        if (savedPath && [[NSFileManager defaultManager] fileExistsAtPath:savedPath]) {
            _videoURL = [NSURL fileURLWithPath:savedPath];
        }
        
        _isEnabled = [[NSUserDefaults standardUserDefaults] boolForKey:@"InstaPlus_FakeCamera_Enabled"];
    }
    return self;
}

#pragma mark - Video Seçici (Gallery Picker)

- (void)pickVideoFromGalleryWithPresenter:(UIViewController *)presenter {
    UIImagePickerController *picker = [[UIImagePickerController alloc] init];
    picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    picker.mediaTypes = @[@"public.movie"];
    picker.delegate = self;
    picker.allowsEditing = NO;
    [presenter presentViewController:picker animated:YES completion:nil];
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey,id> *)info {
    [picker dismissViewControllerAnimated:YES completion:nil];
    
    NSURL *videoURL = info[UIImagePickerControllerMediaURL];
    if (!videoURL) {
        NSLog(@"[InstaPlus] [FakeCamera] Video seçilemedi!");
        return;
    }
    
    // Videoyu uygulamanın Documents dizinine kopyala (kalıcı erişim için)
    NSString *docsDir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    NSString *destPath = [docsDir stringByAppendingPathComponent:@"fakecamera_video.mp4"];
    
    NSError *error = nil;
    [[NSFileManager defaultManager] removeItemAtPath:destPath error:nil]; // Eskisi varsa sil
    [[NSFileManager defaultManager] copyItemAtURL:videoURL toURL:[NSURL fileURLWithPath:destPath] error:&error];
    
    if (error) {
        NSLog(@"[InstaPlus] [FakeCamera] Video kopyalama hatası: %@", error);
        return;
    }
    
    self.videoURL = [NSURL fileURLWithPath:destPath];
    [[NSUserDefaults standardUserDefaults] setObject:destPath forKey:@"InstaPlus_FakeCamera_VideoPath"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[InstaPlus] [FakeCamera] Video seçildi ve kaydedildi: %@", destPath);
    
    // Eğer zaten aktifse, yeni videoyla yeniden başlat
    if (self.isEnabled) {
        [self stop];
        [self startWithVideoURL:self.videoURL];
    }
    
    // Bildirim toast
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = nil;
        for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
            if (w.isKeyWindow) { keyWindow = w; break; }
        }
        if (keyWindow) {
            UILabel *toast = [[UILabel alloc] init];
            toast.text = @"✅ Video seçildi!";
            toast.textColor = [UIColor whiteColor];
            toast.backgroundColor = [UIColor colorWithRed:0.2 green:0.8 blue:0.2 alpha:0.9];
            toast.textAlignment = NSTextAlignmentCenter;
            toast.font = [UIFont boldSystemFontOfSize:14];
            toast.layer.cornerRadius = 12;
            toast.clipsToBounds = YES;
            toast.frame = CGRectMake(keyWindow.bounds.size.width / 2 - 100, keyWindow.bounds.size.height - 120, 200, 40);
            toast.alpha = 0;
            [keyWindow addSubview:toast];
            [UIView animateWithDuration:0.3 animations:^{ toast.alpha = 1.0; } completion:^(BOOL finished) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [UIView animateWithDuration:0.3 animations:^{ toast.alpha = 0; } completion:^(BOOL finished) {
                        [toast removeFromSuperview];
                    }];
                });
            }];
        }
    });
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Video Decoder Başlatma / Durdurma

- (void)startWithVideoURL:(NSURL *)url {
    if (!url) return;
    self.videoURL = url;
    self.isPlaying = YES;
    
    NSLog(@"[InstaPlus] [FakeCamera] Video oynatma başlatılıyor: %@", url.lastPathComponent);
    
    [self.audioBufferLock lock];
    [self.audioBuffer setLength:0];
    [self.audioBufferLock unlock];
    
    dispatch_async(self.decoderQueue, ^{
        self.decoderRunning = YES;
        [self _decoderLoop];
    });
}

- (void)stop {
    NSLog(@"[InstaPlus] [FakeCamera] Video oynatma durduruluyor.");
    self.decoderRunning = NO;
    self.isPlaying = NO;
    
    [self.audioBufferLock lock];
    [self.audioBuffer setLength:0];
    [self.audioBufferLock unlock];
    
    [self.frameLock lock];
    if (self.latestPixelBuffer) {
        CVPixelBufferRelease(self.latestPixelBuffer);
        self.latestPixelBuffer = NULL;
    }
    [self.frameLock unlock];
    
    self.assetReader = nil;
    self.trackOutput = nil;
}

- (void)toggle:(BOOL)enable {
    self.isEnabled = enable;
    [[NSUserDefaults standardUserDefaults] setBool:enable forKey:@"InstaPlus_FakeCamera_Enabled"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    if (enable) {
        NSLog(@"[InstaPlus] [FakeCamera] 🎬 Sahte Kamera AKTİF EDİLDİ");
        if (self.videoURL) {
            [self startWithVideoURL:self.videoURL];
        } else {
            NSLog(@"[InstaPlus] [FakeCamera] ⚠️ Video seçilmemiş! Lütfen önce bir video seçin.");
        }
    } else {
        NSLog(@"[InstaPlus] [FakeCamera] ⬛ Sahte Kamera KAPATILDI");
        [self stop];
    }
}

#pragma mark - Dahili Decoder Döngüsü

- (void)_decoderLoop {
    while (self.decoderRunning) {
        @autoreleasepool {
            if (![self _setupAssetReader]) {
                NSLog(@"[InstaPlus] [FakeCamera] AssetReader başlatılamadı, 1 saniye sonra tekrar deniyor...");
                [NSThread sleepForTimeInterval:1.0];
                continue;
            }
            
            while (self.decoderRunning && self.assetReader.status == AVAssetReaderStatusReading) {
                
                // --- Ses Oku ---
                if (self.audioTrackOutput) {
                    BOOL needAudio = NO;
                    [self.audioBufferLock lock];
                    if (self.audioBuffer.length < 96000) {
                        needAudio = YES;
                    }
                    [self.audioBufferLock unlock];
                    
                    if (needAudio) {
                        CMSampleBufferRef audioSample = [self.audioTrackOutput copyNextSampleBuffer];
                        if (audioSample) {
                            CMBlockBufferRef blockBuffer = CMSampleBufferGetDataBuffer(audioSample);
                            if (blockBuffer) {
                                size_t length = CMBlockBufferGetDataLength(blockBuffer);
                                void *data = malloc(length);
                                CMBlockBufferCopyDataBytes(blockBuffer, 0, length, data);
                                
                                [self.audioBufferLock lock];
                                [self.audioBuffer appendBytes:data length:length];
                                [self.audioBufferLock unlock];
                                
                                free(data);
                            }
                            CFRelease(audioSample);
                        }
                    }
                }
                
                // --- Video Oku ---
                CMSampleBufferRef sampleBuffer = [self.trackOutput copyNextSampleBuffer];
                if (!sampleBuffer) {
                    break;
                }
                
                CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
                if (pixelBuffer) {
                    CVPixelBufferRetain(pixelBuffer);
                    
                    [self.frameLock lock];
                    if (self.latestPixelBuffer) {
                        CVPixelBufferRelease(self.latestPixelBuffer);
                    }
                    self.latestPixelBuffer = pixelBuffer;
                    [self.frameLock unlock];
                }
                
                CFRelease(sampleBuffer);
                [NSThread sleepForTimeInterval:1.0 / self.videoFPS];
            }
            
            self.assetReader = nil;
            self.trackOutput = nil;
            self.audioTrackOutput = nil;
            
            if (self.decoderRunning) {
                NSLog(@"[InstaPlus] [FakeCamera] 🔄 Video sona erdi, başa sarılıyor (loop)...");
            }
        }
    }
}

- (BOOL)_setupAssetReader {
    if (!self.videoURL) return NO;
    
    self.videoAsset = [AVAsset assetWithURL:self.videoURL];
    NSArray *videoTracks = [self.videoAsset tracksWithMediaType:AVMediaTypeVideo];
    if (videoTracks.count == 0) {
        NSLog(@"[InstaPlus] [FakeCamera] Video dosyasında video track bulunamadı!");
        return NO;
    }
    
    AVAssetTrack *videoTrack = videoTracks.firstObject;
    
    self.videoFPS = videoTrack.nominalFrameRate;
    if (self.videoFPS <= 0) self.videoFPS = 30.0;
    
    // NV12 formatı — WebRTC ve yerel önizleme ile sorunsuz uyumlu
    NSDictionary *outputSettings = @{
        (NSString *)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange),
        (NSString *)kCVPixelBufferIOSurfacePropertiesKey: @{}
    };
    
    self.trackOutput = [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:videoTrack
                                                                 outputSettings:outputSettings];
    self.trackOutput.alwaysCopiesSampleData = NO;
    
    NSError *error = nil;
    self.assetReader = [AVAssetReader assetReaderWithAsset:self.videoAsset error:&error];
    if (error) {
        NSLog(@"[InstaPlus] [FakeCamera] AssetReader oluşturma hatası: %@", error);
        return NO;
    }
    
    if ([self.assetReader canAddOutput:self.trackOutput]) {
        [self.assetReader addOutput:self.trackOutput];
    } else {
        NSLog(@"[InstaPlus] [FakeCamera] TrackOutput eklenemedi!");
        return NO;
    }
    
    // Ses Kanalını Ekle
    NSArray *audioTracks = [self.videoAsset tracksWithMediaType:AVMediaTypeAudio];
    if (audioTracks.count > 0) {
        AVAssetTrack *audioTrack = audioTracks.firstObject;
        NSDictionary *audioSettings = @{
            AVFormatIDKey: @(kAudioFormatLinearPCM),
            AVLinearPCMIsFloatKey: @(NO),
            AVLinearPCMBitDepthKey: @(16),
            AVLinearPCMIsNonInterleaved: @(NO),
            AVSampleRateKey: @(48000.0),
            AVNumberOfChannelsKey: @(1)
        };
        self.audioTrackOutput = [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:audioTrack outputSettings:audioSettings];
        self.audioTrackOutput.alwaysCopiesSampleData = NO;
        if ([self.assetReader canAddOutput:self.audioTrackOutput]) {
            [self.assetReader addOutput:self.audioTrackOutput];
        }
    }
    
    if (![self.assetReader startReading]) {
        NSLog(@"[InstaPlus] [FakeCamera] AssetReader başlatılamadı: %@", self.assetReader.error);
        return NO;
    }
    
    NSLog(@"[InstaPlus] [FakeCamera] ✅ Video decoder başlatıldı (%.0f FPS, %@)", self.videoFPS, self.videoURL.lastPathComponent);
    return YES;
}


#pragma mark - Frame Erişimi (Hook'lar Tarafından Çağrılır)

- (CVPixelBufferRef)currentPixelBuffer {
    CVPixelBufferRef buffer = NULL;
    [self.frameLock lock];
    if (self.latestPixelBuffer) {
        buffer = self.latestPixelBuffer;
        CVPixelBufferRetain(buffer);
    }
    [self.frameLock unlock];
    return buffer; // Çağıran taraf release etmeli!
}

- (CMSampleBufferRef)currentSampleBuffer {
    CVPixelBufferRef pixelBuffer = [self currentPixelBuffer];
    if (!pixelBuffer) return NULL;
    
    CMVideoFormatDescriptionRef formatDesc = NULL;
    OSStatus status = CMVideoFormatDescriptionCreateForImageBuffer(kCFAllocatorDefault, pixelBuffer, &formatDesc);
    if (status != noErr || !formatDesc) {
        CVPixelBufferRelease(pixelBuffer);
        return NULL;
    }
    
    CMSampleTimingInfo timingInfo;
    timingInfo.duration = CMTimeMake(1, (int32_t)self.videoFPS);
    timingInfo.presentationTimeStamp = CMClockGetTime(CMClockGetHostTimeClock());
    timingInfo.decodeTimeStamp = kCMTimeInvalid;
    
    CMSampleBufferRef sampleBuffer = NULL;
    status = CMSampleBufferCreateForImageBuffer(kCFAllocatorDefault, pixelBuffer, YES, NULL, NULL, formatDesc, &timingInfo, &sampleBuffer);
    
    CFRelease(formatDesc);
    CVPixelBufferRelease(pixelBuffer);
    
    if (status != noErr) return NULL;
    return sampleBuffer; // Çağıran taraf CFRelease etmeli!
}

- (void)fillAudioBuffer:(void *)buffer length:(NSUInteger)length {
    if (!buffer || length == 0) return;
    
    [self.audioBufferLock lock];
    if (self.audioBuffer.length >= length) {
        // Yeterli ses verisi var, kopyala ve sil
        memcpy(buffer, self.audioBuffer.bytes, length);
        [self.audioBuffer replaceBytesInRange:NSMakeRange(0, length) withBytes:NULL length:0];
    } else {
        // Yeterli veri yoksa (buffer underrun), olanı kopyala, kalanını sessiz (sıfır) yap
        NSUInteger available = self.audioBuffer.length;
        if (available > 0) {
            memcpy(buffer, self.audioBuffer.bytes, available);
            memset((char *)buffer + available, 0, length - available);
            [self.audioBuffer setLength:0];
        } else {
            memset(buffer, 0, length);
        }
    }
    [self.audioBufferLock unlock];
}

@end
