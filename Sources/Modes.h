#import <AppKit/AppKit.h>

// Persist geometry, not CGDisplayMode IDs, which can change after a reconnect.
typedef struct {
    size_t width, height, pixelsWide, pixelsHigh;
    long milliHz;
} Mode;

static Mode describe(CGDisplayModeRef mode) {
    return (Mode){CGDisplayModeGetWidth(mode), CGDisplayModeGetHeight(mode),
                  CGDisplayModeGetPixelWidth(mode), CGDisplayModeGetPixelHeight(mode),
                  lround(CGDisplayModeGetRefreshRate(mode) * 1000)};
}

static BOOL isDouble(Mode m) {
    return m.width && m.height && m.pixelsWide == m.width * 2 && m.pixelsHigh == m.height * 2;
}

static NSString *modeKey(Mode m) {
    return [NSString stringWithFormat:@"%zux%zu/%zux%zu/%ld",
            m.width, m.height, m.pixelsWide, m.pixelsHigh, m.milliHz];
}

static BOOL eligible(BOOL builtIn, BOOL online, BOOL active, BOOL mirrored) {
    return !builtIn && online && active && !mirrored;
}

static NSString *displayKey(NSString *uuid, int rotation) {
    if (!uuid.length) return nil;
    return [NSString stringWithFormat:@"display.%@.%d", uuid, rotation];
}

static NSString *label(Mode m) {
    NSString *rate = m.milliHz ? [NSString stringWithFormat:@"  ·  %g Hz", m.milliHz/1000.] : @"";
    return [NSString stringWithFormat:@"%zu × %zu%@%@", m.width, m.height, rate,
            isDouble(m) ? @"  ·  2×" : @""];
}
