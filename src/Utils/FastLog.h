#import <Foundation/Foundation.h>

@interface FastLog : NSObject

+ (void)log:(NSString *)format, ... NS_FORMAT_FUNCTION(1,2);
+ (NSString *)getAllLogs;
+ (void)clearLogs;

@end
