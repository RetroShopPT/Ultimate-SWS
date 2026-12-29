// Compile with the real menu implementation in a separate test-only bundle.
// No windows, network requests or real game defaults are needed.
#import <AppKit/AppKit.h>
#import <Sparkle/Sparkle.h>
#include <assert.h>

void swos_install_updates(void);

int main(void) {
    @autoreleasepool {
        assert([NSBundle.mainBundle.bundleIdentifier hasPrefix:@"org.example."]);
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        NSMenu *bar = [NSMenu new];
        NSMenuItem *app = [bar addItemWithTitle:@"Test" action:NULL keyEquivalent:@""];
        NSMenu *menu = app.submenu = [NSMenu new];
        NSApp.mainMenu = bar;
        swos_install_updates();
        swos_install_updates();
        assert(menu.numberOfItems == 5);
        NSMenuItem *manual = [menu itemAtIndex:1];
        NSMenuItem *automatic = [menu itemAtIndex:2];
        NSMenuItem *beta = [menu itemAtIndex:3];
        assert(manual.action == @selector(checkForUpdates:));
        SPUStandardUpdaterController *controller = manual.target;
        assert(controller.updater && !controller.updater.automaticallyChecksForUpdates);
        assert(automatic.target && automatic.target == beta.target);
        id<SPUUpdaterDelegate> delegate = beta.target;
        assert([delegate allowedChannelsForUpdater:controller.updater].count == 0);
        [NSApp sendAction:beta.action to:beta.target from:beta];
        assert([[delegate allowedChannelsForUpdater:controller.updater] isEqual:[NSSet setWithObject:@"beta"]]);
        [NSApp sendAction:beta.action to:beta.target from:beta];
        assert([delegate allowedChannelsForUpdater:controller.updater].count == 0);
        [NSUserDefaults.standardUserDefaults removePersistentDomainForName:NSBundle.mainBundle.bundleIdentifier];
        puts("PASS: one menu, automatic checks off, stable -> beta -> stable");
    }
}
