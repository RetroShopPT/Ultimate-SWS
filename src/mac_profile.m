// Manual, local save snapshots. The engine supplies the active profile path.
#import <AppKit/AppKit.h>

static NSURL *failure(NSError **error, NSString *message) {
    if (error) *error = [NSError errorWithDomain:@"UltimateSWS.Profile" code:1
        userInfo:@{NSLocalizedDescriptionKey:message}];
    return nil;
}

// Check every entry before copying. Links and special files are never followed.
static BOOL regularTree(NSURL *url, NSError **error) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSDictionary *attrs = [fm attributesOfItemAtPath:url.path error:error];
    if (!attrs) return NO;
    if ([attrs.fileType isEqual:NSFileTypeRegular]) return YES;
    if (![attrs.fileType isEqual:NSFileTypeDirectory]) {
        failure(error, @"The save folder contains a link or a special file.");
        return NO;
    }
    NSArray *children = [fm contentsOfDirectoryAtURL:url includingPropertiesForKeys:nil options:0 error:error];
    if (!children) return NO;
    for (NSURL *child in children) if (!regularTree(child, error)) return NO;
    return YES;
}

NSURL *sws_snapshot(NSURL *profile, NSError **error) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *save = [profile URLByAppendingPathComponent:@"save"];
    NSURL *backups = [profile URLByAppendingPathComponent:@"Backups"];
    for (NSURL *dir in @[profile, save]) {
        if (![[fm attributesOfItemAtPath:dir.path error:nil].fileType isEqual:NSFileTypeDirectory])
            return failure(error, @"The profile and save folders must be local directories, without links.");
    }
    if (!regularTree(save, error)) return nil;
    NSArray *entries = [fm contentsOfDirectoryAtPath:save.path error:error];
    if (!entries) return nil;
    if (!entries.count) return failure(error, @"Save a game first, then try again.");
    if (![fm fileExistsAtPath:backups.path] &&
        ![fm createDirectoryAtURL:backups withIntermediateDirectories:NO
                       attributes:@{NSFilePosixPermissions:@0700} error:error]) return nil;
    if (![[fm attributesOfItemAtPath:backups.path error:nil].fileType isEqual:NSFileTypeDirectory])
        return failure(error, @"Backups must be a directory inside the profile.");
    NSString *token = NSUUID.UUID.UUIDString;
    NSURL *stage = [backups URLByAppendingPathComponent:[@".partial-" stringByAppendingString:token]];
    NSISO8601DateFormatter *format = [NSISO8601DateFormatter new];
    NSString *stamp = [[format stringFromDate:NSDate.date] stringByReplacingOccurrencesOfString:@":" withString:@"-"];
    NSString *name = [NSString stringWithFormat:@"Saves %@ %@", stamp, [token substringToIndex:8]];
    NSURL *dest = [backups URLByAppendingPathComponent:name];
    BOOL copied = [fm copyItemAtURL:save toURL:stage error:error];
    if (copied && regularTree(stage, error) && regularTree(save, error)) {
        if (![fm contentsEqualAtPath:save.path andPath:stage.path])
            failure(error, @"The saves changed during the copy. Please try again.");
        else if ([fm moveItemAtURL:stage toURL:dest error:error]) return dest;
    }
    [fm removeItemAtURL:stage error:nil];
    return nil;
}

@interface SWSProfile : NSObject
@property(nonatomic, strong) NSURL *root;
@property(nonatomic) BOOL busy;
@end

@implementation SWSProfile
- (void)showSaves:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[self.root URLByAppendingPathComponent:@"save"]];
}
- (void)backupSaves:(id)sender {
    if (self.busy) return;
    self.busy = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSError *error = nil;
        NSURL *dest = sws_snapshot(self.root, &error);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            if (dest) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[dest]];
            else [[NSAlert alertWithError:error] runModal];
        });
    });
}
@end

void swos_install_profile_menu(const char *userDir) {
    static SWSProfile *profile;
    @autoreleasepool {
        if (!userDir || userDir[0] != '/' || profile) return;
        NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
        NSString *path = [NSString stringWithUTF8String:userDir];
        if (!menu || !path.length) return;
        profile = [SWSProfile new];
        profile.root = [NSURL fileURLWithPath:path isDirectory:YES];
        NSInteger position = MIN(1, menu.numberOfItems);
        [menu insertItem:NSMenuItem.separatorItem atIndex:position++];
        [menu insertItemWithTitle:@"Show Saves in Finder" action:@selector(showSaves:)
                    keyEquivalent:@"" atIndex:position++].target = profile;
        [menu insertItemWithTitle:@"Back Up Saves" action:@selector(backupSaves:)
                    keyEquivalent:@"" atIndex:position++].target = profile;
        if (position == menu.numberOfItems || ![menu itemAtIndex:position].isSeparatorItem)
            [menu insertItem:NSMenuItem.separatorItem atIndex:position];
    }
}
