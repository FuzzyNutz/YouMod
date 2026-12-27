#import <Foundation/Foundation.h>
#import "../Files/Headers/YMArtwork.h"
#include <assert.h>

static NSURL *url(NSString *path) { return [NSURL fileURLWithPath:path]; }
static NSURL *YouModDownloadsDirectoryURL(void) { return url(@"local"); }

@interface YMLibraryHelpers : NSObject
+ (NSDictionary *)metadataForURL:(NSURL *)url;
+ (void)setMetadataForURL:(NSURL *)url entry:(NSDictionary *)entry;
@end
#import "folder.inc"
static NSMutableDictionary *meta;
@implementation YMLibraryHelpers
+ (NSDictionary *)metadataForURL:(NSURL *)u { return meta[YMMediaKey(u)] ?: @{}; }
+ (void)setMetadataForURL:(NSURL *)u entry:(NSDictionary *)entry { meta[YMMediaKey(u)] = entry; }
@end

static BOOL exists(NSURL *f) { return [NSFileManager.defaultManager fileExistsAtPath:f.path]; }
static NSData *bytes(NSURL *f) { return [NSData dataWithContentsOfURL:f]; }
int main(int argc, char **argv) {
    @autoreleasepool {
        NSFileManager *fm = NSFileManager.defaultManager;
        meta = NSMutableDictionary.dictionary;
        NSURL *audio = url(@"local/result [abcdefghijk].m4a");
        NSURL *video = url(@"local/result [abcdefghijk].mp4");
        NSData *data = [@"audio" dataUsingEncoding:NSUTF8StringEncoding];
        NSData *art = [@"art" dataUsingEncoding:NSUTF8StringEncoding];
        if (argc == 1) {
            YMReset(YES);
            YMReset(NO);
            assert([data writeToURL:audio atomically:YES]);
            assert([data writeToURL:video atomically:YES]);
            assert([YMFinishStorage(audio,nil) isEqual:audio]);
            assert(!YMChosenFolder(YES) && !YMChosenFolder(NO));
            assert(!YMOpen(audio,YES,YES));
            YMDirectoryGrant *a = YMOpen(url(@"destination"),YES,YES);
            assert(YMProbe(a.dir));
            assert([YMSaveGrant(a,YES) writeToFile:@"audio.plist" atomically:YES]);
            assert(!YMChosenFolder(NO));
            YMDirectoryGrant *v = YMOpen(url(@"destination"),NO,YES);
            assert(YMProbe(v.dir));
            assert([YMSaveGrant(v,NO) writeToFile:@"video.plist" atomically:YES]);
            return 0;
        }
        for (NSString *name in @[@"audio",@"video"]) {
            NSDictionary *entry = [NSDictionary dictionaryWithContentsOfFile:[name stringByAppendingPathExtension:@"plist"]];
            [NSUserDefaults.standardUserDefaults setObject:entry forKey:YMKey([entry[@"audio"] boolValue])];
        }
        YMDirectoryGrant *a = YMResolve(YMChosenFolder(YES));
        YMDirectoryGrant *v = YMResolve(YMChosenFolder(NO));
        assert(a && v && !YMSame(a.dir,v.dir));
        assert(YMSame(YMOpen(a.dir,YES,YES).dir,a.dir));
        assert(!YMFinishStorage(audio,@{}) && exists(audio));
        assert(!YMTransfer(audio,audio,YES) && exists(audio));
        assert(!YMTransfer(audio,YouModDownloadsDirectoryURL(),YES));
        [YMLibraryHelpers setMetadataForURL:audio entry:@{@"private":@YES}];
        NSURL *song = YMFinishStorage(audio,YMChosenFolder(YES));
        assert(song && !exists(audio) && [bytes(song) isEqual:data] && !exists(YMArtworkURL(song)));
        assert([[YMLibraryHelpers metadataForURL:song][@"private"] boolValue]);
        assert(exists(video) && YMAllMedia().count==2);
        YMStoreArtwork(video,art);
        NSURL *movie = YMFinishStorage(video,YMChosenFolder(NO));
        assert(movie && !exists(video) && !exists(YMArtworkURL(video)));
        assert([bytes(YMArtworkURL(movie)) isEqual:art]);
        assert([art writeToURL:audio atomically:YES]);
        assert(!YMTransfer(audio,a.dir,YES) && exists(audio));
        NSURL *second = YMFinishStorage(audio,YMChosenFolder(YES));
        assert([second.lastPathComponent isEqual:@"result 2 [abcdefghijk].m4a"]);
        assert([bytes(song) isEqual:data] && [bytes(second) isEqual:art]);
        assert(YMAllMedia().count == 3);
        assert(YMTransfer(song,YouModDownloadsDirectoryURL(),YES));
        assert([bytes(audio) isEqual:data] && !exists(song));
        assert([[YMLibraryHelpers metadataForURL:audio][@"private"] boolValue]);
        NSDictionary *old = YMChosenFolder(YES);
        YMReset(YES);
        assert(!YMFinishStorage(audio,old) && exists(audio));
        assert(exists(second) && YMAllMedia().count==2);
        assert([fm moveItemAtURL:v.dir toURL:url(@"disconnected") error:nil]);
        assert([data writeToURL:video atomically:YES]);
        assert(!YMFinishStorage(video,YMChosenFolder(NO)) && exists(video));
        assert(!YMFinishStorage(audio,YMChosenFolder(NO)) && exists(audio));
        NSURL *renamed = url(@"local/renamed.mp4");
        YMStoreArtwork(video,art);
        YMMoveArtwork(video,renamed);
        assert(!exists(YMArtworkURL(video)) && [bytes(YMArtworkURL(renamed)) isEqual:art]);
        YMStoreArtwork(renamed,nil);
        assert(!exists(YMArtworkURL(renamed)));
        YMReset(NO);
        NSLog(@"Storage tests passed");
    }
}
