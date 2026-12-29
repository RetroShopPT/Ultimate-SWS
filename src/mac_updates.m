// Optional macOS-only application menu. SDL owns NSApp and its delegate.
#import <AppKit/AppKit.h>
#import <Sparkle/Sparkle.h>

static NSString *const BetaKey = @"UltimateSWSIncludeBeta";

@interface SWSUpdates : NSObject <SPUUpdaterDelegate, NSMenuItemValidation>
@property(nonatomic, strong) SPUStandardUpdaterController *controller;
@end

@implementation SWSUpdates
- (NSSet<NSString *> *)allowedChannelsForUpdater:(SPUUpdater *)updater {
    return [NSUserDefaults.standardUserDefaults boolForKey:BetaKey] ?
        [NSSet setWithObject:@"beta"] : [NSSet set];
}
- (void)toggleBeta:(NSMenuItem *)item {
    NSUserDefaults *settings = NSUserDefaults.standardUserDefaults;
    [settings setBool:![settings boolForKey:BetaKey] forKey:BetaKey];
    if (self.controller.updater.automaticallyChecksForUpdates)
        [self.controller.updater resetUpdateCycleAfterShortDelay];
}
- (void)toggleAutomatic:(NSMenuItem *)item {
    SPUUpdater *updater = self.controller.updater;
    updater.automaticallyChecksForUpdates = !updater.automaticallyChecksForUpdates;
}
- (BOOL)validateMenuItem:(NSMenuItem *)item {
    if (item.action == @selector(toggleBeta:)) {
        item.state = [NSUserDefaults.standardUserDefaults boolForKey:BetaKey] ?
            NSControlStateValueOn : NSControlStateValueOff;
    } else if (item.action == @selector(toggleAutomatic:)) {
        item.state = self.controller.updater.automaticallyChecksForUpdates ?
            NSControlStateValueOn : NSControlStateValueOff;
    }
    return self.controller.updater.canCheckForUpdates;
}
@end

void swos_install_updates(void) {
    static SWSUpdates *updates;
    @autoreleasepool {
        NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
        if (!menu || updates || ![NSBundle.mainBundle objectForInfoDictionaryKey:@"SUFeedURL"])
            return;
        updates = [SWSUpdates new];
        updates.controller = [[SPUStandardUpdaterController alloc]
            initWithStartingUpdater:YES updaterDelegate:updates userDriverDelegate:nil];
        NSInteger index = MIN(1, menu.numberOfItems);
        [menu insertItem:NSMenuItem.separatorItem atIndex:index++];
        [menu insertItemWithTitle:@"Check for Updates…" action:@selector(checkForUpdates:)
                    keyEquivalent:@"" atIndex:index++].target = updates.controller;
        [menu insertItemWithTitle:@"Automatically Check for Updates" action:@selector(toggleAutomatic:)
                    keyEquivalent:@"" atIndex:index++].target = updates;
        [menu insertItemWithTitle:@"Include Beta Updates" action:@selector(toggleBeta:)
                    keyEquivalent:@"" atIndex:index++].target = updates;
        [menu insertItem:NSMenuItem.separatorItem atIndex:index];
    }
}
