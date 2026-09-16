// FakeCameraManager.h
// [InstaPlus] Canlı Yayında Sahte Kamera - Hazır Video Oynatma
// Kameradan gelen video frame'lerini yakalayıp,
// yerine önceden seçilmiş bir videodan frame enjekte eder.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>

@interface FakeCameraManager : NSObject

@property (nonatomic, assign) BOOL isEnabled;
@property (nonatomic, strong) NSURL *videoURL;
@property (nonatomic, assign) BOOL isPlaying;

+ (instancetype)shared;

/// Kullanıcının fotoğraf galerisinden video seçmesini sağlar
- (void)pickVideoFromGalleryWithPresenter:(UIViewController *)presenter;

/// Doğrudan bir video URL'si ile başlat
- (void)startWithVideoURL:(NSURL *)url;

/// Video oynatmayı durdur ve kameraya geri dön
- (void)stop;

/// Mevcut video frame'ini CVPixelBuffer olarak döndürür (WebRTC enjeksiyonu için)
- (CVPixelBufferRef)currentPixelBuffer;

/// Mevcut video frame'ini CMSampleBuffer olarak döndürür (AVCaptureSession enjeksiyonu için)
- (CMSampleBufferRef)currentSampleBuffer;

/// CoreAudio için sahte ses tamponunu doldurur (Silent Audio Injection)
- (void)fillAudioBuffer:(void *)buffer length:(NSUInteger)length;

/// Açma / Kapama
- (void)toggle:(BOOL)enable;

@end
