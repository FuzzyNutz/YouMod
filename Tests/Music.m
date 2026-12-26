#import <Foundation/Foundation.h>
#import <assert.h>
@interface YMFormat : NSObject
@property BOOL isOriginal, isDubbed, isAutoDubbed, isDRC, audioIsDefault, isVideo;
@property long long bitrate;
@property(copy) NSString *codec, *audioTrackID;
@end
@implementation YMFormat
@end
NSArray<YMFormat *> *YMAudioTracksInFormats(NSArray<YMFormat *> *);
#import "tracks.inc"
#import "pick.inc"

int main(void) {
    @autoreleasepool {
        NSDictionary *preset = @{@"audioOnly": @YES, @"acodec": @"mp4a", @"originalAAC": @YES};
        YMFormat *opus = [YMFormat new], *dub = [YMFormat new], *aac = [YMFormat new];
        opus.codec = @"opus";
        opus.isOriginal = YES;
        dub.codec = @"mp4a";
        dub.isAutoDubbed = YES;
        dub.audioIsDefault = YES;
        aac.codec = @"mp4a";
        aac.isOriginal = YES;
        assert((YMPickAudio(@[opus, dub, aac], preset) == aac));
        assert((YMPickAudio(@[opus, dub], preset) == nil));
        assert(YMPickAudio(@[], preset) == nil);
        assert(YMPickAudio(@[opus], @{@"acodec": @"mp4a"}) == opus);
    }
}
