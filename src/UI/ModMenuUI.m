#import "ModMenuUI.h"
#import "VoiceGalleryViewController.h"
#import "RVCSettingsViewController.h"
#import "FakeCameraManager.h"
#import "InstaLocalization.h"
#import "OptimizationMenuUI.h"
#import "FastLog.h"
#import <objc/runtime.h>
static UIView *modMenuView = nil;
static NSArray *settingsArray = nil;

void ShowFloatingModMenu(void) {
    [ModMenuUI showFloatingModMenu];
}

@implementation ModMenuUI

+ (void)initialize {
    if (self == [ModMenuUI class]) {
        [self rebuildSettingsArray];
    }
}

+ (void)rebuildSettingsArray {
    settingsArray = @[
        @{@"key": @"adBlockerEnabled", @"titleKey": @"ad_blocker", @"default": @YES},
        @{@"key": @"screenshot_protection", @"titleKey": @"anti_screenshot", @"default": @YES},
        @{@"key": @"no_seen_receipt", @"titleKey": @"hide_seen", @"default": @YES},
        @{@"key": @"disable_typing_status", @"titleKey": @"hide_typing", @"default": @YES},
        @{@"key": @"keep_deleted_message", @"titleKey": @"keep_deleted", @"default": @YES},
        @{@"key": @"disable_view_once_limitations", @"titleKey": @"unlimited_view_once", @"default": @YES},
        @{@"key": @"auto_save_visual_messages", @"titleKey": @"auto_save_view_once", @"default": @YES},
        @{@"key": @"like_confirm", @"titleKey": @"like_confirm", @"default": @NO},
        @{@"key": @"follow_confirm", @"titleKey": @"follow_confirm", @"default": @NO},
        @{@"key": @"call_confirm", @"titleKey": @"call_confirm", @"default": @YES},
        @{@"key": @"rvc_enabled", @"titleKey": @"rvc_voice_changer", @"default": @NO},
        @{@"key": @"InstaPlus_FakeCamera_Enabled", @"titleKey": @"fake_camera", @"default": @NO},
        @{@"key": @"voice_gallery_button_enabled", @"titleKey": @"voice_gallery_btn", @"default": @NO},
        @{@"key": @"media_download_button_enabled", @"titleKey": @"media_download_btn", @"default": @YES},
        @{@"key": @"instantsButtonEnabled", @"titleKey": @"instant_btn", @"default": @YES}
    ];
}

+ (void)switchChanged:(UISwitch *)sender {
    if (sender.tag >= 0 && sender.tag < settingsArray.count) {
        NSString *key = settingsArray[sender.tag][@"key"];
        [[NSUserDefaults standardUserDefaults] setBool:sender.on forKey:key];
        [[NSUserDefaults standardUserDefaults] synchronize];
        
        if ([key isEqualToString:@"voice_gallery_button_enabled"]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                Class managerClass = NSClassFromString(@"FloatingVoiceButtonManager");
                if (managerClass) {
                    id shared = [managerClass performSelector:@selector(sharedManager)];
                    [shared performSelector:@selector(updateVisibility)];
                }
            });
        } else if ([key isEqualToString:@"instantsButtonEnabled"]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!sender.on) {
                    Class instantsClass = NSClassFromString(@"InstantsManager");
                    if (instantsClass) {
                        id shared = [instantsClass performSelector:@selector(sharedManager)];
                        [shared performSelector:@selector(hideInstantPickerButton)];
                    }
                }
            });
        } else if ([key isEqualToString:@"InstaPlus_FakeCamera_Enabled"]) {
            [[FakeCameraManager shared] toggle:sender.on];
        } else if ([key isEqualToString:@"media_download_button_enabled"]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                Class managerClass = NSClassFromString(@"DMMediaOverlayManager");
                if (managerClass) {
                    id shared = [managerClass performSelector:@selector(sharedManager)];
                    BOOL enabled = sender.on;
                    if (enabled) {
                        [shared performSelector:@selector(showOverlayIfNeeded)];
                    } else {
                        [shared performSelector:@selector(hideOverlay)];
                    }
                }
            });
        }
    }
}

+ (void)saveAndCloseMenu {
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self closeMenu];
}

+ (void)closeMenu {
    if (modMenuView) {
        [UIView animateWithDuration:0.3 animations:^{
            modMenuView.alpha = 0.0;
            modMenuView.transform = CGAffineTransformMakeScale(0.8, 0.8);
        }];
    }
}

+ (void)openVoiceGallery {
    [self closeMenu];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [VoiceGalleryViewController showOverlay];
    });
}

+ (void)openFakeCameraVideoPicker {
    [self closeMenu];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = nil;
        for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
            if (w.isKeyWindow) { keyWindow = w; break; }
        }
        if (!keyWindow) return;
        
        UIViewController *root = keyWindow.rootViewController;
        while (root.presentedViewController) {
            root = root.presentedViewController;
        }
        
        [[FakeCameraManager shared] pickVideoFromGalleryWithPresenter:root];
    });
}

+ (void)openInternalGallery {
    [self closeMenu];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = nil;
        for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
            if (w.isKeyWindow) { keyWindow = w; break; }
        }
        if (!keyWindow) return;
        
        UIViewController *root = keyWindow.rootViewController;
        while (root.presentedViewController) {
            root = root.presentedViewController;
        }
        
        Class galleryClass = NSClassFromString(@"GalleryListViewController");
        if (galleryClass) {
            UITableViewController *galleryVC = [(UITableViewController *)[galleryClass alloc] initWithStyle:UITableViewStylePlain];
            UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:galleryVC];
            [root presentViewController:nav animated:YES completion:nil];
        }
    });
}

+ (void)openRVCSettings {
    [self closeMenu];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = nil;
        for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
            if (w.isKeyWindow) { keyWindow = w; break; }
        }
        if (!keyWindow) return;
        
        UIViewController *root = keyWindow.rootViewController;
        while (root.presentedViewController) {
            root = root.presentedViewController;
        }
        
        [RVCSettingsViewController showSettings];
    });
}

+ (void)openOptimizationMenu {
    [self closeMenu];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [OptimizationMenuUI showOptimizationMenu];
    });
}

+ (void)showFastLogOverlay {
    UIWindow *keyWindow = nil;
    for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
        if (w.isKeyWindow) { keyWindow = w; break; }
    }
    if (!keyWindow) return;
    
    UIView *overlay = [[UIView alloc] initWithFrame:keyWindow.bounds];
    overlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.9];
    overlay.tag = 998899; // Unique tag
    overlay.alpha = 0;
    
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 50, overlay.bounds.size.width - 40, 30)];
    titleLabel.text = @"FastLog";
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.font = [UIFont boldSystemFontOfSize:22];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    [overlay addSubview:titleLabel];
    
    UITextView *tv = [[UITextView alloc] initWithFrame:CGRectMake(20, 90, overlay.bounds.size.width - 40, overlay.bounds.size.height - 180)];
    tv.backgroundColor = [UIColor colorWithWhite:0.1 alpha:1.0];
    tv.textColor = [UIColor greenColor];
    tv.font = [UIFont fontWithName:@"Courier" size:12];
    tv.editable = NO;
    tv.tag = 998898;
    tv.text = [FastLog getAllLogs];
    tv.layer.cornerRadius = 8;
    [overlay addSubview:tv];
    
    // Auto-scroll to bottom
    if (tv.text.length > 0) {
        NSRange bottom = NSMakeRange(tv.text.length - 1, 1);
        [tv scrollRangeToVisible:bottom];
    }
    
    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(20, overlay.bounds.size.height - 70, 100, 40);
    closeBtn.backgroundColor = [UIColor redColor];
    closeBtn.layer.cornerRadius = 8;
    [closeBtn setTitle:@"Kapat" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(closeFastLogOverlay:) forControlEvents:UIControlEventTouchUpInside];
    [overlay addSubview:closeBtn];
    
    UIButton *copyBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    copyBtn.frame = CGRectMake(130, overlay.bounds.size.height - 70, 100, 40);
    copyBtn.backgroundColor = [UIColor blueColor];
    copyBtn.layer.cornerRadius = 8;
    [copyBtn setTitle:@"Kopyala" forState:UIControlStateNormal];
    [copyBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [copyBtn addTarget:self action:@selector(copyFastLogs:) forControlEvents:UIControlEventTouchUpInside];
    [overlay addSubview:copyBtn];
    
    UIButton *clearBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    clearBtn.frame = CGRectMake(240, overlay.bounds.size.height - 70, overlay.bounds.size.width - 260, 40);
    clearBtn.backgroundColor = [UIColor darkGrayColor];
    clearBtn.layer.cornerRadius = 8;
    [clearBtn setTitle:@"Temizle" forState:UIControlStateNormal];
    [clearBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [clearBtn addTarget:self action:@selector(clearFastLogs:) forControlEvents:UIControlEventTouchUpInside];
    [overlay addSubview:clearBtn];
    
    [keyWindow addSubview:overlay];
    
    [UIView animateWithDuration:0.3 animations:^{
        overlay.alpha = 1.0;
    }];
}

+ (void)closeFastLogOverlay:(UIButton *)sender {
    UIView *overlay = sender.superview;
    [UIView animateWithDuration:0.3 animations:^{
        overlay.alpha = 0.0;
    } completion:^(BOOL finished) {
        [overlay removeFromSuperview];
    }];
}

+ (void)copyFastLogs:(UIButton *)sender {
    UIView *overlay = sender.superview;
    UITextView *tv = [overlay viewWithTag:998898];
    if (tv) {
        [UIPasteboard generalPasteboard].string = tv.text;
        [sender setTitle:@"Kopyalandı!" forState:UIControlStateNormal];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [sender setTitle:@"Kopyala" forState:UIControlStateNormal];
        });
    }
}

+ (void)clearFastLogs:(UIButton *)sender {
    [FastLog clearLogs];
    UIView *overlay = sender.superview;
    UITextView *tv = [overlay viewWithTag:998898];
    if (tv) {
        tv.text = @"";
    }
}

+ (void)changeLanguageTapped:(UIButton *)sender {
    UIWindow *keyWindow = nil;
    for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
        if (w.isKeyWindow) { keyWindow = w; break; }
    }
    if (!keyWindow) return;
    
    UIViewController *root = keyWindow.rootViewController;
    while (root.presentedViewController) {
        root = root.presentedViewController;
    }
    
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:L(@"language")
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    
    InstaLocalization *loc = [InstaLocalization shared];
    for (NSString *code in [loc availableLanguageCodes]) {
        NSString *displayName = [loc displayNameForLanguage:code];
        BOOL isCurrent = [code isEqualToString:[loc currentLanguage]];
        NSString *title = isCurrent ? [NSString stringWithFormat:@"✓ %@", displayName] : displayName;
        
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [loc setLanguage:code];
            // Menüyü yeniden aç
            [self destroyMenu];
            [self showFloatingModMenu];
        }]];
    }
    
    [sheet addAction:[UIAlertAction actionWithTitle:L(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = sender;
        sheet.popoverPresentationController.sourceRect = sender.bounds;
    }
    
    [root presentViewController:sheet animated:YES completion:nil];
}

+ (void)destroyMenu {
    if (modMenuView) {
        [modMenuView removeFromSuperview];
        modMenuView = nil;
    }
}

+ (void)showFloatingModMenu {
    UIWindow *keyWindow = nil;
    for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
        if (w.isKeyWindow) { keyWindow = w; break; }
    }
    if (!keyWindow) return;
    
    if (modMenuView) {
        if (modMenuView.alpha == 0.0) {
            [UIView animateWithDuration:0.3 animations:^{
                modMenuView.alpha = 1.0;
                modMenuView.transform = CGAffineTransformIdentity;
            }];
            [keyWindow bringSubviewToFront:modMenuView];
        }
        return;
    }
    
    // Rebuild settings array to pick up latest language
    [self rebuildSettingsArray];
    
    modMenuView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 520)];
    modMenuView.center = keyWindow.center;
    modMenuView.backgroundColor = [UIColor clearColor];
    modMenuView.alpha = 0.0;
    modMenuView.transform = CGAffineTransformMakeScale(0.8, 0.8);
    
    UIVisualEffectView *menuBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    menuBlurView.frame = modMenuView.bounds;
    menuBlurView.layer.cornerRadius = 24;
    menuBlurView.clipsToBounds = YES;
    menuBlurView.layer.borderWidth = 1.5;
    menuBlurView.layer.borderColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:0.5].CGColor;
    [modMenuView addSubview:menuBlurView];
    
    modMenuView.layer.shadowColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:0.6].CGColor;
    modMenuView.layer.shadowOffset = CGSizeZero;
    modMenuView.layer.shadowOpacity = 0.5;
    modMenuView.layer.shadowRadius = 15;
    
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 20, 280, 30)];
    titleLabel.text = L(@"mod_title");
    titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    [modMenuView addSubview:titleLabel];
    
    UILabel *subLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 45, 280, 20)];
    subLabel.text = L(@"mod_subtitle");
    subLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    subLabel.textColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
    subLabel.textAlignment = NSTextAlignmentCenter;
    [modMenuView addSubview:subLabel];
    
    UIView *separatorLine = [[UIView alloc] initWithFrame:CGRectMake(25, 75, 270, 1)];
    separatorLine.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.15];
    [modMenuView addSubview:separatorLine];
    
    UIScrollView *scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 85, 320, 350)];
    [modMenuView addSubview:scrollView];
    
    CGFloat currentY = 5;
    CGFloat langRowHeight = 35;
    
    // Dil Seçici Satırı (ScrollView içinde şık görünüm - iki çizgi arasında ortalı)
    InstaLocalization *loc = [InstaLocalization shared];
    UILabel *langRowLabel = [[UILabel alloc] initWithFrame:CGRectMake(30, currentY, 150, langRowHeight)];
    langRowLabel.text = [NSString stringWithFormat:@"🌐 %@", L(@"language")];
    langRowLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    langRowLabel.textColor = [UIColor whiteColor];
    langRowLabel.textAlignment = NSTextAlignmentLeft;
    [scrollView addSubview:langRowLabel];
    
    UIButton *langBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    langBtn.frame = CGRectMake(180, currentY + (langRowHeight - 30) / 2.0, 110, 30);
    langBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    langBtn.layer.cornerRadius = 10;
    langBtn.layer.borderWidth = 1.0;
    langBtn.layer.borderColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:0.6].CGColor;
    NSString *currentLangDisplay = [NSString stringWithFormat:@"%@ ▾", [loc displayNameForLanguage:[loc currentLanguage]]];
    [langBtn setTitle:currentLangDisplay forState:UIControlStateNormal];
    [langBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    langBtn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
    [langBtn addTarget:self action:@selector(changeLanguageTapped:) forControlEvents:UIControlEventTouchUpInside];
    [scrollView addSubview:langBtn];
    
    currentY += langRowHeight + 5;
    UIView *langSep = [[UIView alloc] initWithFrame:CGRectMake(30, currentY, 260, 1)];
    langSep.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    [scrollView addSubview:langSep];
    currentY += 5;
    
    for (int i = 0; i < settingsArray.count; i++) {
        NSDictionary *dict = settingsArray[i];
        UILabel *swLabel = [[UILabel alloc] initWithFrame:CGRectMake(30, currentY, 200, 35)];
        swLabel.text = L(dict[@"titleKey"]);
        swLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        swLabel.textColor = [UIColor whiteColor];
        [scrollView addSubview:swLabel];
        
        if ([dict[@"key"] isEqualToString:@"rvc_enabled"]) {
            UIButton *settingsGear = [UIButton buttonWithType:UIButtonTypeSystem];
            settingsGear.frame = CGRectMake(195, currentY, 35, 35);
            [settingsGear setTitle:@"⚙️" forState:UIControlStateNormal];
            settingsGear.titleLabel.font = [UIFont systemFontOfSize:18];
            [settingsGear addTarget:self action:@selector(openRVCSettings) forControlEvents:UIControlEventTouchUpInside];
            [scrollView addSubview:settingsGear];
        }
        
        if ([dict[@"key"] isEqualToString:@"InstaPlus_FakeCamera_Enabled"]) {
            UIButton *videoPickBtn = [UIButton buttonWithType:UIButtonTypeSystem];
            videoPickBtn.frame = CGRectMake(195, currentY, 35, 35);
            [videoPickBtn setTitle:@"🎬" forState:UIControlStateNormal];
            videoPickBtn.titleLabel.font = [UIFont systemFontOfSize:18];
            [videoPickBtn addTarget:self action:@selector(openFakeCameraVideoPicker) forControlEvents:UIControlEventTouchUpInside];
            [scrollView addSubview:videoPickBtn];
        }
        
        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(240, currentY + 2.5, 0, 0)];
        sw.onTintColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
        sw.transform = CGAffineTransformMakeScale(0.8, 0.8);
        if ([[NSUserDefaults standardUserDefaults] objectForKey:dict[@"key"]]) {
            sw.on = [[NSUserDefaults standardUserDefaults] boolForKey:dict[@"key"]];
        } else {
            sw.on = [dict[@"default"] boolValue];
        }
        
        sw.tag = i;
        [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        [scrollView addSubview:sw];
        
        currentY += 45;
    }
    
    UIButton *optBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    optBtn.frame = CGRectMake(20, currentY, 280, 42);
    optBtn.backgroundColor = [UIColor colorWithRed:0.95 green:0.65 blue:0.1 alpha:0.15];
    optBtn.layer.cornerRadius = 10;
    optBtn.layer.borderWidth = 1.0;
    optBtn.layer.borderColor = [UIColor colorWithRed:0.95 green:0.65 blue:0.1 alpha:0.6].CGColor;
    [optBtn setTitle:L(@"opt_menu_entry_btn") forState:UIControlStateNormal];
    [optBtn setTitleColor:[UIColor colorWithRed:1.0 green:0.85 blue:0.2 alpha:1.0] forState:UIControlStateNormal];
    optBtn.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightBold];
    [optBtn addTarget:self action:@selector(openOptimizationMenu) forControlEvents:UIControlEventTouchUpInside];
    [scrollView addSubview:optBtn];
    
    currentY += 50;
    
    UIButton *logBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    logBtn.frame = CGRectMake(20, currentY, 280, 40);
    logBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.1];
    logBtn.layer.cornerRadius = 10;
    logBtn.layer.borderWidth = 1.0;
    logBtn.layer.borderColor = [UIColor colorWithRed:0.2 green:0.8 blue:0.4 alpha:0.6].CGColor;
    [logBtn setTitle:@"FastLog" forState:UIControlStateNormal];
    [logBtn setTitleColor:[UIColor greenColor] forState:UIControlStateNormal];
    logBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [logBtn addTarget:self action:@selector(showFastLogOverlay) forControlEvents:UIControlEventTouchUpInside];
    [scrollView addSubview:logBtn];
    
    currentY += 50;
    
    scrollView.contentSize = CGSizeMake(320, currentY + 10);
    
    UIButton *galleryBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    galleryBtn.frame = CGRectMake(20, 450, 135, 45);
    galleryBtn.backgroundColor = [UIColor colorWithRed:0.2 green:0.6 blue:0.8 alpha:1.0];
    galleryBtn.layer.cornerRadius = 12;
    [galleryBtn setTitle:L(@"internal_gallery") forState:UIControlStateNormal];
    [galleryBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    galleryBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [galleryBtn addTarget:self action:@selector(openInternalGallery) forControlEvents:UIControlEventTouchUpInside];
    [modMenuView addSubview:galleryBtn];
    
    UIButton *saveBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    saveBtn.frame = CGRectMake(165, 450, 135, 45);
    saveBtn.backgroundColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
    saveBtn.layer.cornerRadius = 12;
    [saveBtn setTitle:L(@"save") forState:UIControlStateNormal];
    [saveBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    saveBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [saveBtn addTarget:self action:@selector(saveAndCloseMenu) forControlEvents:UIControlEventTouchUpInside];
    [modMenuView addSubview:saveBtn];
    
    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(280, 20, 30, 30);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.5] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightMedium];
    [closeBtn addTarget:self action:@selector(closeMenu) forControlEvents:UIControlEventTouchUpInside];
    [modMenuView addSubview:closeBtn];
    
    [keyWindow addSubview:modMenuView];
    
    [UIView animateWithDuration:0.3 animations:^{
        modMenuView.alpha = 1.0;
        modMenuView.transform = CGAffineTransformIdentity;
    }];
}

+ (BOOL)isMenuVisible {
    return (modMenuView != nil && modMenuView.alpha > 0.0);
}

@end
