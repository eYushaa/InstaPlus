#import "FastLog.h"

static NSMutableArray<NSString *> *globalLogs;
static dispatch_queue_t logQueue;

@implementation FastLog

+ (void)initialize {
    if (self == [FastLog class]) {
        globalLogs = [NSMutableArray array];
        logQueue = dispatch_queue_create("com.instaplus.fastlog", DISPATCH_QUEUE_SERIAL);
    }
}

+ (void)log:(NSString *)format, ... {
    if (!format) return;
    
    va_list args;
    va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    
    // Yinede normal konsola da basalım
    NSLog(@"%@", message);
    
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    [formatter setDateFormat:@"HH:mm:ss.SSS"];
    NSString *timeStr = [formatter stringFromDate:[NSDate date]];
    
    NSString *formattedMessage = [NSString stringWithFormat:@"[%@] %@", timeStr, message];
    
    dispatch_async(logQueue, ^{
        [globalLogs addObject:formattedMessage];
        // En fazla 500 satır log tutalım (hafıza şişmesini önlemek için)
        if (globalLogs.count > 500) {
            [globalLogs removeObjectAtIndex:0];
        }
    });
}

+ (NSString *)getAllLogs {
    __block NSString *allLogs = @"";
    dispatch_sync(logQueue, ^{
        allLogs = [globalLogs componentsJoinedByString:@"\n"];
    });
    return allLogs;
}

+ (void)clearLogs {
    dispatch_async(logQueue, ^{
        [globalLogs removeAllObjects];
    });
}

@end
