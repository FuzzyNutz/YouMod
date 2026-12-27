#pragma once
#import <AVFoundation/AVFoundation.h>
#import "YMArtwork.h"

// Called on the library scan queue, never during cell layout.
static inline NSData *YMMusicArtwork(NSURL *file) {
    if ([file.pathExtension.lowercaseString isEqualToString:@"m4a"]) {
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:file options:nil];
        for (AVMetadataItem *item in asset.commonMetadata) {
            if ([item.commonKey isEqual:AVMetadataCommonKeyArtwork]) {
                NSData *data = item.dataValue;
                if (data.length) return data;
            }
        }
    }
    return [NSData dataWithContentsOfURL:YMArtworkURL(file)];
}

static inline void YMCacheDownloadArtwork(NSURL *file, NSData *cover) {
    // Leave existing sidecars alone. Only the temporary mux input is needed for M4A.
    if (![file.pathExtension.lowercaseString isEqualToString:@"m4a"])
        YMStoreArtwork(file, cover);
}
