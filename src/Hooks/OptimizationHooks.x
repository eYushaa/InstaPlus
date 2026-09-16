#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreLocation/CoreLocation.h>
#import <objc/runtime.h>

// Helper to read optimization toggle with default fallback
static inline BOOL isOptEnabled(NSString *key, BOOL defaultVal) {
    id val = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if (val != nil) {
        return [val boolValue];
    }
    return defaultVal;
}


// Helper for OLED True Black: Detect dark gray theme colors (#121212, #1a1a1a, #262626, etc.)
static inline BOOL isDarkGrayCGColor(CGColorRef cgColor) {
    if (!cgColor) return NO;
    size_t numComponents = CGColorGetNumberOfComponents(cgColor);
    const CGFloat *components = CGColorGetComponents(cgColor);
    if (!components) return NO;
    
    // Monochrome / Grayscale: [white, alpha]
    if (numComponents == 2) {
        CGFloat white = components[0];
        CGFloat alpha = components[1];
        if (alpha >= 0.65 && white > 0.005 && white <= 0.28) {
            return YES;
        }
    }
    // RGBA: [red, green, blue, alpha]
    else if (numComponents >= 4) {
        CGFloat r = components[0];
        CGFloat g = components[1];
        CGFloat b = components[2];
        CGFloat a = components[3];
        if (a >= 0.65 && (r > 0.005 || g > 0.005 || b > 0.005)) {
            if (r <= 0.28 && g <= 0.28 && b <= 0.28) {
                if (fabs(r - g) <= 0.07 && fabs(g - b) <= 0.07 && fabs(r - b) <= 0.07) {
                    return YES;
                }
            }
        }
    }
    return NO;
}

static inline BOOL isDarkGrayColor(UIColor *color) {
    if (!color) return NO;
    return isDarkGrayCGColor(color.CGColor);
}

// Forward definition for iOS 15+ ProMotion API
typedef struct {
    float minimum;
    float maximum;
    float preferred;
} CAFrameRateRange;

@interface CADisplayLink (InstaPlusProMotion)
- (void)setPreferredFrameRateRange:(CAFrameRateRange)range;
@end

@interface IGSundialVideoPlaybackView : UIView
- (void)play;
- (void)pause;
- (void)prepareAndPlay;
- (void)autoAdvanceToNextReel;
@end

@interface IGFeedVideoCell : UICollectionViewCell
- (void)play;
- (void)pause;
@end

@interface FNFPlayer : NSObject
- (void)play;
- (void)setRate:(float)rate;
@end

@interface FNFAVPlayer : NSObject
- (void)play;
- (void)setRate:(float)rate;
@end

@interface IGFNFVideoPlayer : NSObject
- (void)play;
- (void)setRate:(float)rate;
@end

// =============================================================================
// 1. PROMOTION / 60 FPS CAP (opt_limit_60fps)
// =============================================================================
%hook CADisplayLink

- (void)setPreferredFramesPerSecond:(NSInteger)fps {
    if (isOptEnabled(@"opt_limit_60fps", YES)) {
        if (fps > 60) {
            fps = 60;
        }
    }
    %orig(fps);
}

- (void)setPreferredFrameRateRange:(CAFrameRateRange)range {
    if (isOptEnabled(@"opt_limit_60fps", YES)) {
        // Minimum veya preferred değerlerin maximum'dan büyük kalması CoreAnimation'da
        // NSInvalidArgumentException fırlatıp uygulamanın çökmesine neden olur.
        // Bu yüzden tüm alanları 60 FPS sınırına çekip tutarlılık sağlıyoruz:
        if (range.maximum > 60.0f) {
            range.maximum = 60.0f;
        }
        if (range.minimum > 60.0f) {
            range.minimum = 60.0f;
        }
        if (range.preferred > 60.0f) {
            range.preferred = 60.0f;
        }
        if (range.minimum > range.maximum) {
            range.minimum = range.maximum;
        }
        if (range.preferred > range.maximum) {
            range.preferred = range.maximum;
        }
    }
    @try {
        %orig(range);
    } @catch (NSException *e) {
        // Çökme riskini tamamen sıfırla
    }
}

%end

// =============================================================================
// 2. OLED TRUE BLACK (#000000) (opt_oled_true_black)
// =============================================================================

// Instagram gönderileri (postlar), feed kartları, header'lar ve tüm container'lar
%hook UIView

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

// Meta ComponentKit ve özel grafik katmanları
%hook CALayer

- (void)setBackgroundColor:(CGColorRef)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayCGColor(color)) {
        static CGColorRef pureBlack = NULL;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            pureBlack = CGColorRetain([UIColor blackColor].CGColor);
        });
        %orig(pureBlack);
        return;
    }
    %orig;
}

%end

%hook UICollectionView

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

%hook UITableView

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

%hook UICollectionViewCell

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

%hook UITableViewCell

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

%hook UIWindow

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

// iOS Sistem Koyu Tema Renkleri
%hook UIColor

+ (UIColor *)systemBackgroundColor {
    if (isOptEnabled(@"opt_oled_true_black", YES)) {
        return [UIColor blackColor];
    }
    return %orig;
}

+ (UIColor *)secondarySystemBackgroundColor {
    if (isOptEnabled(@"opt_oled_true_black", YES)) {
        return [UIColor blackColor];
    }
    return %orig;
}

+ (UIColor *)tertiarySystemBackgroundColor {
    if (isOptEnabled(@"opt_oled_true_black", YES)) {
        return [UIColor blackColor];
    }
    return %orig;
}

+ (UIColor *)systemGroupedBackgroundColor {
    if (isOptEnabled(@"opt_oled_true_black", YES)) {
        return [UIColor blackColor];
    }
    return %orig;
}

+ (UIColor *)secondarySystemGroupedBackgroundColor {
    if (isOptEnabled(@"opt_oled_true_black", YES)) {
        return [UIColor blackColor];
    }
    return %orig;
}

%end

// Bar görünümleri (Navigation Bar, Tab Bar)
%hook UIBarAppearance

- (void)setBackgroundColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

%hook UINavigationBar

- (void)setBarTintColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

%hook UITabBar

- (void)setBarTintColor:(UIColor *)color {
    if (isOptEnabled(@"opt_oled_true_black", YES) && isDarkGrayColor(color)) {
        %orig([UIColor blackColor]);
        return;
    }
    %orig;
}

%end

// =============================================================================
// 3. GPS / LOCATION SERVICES BLOCKER (opt_block_location)
// =============================================================================
%hook CLLocationManager

- (void)startUpdatingLocation {
    if (isOptEnabled(@"opt_block_location", YES)) {
        return;
    }
    %orig;
}

- (void)startMonitoringSignificantLocationChanges {
    if (isOptEnabled(@"opt_block_location", YES)) {
        return;
    }
    %orig;
}

- (void)requestLocation {
    if (isOptEnabled(@"opt_block_location", YES)) {
        return;
    }
    %orig;
}

%end

// =============================================================================
// 4. CAMERA QUICK-SLEEP (opt_camera_quick_sleep)
// =============================================================================
static NSHashTable *trackedCameraSessions = nil;

%hook AVCaptureSession

- (instancetype)init {
    self = %orig;
    if (self) {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            trackedCameraSessions = [NSHashTable weakObjectsHashTable];
            
            // Background notification -> stop all running capture sessions immediately
            [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification
                                                              object:nil
                                                               queue:[NSOperationQueue mainQueue]
                                                          usingBlock:^(NSNotification * _Nonnull note) {
                if (isOptEnabled(@"opt_camera_quick_sleep", YES)) {
                    for (AVCaptureSession *session in trackedCameraSessions) {
                        if ([session isRunning]) {
                            [session stopRunning];
                        }
                    }
                }
            }];
            
            // Custom Quick-Sleep notification
            [[NSNotificationCenter defaultCenter] addObserverForName:@"InstaPlusCameraSleepNotification"
                                                              object:nil
                                                               queue:[NSOperationQueue mainQueue]
                                                          usingBlock:^(NSNotification * _Nonnull note) {
                if (isOptEnabled(@"opt_camera_quick_sleep", YES)) {
                    for (AVCaptureSession *session in trackedCameraSessions) {
                        if ([session isRunning]) {
                            [session stopRunning];
                        }
                    }
                }
            }];
        });
        
        [trackedCameraSessions addObject:self];
    }
    return self;
}

%end

%hook UIViewController

- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    if (isOptEnabled(@"opt_camera_quick_sleep", YES)) {
        NSString *vcClass = NSStringFromClass([self class]);
        if ([vcClass containsString:@"Camera"] || 
            [vcClass containsString:@"Capture"] || 
            [vcClass containsString:@"QuickCam"] ||
            [vcClass containsString:@"StoryCreation"] ||
            [vcClass containsString:@"Instant"]) {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"InstaPlusCameraSleepNotification" object:nil];
        }
    }
}

%end

// =============================================================================
// 5. BACKGROUND TASK BLOCKER (opt_block_background_tasks)
// =============================================================================
%hook UIApplication

- (UIBackgroundTaskIdentifier)beginBackgroundTaskWithName:(NSString *)taskName expirationHandler:(void (^)(void))handler {
    if (isOptEnabled(@"opt_block_background_tasks", YES)) {
        if (handler) {
            dispatch_async(dispatch_get_main_queue(), handler);
        }
        return UIBackgroundTaskInvalid;
    }
    return %orig;
}

- (UIBackgroundTaskIdentifier)beginBackgroundTaskWithExpirationHandler:(void (^)(void))handler {
    if (isOptEnabled(@"opt_block_background_tasks", YES)) {
        if (handler) {
            dispatch_async(dispatch_get_main_queue(), handler);
        }
        return UIBackgroundTaskInvalid;
    }
    return %orig;
}

%end

// =============================================================================
// 6. VIDEO & FEED PRELOAD BLOCKER (opt_disable_preload)
// =============================================================================
%hook IGVideoPreloadManager

- (void)preloadVideoForPlaybackCoordinator:(id)arg1 {
    if (isOptEnabled(@"opt_disable_preload", YES)) {
        return;
    }
    %orig;
}

- (void)preloadVideoWithConfig:(id)arg1 {
    if (isOptEnabled(@"opt_disable_preload", YES)) {
        return;
    }
    %orig;
}

%end

%hook IGPrefetchManager

- (void)prefetchFeedMedia:(id)arg1 {
    if (isOptEnabled(@"opt_disable_preload", YES)) {
        return;
    }
    %orig;
}

- (void)prefetchMediaForItems:(id)arg1 {
    if (isOptEnabled(@"opt_disable_preload", YES)) {
        return;
    }
    %orig;
}

%end

// =============================================================================
// 7. META TELEMETRY & ANALYTICS BLOCKER (opt_block_telemetry)
// =============================================================================
%hook IGAnalyticsLogger

- (void)logEvent:(id)event {
    if (isOptEnabled(@"opt_block_telemetry", YES)) {
        return;
    }
    %orig;
}

- (void)uploadEvents {
    if (isOptEnabled(@"opt_block_telemetry", YES)) {
        return;
    }
    %orig;
}

- (void)processEvents {
    if (isOptEnabled(@"opt_block_telemetry", YES)) {
        return;
    }
    %orig;
}

%end

%hook FBAnalytics

- (void)logEvent:(id)event {
    if (isOptEnabled(@"opt_block_telemetry", YES)) {
        return;
    }
    %orig;
}

%end

// =============================================================================
// 8. SHIMMER & HEAVY UI ANIMATIONS BLOCKER (opt_disable_shimmer)
// =============================================================================
%hook FBShimmeringView

- (void)setShimmering:(BOOL)shimmering {
    if (isOptEnabled(@"opt_disable_shimmer", YES)) {
        %orig(NO);
        return;
    }
    %orig;
}

- (BOOL)isShimmering {
    if (isOptEnabled(@"opt_disable_shimmer", YES)) {
        return NO;
    }
    return %orig;
}

%end

// =============================================================================
// 9. HAPTICS (TAPTIC ENGINE) DISABLER (opt_disable_haptics)
// =============================================================================
%hook UIImpactFeedbackGenerator

- (void)impactOccurred {
    if (isOptEnabled(@"opt_disable_haptics", NO)) {
        return;
    }
    %orig;
}

- (void)impactOccurredWithIntensity:(CGFloat)intensity {
    if (isOptEnabled(@"opt_disable_haptics", NO)) {
        return;
    }
    %orig;
}

%end

%hook UISelectionFeedbackGenerator

- (void)selectionChanged {
    if (isOptEnabled(@"opt_disable_haptics", NO)) {
        return;
    }
    %orig;
}

%end

%hook UINotificationFeedbackGenerator

- (void)notificationOccurred:(UINotificationFeedbackType)notificationType {
    if (isOptEnabled(@"opt_disable_haptics", NO)) {
        return;
    }
    %orig;
}

%end


// =============================================================================
// 12. AGGRESSIVE RAM & CACHE PURGE (opt_aggressive_memory_purge)
// =============================================================================
static void performAggressiveMemoryPurge(void) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        // 1. URLCache bellek önbelleğini boşalt
        [[NSURLCache sharedURLCache] removeAllCachedResponses];
        
        // 2. PINMemoryCache varsa temizle
        Class pinClass = NSClassFromString(@"PINMemoryCache");
        if (pinClass && [pinClass respondsToSelector:@selector(sharedCache)]) {
            id shared = [pinClass performSelector:@selector(sharedCache)];
            if ([shared respondsToSelector:@selector(removeAllObjects)]) {
                [shared performSelector:@selector(removeAllObjects)];
            }
        }
        
        dispatch_async(dispatch_get_main_queue(), ^{
            // 3. Sistem seviyesinde bellek uyarısı tetikleyerek Meta'nın RAM'deki gereksiz decode edilmiş görsellerini boşaltmasını sağla
            [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidReceiveMemoryWarningNotification
                                                                object:[UIApplication sharedApplication]];
        });
    });
}

%hook UITabBarController

- (void)setSelectedViewController:(UIViewController *)selectedViewController {
    %orig;
    if (isOptEnabled(@"opt_aggressive_memory_purge", YES)) {
        static NSTimeInterval lastPurgeTime = 0;
        NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
        if (now - lastPurgeTime > 4.0) {
            lastPurgeTime = now;
            performAggressiveMemoryPurge();
        }
    }
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    %orig;
    if (isOptEnabled(@"opt_aggressive_memory_purge", YES)) {
        static NSTimeInterval lastPurgeTime = 0;
        NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
        if (now - lastPurgeTime > 4.0) {
            lastPurgeTime = now;
            performAggressiveMemoryPurge();
        }
    }
}

%end


