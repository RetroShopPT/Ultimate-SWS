// Disposable Sparkle integration driver. This target never links into the game.
#import <AppKit/AppKit.h>
#import <Sparkle/Sparkle.h>

@interface Probe : NSObject <NSApplicationDelegate, SPUUpdaterDelegate, SPUUserDriver>
@property(strong) SPUUpdater *updater;
@end

// Let Sparkle finish its error cleanup before the next check uses this host.
static void finishCheck(void (^ack)(void), int result) {
    ack();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        exit(result);
    });
}

@implementation Probe
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    NSBundle *driver = NSBundle.mainBundle;
    NSURL *root = driver.bundleURL.URLByDeletingLastPathComponent;
    NSBundle *host = [NSBundle bundleWithURL:[root URLByAppendingPathComponent:@"target/Probe.app"]];
    NSDictionary *info = host.infoDictionary;
    if (![driver.bundleIdentifier hasPrefix:@"org.example.port-driver."] ||
        ![host.bundleIdentifier hasPrefix:@"org.example.port-test."] ||
        ![info[@"SURequireSignedFeed"] boolValue] || ![info[@"SUVerifyUpdateBeforeExtraction"] boolValue] ||
        ![[NSURL URLWithString:info[@"SUFeedURL"]].host isEqual:@"127.0.0.1"]) exit(10);
    self.updater = [[SPUUpdater alloc] initWithHostBundle:host applicationBundle:driver
                                              userDriver:self delegate:self];
    NSError *error = nil;
    if (![self.updater startUpdater:&error]) {
        NSLog(@"Startup: %@", error);
        exit(11);
    }
    [self.updater checkForUpdates];
}

- (NSSet<NSString *> *)allowedChannelsForUpdater:(SPUUpdater *)updater {
    return getenv("PROBE_BETA") ? [NSSet setWithObject:@"beta"] : [NSSet set];
}
- (void)showUpdatePermissionRequest:(SPUUpdatePermissionRequest *)req reply:(void (^)(SUUpdatePermissionResponse *))reply { exit(12); }
- (void)showUserInitiatedUpdateCheckWithCancellation:(void (^)(void))cancel {}
- (void)showUpdateFoundWithAppcastItem:(SUAppcastItem *)item state:(SPUUserUpdateState *)state reply:(void (^)(SPUUserUpdateChoice))reply {
    fprintf(stderr, "selected=%s\n", item.versionString.UTF8String);
    NSURL *feed = self.updater.feedURL;
    if (![item.fileURL.host isEqual:feed.host] || ![item.fileURL.port isEqual:feed.port] ||
        ![item.versionString isEqual:NSProcessInfo.processInfo.environment[@"PROBE_EXPECT"]]) exit(13);
    reply(SPUUserUpdateChoiceInstall);
}
- (void)showUpdateReleaseNotesWithDownloadData:(SPUDownloadData *)data {}
- (void)showUpdateReleaseNotesFailedToDownloadWithError:(NSError *)error { exit(14); }
- (void)showUpdateNotFoundWithError:(NSError *)error acknowledgement:(void (^)(void))ack {
    if ([error.domain isEqual:SUSparkleErrorDomain] && error.code == SUNoUpdateError) {
        finishCheck(ack, 20);
        return;
    }
    NSLog(@"Unexpected no-update: %@", error);
    exit(15);
}
- (void)showUpdaterError:(NSError *)error acknowledgement:(void (^)(void))ack {
    for (NSError *e = error; e; e = e.userInfo[NSUnderlyingErrorKey]) {
        NSLog(@"%@ %ld: %@", e.domain, (long)e.code, e.localizedDescription);
        if ([e.domain isEqual:SUSparkleErrorDomain] && (e.code == SUSignatureError || e.code == SUValidationError)) {
            finishCheck(ack, 21);
            return;
        }
    }
    exit(16);
}
- (void)showDownloadInitiatedWithCancellation:(void (^)(void))cancel {}
- (void)showDownloadDidReceiveExpectedContentLength:(uint64_t)n {}
- (void)showDownloadDidReceiveDataOfLength:(uint64_t)n {}
- (void)showDownloadDidStartExtractingUpdate { fprintf(stderr, "extracting\n"); }
- (void)showExtractionReceivedProgress:(double)p {}
- (void)showReadyToInstallAndRelaunch:(void (^)(SPUUserUpdateChoice))reply {
    fprintf(stderr, "installing\n");
    reply(SPUUserUpdateChoiceInstall);
    // LaunchServices may not deliver a quit event to a headless test process.
    // Quit normally after the handoff. The parent verifies the actual replacement.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [NSApp terminate:nil];
    });
}
- (void)showInstallingUpdateWithApplicationTerminated:(BOOL)t retryTerminatingApplication:(void (^)(void))retry {
    // This driver has no windows or unsaved work. The installer waits for its exit.
    if (!t) dispatch_async(dispatch_get_main_queue(), ^{ [NSApp terminate:nil]; });
}
- (void)showUpdateInstalledAndRelaunched:(BOOL)r acknowledgement:(void (^)(void))ack { ack(); exit(0); }
- (void)dismissUpdateInstallation {}
- (void)showUpdateInFocus {}
@end

int main(void) {
    if (!getenv("PROBE_EXPECT")) return 0;
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        Probe *driver = [Probe new];
        NSApp.delegate = driver;
        [NSApp run];
        (void)driver.updater;
    }
    return 0;
}
