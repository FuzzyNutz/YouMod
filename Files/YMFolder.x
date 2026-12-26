#import "Headers.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// A single preference keeps the bookmark and the displayed path together.
static NSString *const YMFolderKey = @"YMFilesDestination";

NSDictionary *YMChosenFolder(void) {
    return [NSUserDefaults.standardUserDefaults dictionaryForKey:YMFolderKey];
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
    if (![folder startAccessingSecurityScopedResource]) return NO;
    __block BOOL saved = NO;
    @try {
        if (stale || ![selection[@"path"] isEqual:folder.path]) {
            dispatch_sync(dispatch_get_main_queue(), ^{
                if ([selection isEqual:YMChosenFolder()] && !YMRememberFolder(folder))
                    YouModSendError(@"Select your download folder again to renew access.");
            });
        }
        if ([folder.URLByStandardizingPath.path isEqual:source.URLByDeletingLastPathComponent.URLByStandardizingPath.path])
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
        [folder stopAccessingSecurityScopedResource];
    }
    return saved;
}

@interface YMFolderController : UITableViewController <UIDocumentPickerDelegate>
@end

@implementation YMFolderController
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return 2; }
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    NSString *path = YMChosenFolder()[@"path"] ?: YouModDownloadsDirectoryURL().path;
    return [path stringByAppendingString:@"\n\nFiles downloads stay in the library. Choosing another folder also saves a copy there. Photos is unchanged."];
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
        [table reloadData];
        return;
    }
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *folder = urls.firstObject;
    BOOL scoped = [folder startAccessingSecurityScopedResource];
    BOOL ok = scoped && YMRememberFolder(folder);
    if (scoped) [folder stopAccessingSecurityScopedResource];
    if (!ok) YouModSendError(@"Could not retain access. Choose another folder.");
    [self.tableView reloadData];
}
@end

void YMShowFolderSettings(UIViewController *vc) {
    YMFolderController *screen = [[YMFolderController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    screen.title = @"Download Location";
    [vc.navigationController pushViewController:screen animated:YES];
}
