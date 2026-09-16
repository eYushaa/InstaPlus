// FakeCameraHooks.x
// [InstaPlus] Canlı Yayında Sahte Kamera - AVCaptureSession & WebRTC Hook'ları
//
// Bu dosya AVCaptureSession ve WebRTC video pipeline'ını yakalayıp
// kamera frame'lerini FakeCameraManager'dan gelen video frame'leriyle değiştirir.

#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <objc/runtime.h>
#import "FakeCameraManager.h"

static BOOL isFakeCameraEnabled = NO;

// ================================================================
// [InstaPlus] SAHTE KAMERA PROXY
// ================================================================

@interface InstaFakeCameraProxy : NSObject <AVCaptureVideoDataOutputSampleBufferDelegate>
@property (nonatomic, weak) id<AVCaptureVideoDataOutputSampleBufferDelegate> originalDelegate;
@end

@implementation InstaFakeCameraProxy

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    if ([[FakeCameraManager shared] isEnabled]) {
        if ([[FakeCameraManager shared] isPlaying]) {
            // Gerçek frame'i düşür, sahte frame'i al ve gönder
            CMSampleBufferRef fakeSample = [[FakeCameraManager shared] currentSampleBuffer];
            if (fakeSample) {
                if ([self.originalDelegate respondsToSelector:@selector(captureOutput:didOutputSampleBuffer:fromConnection:)]) {
                    [self.originalDelegate captureOutput:output didOutputSampleBuffer:fakeSample fromConnection:connection];
                }
                CFRelease(fakeSample);
            }
        }
        return; // Asla gerçek kamerayı sızdırma!
    }
    
    // Sahte kamera kapalıysa gerçek frame'i ilet
    if ([self.originalDelegate respondsToSelector:@selector(captureOutput:didOutputSampleBuffer:fromConnection:)]) {
        [self.originalDelegate captureOutput:output didOutputSampleBuffer:sampleBuffer fromConnection:connection];
    }
}

- (void)captureOutput:(AVCaptureOutput *)output didDropSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    if ([self.originalDelegate respondsToSelector:@selector(captureOutput:didDropSampleBuffer:fromConnection:)]) {
        [self.originalDelegate captureOutput:output didDropSampleBuffer:sampleBuffer fromConnection:connection];
    }
}

@end

#pragma mark - AVCaptureVideoDataOutput Delegate Hook

%hook AVCaptureVideoDataOutput

- (void)setSampleBufferDelegate:(id<AVCaptureVideoDataOutputSampleBufferDelegate>)delegate queue:(dispatch_queue_t)queue {
    if (delegate && ![delegate isKindOfClass:[InstaFakeCameraProxy class]]) {
        NSLog(@"[InstaPlus] [FakeCamera] AVCaptureVideoDataOutput delegate proxy arkasına alınıyor.");
        
        InstaFakeCameraProxy *proxy = [[InstaFakeCameraProxy alloc] init];
        proxy.originalDelegate = delegate;
        
        // Proxy'i hafızada tutmak için output'a bağla
        objc_setAssociatedObject(self, @selector(setSampleBufferDelegate:queue:), proxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        
        %orig(proxy, queue);
        return;
    }
    %orig;
}

%end

#pragma mark - WebRTC (Voximplant) Direct Hook

%hook VIRTCCameraVideoCapturer

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    if ([[FakeCameraManager shared] isEnabled]) {
        if ([[FakeCameraManager shared] isPlaying]) {
            CMSampleBufferRef fakeSample = [[FakeCameraManager shared] currentSampleBuffer];
            if (fakeSample) {
                %orig(output, fakeSample, connection);
                CFRelease(fakeSample);
            }
        }
        return; // Asla gerçek kamerayı sızdırma!
    }
    %orig;
}

%end

%hook RTCCameraVideoCapturer

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    if ([[FakeCameraManager shared] isEnabled]) {
        if ([[FakeCameraManager shared] isPlaying]) {
            CMSampleBufferRef fakeSample = [[FakeCameraManager shared] currentSampleBuffer];
            if (fakeSample) {
                %orig(output, fakeSample, connection);
                CFRelease(fakeSample);
            }
        }
        return; // Asla gerçek kamerayı sızdırma!
    }
    %orig;
}

%end

#pragma mark - AVCaptureVideoPreviewLayer Hook (Gizlilik Koruması)
%hook AVCaptureVideoPreviewLayer
- (void)setSession:(AVCaptureSession *)session {
    %orig;
    if ([[FakeCameraManager shared] isEnabled]) {
        // iOS, hidden=YES veya opacity=0 olan katmanlarda kamerayı güç tasarrufu için durdurur.
        // Bu yüzden gizlemek yerine üzerini simsiyah bir katmanla örtüyoruz.
        CALayer *blackLayer = [CALayer layer];
        blackLayer.backgroundColor = [UIColor blackColor].CGColor;
        blackLayer.frame = CGRectMake(-1000, -1000, 10000, 10000);
        blackLayer.zPosition = 9999;
        [self addSublayer:blackLayer];
    }
}
%end

#pragma mark - RTCVideoFrame Hook (Yönlendirme / Zoom Düzeltmesi)
%hook VIRTCVideoFrame
- (instancetype)initWithBuffer:(id)buffer rotation:(NSInteger)rotation timeStampNs:(int64_t)timeStampNs {
    if ([[FakeCameraManager shared] isEnabled]) {
        return %orig(buffer, 0, timeStampNs); // Rotasyonu 0'a zorla
    }
    return %orig;
}
%end

%hook RTCVideoFrame
- (instancetype)initWithBuffer:(id)buffer rotation:(NSInteger)rotation timeStampNs:(int64_t)timeStampNs {
    if ([[FakeCameraManager shared] isEnabled]) {
        return %orig(buffer, 0, timeStampNs); // Rotasyonu 0'a zorla
    }
    return %orig;
}
%end

#pragma mark - AVCaptureDevice Hook (Loglama)

%hook AVCaptureDevice

+ (AVCaptureDevice *)defaultDeviceWithMediaType:(AVMediaType)mediaType {
    if ([[FakeCameraManager shared] isEnabled] && [mediaType isEqualToString:AVMediaTypeVideo]) {
        NSLog(@"[InstaPlus] [FakeCamera] 📷 Kamera istendi ama sahte kamera aktif! Proxy frame beslenecek.");
    }
    return %orig;
}

%end

#pragma mark - Toggle Fonksiyonları (ModMenuUI ve diğer dosyalardan çağrılır)

void fakeCamera_toggle(BOOL enable) {
    isFakeCameraEnabled = enable;
    [[FakeCameraManager shared] toggle:enable];
}

void fakeCamera_pickVideo(UIViewController *presenter) {
    [[FakeCameraManager shared] pickVideoFromGalleryWithPresenter:presenter];
}

BOOL fakeCamera_isEnabled(void) {
    return [[FakeCameraManager shared] isEnabled];
}

BOOL fakeCamera_hasVideo(void) {
    return [[FakeCameraManager shared] videoURL] != nil;
}
