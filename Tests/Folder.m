#import <Foundation/Foundation.h>
#import <assert.h>
static void YouModSendError(NSString *message) { NSLog(@"%@", message); }
#import "folder.inc"
int main(int argc, char **argv) {
    @autoreleasepool {
        NSURL *folder = [NSURL fileURLWithPath:@"destination" isDirectory:YES];
        if (argc == 1) {
            assert(YMRememberFolder(folder));
            assert([YMChosenFolder() writeToFile:@"selection.plist" atomically:YES]);
            return 0;
        }
        NSDictionary *saved = [NSDictionary dictionaryWithContentsOfFile:@"selection.plist"];
        assert(saved);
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
