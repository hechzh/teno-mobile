#import "JwdCardFixture.h"
#import <JwdVtrSDK/JWDProtocolClient.h>
#import <JwdVtrSDK/JWDReplyParser.h>

@interface FixtureCommandWriter : JWDProtocolClient
@property(nonatomic, weak) JwdCardFixture *card;
@end

@implementation FixtureCommandWriter
- (void)sendCommand:(NSString *)command {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.card.onCommand) self.card.onCommand(command);
    });
}
@end

@implementation JwdCardFixture {
    JWDReplyParser *_parser;
}
- (instancetype)init {
    if ((self = [super init])) {
        _client = [[JWDClient alloc] init];
        _parser = [_client valueForKey:@"replyParser"];
        FixtureCommandWriter *writer = [FixtureCommandWriter new];
        writer.card = self;
        [_client setValue:writer forKey:@"protocolClient"];
    }
    return self;
}
- (void)reply:(NSString *)text {
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    const uint8_t *bytes = data.bytes;
    NSMutableArray *hex = [NSMutableArray array];
    for (NSUInteger i = 0; i < data.length; i++) [hex addObject:[NSString stringWithFormat:@"%02X", bytes[i]]];
    [_parser parseMessage:[hex componentsJoinedByString:@" "]];
}
- (void)audio:(NSData *)data { [_parser postAudioData:data]; }
@end
