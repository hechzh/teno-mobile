#import <Foundation/Foundation.h>
#import <JwdVtrSDK/JWDClient.h>

NS_ASSUME_NONNULL_BEGIN
@interface JwdCardFixture : NSObject
@property(nonatomic, readonly) JWDClient *client;
@property(nonatomic, copy, nullable) void (^onCommand)(NSString *);
- (void)reply:(NSString *)text;
- (void)audio:(NSData *)data;
@end
NS_ASSUME_NONNULL_END
