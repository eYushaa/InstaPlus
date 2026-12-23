#import <AVFoundation/AVFoundation.h>
#import "LocalPhotoManager.h"
#import <Photos/Photos.h>
@implementation LocalPhotoManager


+ (instancetype)sharedManager {
    static LocalPhotoManager *sharedManager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedManager = [[self alloc] init];
    });
    return sharedManager;
}

- (NSString *)baseGalleryPath {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *documentsDirectory = [paths firstObject];
    return [documentsDirectory stringByAppendingPathComponent:@"InstaPlus_Gallery"];
}

static NSString *galleryUser(NSString *name) {
    if (!name.length || [name containsString:@"/"] || [name isEqualToString:@"."] || [name isEqualToString:@".."]) return @"Unknown_User";
    return name;
}

- (BOOL)saveImage:(UIImage *)image forUsername:(NSString *)username error:(NSError **)error {
    if (!image) return NO;
    username = galleryUser(username);
    NSData *imageData = UIImageJPEGRepresentation(image, 0.95);
    if (!imageData.length) return NO;
    NSString *userFolderPath = [[self baseGalleryPath] stringByAppendingPathComponent:username];
    NSFileManager *fm = [NSFileManager defaultManager];
    
    if (![fm fileExistsAtPath:userFolderPath]) {
        [fm createDirectoryAtPath:userFolderPath withIntermediateDirectories:YES attributes:nil error:error];
    }
    
    NSString *fileName = [NSString stringWithFormat:@"photo_%@.jpg", [[NSUUID UUID] UUIDString]];
    NSString *filePath = [userFolderPath stringByAppendingPathComponent:fileName];
    
    @synchronized (self) {
        static NSString *lastPath;
        static NSTimeInterval lastTime;
        NSTimeInterval now = NSDate.timeIntervalSinceReferenceDate;
        if (lastPath && now - lastTime < 3 && [lastPath.stringByDeletingLastPathComponent isEqualToString:userFolderPath] &&
            [imageData isEqualToData:[NSData dataWithContentsOfFile:lastPath]]) return YES;
        if (![imageData writeToFile:filePath options:NSDataWritingAtomic error:error]) return NO;
        lastPath = filePath;
        lastTime = now;
        return YES;
    }
}

static NSURL *cleanVideoURL(NSURL *url) {
    if (!url) return nil;
    if ([url isFileURL]) return url;
    
    NSString *urlStr = url.absoluteString;
    // DO NOT strip parameters if the URL has a signature, otherwise 403 Forbidden
    if ([urlStr containsString:@"_nc_ht="] || [urlStr containsString:@"efg="] || [urlStr containsString:@"_nc_cat="]) {
        return url;
    }
    
    BOOL hasRangeParams = [urlStr containsString:@"bytestart="] || 
                         [urlStr containsString:@"byteend="] || 
                         [urlStr containsString:@"bytestart"] || 
                         [urlStr containsString:@"range="] || 
                         [urlStr containsString:@"seg-"];
                         
    if (hasRangeParams) {
        NSURLComponents *components = [NSURLComponents componentsWithString:urlStr];
        NSMutableArray<NSURLQueryItem *> *filteredItems = [NSMutableArray array];
        for (NSURLQueryItem *item in components.queryItems) {
            NSString *lowerName = item.name.lowercaseString;
            if (![lowerName containsString:@"bytestart"] && 
                ![lowerName containsString:@"byteend"] && 
                ![lowerName isEqualToString:@"range"]) {
                [filteredItems addObject:item];
            }
        }
        components.queryItems = filteredItems;
        if (components.URL) return components.URL;
    }
    return url;
}


// Called only by background save jobs. Keep the response on disk until validated.
- (BOOL)saveVideoFromURL:(NSURL *)videoURL forUsername:(NSString *)username error:(NSError **)error {
    videoURL = cleanVideoURL(videoURL);
    if (!videoURL) return NO;
    NSString *folder = [[self baseGalleryPath] stringByAppendingPathComponent:galleryUser(username)];
    NSString *key = [folder stringByAppendingFormat:@"|%@", videoURL.absoluteString];
    NSFileManager *fm = NSFileManager.defaultManager;
    static NSString *lastKey, *lastPath;
    static NSTimeInterval lastTime;
    @synchronized (self) {
        if ([key isEqualToString:lastKey] && NSDate.timeIntervalSinceReferenceDate - lastTime < 5 &&
            [fm fileExistsAtPath:lastPath]) return YES;
    }
    if (![fm createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    NSString *name = [NSString stringWithFormat:@"video_%@.mp4", NSUUID.UUID.UUIDString];
    NSURL *destination = [NSURL fileURLWithPath:[folder stringByAppendingPathComponent:name]];
    NSURL *stage = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    if (videoURL.isFileURL) {
        if (![fm copyItemAtURL:videoURL toURL:stage error:error]) return NO;
    } else {
        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        __block NSError *failure = nil;
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:videoURL];
        request.timeoutInterval = 60;
        NSURLSessionDownloadTask *task = [NSURLSession.sharedSession downloadTaskWithRequest:request completionHandler:^(NSURL *file, NSURLResponse *response, NSError *err) {
            failure = err;
            if (!failure) {
                NSInteger code = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)response statusCode] : 0;
                if (code != 200 || !file) {
                    failure = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorBadServerResponse userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"HTTP %ld", (long)code]}];
                } else {
                    [fm moveItemAtURL:file toURL:stage error:&failure];
                }
            }
            dispatch_semaphore_signal(done);
        }];
        [task resume];
        if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 120 * NSEC_PER_SEC))) {
            [task cancel];
            dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
            [fm removeItemAtURL:stage error:nil];
            failure = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil];
        }
        if (failure) {
            if (error) *error = failure;
            return NO;
        }
    }
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:stage options:nil];
    if (![asset tracksWithMediaType:AVMediaTypeVideo].count) {
        [fm removeItemAtURL:stage error:nil];
        if (error) *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCannotDecodeContentData userInfo:nil];
        return NO;
    }
    @synchronized (self) {
        if ([key isEqualToString:lastKey] && NSDate.timeIntervalSinceReferenceDate - lastTime < 5 &&
            [fm fileExistsAtPath:lastPath]) {
            [fm removeItemAtURL:stage error:nil];
            return YES;
        }
        if (![fm moveItemAtURL:stage toURL:destination error:error]) {
            [fm removeItemAtURL:stage error:nil];
            return NO;
        }
        lastKey = key;
        lastTime = NSDate.timeIntervalSinceReferenceDate;
        lastPath = destination.path;
        return YES;
    }
}

- (NSArray<NSString *> *)getSavedUsernames {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *basePath = [self baseGalleryPath];
    
    if (![fm fileExistsAtPath:basePath]) {
        return @[];
    }
    
    NSError *error = nil;
    NSArray *contents = [fm contentsOfDirectoryAtPath:basePath error:&error];
    if (error) return @[];
    
    NSMutableArray *usernames = [NSMutableArray array];
    for (NSString *item in contents) {
        BOOL isDir = NO;
        NSString *fullPath = [basePath stringByAppendingPathComponent:item];
        if ([fm fileExistsAtPath:fullPath isDirectory:&isDir] && isDir) {
            [usernames addObject:item];
        }
    }
    
    return usernames;
}

- (NSArray<NSString *> *)getImagesForUsername:(NSString *)username {
    return [self getMediaForUsername:username];
}

- (NSArray<NSString *> *)getMediaForUsername:(NSString *)username {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *userFolderPath = [[self baseGalleryPath] stringByAppendingPathComponent:username];
    
    if (![fm fileExistsAtPath:userFolderPath]) {
        return @[];
    }
    
    NSError *error = nil;
    NSArray *contents = [fm contentsOfDirectoryAtPath:userFolderPath error:&error];
    if (error) return @[];
    
    NSMutableArray *mediaPaths = [NSMutableArray array];
    for (NSString *item in contents) {
        NSString *fullPath = [userFolderPath stringByAppendingPathComponent:item];
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:fullPath isDirectory:&isDir] && !isDir) {
            NSString *lower = item.lowercaseString;
            if ([lower hasSuffix:@".jpg"] || [lower hasSuffix:@".jpeg"] || [lower hasSuffix:@".png"] || [lower hasSuffix:@".mp4"] || [lower hasSuffix:@".mov"]) {
                [mediaPaths addObject:fullPath];
            }
        }
    }
    
    // Sort by modification date (newest first)
    [mediaPaths sortUsingComparator:^NSComparisonResult(NSString *path1, NSString *path2) {
        NSDictionary *attrs1 = [fm attributesOfItemAtPath:path1 error:nil];
        NSDictionary *attrs2 = [fm attributesOfItemAtPath:path2 error:nil];
        NSDate *date1 = attrs1[NSFileModificationDate];
        NSDate *date2 = attrs2[NSFileModificationDate];
        return [date2 compare:date1]; // descending
    }];
    
    return mediaPaths;
}

- (NSArray<NSString *> *)getAllMedia {
    NSMutableArray *allMedia = [NSMutableArray array];
    NSArray *usernames = [self getSavedUsernames];
    for (NSString *un in usernames) {
        [allMedia addObjectsFromArray:[self getMediaForUsername:un]];
    }
    
    NSFileManager *fm = [NSFileManager defaultManager];
    [allMedia sortUsingComparator:^NSComparisonResult(NSString *path1, NSString *path2) {
        NSDictionary *attrs1 = [fm attributesOfItemAtPath:path1 error:nil];
        NSDictionary *attrs2 = [fm attributesOfItemAtPath:path2 error:nil];
        NSDate *date1 = attrs1[NSFileModificationDate];
        NSDate *date2 = attrs2[NSFileModificationDate];
        return [date2 compare:date1];
    }];
    
    return allMedia;
}

- (BOOL)deleteMediaAtPath:(NSString *)path error:(NSError **)error {
    if (!path) return NO;
    return [[NSFileManager defaultManager] removeItemAtPath:path error:error];
}

- (BOOL)deleteGalleryForUsername:(NSString *)username error:(NSError **)error {
    NSString *userFolderPath = [[self baseGalleryPath] stringByAppendingPathComponent:username];
    NSFileManager *fm = [NSFileManager defaultManager];
    if ([fm fileExistsAtPath:userFolderPath]) {
        return [fm removeItemAtPath:userFolderPath error:error];
    }
    return YES;
}

- (BOOL)deleteAllGalleries:(NSError **)error {
    NSString *basePath = [self baseGalleryPath];
    NSFileManager *fm = [NSFileManager defaultManager];
    if ([fm fileExistsAtPath:basePath]) {
        return [fm removeItemAtPath:basePath error:error];
    }
    return YES;
}

@end
