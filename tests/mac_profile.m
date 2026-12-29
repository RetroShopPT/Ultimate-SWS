#import <AppKit/AppKit.h>
#include <assert.h>

void swos_install_profile_menu(const char *);
NSURL *sws_snapshot(NSURL *, NSError **);

static void rejects(NSURL *profile) {
    NSError *error = nil;
    assert(!sws_snapshot(profile, &error) && error.localizedDescription.length);
}

int main(void) {
    @autoreleasepool {
        NSFileManager *fm = NSFileManager.defaultManager;
        NSURL *profile = [fm.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSURL *save = [profile URLByAppendingPathComponent:@"save"];
        NSURL *nested = [save URLByAppendingPathComponent:@"Season 1"];
        NSURL *game = [nested URLByAppendingPathComponent:@"Época.sav"];
        NSURL *link = [save URLByAppendingPathComponent:@"external"];
        NSURL *backups = [profile URLByAppendingPathComponent:@"Backups"];
        NSData *bytes = [@"first" dataUsingEncoding:NSUTF8StringEncoding];
        assert([fm createDirectoryAtURL:save withIntermediateDirectories:YES attributes:nil error:nil]);
        rejects(profile);
        assert([fm createDirectoryAtURL:nested withIntermediateDirectories:NO attributes:nil error:nil]);
        assert([bytes writeToURL:game atomically:YES]);
        assert([fm createSymbolicLinkAtURL:link withDestinationURL:profile error:nil]);
        rejects(profile);
        assert([fm removeItemAtURL:link error:nil]);
        assert([fm createSymbolicLinkAtURL:backups withDestinationURL:save error:nil]);
        rejects(profile);
        assert([fm removeItemAtURL:backups error:nil]);
        NSURL *first = sws_snapshot(profile, nil);
        assert(first && [fm contentsEqualAtPath:save.path andPath:first.path]);
        assert([@"second" writeToURL:game atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        NSURL *second = sws_snapshot(profile, nil);
        assert(second && ![second isEqual:first]);
        assert([fm contentsEqualAtPath:save.path andPath:second.path]);
        assert([[NSData dataWithContentsOfURL:[first URLByAppendingPathComponent:@"Season 1/Época.sav"]] isEqual:bytes]);
        assert([fm contentsOfDirectoryAtPath:backups.path error:nil].count == 2);
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        NSMenu *bar = [NSMenu new];
        NSMenuItem *app = [bar addItemWithTitle:@"Test" action:NULL keyEquivalent:@""];
        NSMenu *menu = app.submenu = [NSMenu new];
        NSApp.mainMenu = bar;
        swos_install_profile_menu(".");
        assert(menu.numberOfItems == 0);
        swos_install_profile_menu(profile.fileSystemRepresentation);
        swos_install_profile_menu(profile.fileSystemRepresentation);
        assert(menu.numberOfItems == 4 && [menu itemWithTitle:@"Back Up Saves"].target);
        assert([fm removeItemAtURL:profile error:nil]);
        puts("PASS isolated snapshots, Unicode, previous version, empty saves, unsafe links, single menu");
    }
}
