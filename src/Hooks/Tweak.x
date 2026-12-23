#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/message.h>
#import "MediaExtractor.h"
#import "FloatingButtonManager.h"
#import "FloatingVoiceButtonManager.h"
#import "DMMediaOverlayManager.h"
#import "InstantsManager.h"
#import "InstaLocalization.h"

%hook UIWindow

- (void)makeKeyAndVisible {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[FloatingButtonManager sharedManager] attachToWindow:self];
        [[FloatingVoiceButtonManager sharedManager] attachToWindow:self];
    });
}

%end

%hook UIViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    
    NSString *vcClass = NSStringFromClass([self class]);
    NSString *title = self.title ? self.title : (self.navigationItem.title ? self.navigationItem.title : @"");
    
    // "It's time to update Instagram / Beta update expired" uyarısını otomatik kapat/engelle
    if ([vcClass containsString:@"Update"] || [vcClass containsString:@"ForceUpdate"] || [vcClass containsString:@"BetaExpiry"]) {
        [self dismissViewControllerAnimated:NO completion:nil];
        return;
    }
    
    // 1. Şipşak (New Instant) Kamera Ekranı Tespiti -> 🖼️ Galeriden Seç & Kırp Butonunu Göster
    BOOL isCameraVC = [vcClass containsString:@"Instant"] || 
                      [vcClass containsString:@"Camera"] || 
                      [vcClass containsString:@"QuickCam"] ||
                      [vcClass containsString:@"StoryCreation"] ||
                      [vcClass containsString:@"Capture"] ||
                      [vcClass containsString:@"VisualMessageDraft"] ||
                      [title.lowercaseString containsString:@"instant"];
                      
    if (isCameraVC) {
        [[InstantsManager sharedManager] showInstantPickerButton];
    } else {
        UIViewController *parent = self.parentViewController;
        BOOL parentIsCamera = NO;
        while (parent) {
            NSString *pClass = NSStringFromClass([parent class]);
            if ([pClass containsString:@"Camera"] || 
                [pClass containsString:@"Instant"] || 
                [pClass containsString:@"QuickCam"] || 
                [pClass containsString:@"StoryCreation"] || 
                [pClass containsString:@"Capture"] || 
                [pClass containsString:@"VisualMessageDraft"]) {
                parentIsCamera = YES;
                break;
            }
            parent = parent.parentViewController;
        }
        
        if (!parentIsCamera) {
            [[InstantsManager sharedManager] hideInstantPickerButton];
        }
    }
    
    // 2. DM Tek Gösterimlik Görsel/Video, Story, Post ve Reels Ekranlarında Kaydet İkonunu (📥) Göster
    if ([vcClass containsString:@"Direct"] || 
        [vcClass containsString:@"Visual"] || 
        [vcClass containsString:@"Story"] || 
        [vcClass containsString:@"Reel"] || 
        [vcClass containsString:@"Feed"] || 
        [vcClass containsString:@"Post"] || 
        [vcClass containsString:@"Viewer"] || 
        [vcClass containsString:@"Media"] ||
        [vcClass containsString:@"Photo"] ||
        [vcClass containsString:@"Video"]) {
        
        [[DMMediaOverlayManager sharedManager] showOverlayIfNeeded];
        
        // Otomatik kaydetme SADECE tek gösterimlik izleyici ekranında (VisualMessageViewer) çalışsın (Normal chat içinde çalışmasın!)
        if ([vcClass containsString:@"VisualMessageViewer"] || [vcClass containsString:@"DirectVisualMessageViewer"] || [vcClass containsString:@"VisualMessageViewController"]) {
            if ([[NSUserDefaults standardUserDefaults] boolForKey:@"auto_save_visual_messages"]) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (self.isViewLoaded && self.view.window && !self.presentedViewController &&
                        [[NSUserDefaults standardUserDefaults] boolForKey:@"auto_save_visual_messages"]) {
                        [[DMMediaOverlayManager sharedManager] saveCurrentActiveMediaWithToast:YES];
                    }
                });
            }
        }
    }
}

%end

// 3. Screenshot (Ekran Görüntüsü ve Ekran Kaydı) Bildirimi Engelleyici Hook'lar (SCInsta Anti-SS)
%hook UIApplication
- (void)userDidTakeScreenshotNotification:(NSNotification *)notification {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) {
        NSLog(@"[InstaPlus] Screenshot notification intercepted and blocked!");
        return;
    }
    %orig;
}
%end

%hook NSNotificationCenter
- (void)postNotificationName:(NSNotificationName)aName object:(id)anObject userInfo:(NSDictionary *)aUserInfo {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) {
        if ([aName isEqualToString:UIApplicationUserDidTakeScreenshotNotification] ||
            [aName containsString:@"Screenshot"] ||
            [aName containsString:@"ScreenCapture"]) {
            NSLog(@"[InstaPlus] Blocked screenshot notification post!");
            return;
        }
    }
    %orig;
}
%end

%hook IGStoryViewerContainerView
- (void)setShouldBlockScreenshot:(BOOL)arg1 viewModel:(id)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook _TtC34IGDirectVisualMessageViewerSession34IGDirectVisualMessageViewerSession
- (void)visualMessageViewerController:(id)controller didDetectScreenshotForVisualMessage:(id)message atIndex:(NSInteger)index {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook _TtC31IGDirectVisualMessageServiceKit34IGDirectVisualMessageReplayService
- (void)visualMessageViewerController:(id)controller didDetectScreenshotForVisualMessage:(id)message atIndex:(NSInteger)index {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook IGDirectVisualMessageViewerEventHandler
- (void)visualMessageViewerController:(id)controller didDetectScreenshotForVisualMessage:(id)message atIndex:(NSInteger)index {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook IGDirectVisualMessageScreenshotSafetyLogger
- (id)initWithUserSession:(id)arg1 entryPoint:(NSInteger)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) {
        NSLog(@"[InstaPlus] Disable visual message screenshot safety logger");
        return nil;
    }
    return %orig;
}
%end

%hook IGScreenshotObserver
- (id)initForController:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return nil;
    return %orig;
}
%end

%hook _TtC32IGStoryScreenshotObserverHandler32IGStoryScreenshotObserverHandler
- (void)screenshotObserverDidSeeScreenshotTaken:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
- (void)screenshotObserverDidSeeActiveScreenCapture:(id)arg1 event:(NSInteger)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook _TtC27IGDirectMediaViewerKitSwift33IGDirectMediaViewerViewController
- (void)screenshotObserverDidSeeScreenshotTaken:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
- (void)screenshotObserverDidSeeActiveScreenCapture:(id)arg1 event:(NSInteger)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook _TtC30IGStoryViewerScreenshotHandler30IGStoryViewerScreenshotHandler
- (void)screenshotObserverDidSeeScreenshotTaken:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
- (void)screenshotObserverDidSeeActiveScreenCapture:(id)arg1 event:(NSInteger)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook IGSundialFeedViewController
- (void)screenshotObserverDidSeeScreenshotTaken:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
- (void)screenshotObserverDidSeeActiveScreenCapture:(id)arg1 event:(NSInteger)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

%hook IGDirectVisualMessageViewerController
- (void)screenshotObserverDidSeeScreenshotTaken:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
- (void)screenshotObserverDidSeeActiveScreenCapture:(id)arg1 event:(NSInteger)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"screenshot_protection"]) return;
    %orig;
}
%end

// Beta / Update Uyarısı Engelleyici Kancalar
%hook IGForceUpdateViewController
- (void)viewDidLoad {
    // Görünümün yüklenmesini engelle
}
%end

%hook IGAppAppeals
+ (BOOL)isAppExpired {
    return NO;
}
%end

// Global variables for storing the most recent video URL, media object, and playback timestamp
NSURL *gLastPlayingVideoURL = nil;
id gLastPlayingMediaObject = nil;
NSTimeInterval gLastPlayingVideoTime = 0;

static void updateLastPlayingMedia(id media, NSURL *url) {
    url = [MediaExtractor progressiveURL:url];
    if (!media && !url) return;
    void (^publish)(void) = ^{
        gLastPlayingMediaObject = media;
        gLastPlayingVideoURL = url;
        gLastPlayingVideoTime = [NSDate timeIntervalSinceReferenceDate];
    };
    if (NSThread.isMainThread) publish();
    else dispatch_async(dispatch_get_main_queue(), publish);
}

static id playbackValue(id obj, NSString *key) {
    @try {
        if ([obj respondsToSelector:NSSelectorFromString(key)]) return [obj valueForKey:key];
    } @catch (NSException *exception) {}
    return nil;
}

static void capturePlayback(id player) {
    id inner = playbackValue(player, @"videoPlayer") ?: player;
    id video = playbackValue(inner, @"video");
    id item = playbackValue(inner, @"currentItem");
    NSURL *url = [MediaExtractor videoURLFromPlaybackItem:item];
    if (!url) url = [MediaExtractor videoURLFromPlaybackItem:video];
    if (!url) {
        id asset = playbackValue(item, @"asset") ?: playbackValue(inner, @"asset") ?: playbackValue(inner, @"representation");
        url = [MediaExtractor progressiveURL:playbackValue(asset, @"URL") ?: playbackValue(asset, @"url")];
    }
    updateLastPlayingMedia(video, url);
}

%hook AVPlayer
- (void)play {
    %orig;
    @try {
        AVPlayerItem *item = self.currentItem;
        if ([item.asset isKindOfClass:[AVURLAsset class]]) {
            NSURL *url = [(AVURLAsset *)item.asset URL];
            updateLastPlayingMedia(nil, url);
        }
    } @catch (NSException *e) {}
}

- (void)setRate:(float)rate {
    %orig;
    if (rate > 0.01) {
        @try {
            AVPlayerItem *item = self.currentItem;
            if ([item.asset isKindOfClass:[AVURLAsset class]]) {
                NSURL *url = [(AVURLAsset *)item.asset URL];
                updateLastPlayingMedia(nil, url);
            }
        } @catch (NSException *e) {}
    }
}
%end

%hook FNFPlayer
- (void)play {
    %orig;
    capturePlayback(self);
}
- (void)setRate:(float)rate {
    %orig;
    if (rate > 0) capturePlayback(self);
}
- (void)setRate:(float)rate context:(id)context {
    %orig;
    if (rate > 0) capturePlayback(self);
}
%end

// These two implementations have different return types on arm64.
%hook IGFNFVideoPlayer
- (NSInteger)playWithReason:(NSInteger)reason callsiteContext:(id)context {
    NSInteger result = %orig;
    capturePlayback(self);
    return result;
}
%end

%hook _TtC21IGVideoPlayerKitSwift13IGVideoPlayer
- (void)playWithReason:(NSInteger)reason callsiteContext:(id)context {
    %orig;
    capturePlayback(self);
}
%end

%hook IGDirectVisualMessageViewerController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    id message = playbackValue(self, @"currentVisualMessage") ?: playbackValue(self, @"currentMedia");
    if (message) updateLastPlayingMedia(message, nil);
}
- (void)storyPlayerMediaView:(id)view willLoadURL:(id)value {
    %orig;
    NSURL *url = [MediaExtractor progressiveURL:value];
    if (url && [@[@"mp4", @"mov", @"m4v"] containsObject:url.pathExtension.lowercaseString]) {
        updateLastPlayingMedia(nil, url);
    }
}
%end

// ============================================================================
// InstaPlus: GİZLİLİK VE GİZLİ MOD (STEALTH HOOKS)
// ============================================================================

static void showActionConfirmationAlert(NSString *actionTitle, void (^onConfirm)(void)) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = [UIApplication sharedApplication].keyWindow;
        UIViewController *root = keyWindow.rootViewController;
        while (root.presentedViewController) {
            root = root.presentedViewController;
        }
        
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:L(@"confirmation_required")
                                                                       message:[NSString stringWithFormat:L(@"confirm_message_format"), actionTitle]
                                                                preferredStyle:UIAlertControllerStyleAlert];
        
        [alert addAction:[UIAlertAction actionWithTitle:L(@"yes") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            if (onConfirm) onConfirm();
        }]];
        
        [alert addAction:[UIAlertAction actionWithTitle:L(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
        
        if (root) {
            [root presentViewController:alert animated:YES completion:nil];
        }
    });
}

#define CONFIRM_BLOCK_START(FLAG, PREF_KEY, TITLE_KEY) \
    if (FLAG) { \
        FLAG = NO; \
    } else if ([[NSUserDefaults standardUserDefaults] boolForKey:PREF_KEY]) { \
        __weak id weakSelf = self; \
        id savedArg1 = arg1; \
        SEL currentSel = _cmd; \
        showActionConfirmationAlert(L(TITLE_KEY), ^{ \
            FLAG = YES; \
            _Pragma("clang diagnostic push") \
            _Pragma("clang diagnostic ignored \"-Warc-performSelector-leaks\"") \
            [weakSelf performSelector:currentSel withObject:savedArg1]; \
            FLAG = NO; \
            _Pragma("clang diagnostic pop") \
        }); \
        return; \
    }

#define CONFIRM_BLOCK_START_0ARG(FLAG, PREF_KEY, TITLE_KEY) \
    if (FLAG) { \
        FLAG = NO; \
    } else if ([[NSUserDefaults standardUserDefaults] boolForKey:PREF_KEY]) { \
        __weak id weakSelf = self; \
        SEL currentSel = _cmd; \
        showActionConfirmationAlert(L(TITLE_KEY), ^{ \
            FLAG = YES; \
            _Pragma("clang diagnostic push") \
            _Pragma("clang diagnostic ignored \"-Warc-performSelector-leaks\"") \
            [weakSelf performSelector:currentSel]; \
            FLAG = NO; \
            _Pragma("clang diagnostic pop") \
        }); \
        return; \
    }

static BOOL _likeConfirmBypassed = NO;
static BOOL _doubleTapConfirmBypassed = NO;
static BOOL _followConfirmBypassed = NO;
static BOOL _audioCallConfirmBypassed = NO;
static BOOL _videoCallConfirmBypassed = NO;

%hook IGUFIInteractionCountsView
- (void)_onLikeButtonPressed {
    CONFIRM_BLOCK_START_0ARG(_likeConfirmBypassed, @"like_confirm", @"action_like_post")
    %orig;
}
%end

%hook IGUFIButtonBarView
- (void)_onLikeButtonPressed { CONFIRM_BLOCK_START_0ARG(_likeConfirmBypassed, @"like_confirm", @"action_like_post") %orig;
}
%end

%hook _TtC27IGSundialCommonInteractions37IGSundialViewerInteractionCoordinator
- (void)performLike:(id)target with:(id)media mediaIndex:(NSInteger)index userInfo:(id)info {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"like_confirm"]) {
        showActionConfirmationAlert(L(@"action_like_post"), ^{
            %orig(target, media, index, info);
        });
        return;
    }
    %orig;
}
%end

%hook IGFeedPhotoView
- (void)_onDoubleTap:(id)arg1 {
    CONFIRM_BLOCK_START(_doubleTapConfirmBypassed, @"like_confirm", @"action_double_tap_like")
    %orig;
}
%end

%hook IGFeedItemVideoView
- (void)overlayViewDidDoubleTap:(id)arg1 {
    CONFIRM_BLOCK_START(_doubleTapConfirmBypassed, @"like_confirm", @"action_double_tap_like")
    %orig;
}
%end

%hook IGContextSheetHeaderView
- (void)_didPressFollowButton { CONFIRM_BLOCK_START_0ARG(_followConfirmBypassed, @"follow_confirm", @"action_follow_user") %orig;
}
%end

%hook IGMediaOverlayEarlyAccessView
- (void)_didTapFollowButton { CONFIRM_BLOCK_START_0ARG(_followConfirmBypassed, @"follow_confirm", @"action_follow_user") %orig;
}
%end

%hook _TtC11IGFollowing18IGFollowController
- (void)didPressFollowButtonFromControlEvent { CONFIRM_BLOCK_START_0ARG(_followConfirmBypassed, @"follow_confirm", @"action_follow_user") %orig;
}
%end

%hook IGDirectThreadCallButtonsCoordinator
- (void)_didTapAudioButton { CONFIRM_BLOCK_START_0ARG(_audioCallConfirmBypassed, @"call_confirm", @"action_voice_call") %orig;
}
- (void)_didTapVideoButton { CONFIRM_BLOCK_START_0ARG(_videoCallConfirmBypassed, @"call_confirm", @"action_video_call") %orig;
}
- (void)_didTapAudioJointButton {
    CONFIRM_BLOCK_START_0ARG(_audioCallConfirmBypassed, @"call_confirm", @"action_voice_call")
    %orig;
}
- (void)_didTapVideoJointButton {
    CONFIRM_BLOCK_START_0ARG(_videoCallConfirmBypassed, @"call_confirm", @"action_video_call")
    %orig;
}
%end

%hook IGStorySeenStateUploader
- (id)initWithUserSessionPK:(id)arg1 networker:(id)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"no_seen_receipt"]) {
        NSLog(@"[InstaPlus] Story seen receipt prevented");
        return nil;
    }
    return %orig;
}
- (id)networker {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"no_seen_receipt"]) {
        return nil;
    }
    return %orig;
}
%end

%hook _TtC39IGDirectThreadViewListAdapterDataSource39IGDirectThreadViewListAdapterDataSource
- (BOOL)shouldUpdateLastSeenMessage {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"no_seen_receipt"]) {
        return NO;
    }
    return %orig;
}
%end

%hook IGDirectTypingStatusService
- (void)updateOutgoingStatusIsActive:(_Bool)active threadKey:(id)key threadMetadata:(id)metadata typingStatusType:(long long)type {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"disable_typing_status"]) return;
    %orig(active, key, metadata, type);
}
%end

%hook IGDirectRealtimeIrisThreadDelta
+ (id)removeItemWithMessageId:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return nil;
    }
    return %orig;
}
+ (id)removeMessageWithMessageId:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return nil;
    }
    return %orig;
}
%end

%hook IGDirectMessageUpdate
+ (id)removeMessageWithMessageId:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return nil;
    }
    return %orig;
}
%end

%hook IGDirectPublishedMessageSet
- (id)removeMessageWithClientContext:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return self;
    }
    return %orig;
}
- (id)removeMessageWithServerId:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return self;
    }
    return %orig;
}
%end

%hook IGDirectThread
- (void)removeMessage:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return;
    }
    %orig;
}
- (void)removeMessageWithId:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return;
    }
    %orig;
}
%end

%hook IGDirectCache
- (void)removeMessageWithId:(id)arg1 fromThreadId:(id)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return;
    }
    %orig(arg1, arg2);
}
- (void)removeMessageWithServerId:(id)arg1 fromThreadId:(id)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"keep_deleted_message"]) {
        return;
    }
    %orig(arg1, arg2);
}
%end

%hook IGDirectVisualMessage
- (NSInteger)viewMode {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"disable_view_once_limitations"]) {
        return 1; // Sınırsız / Tekrar Oynatılabilir (Replayable)
    }
    return %orig;
}
%end

%hook IGDirectVisualMessageViewerEventHandler
- (void)visualMessageViewerController:(id)arg1 didBeginPlaybackForVisualMessage:(id)arg2 atIndex:(NSInteger)arg3 {
    id video = playbackValue(arg2, @"rawVideo") ?: playbackValue(arg2, @"video");
    if (video) updateLastPlayingMedia(video, nil);
    else if (NSThread.isMainThread) [MediaExtractor clearGlobalVideoCache];
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"disable_view_once_limitations"]) {
        return; // Sunucuya izlendi bildirimi gitmesini engelle
    }
    %orig;
}
- (void)visualMessageViewerController:(id)arg1 didEndPlaybackForVisualMessage:(id)arg2 atIndex:(NSInteger)arg3 mediaCurrentTime:(CGFloat)arg4 forNavType:(NSInteger)arg5 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"disable_view_once_limitations"]) {
        return; // Sunucuya bitti/silinsin bildirimi gitmesini engelle
    }
    %orig;
}
%end

%hook IGDirectVisualMessageActionSummary
- (BOOL)isSeen {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"disable_view_once_limitations"]) {
        return NO;
    }
    return %orig;
}
- (BOOL)isExpired {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"disable_view_once_limitations"]) {
        return NO;
    }
    return %orig;
}
%end

// ============================================================================
// InstaPlus: REKLAM VE SPONSORLU İÇERİK ENGELLEME
// ============================================================================

static NSArray *removeSponsoredFeedItems(NSArray *objs) {
    if (!objs) return nil;
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"adBlockerEnabled"]) {
        return objs;
    }
    NSMutableArray *filtered = [NSMutableArray array];
    for (id obj in objs) {
        id sponsored = playbackValue(obj, @"isSponsored");
        id sponsoredApp = playbackValue(obj, @"isSponsoredApp");
        if (([sponsored isKindOfClass:NSNumber.class] && [sponsored boolValue]) ||
            ([sponsoredApp isKindOfClass:NSNumber.class] && [sponsoredApp boolValue])) {
            continue;
        } else if ([obj isKindOfClass:objc_getClass("IGAdItem")]) {
            continue;
        } else if ([obj isKindOfClass:objc_getClass("IGDiscoveryGridItem")]) {
            @try {
                if ([[(id)obj model] isKindOfClass:objc_getClass("IGAdItem")]) continue;
            } @catch(NSException *e) {}
        }
        [filtered addObject:obj];
    }
    return [filtered copy];
}

%hook IGMainFeedListAdapterDataSource
- (NSArray *)objectsForListAdapter:(id)arg1 {
    NSArray *orig = %orig;
    return removeSponsoredFeedItems(orig);
}
%end

%hook _TtC28IGExploreViewControllerSwift26IGExploreListKitDataSource
- (NSArray *)objectsForListAdapter:(id)arg1 {
    NSArray *orig = %orig;
    return removeSponsoredFeedItems(orig);
}
%end

%hook IGStoryAdPool
- (id)initWithUserSession:(id)arg1 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"adBlockerEnabled"]) {
        return nil;
    }
    return %orig;
}
%end

%hook IGStoryAdsManager
- (id)initWithUserSession:(id)arg1 storyViewerLoggingContext:(id)arg2 storyFullscreenSectionLoggingContext:(id)arg3 viewController:(id)arg4 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"adBlockerEnabled"]) {
        return nil;
    }
    return %orig;
}
%end

%hook IGStoryAdsFetcher
- (id)initWithUserSession:(id)arg1 delegate:(id)arg2 {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"adBlockerEnabled"]) {
        return nil;
    }
    return %orig;
}
%end

// ============================================================================
// InstaPlus: FAKE CAMERA (ŞİPŞAK) HOOKS
// ============================================================================

static void clearInstantImageAfterDelay(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[InstantsManager sharedManager] clearPendingInstantImage];
        UIWindow *keyWindow = [UIApplication sharedApplication].keyWindow;
        UIView *previewOverlay = [keyWindow viewWithTag:998877];
        if (previewOverlay) {
            [previewOverlay removeFromSuperview];
        }
        UIView *cancelBtn = [keyWindow viewWithTag:998878];
        if (cancelBtn) {
            [cancelBtn removeFromSuperview];
        }
    });
}

%hook AVCapturePhoto

- (NSData *)fileDataRepresentation {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        clearInstantImageAfterDelay();
        return UIImageJPEGRepresentation(pending, 0.95);
    }
    return %orig;
}

- (CGImageRef)CGImageRepresentation {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        clearInstantImageAfterDelay();
        return pending.CGImage;
    }
    return %orig;
}

%end

// Modern Instagram UIImage spoofing
%hook UIImage

+ (UIImage *)imageWithCGImage:(CGImageRef)cgImage {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        CGFloat w = CGImageGetWidth(cgImage);
        CGFloat h = CGImageGetHeight(cgImage);
        if (w > 200 && h > 200) {
            clearInstantImageAfterDelay();
            return pending;
        }
    }
    return %orig;
}

+ (UIImage *)imageWithCGImage:(CGImageRef)cgImage scale:(CGFloat)scale orientation:(UIImageOrientation)orientation {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        CGFloat w = CGImageGetWidth(cgImage);
        CGFloat h = CGImageGetHeight(cgImage);
        if (w > 200 && h > 200) {
            clearInstantImageAfterDelay();
            return pending;
        }
    }
    return %orig;
}

+ (UIImage *)imageWithData:(NSData *)data {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending && data.length > 30000) {
        clearInstantImageAfterDelay();
        return pending;
    }
    return %orig;
}

+ (UIImage *)imageWithData:(NSData *)data scale:(CGFloat)scale {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending && data.length > 30000) {
        clearInstantImageAfterDelay();
        return pending;
    }
    return %orig;
}

- (instancetype)initWithData:(NSData *)data {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending && data.length > 30000) {
        clearInstantImageAfterDelay();
        return pending;
    }
    return %orig;
}

- (instancetype)initWithCGImage:(CGImageRef)cgImage {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        CGFloat w = CGImageGetWidth(cgImage);
        if (w > 200) {
            clearInstantImageAfterDelay();
            return pending;
        }
    }
    return %orig;
}

- (instancetype)initWithCGImage:(CGImageRef)cgImage scale:(CGFloat)scale orientation:(UIImageOrientation)orientation {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        CGFloat w = CGImageGetWidth(cgImage);
        if (w > 200) {
            clearInstantImageAfterDelay();
            return pending;
        }
    }
    return %orig;
}

%end

%hook IGSampleBuffer

- (id)image {
    UIImage *pending = [[InstantsManager sharedManager] pendingInstantImage];
    if (pending) {
        clearInstantImageAfterDelay();
        return pending;
    }
    return %orig;
}

%end

%hook AVCaptureSession

- (void)startRunning {
    %orig;
    [[InstantsManager sharedManager] showInstantPickerButton];
}

- (void)stopRunning {
    %orig;
    [[InstantsManager sharedManager] hideInstantPickerButton];
}

%end

%ctor {
    NSDictionary *defaults = @{
        @"adBlockerEnabled": @YES,
        @"screenshot_protection": @YES,
        @"no_seen_receipt": @YES,
        @"disable_typing_status": @YES,
        @"keep_deleted_message": @YES,
        @"disable_view_once_limitations": @YES,
        @"auto_save_visual_messages": @YES,
        @"media_download_button_enabled": @YES,
        @"instantsButtonEnabled": @YES,
        @"call_confirm": @YES,
        @"offline_mode_enabled": @YES,
        @"InstaPlus_FakeCamera_Enabled": @NO
    };
    [[NSUserDefaults standardUserDefaults] registerDefaults:defaults];
    [[NSUserDefaults standardUserDefaults] synchronize];
    %init;
}
