#import "Headers.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// A single preference keeps the bookmark and the displayed path together.
static NSString *const YMFolderKey = @"YMFilesDestination";

NSDictionary *YMChosenFolder(void) {
    return [NSUserDefaults.standardUserDefaults dictionaryForKey:YMFolderKey];
}

static BOOL YMFolderWritable(NSURL *folder) {
    NSNumber *directory = nil;
    return folder.isFileURL && [folder getResourceValue:&directory forKey:NSURLIsDirectoryKey error:nil]
        && directory.boolValue && [NSFileManager.defaultManager isWritableFileAtPath:folder.path];
}

static BOOL YMRememberFolder(NSURL *url) {
    NSData *data = [url bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark
                includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
    if (!data) return NO;
    [NSUserDefaults.standardUserDefaults setObject:@{@"bookmark":data, @"path":url.path} forKey:YMFolderKey];
    return YES;
}

// Called on the mux worker, after the local library file has closed.
BOOL YMExportDownload(NSURL *source, NSDictionary *selection) {
    if (!selection) return YES;
    NSData *data = selection[@"bookmark"];
    if (![data isKindOfClass:NSData.class]) return NO;
    BOOL stale = NO;
    NSURL *folder = [NSURL URLByResolvingBookmarkData:data options:NSURLBookmarkResolutionWithoutUI
                      relativeToURL:nil bookmarkDataIsStale:&stale error:nil];
    BOOL scoped = [folder startAccessingSecurityScopedResource];
    if (!scoped && !YMFolderWritable(folder)) return NO;
    __block BOOL saved = NO;
    @try {
        if (stale || ![selection[@"path"] isEqual:folder.path]) {
            dispatch_sync(dispatch_get_main_queue(), ^{
                if ([selection isEqual:YMChosenFolder()] && !YMRememberFolder(folder))
                    YouModSendError(@"Select your download folder again to renew access.");
            });
        }
        if ([folder.URLByResolvingSymlinksInPath.path isEqual:source.URLByDeletingLastPathComponent.URLByResolvingSymlinksInPath.path])
            return YES;
        NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
        [coordinator coordinateWritingItemAtURL:folder options:NSFileCoordinatorWritingForMerging
            error:nil byAccessor:^(NSURL *directory) {
                NSFileManager *manager = NSFileManager.defaultManager;
                NSString *name = source.lastPathComponent;
                NSURL *target = [directory URLByAppendingPathComponent:name];
                for (NSUInteger n = 2; [manager fileExistsAtPath:target.path]; n++) {
                    NSString *next = [NSString stringWithFormat:@"%@ %lu.%@", name.stringByDeletingPathExtension,
                                      (unsigned long)n, name.pathExtension];
                    target = [directory URLByAppendingPathComponent:next];
                }
                saved = [manager copyItemAtURL:source toURL:target error:nil];
            }];
    } @finally {
        if (scoped) [folder stopAccessingSecurityScopedResource];
    }
    return saved;
}

@interface YMFolderController : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic, copy) NSString *selectionStatus;
@end

@implementation YMFolderController
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return 2; }
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    NSString *location = YMChosenFolder()[@"path"];
    if (!location.length) {
        NSURL *plist = [NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"Info.plist"];
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfURL:plist];
        NSString *name = info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"] ?: @"YouTube";
        BOOL visible = [info[@"UIFileSharingEnabled"] boolValue] && [info[@"LSSupportsOpeningDocumentsInPlace"] boolValue];
        location = visible ? [NSString stringWithFormat:@"Default: On My iPhone › %@ › YouMod_Downloads", name]
            : @"Default: App Documents › YouMod_Downloads\nThis installation may hide Documents in Files. Choose an accessible folder below iCloud Drive or On My iPhone.";
    }
    NSString *status = self.selectionStatus.length ? [self.selectionStatus stringByAppendingString:@"\n\n"] : @"";
    return [NSString stringWithFormat:@"%@%@\n\nDownloads save once in the library. Choosing another folder adds a separate copy.", status, location];
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text = index.row ? @"Restore Default Location" : @"Choose Folder…";
    cell.textLabel.textColor = table.tintColor;
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index {
    [table deselectRowAtIndexPath:index animated:YES];
    if (index.row) {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:YMFolderKey];
        self.selectionStatus = @"Default location restored.";
        [table reloadData];
        return;
    }
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    picker.modalPresentationStyle = UIModalPresentationFullScreen;
    self.selectionStatus = nil;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    picker.delegate = nil;
    NSURL *folder = urls.firstObject;
    BOOL scoped = [folder startAccessingSecurityScopedResource];
    if (!folder.isFileURL) {
        self.selectionStatus = @"Files returned no folder. Your location is unchanged.";
    } else if (!scoped && !YMFolderWritable(folder)) {
        self.selectionStatus = @"No write access. Try a new folder in iCloud Drive or On My iPhone.";
    } else if ([folder.URLByResolvingSymlinksInPath.path isEqual:YouModDownloadsDirectoryURL().URLByResolvingSymlinksInPath.path]) {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:YMFolderKey];
        self.selectionStatus = @"Library selected.";
    } else if (!YMRememberFolder(folder)) {
        self.selectionStatus = @"Could not save folder access. Your location is unchanged.";
    } else {
        self.selectionStatus = @"Folder saved.";
    }
    if (scoped) [folder stopAccessingSecurityScopedResource];
    [self.tableView reloadData];
    if (picker.presentingViewController && !picker.isBeingDismissed)
        [picker dismissViewControllerAnimated:YES completion:nil];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker {
    self.selectionStatus = @"No folder selected. Your location is unchanged.";
    [self.tableView reloadData];
}
@end

void YMShowFolderSettings(UIViewController *vc) {
    YMFolderController *screen = [[YMFolderController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    screen.title = @"Download Location";
    YMPushOntoHost(screen, vc);
}
