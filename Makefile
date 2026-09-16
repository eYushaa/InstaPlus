export THEOS_DEVICE_IP = 127.0.0.1
ARCHS = arm64
TARGET = iphone:clang:14.5:13.0
CODESIGNING_METHOD = adhoc

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = InstaPlusV2
InstaPlusV2_FILES = src/Hooks/Tweak.x src/Hooks/InstaPlusFeatures.x src/Hooks/LiveRVCHooks.x src/Hooks/FakeCameraHooks.x src/Hooks/OptimizationHooks.x src/Managers/FloatingButtonManager.m src/Managers/FloatingVoiceButtonManager.m src/Managers/LocalPhotoManager.m src/Managers/MediaExtractor.m src/Managers/DMMediaOverlayManager.m src/Managers/InstantsManager.m src/Managers/InstaLocalStorage.m src/Managers/FakeCameraManager.m src/UI/GalleryListViewController.m src/UI/UserGalleryViewController.m src/UI/VoiceGalleryViewController.m src/UI/RVCSettingsViewController.m src/UI/ModMenuUI.m src/UI/OptimizationMenuUI.m src/Utils/InstaLocalization.m src/Utils/FastLog.m src/Utils/fishhook.c
InstaPlusV2_CFLAGS = -fobjc-arc -fno-modules -fno-threadsafe-statics -Wno-deprecated-declarations -Wno-enum-conversion -Isrc/UI -Isrc/Managers -Isrc/Utils -Isrc/Hooks
InstaPlusV2_LDFLAGS = -lc++
InstaPlusV2_FRAMEWORKS = UIKit Foundation AVFoundation AVKit Photos AudioToolbox CoreMedia CoreVideo CoreLocation QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
