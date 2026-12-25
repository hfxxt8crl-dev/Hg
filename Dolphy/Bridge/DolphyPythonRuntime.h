#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface DolphyPythonRuntime : NSObject
+ (BOOL)startWithError:(NSError * _Nullable * _Nullable)error;
+ (NSString *)runSource:(NSString *)source error:(NSError * _Nullable * _Nullable)error;
+ (BOOL)isRunning;
@end

NS_ASSUME_NONNULL_END
