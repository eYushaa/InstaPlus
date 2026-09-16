#import "OptimizationMenuUI.h"
#import "ModMenuUI.h"
#import "InstaLocalization.h"

static UIView *optMenuView = nil;
static NSArray *optSettingsArray = nil;

@implementation OptimizationMenuUI

+ (void)initialize {
    if (self == [OptimizationMenuUI class]) {
        [self rebuildSettingsArray];
    }
}

+ (void)rebuildSettingsArray {
    optSettingsArray = @[
        @{
            @"key": @"opt_limit_60fps",
            @"titleKey": @"opt_fps_title",
            @"descKey": @"opt_fps_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_oled_true_black",
            @"titleKey": @"opt_oled_title",
            @"descKey": @"opt_oled_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_block_location",
            @"titleKey": @"opt_gps_title",
            @"descKey": @"opt_gps_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_camera_quick_sleep",
            @"titleKey": @"opt_cam_title",
            @"descKey": @"opt_cam_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_block_background_tasks",
            @"titleKey": @"opt_bg_title",
            @"descKey": @"opt_bg_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_disable_preload",
            @"titleKey": @"opt_preload_title",
            @"descKey": @"opt_preload_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_block_telemetry",
            @"titleKey": @"opt_telemetry_title",
            @"descKey": @"opt_telemetry_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_disable_shimmer",
            @"titleKey": @"opt_anim_title",
            @"descKey": @"opt_anim_desc",
            @"default": @YES
        },
        @{
            @"key": @"opt_disable_haptics",
            @"titleKey": @"opt_haptic_title",
            @"descKey": @"opt_haptic_desc",
            @"default": @NO
        },

        @{
            @"key": @"opt_aggressive_memory_purge",
            @"titleKey": @"opt_ram_title",
            @"descKey": @"opt_ram_desc",
            @"default": @YES
        }
    ];
}

+ (void)switchChanged:(UISwitch *)sender {
    if (sender.tag >= 0 && sender.tag < optSettingsArray.count) {
        NSString *key = optSettingsArray[sender.tag][@"key"];
        [[NSUserDefaults standardUserDefaults] setBool:sender.on forKey:key];
        [[NSUserDefaults standardUserDefaults] synchronize];
        
        [[NSNotificationCenter defaultCenter] postNotificationName:@"InstaPlusOptimizationChangedNotification"
                                                            object:nil
                                                          userInfo:@{@"key": key, @"value": @(sender.on)}];
    }
}

+ (void)goBackToModMenu {
    [self closeMenu];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [ModMenuUI showFloatingModMenu];
    });
}

+ (void)saveAndCloseMenu {
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self closeMenu];
}

+ (void)closeMenu {
    if (optMenuView) {
        [UIView animateWithDuration:0.25 animations:^{
            optMenuView.alpha = 0.0;
            optMenuView.transform = CGAffineTransformMakeScale(0.85, 0.85);
        } completion:^(BOOL finished) {
            [optMenuView removeFromSuperview];
            optMenuView = nil;
        }];
    }
}

+ (BOOL)isMenuVisible {
    return (optMenuView != nil && optMenuView.alpha > 0.0);
}

+ (void)showOptimizationMenu {
    UIWindow *keyWindow = nil;
    for (UIWindow *w in [[UIApplication sharedApplication] windows]) {
        if (w.isKeyWindow) { keyWindow = w; break; }
    }
    if (!keyWindow) return;

    if (optMenuView) {
        if (optMenuView.alpha == 0.0) {
            [UIView animateWithDuration:0.25 animations:^{
                optMenuView.alpha = 1.0;
                optMenuView.transform = CGAffineTransformIdentity;
            }];
            [keyWindow bringSubviewToFront:optMenuView];
        }
        return;
    }

    [self rebuildSettingsArray];

    // ModMenuUI ile birebir aynı boyut ve konum (320x520)
    optMenuView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 520)];
    optMenuView.center = keyWindow.center;
    optMenuView.backgroundColor = [UIColor clearColor];
    optMenuView.alpha = 0.0;
    optMenuView.transform = CGAffineTransformMakeScale(0.85, 0.85);

    // Dark Blur arkaplan ve mor kenarlık
    UIVisualEffectView *menuBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    menuBlurView.frame = optMenuView.bounds;
    menuBlurView.layer.cornerRadius = 24;
    menuBlurView.clipsToBounds = YES;
    menuBlurView.layer.borderWidth = 1.5;
    menuBlurView.layer.borderColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:0.5].CGColor;
    [optMenuView addSubview:menuBlurView];

    // Mor dış parlama gölgesi
    optMenuView.layer.shadowColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:0.6].CGColor;
    optMenuView.layer.shadowOffset = CGSizeZero;
    optMenuView.layer.shadowOpacity = 0.5;
    optMenuView.layer.shadowRadius = 15;

    // Geri Dönme Oku (←) - Sol Üst
    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    backBtn.frame = CGRectMake(12, 16, 36, 36);
    [backBtn setTitle:@"←" forState:UIControlStateNormal];
    backBtn.titleLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightBold];
    [backBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [backBtn addTarget:self action:@selector(goBackToModMenu) forControlEvents:UIControlEventTouchUpInside];
    [optMenuView addSubview:backBtn];

    // Başlık
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(48, 18, 224, 24)];
    titleLabel.text = L(@"opt_title");
    titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    [optMenuView addSubview:titleLabel];

    // Alt Başlık
    UILabel *subLabel = [[UILabel alloc] initWithFrame:CGRectMake(40, 42, 240, 18)];
    subLabel.text = L(@"opt_subtitle");
    subLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightBold];
    subLabel.textColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
    subLabel.textAlignment = NSTextAlignmentCenter;
    [optMenuView addSubview:subLabel];

    // Kapatma Butonu (✕) - Sağ Üst
    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(276, 16, 32, 32);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.5] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightMedium];
    [closeBtn addTarget:self action:@selector(closeMenu) forControlEvents:UIControlEventTouchUpInside];
    [optMenuView addSubview:closeBtn];

    // Ayırıcı çizgi
    UIView *separatorLine = [[UIView alloc] initWithFrame:CGRectMake(20, 68, 280, 1)];
    separatorLine.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.15];
    [optMenuView addSubview:separatorLine];

    // İçerik ScrollView
    UIScrollView *scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 75, 320, 365)];
    scrollView.showsVerticalScrollIndicator = YES;
    [optMenuView addSubview:scrollView];

    CGFloat currentY = 8;
    for (int i = 0; i < optSettingsArray.count; i++) {
        NSDictionary *dict = optSettingsArray[i];

        // Başlık
        UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(22, currentY, 215, 18)];
        titleLbl.text = L(dict[@"titleKey"]);
        titleLbl.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
        titleLbl.textColor = [UIColor whiteColor];
        [scrollView addSubview:titleLbl];

        // Açıklama
        UILabel *descLbl = [[UILabel alloc] initWithFrame:CGRectMake(22, currentY + 18, 215, 32)];
        descLbl.text = L(dict[@"descKey"]);
        descLbl.font = [UIFont systemFontOfSize:9.5 weight:UIFontWeightRegular];
        descLbl.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
        descLbl.numberOfLines = 2;
        descLbl.lineBreakMode = NSLineBreakByWordWrapping;
        [scrollView addSubview:descLbl];

        // Switch
        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(244, currentY + 8, 0, 0)];
        sw.onTintColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
        sw.transform = CGAffineTransformMakeScale(0.75, 0.75);

        if ([[NSUserDefaults standardUserDefaults] objectForKey:dict[@"key"]]) {
            sw.on = [[NSUserDefaults standardUserDefaults] boolForKey:dict[@"key"]];
        } else {
            sw.on = [dict[@"default"] boolValue];
        }

        sw.tag = i;
        [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        [scrollView addSubview:sw];

        currentY += 54;

        // Satır altı ince ayırıcı çizgi
        if (i < optSettingsArray.count - 1) {
            UIView *rowSep = [[UIView alloc] initWithFrame:CGRectMake(22, currentY, 276, 1)];
            rowSep.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.07];
            [scrollView addSubview:rowSep];
            currentY += 6;
        }
    }

    scrollView.contentSize = CGSizeMake(320, currentY + 10);

    // Alt Kaydet & Kapat Butonu
    UIButton *saveBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    saveBtn.frame = CGRectMake(25, 455, 270, 44);
    saveBtn.backgroundColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
    saveBtn.layer.cornerRadius = 12;
    [saveBtn setTitle:L(@"save_and_close") forState:UIControlStateNormal];
    [saveBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    saveBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [saveBtn addTarget:self action:@selector(saveAndCloseMenu) forControlEvents:UIControlEventTouchUpInside];
    [optMenuView addSubview:saveBtn];

    [keyWindow addSubview:optMenuView];

    [UIView animateWithDuration:0.25 animations:^{
        optMenuView.alpha = 1.0;
        optMenuView.transform = CGAffineTransformIdentity;
    }];
}

@end
