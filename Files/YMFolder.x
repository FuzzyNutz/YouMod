#import "Headers.h"
#import "Headers/YMArtwork.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString *YMKey(BOOL audio) { return audio ? @"YMExternalAudio" : @"YMExternalVideo"; }
static NSString *YMChild(BOOL audio) { return audio ? @"YouMod Music" : @"YouMod Videos"; }

NSDictionary *YMChosenFolder(BOOL audio) {
    return [NSUserDefaults.standardUserDefaults dictionaryForKey:YMKey(audio)];
}

static BOOL YMSame(NSURL *a, NSURL *b) {
    return [a.URLByResolvingSymlinksInPath.path isEqual:b.URLByResolvingSymlinksInPath.path];
}

static BOOL YMRegular(NSURL *file) {
    NSDictionary *attr = [NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil];
    return [attr[NSFileType] isEqual:NSFileTypeRegular];
}

static BOOL YMMatches(NSURL *url, BOOL audio) {
    return [(audio ? @[@"m4a",@"mka"] : @[@"mp4",@"mkv"]) containsObject:url.pathExtension.lowercaseString];
}

static NSArray *YMList(NSURL *dir, BOOL audio) {
    if (!dir) return @[];
    NSMutableArray *files = [NSMutableArray array];
    for (NSURL *url in [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir includingPropertiesForKeys:nil
                             options:NSDirectoryEnumerationSkipsHiddenFiles error:nil]) {
        if (YMMatches(url, audio) && YMRegular(url)) [files addObject:url];
    }
    return files;
}

// A player can outlive its library screen. Hold at most one active grant per type,
// releasing the old grant on disconnection or replacement.
@interface YMDirectoryGrant : NSObject
@property(nonatomic,strong) NSURL *parent;
@property(nonatomic,strong) NSURL *dir;
@property(nonatomic,copy) NSData *bookmark;
@property(nonatomic) BOOL scoped;
@end
@implementation YMDirectoryGrant
- (void)dealloc { if (_scoped) [_parent stopAccessingSecurityScopedResource]; }
@end

static YMDirectoryGrant *grants[2];

static NSDictionary *YMSaveGrant(YMDirectoryGrant *grant, BOOL audio) {
    NSData *data = [grant.parent bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark
                     includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
    if (!data) return nil;
    NSDictionary *entry = @{@"bookmark":data, @"path":grant.dir.path, @"audio":@(audio)};
    grant.bookmark = data;
    @synchronized(YMDirectoryGrant.class) {
        [NSUserDefaults.standardUserDefaults setObject:entry forKey:YMKey(audio)];
        grants[audio] = grant;
    }
    return entry;
}

static YMDirectoryGrant *YMOpen(NSURL *parent, BOOL audio, BOOL create) {
    if (!parent.isFileURL) return nil;
    YMDirectoryGrant *grant = [YMDirectoryGrant new];
    grant.parent = parent;
    grant.scoped = [parent startAccessingSecurityScopedResource];
    NSURL *dir = [parent.lastPathComponent isEqual:YMChild(audio)] ? parent :
        [parent URLByAppendingPathComponent:YMChild(audio) isDirectory:YES];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (create && ![fm fileExistsAtPath:dir.path] &&
        ![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:nil error:nil]) return nil;
    if (![[fm attributesOfItemAtPath:dir.path error:nil][NSFileType] isEqual:NSFileTypeDirectory]) return nil;
    grant.dir = dir;
    return grant;
}

static YMDirectoryGrant *YMResolve(NSDictionary *entry) {
    NSData *data = entry[@"bookmark"];
    if (![data isKindOfClass:NSData.class]) return nil;
    BOOL audio = [entry[@"audio"] boolValue];
    @synchronized(YMDirectoryGrant.class) {
        if (![entry isEqual:YMChosenFolder(audio)]) return nil;
        YMDirectoryGrant *old = grants[audio];
        if ([old.bookmark isEqual:data] && [NSFileManager.defaultManager isReadableFileAtPath:old.dir.path])
            return old;
        grants[audio] = nil;
        BOOL stale = NO;
        NSURL *parent = [NSURL URLByResolvingBookmarkData:data options:NSURLBookmarkResolutionWithoutUI
                         relativeToURL:nil bookmarkDataIsStale:&stale error:nil];
        YMDirectoryGrant *grant = YMOpen(parent,audio,NO);
        if (!grant) return nil;
        grant.bookmark = data;
        grants[audio] = grant;
        if (stale || ![entry[@"path"] isEqual:grant.dir.path]) YMSaveGrant(grant,audio);
        return grant;
    }
}

static void YMReset(BOOL audio) {
    @synchronized(YMDirectoryGrant.class) {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:YMKey(audio)];
        grants[audio] = nil;
    }
}

static BOOL YMProbe(NSURL *dir) {
    if (!dir) return NO;
    NSURL *probe = [dir URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
    NSData *data = [@"YouMod" dataUsingEncoding:NSUTF8StringEncoding];
    if (![data writeToURL:probe options:NSDataWritingWithoutOverwriting error:nil]) return NO;
    BOOL ok = [[NSData dataWithContentsOfURL:probe] isEqual:data];
    return [NSFileManager.defaultManager removeItemAtURL:probe error:nil] && ok;
}

NSArray<NSURL *> *YMAllMedia(void) {
    NSMutableArray *all = [NSMutableArray array];
    for (int audio = 0; audio <= 1; audio++) {
        [all addObjectsFromArray:YMList(YouModDownloadsDirectoryURL(),audio)];
        YMDirectoryGrant *grant = YMResolve(YMChosenFolder(audio));
        if (grant) [all addObjectsFromArray:YMList(grant.dir,audio)];
    }
    return all;
}

BOOL YMIsLocal(NSURL *file) {
    return YMSame(file.URLByDeletingLastPathComponent,YouModDownloadsDirectoryURL());
}

NSString *YMMediaKey(NSURL *file) {
    return YMIsLocal(file) ? file.lastPathComponent : [@"external:" stringByAppendingString:file.path];
}

// Never overwrite a destination. Stage under a hidden unique name, then verify
// the final bytes before removing the source. A failed move keeps the original.
static BOOL YMCopyChecked(NSURL *from, NSURL *to) {
    NSFileManager *fm = NSFileManager.defaultManager;
    if ([fm fileExistsAtPath:to.path] || !YMRegular(from)) return NO;
    NSURL *tmp = [to.URLByDeletingLastPathComponent URLByAppendingPathComponent:
        [@".ym-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    if (![fm copyItemAtURL:from toURL:tmp error:nil] ||
        !YMRegular(tmp) || ![fm contentsEqualAtPath:from.path andPath:tmp.path] ||
        ![fm moveItemAtURL:tmp toURL:to error:nil]) {
        [fm removeItemAtURL:tmp error:nil];
        return NO;
    }
    // A provider can implement a rename as another copy.
    return YMRegular(to) && [fm contentsEqualAtPath:from.path andPath:to.path];
}

static NSURL *YMTransfer(NSURL *source, NSURL *dir, BOOL migrating) {
    if (!dir || !YMRegular(source) || YMSame(source.URLByDeletingLastPathComponent,dir)) return nil;
    __block NSURL *result = nil;
    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
    [coordinator coordinateWritingItemAtURL:source options:NSFileCoordinatorWritingForMoving
        writingItemAtURL:dir options:NSFileCoordinatorWritingForMerging error:nil
        byAccessor:^(NSURL *from, NSURL *directory) {
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *name = from.lastPathComponent;
        NSURL *to = [directory URLByAppendingPathComponent:name];
        for (NSUInteger n = 2; [fm fileExistsAtPath:to.path] || [fm fileExistsAtPath:YMArtworkURL(to).path]; n++) {
            if (migrating || n > 1000) return;
            NSString *base = name.stringByDeletingPathExtension;
            NSRange tag = [base rangeOfString:@" \\[[A-Za-z0-9_-]{11}\\]$" options:NSRegularExpressionSearch];
            NSMutableString *next = base.mutableCopy;
            [next insertString:[NSString stringWithFormat:@" %lu",(unsigned long)n]
                       atIndex:tag.location == NSNotFound ? base.length : tag.location];
            to = [directory URLByAppendingPathComponent:[next stringByAppendingPathExtension:name.pathExtension]];
        }
        NSURL *art = YMArtworkURL(from);
        BOOL hasArt = YMRegular(art);
        if (!YMCopyChecked(from,to)) return;
        if (hasArt && !YMCopyChecked(art,YMArtworkURL(to))) {
            // Only roll back our own matching copy while the source is still intact.
            if (YMRegular(from) && YMRegular(to) && [fm contentsEqualAtPath:from.path andPath:to.path])
                [fm removeItemAtURL:to error:nil];
            return;
        }
        NSDictionary *metadata = [YMLibraryHelpers metadataForURL:from];
        if (![fm removeItemAtURL:from error:nil]) return;
        if (hasArt) [fm removeItemAtURL:art error:nil];
        [YMLibraryHelpers setMetadataForURL:to entry:metadata];
        [YMLibraryHelpers setMetadataForURL:from entry:nil];
        result = to;
    }];
    return result;
}

NSURL *YMFinishStorage(NSURL *source, NSDictionary *entry) {
    if (!entry) return source;
    if (!YMMatches(source,[entry[@"audio"] boolValue])) return nil;
    YMDirectoryGrant *grant = YMResolve(entry);
    return YMTransfer(source,grant.dir,NO);
}

// UI
// Keep the signed identity visible to the system picker while it is presented.
static __weak UIDocumentPickerViewController *activePicker;
static BOOL creatingPicker;
BOOL YMFolderPickerActive(void) { return NSThread.isMainThread && (creatingPicker || activePicker != nil); }

@interface YMFolderController : UITableViewController <UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate>
@property(nonatomic) BOOL audio;
@property(nonatomic) BOOL moving;
@property(nonatomic,strong) NSMutableDictionary *status;
@end

@implementation YMFolderController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.status = [NSMutableDictionary dictionary];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return 2; }
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return YMChosenFolder(section == 0) ? 5 : 1;
}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
    return section ? @"Videos" : @"Music";
}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    BOOL audio = section == 0;
    NSString *path = YMChosenFolder(audio)[@"path"] ?: @"YouTube › YouMod_Downloads";
    NSString *state = self.status[@(audio)] ?: (YMChosenFolder(audio) ? @"Tap Check Access to verify" : @"Local storage");
    return [NSString stringWithFormat:@"%@\n%@\n\nSelect an independent folder in Files. YouMod uses a subfolder named “%@”. Only new Files downloads change location. Restoring local storage disconnects the folder without deleting files.",state,path,YMChild(audio)];
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text = @[@"Choose Folder…",@"Check Access",@"Move Local Files Here…",@"Move Files Back to YouTube…",@"Restore Local Storage"][ip.row];
    cell.textLabel.textColor = self.moving ? UIColor.secondaryLabelColor : table.tintColor;
    cell.textLabel.adjustsFontSizeToFitWidth = YES;
    return cell;
}
- (void)report:(NSString *)message {
    self.status[@(self.audio)] = message;
    [self.tableView reloadData];
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [table deselectRowAtIndexPath:ip animated:YES];
    if (self.moving) return;
    self.audio = ip.section == 0;
    if (YMDownloadIsBusy() || YMDownloadQueueCount()) {
        [self report:@"Finish or clear the download queue before changing storage."];
        return;
    }
    if (ip.row == 4) {
        YMReset(self.audio);
        [self report:@"Local storage restored. External files were left in place."];
        return;
    }
    if (ip.row == 0) {
        UIDocumentPickerViewController *picker = nil;
        creatingPicker = YES;
        @try {
            picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];
            activePicker = picker;
        } @finally { creatingPicker = NO; }
        picker.delegate = self;
        picker.modalPresentationStyle = UIModalPresentationFormSheet;
        picker.presentationController.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
        return;
    }
    YMDirectoryGrant *grant = YMResolve(YMChosenFolder(self.audio));
    if (!YMProbe(grant.dir)) {
        [self report:@"Access unavailable. Choose the folder again."];
        return;
    }
    if (ip.row == 1) { [self report:@"Connected • Read and write verified"]; return; }
    BOOL back = ip.row == 3;
    NSURL *local = YouModDownloadsDirectoryURL();
    NSArray *files = YMList(back ? grant.dir : local,self.audio);
    if (!files.count) { [self report:@"No matching files to move."]; return; }
    NSURL *target = back ? local : grant.dir;
    NSString *message = [NSString stringWithFormat:@"Move %lu %@ files to %@? This includes all matching files in %@, even private items. Files outside YouTube can be opened directly in Files. Each original is removed only after verification. Name conflicts stay in place. Keep YouTube open.",
        (unsigned long)files.count,self.audio ? @"music" : @"video",target.path,back ? grant.dir.path : local.lastPathComponent];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Move existing downloads?" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Move" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        if (YMDownloadIsBusy() || YMDownloadQueueCount()) { [self report:@"Wait for downloads to finish."]; return; }
        self.moving = YES;
        self.navigationItem.hidesBackButton = YES;
        [self report:@"Moving and verifying files…"];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0), ^{
            NSUInteger moved = 0;
            for (NSURL *file in files) @autoreleasepool {
                if (YMTransfer(file,target,YES)) moved++;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                self.moving = NO;
                self.navigationItem.hidesBackButton = NO;
                [self report:[NSString stringWithFormat:@"Moved %lu of %lu. Conflicts or failed moves retain their originals.",
                              (unsigned long)moved,(unsigned long)files.count]];
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    activePicker = nil;
    NSURL *folder = urls.firstObject;
    NSString *home = [NSURL fileURLWithPath:NSHomeDirectory()].URLByResolvingSymlinksInPath.path;
    if (!folder.isFileURL || [folder.URLByResolvingSymlinksInPath.path isEqual:home] || [folder.URLByResolvingSymlinksInPath.path hasPrefix:[home stringByAppendingString:@"/"]]) {
        [self report:@"Choose a folder outside YouTube in On My iPhone or iCloud Drive."];
        return;
    }
    YMDirectoryGrant *grant = YMOpen(folder,self.audio,YES);
    if (!YMProbe(grant.dir)) {
        [self report:@"Could not write and read a test file. Previous location unchanged."];
    } else if (!YMSaveGrant(grant,self.audio)) {
        [self report:@"Files did not grant persistent access. Previous location unchanged."];
    } else {
        [self report:@"Connected • New downloads will save here."];
    }
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)controller { activePicker = nil; }
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker {
    activePicker = nil;
    [self report:@"Cancelled. Location unchanged."];
}
@end

void YMShowFolderSettings(UIViewController *vc) {
    YMFolderController *screen = [[YMFolderController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    screen.title = @"Download Location";
    YMPushOntoHost(screen, vc);
}
