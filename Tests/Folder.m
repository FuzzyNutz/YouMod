#import <Foundation/Foundation.h>
#import <assert.h>
#import "../Files/Headers/YMArtwork.h"
static void YouModSendError(NSString *message) { NSLog(@"%@", message); }
#import "folder.inc"
int main(int argc, char **argv) {
    @autoreleasepool {
        NSURL *folder = [NSURL fileURLWithPath:@"destination" isDirectory:YES];
        NSURL *audio = [NSURL fileURLWithPath:@"result.m4a"];
        NSURL *video = [NSURL fileURLWithPath:@"result.mp4"];
        NSData *a = [@"art-a" dataUsingEncoding:NSUTF8StringEncoding];
        NSData *v = [@"art-v" dataUsingEncoding:NSUTF8StringEncoding];
        assert(YMFolderWritable(folder));
        assert(!YMFolderWritable(nil));
        assert(!YMFolderWritable(audio));
        if (argc == 1) {
            [NSUserDefaults.standardUserDefaults removeObjectForKey:YMFolderKey];
            assert(YMChosenFolder() == nil);
            NSFileManager *fm = NSFileManager.defaultManager;
            NSSet *before = [NSSet setWithArray:[fm contentsOfDirectoryAtPath:@"." error:nil]];
            assert(YMExportDownload(audio, YMChosenFolder()));
            assert(YMExportDownload(video, YMChosenFolder()));
            assert([before isEqual:[NSSet setWithArray:[fm contentsOfDirectoryAtPath:@"." error:nil]]]);
            assert(![fm fileExistsAtPath:@"Downloaded"]);
            assert(YMRememberFolder(audio.URLByDeletingLastPathComponent));
            assert(YMExportDownload(audio, YMChosenFolder()));
            assert(![fm fileExistsAtPath:@"result 2.m4a"]);
            YMStoreArtwork(audio, a);
            YMStoreArtwork(video, v);
            assert(YMRememberFolder(folder));
            assert([YMChosenFolder() writeToFile:@"selection.plist" atomically:YES]);
            return 0;
        }
        NSDictionary *saved = [NSDictionary dictionaryWithContentsOfFile:@"selection.plist"];
        assert(saved);
        assert([[NSData dataWithContentsOfURL:YMArtworkURL(audio)] isEqual:a]);
        NSURL *renamed = [NSURL fileURLWithPath:@"renamed.m4a"];
        YMMoveArtwork(audio, renamed);
        assert(![NSData dataWithContentsOfURL:YMArtworkURL(audio)]);
        assert([[NSData dataWithContentsOfURL:YMArtworkURL(renamed)] isEqual:a]);
        YMStoreArtwork(renamed, nil);
        assert(![NSData dataWithContentsOfURL:YMArtworkURL(renamed)]);
        assert([[NSData dataWithContentsOfURL:YMArtworkURL(video)] isEqual:v]);
        NSURL *source = [NSURL fileURLWithPath:@"result.m4a"];
        assert(YMExportDownload(source, nil));
        assert(!YMExportDownload(source, @{}));
        assert(YMExportDownload(source, saved));
        assert(YMExportDownload(source, saved));
        assert(YMExportDownload([NSURL fileURLWithPath:@"result.mp4"], saved));
        assert([NSFileManager.defaultManager contentsEqualAtPath:source.path andPath:@"destination/result 2.m4a"]);
        assert([NSFileManager.defaultManager contentsEqualAtPath:@"result.mp4" andPath:@"destination/result.mp4"]);
    }
    return 0;
}
