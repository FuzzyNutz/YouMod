#pragma once
#import <Foundation/Foundation.h>

// Include the media extension so a video and audio rendition never share a cover.
static inline NSURL *YMArtworkURL(NSURL *media) {
    return [media URLByAppendingPathExtension:@"jpg"];
}

static inline void YMStoreArtwork(NSURL *media, NSData *jpeg) {
    NSURL *target = YMArtworkURL(media);
    if (!jpeg.length || ![jpeg writeToURL:target atomically:YES])
        [NSFileManager.defaultManager removeItemAtURL:target error:nil];
}

static inline void YMMoveArtwork(NSURL *from, NSURL *to) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *old = YMArtworkURL(from);
    NSURL *next = YMArtworkURL(to);
    if ([old isEqual:next]) return;
    [fm removeItemAtURL:next error:nil];
    if ([fm fileExistsAtPath:old.path]) [fm moveItemAtURL:old toURL:next error:nil];
}
