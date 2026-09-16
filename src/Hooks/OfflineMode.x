#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "FastLog.h"

#define DEBUG_LOG 1
#if DEBUG_LOG
#define OMLog(fmt, ...) [FastLog log:(@"[OfflineMode] " fmt), ##__VA_ARGS__]
#else
#define OMLog(fmt, ...)
#endif

static inline BOOL isOfflineModeActive() {
    id val = [[NSUserDefaults standardUserDefaults] objectForKey:@"offline_mode_enabled"];
    if (val != nil) {
        return [val boolValue];
    }
    return YES;
}

// Helper to strip presence indicators from MQTT CONNECT payload
static NSDictionary* appSpecificInfoWithoutPresence(NSDictionary *original) {
    if (!original || ![original isKindOfClass:[NSDictionary class]]) return original;
    NSMutableDictionary *mut = [original mutableCopy];
    [mut removeObjectForKey:@"is_foreground"];
    [mut removeObjectForKey:@"state"];
    [mut removeObjectForKey:@"foreground_state"];
    [mut removeObjectForKey:@"presence"];
    return mut;
}

// =============================================================================
// Bu dosya SADECE gerçek class-dump'ta (clean_presence_dump5.txt) doğrulanmış
// sınıf/metotları hedefliyor. Önceki tüm hayali sınıflar (IGUser, IGUserDefaults,
// IGAccountSettings, FBMQTTClient, vs.) tamamen kaldırıldı.
// =============================================================================

// -----------------------------------------------------------------------
// 1) ANA HEDEF: BCNPresenceRSTransportManager
// setOnlineStatusEnabled: -> ana anahtar, her zaman kapalı tut.
// reportAppStateChange:availability: -> uygulama foreground/background her
// geçtiğinde ("girince aktif", "çıkınca aktif kalıyor" - HER İKİSİ de burdan
// geçiyor olmalı) sunucuya bildirilen availability değerini her zaman NO'ya
// zorluyoruz. Argüman sayısı/tipini dump'tan aynen koruyoruz (state:id, 
// availability:BOOL) - crash riskini en aza indirmek için ilk argümana
// dokunmuyoruz, sadece BOOL olan ikinci argümanı zorluyoruz.
// -----------------------------------------------------------------------
%hook BCNPresenceRSTransportManager

- (void)setOnlineStatusEnabled:(BOOL)arg1 {
    OMLog(@"[ANA HEDEF] setOnlineStatusEnabled: %d cagrildi", arg1);
    if (isOfflineModeActive()) {
        OMLog(@"  -> NO'ya zorlaniyor");
        %orig(NO);
        return;
    }
    %orig;
}

- (void)reportAppStateChange:(id)arg1 availability:(BOOL)arg2 {
    OMLog(@"[ANA HEDEF] reportAppStateChange:%@ availability:%d cagrildi", arg1, arg2);
    if (isOfflineModeActive()) {
        OMLog(@"  -> availability NO'ya zorlaniyor");
        %orig(arg1, NO);
        return;
    }
    %orig;
}

- (void)logPresenceSettingWithStatus:(id)arg1 trigger:(id)arg2 {
    OMLog(@"[GOZLEM] logPresenceSettingWithStatus:%@ trigger:%@", arg1, arg2);
    %orig;
}

%end

// -----------------------------------------------------------------------
// 2) IGPresenceManager - updatePresenceVisibility (onceki dump'tan dogrulanmis,
// argumansiz, no-op yapmak risksiz)
// -----------------------------------------------------------------------
%hook IGPresenceManager
- (void)updatePresenceVisibility {
    OMLog(@"[EMIN] IGPresenceManager -updatePresenceVisibility cagrildi");
    if (isOfflineModeActive()) {
        OMLog(@"  -> Engellendi");
        return;
    }
    %orig;
}

- (void)makeUserAvailableWhenInForeground {
    OMLog(@"[EMIN] IGPresenceManager -makeUserAvailableWhenInForeground cagrildi");
    if (isOfflineModeActive()) {
        OMLog(@"  -> Engellendi");
        return;
    }
    %orig;
}
%end

// -----------------------------------------------------------------------
// 3) AG KATMANI GUVENLIK AGI: IGRealtimeMqttClient / FBMQTTClient
// publishToTopic:payload:... - topic ismi presence/activity/online iceriyorsa
// paketi hic gondermeden dusur. 
// AYRICA: UYGULAMA İLK AÇILIŞINDA (CONNECT) GİDEN "is_foreground" SIZINTISINI ENGELLER.
// -----------------------------------------------------------------------
%hook FBMQTTClient

- (void)configureWithClientConfig:(id)arg1 
    customConnectionConfiguration:(id)arg2 
               clientCapabilities:(unsigned long long)arg3 
             endpointCapabilities:(unsigned long long)arg4 
                  appSpecificInfo:(id)arg5 
      showOnlineOnForegroundBlock:(BOOL (^)(void))arg6 
        credentialsAvailableBlock:(id)arg7 
          credentialsFetcherBlock:(id)arg8 
          userAgentFormatterBlock:(id)arg9 
                  analyticsLogger:(id)arg10 {
                  
    if (isOfflineModeActive()) {
        OMLog(@"[MQTT] FBMQTTClient CONNECT Handshake yakalandı -> appSpecificInfo temizleniyor.");
        BOOL (^newBlock)(void) = ^BOOL {
            return NO;
        };
        NSDictionary *cleanInfo = appSpecificInfoWithoutPresence(arg5);
        %orig(arg1, arg2, arg3, arg4, cleanInfo, newBlock, arg7, arg8, arg9, arg10);
    } else {
        %orig;
    }
}
%end

%hook IGRealtimeMqttClient

- (void)configureWithClientConfig:(id)arg1 
    customConnectionConfiguration:(id)arg2 
               clientCapabilities:(unsigned long long)arg3 
             endpointCapabilities:(unsigned long long)arg4 
                  appSpecificInfo:(id)arg5 
      showOnlineOnForegroundBlock:(BOOL (^)(void))arg6 
        credentialsAvailableBlock:(id)arg7 
          credentialsFetcherBlock:(id)arg8 
          userAgentFormatterBlock:(id)arg9 
                  analyticsLogger:(id)arg10 {
                  
    if (isOfflineModeActive()) {
        OMLog(@"[MQTT] IGRealtimeMqttClient CONNECT Handshake yakalandı -> appSpecificInfo temizleniyor.");
        BOOL (^newBlock)(void) = ^BOOL {
            return NO;
        };
        NSDictionary *cleanInfo = appSpecificInfoWithoutPresence(arg5);
        %orig(arg1, arg2, arg3, arg4, cleanInfo, newBlock, arg7, arg8, arg9, arg10);
    } else {
        %orig;
    }
}

- (void)publishToTopic:(NSString *)topic payload:(id)payload successBlock:(id)successBlock failureBlock:(id)failureBlock timeoutBlock:(id)timeoutBlock {
    BOOL isPresenceTopic = NO;
    if ([topic isKindOfClass:[NSString class]]) {
        NSString *lower = [topic lowercaseString];
        if ([lower containsString:@"presence"] || 
            [lower containsString:@"activity"] || 
            [lower containsString:@"online_status"] ||
            [lower isEqualToString:@"/t_app_state"] ||
            [lower isEqualToString:@"/t_state"] ||
            [lower isEqualToString:@"/t_fs"]) {
            isPresenceTopic = YES;
        }
    }
    if (isPresenceTopic) {
        OMLog(@"[MQTT] publishToTopic: %@ (presence/state-related)", topic);
        if (isOfflineModeActive()) {
            OMLog(@"  -> Paket dusuruldu");
            return;
        }
    }
    %orig;
}

- (void)_didEnterBackground {
    OMLog(@"[GOZLEM] IGRealtimeMqttClient -_didEnterBackground cagrildi");
    %orig;
}

%end

// -----------------------------------------------------------------------
// 4) IGUnifiedPresenceManagerHolder - sadece gozlem
// -----------------------------------------------------------------------
%hook IGUnifiedPresenceManagerHolder
- (void)activityStatusDidUpdate:(id)arg1 {
    OMLog(@"[GOZLEM] activityStatusDidUpdate: %@", arg1);
    %orig;
}
- (void)startPresenceDataCallback {
    OMLog(@"[GOZLEM] startPresenceDataCallback cagrildi");
    %orig;
}
%end

// -----------------------------------------------------------------------
// 5) IGDirectRealtimeService - MQTT/Realtime servisinin bizi arka planda
// sanmasini saglayarak on plana ciktigimizda giden aktiflik paketini keser.
// -----------------------------------------------------------------------
%hook IGDirectRealtimeService
- (BOOL)isExecutingInBackgroundMode {
    if (isOfflineModeActive()) {
        OMLog(@"[EMIN] IGDirectRealtimeService isExecutingInBackgroundMode -> YES");
        return YES;
    }
    return %orig;
}
%end

// -----------------------------------------------------------------------
// 6) IGUnifiedPresenceManager - Gozlem ve mudahale
// -----------------------------------------------------------------------
%hook IGUnifiedPresenceManager
- (void)updatePresence:(id)arg1 shouldClearExisting:(BOOL)arg2 {
    OMLog(@"[EMIN] IGUnifiedPresenceManager updatePresence:shouldClearExisting:");
    %orig;
}
- (void)handleUPCRealtimePresenceUpdateForUserPk:(id)arg1 isActive:(BOOL)arg2 {
    OMLog(@"[EMIN] IGUnifiedPresenceManager handleUPCRealtimePresenceUpdateForUserPk:%@ isActive:%d", arg1, arg2);
    %orig;
}
- (void)didAnnouncePresenceUpdate:(id)arg1 {
    OMLog(@"[EMIN] IGUnifiedPresenceManager didAnnouncePresenceUpdate:");
    %orig;
}
%end

// -----------------------------------------------------------------------
// 7) IGActivityStatusSettingService / IGActivityStatusSetting
// Uygulama acilista C++ katmaninin durumumuzu ogrenmek icin 
// bu servisi veya modeli kullanip kullanmadigini gormek icin ekliyoruz.
// -----------------------------------------------------------------------
%hook IGActivityStatusSettingService
- (BOOL)activityStatusEnabled {
    BOOL orig = %orig;
    OMLog(@"[EMIN] IGActivityStatusSettingService activityStatusEnabled cagrildi, donen: %d", orig);
    // Print call stack to see who is asking
    NSArray *syms = [NSThread  callStackSymbols];
    OMLog(@"[EMIN] Stack: %@", syms);
    if (isOfflineModeActive()) {
        OMLog(@"[EMIN] -> Zorla NO donduruluyor (Gizlenmek icin)");
        return NO;
    }
    return orig;
}
- (id)cachedActivityStatusSetting {
    id orig = %orig;
    OMLog(@"[EMIN] IGActivityStatusSettingService cachedActivityStatusSetting cagrildi, donen: %@", orig);
    
    if (orig) {
        unsigned int count;
        objc_property_t *properties = class_copyPropertyList([orig class], &count);
        for (int i = 0; i < count; i++) {
            const char *propertyName = property_getName(properties[i]);
            OMLog(@"[DUMP] Property: %s", propertyName);
            
            // If we find a property that looks like "activityStatus" or "enabled", we can log its value
            NSString *propStr = [NSString stringWithUTF8String:propertyName];
            if ([propStr containsString:@"activityStatus"] || [propStr containsString:@"nabled"]) {
                @try {
                    id val = [orig valueForKey:propStr];
                    OMLog(@"[DUMP] Value of %@: %@", propStr, val);
                } @catch(NSException *e) {}
            }
        }
        free(properties);
    }
    
    return orig;
}
%end

%hook IGActivityStatusSetting
- (BOOL)activityStatusEnabled {
    BOOL orig = %orig;
    OMLog(@"[EMIN] IGActivityStatusSetting activityStatusEnabled cagrildi, donen: %d", orig);
    NSArray *syms = [NSThread  callStackSymbols];
    OMLog(@"[EMIN] Stack: %@", syms);
    if (isOfflineModeActive()) {
        OMLog(@"[EMIN] -> Zorla NO donduruluyor (Gizlenmek icin)");
        return NO;
    }
    return orig;
}
- (BOOL)isActivityStatusEnabled {
    BOOL orig = %orig;
    OMLog(@"[EMIN] IGActivityStatusSetting isActivityStatusEnabled cagrildi, donen: %d", orig);
    if (isOfflineModeActive()) {
        return NO;
    }
    return orig;
}
%end



// -----------------------------------------------------------------------
// 5) Uygulama arka plana / one plana gectiginde proaktif guvenlik agi.
// Artik gercek metot isimlerini biliyoruz, bu yuzden runtime'da tarayip
// zorlayabiliriz - class ismini biliyoruz ama instance'a singleton
// uzerinden erisemiyoruz (dump'ta sharedInstance yok), o yuzden bu blok
// sadece log amacli, gercek engelleme yukaridaki hook'larda oluyor.
// -----------------------------------------------------------------------
%ctor {
    OMLog(@"OfflineMode yuklendi - offline_mode_enabled=%d", isOfflineModeActive());

    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification
                                                        object:nil
                                                         queue:[NSOperationQueue mainQueue]
                                                    usingBlock:^(NSNotification *note) {
        OMLog(@"App arka plana gecti (offlineActive=%d)", isOfflineModeActive());
    }];

    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                        object:nil
                                                         queue:[NSOperationQueue mainQueue]
                                                    usingBlock:^(NSNotification *note) {
        OMLog(@"App on plana gecti (offlineActive=%d)", isOfflineModeActive());
    }];

    // Dosya sistemine yuklendi isareti - Filza ile kontrol edebilirsin:
    // Documents/offlinemode_loaded.txt
    NSArray *docPaths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    if (docPaths.count > 0) {
        NSString *marker = [docPaths[0] stringByAppendingPathComponent:@"offlinemode_loaded.txt"];
        NSString *content = [NSString stringWithFormat:@"Yuklendi: %@\n", [NSDate date]];
        [content writeToFile:marker atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}
