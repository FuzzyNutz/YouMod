#import <Foundation/Foundation.h>
#import <assert.h>

// Use the production mux argument builder with the host ffmpeg executable.
#define YMFFmpegLog(...) ((void)0)
@interface YMFormat : NSObject
@property BOOL isOriginal, audioIsDefault;
@property NSString *audioTrackID, *audioTrackName;
@end
@interface YMCaptionTrack : NSObject
@property NSURL *localURL;
@property NSString *languageCode, *name;
@end
static NSString *YMISO639Language(NSString *language) { return language; }
@interface YMFFmpegHelpers : NSObject
@end
@implementation YMFFmpegHelpers
+ (BOOL)runSync:(NSArray *)args failureOut:(NSString **)failure {
    NSTask *task = [NSTask new];
    task.launchPath = @"/usr/bin/env";
    task.arguments = [@[@"ffmpeg", @"-loglevel", @"error"] arrayByAddingObjectsFromArray:args];
    [task launch];
    [task waitUntilExit];
    return task.terminationStatus == 0;
}
@end
#import "mux.inc"

static NSURL *file(NSString *name) { return [NSURL fileURLWithPath:name]; }

int main(void) {
    @autoreleasepool {
        for (NSString *ext in @[@"mp4", @"m4a", @"mkv", @"mka"]) {
            BOOL video = [ext isEqual:@"mp4"] || [ext isEqual:@"mkv"];
            dispatch_semaphore_t done = dispatch_semaphore_create(0);
            YMFFmpegMuxTracks(video ? file(@"video.mp4") : nil, @[file(@"audio.m4a")], nil, @[],
                file([@"result" stringByAppendingPathExtension:ext]), file(@"cover.jpg"),
                ^(BOOL ok, NSString *error) {
                    assert(ok);
                    dispatch_semaphore_signal(done);
                });
            assert(!dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 30*NSEC_PER_SEC)));
        }
    }
    return 0;
}
