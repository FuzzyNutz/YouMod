#import "../Files/Headers/YMMusicArtwork.h"
#include <assert.h>
int main(void) {
    @autoreleasepool {
        NSData *cover = [NSData dataWithContentsOfFile:@"cover.jpg"];
        NSURL *song = [NSURL fileURLWithPath:@"result.m4a"];
        assert(cover.length);
        YMCacheDownloadArtwork(song, cover);
        assert(![[NSFileManager defaultManager] fileExistsAtPath:YMArtworkURL(song).path]);
        assert([YMMusicArtwork(song) isEqual:cover]);
        NSURL *legacy = [NSURL fileURLWithPath:@"audio.m4a"];
        assert(!YMMusicArtwork(legacy));
        YMStoreArtwork(legacy, cover);
        assert([YMMusicArtwork(legacy) isEqual:cover]);
        NSURL *video = [NSURL fileURLWithPath:@"result.mp4"];
        YMCacheDownloadArtwork(video, cover);
        assert([[NSData dataWithContentsOfURL:YMArtworkURL(video)] isEqual:cover]);
    }
}
