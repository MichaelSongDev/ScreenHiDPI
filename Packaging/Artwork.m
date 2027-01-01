// Draw the app icon and disk image background using only the macOS SDK.
#import <AppKit/AppKit.h>

static NSColor *color(int rgb) {
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0
                               blue:(rgb&255)/255.0 alpha:1];
}

static NSBezierPath *roundRect(NSRect r, CGFloat radius) {
    return [NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];
}

static void caption(NSString *s, CGFloat x, CGFloat y, CGFloat size, CGFloat weight, int rgb) {
    NSDictionary *style = @{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
                            NSForegroundColorAttributeName:color(rgb)};
    NSSize box = [s sizeWithAttributes:style];
    [s drawAtPoint:NSMakePoint(x-box.width/2, y-box.height/2) withAttributes:style];
}

static void icon(void) {
    NSBezierPath *tile = roundRect(NSMakeRect(100,100,824,824),183);
    [NSGraphicsContext saveGraphicsState];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [color(0x101d42) colorWithAlphaComponent:0.35];
    shadow.shadowOffset = NSMakeSize(0,-12);
    shadow.shadowBlurRadius = 23;
    [shadow set];
    [color(0x2434aa) setFill];
    [tile fill];
    [NSGraphicsContext restoreGraphicsState];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[color(0x191953),color(0x414dea),
                                                          color(0x0aafff),color(0x62f4db)]];
    [g drawInBezierPath:tile angle:56];
    [[NSColor.whiteColor colorWithAlphaComponent:0.35] setStroke];
    tile.lineWidth = 4;
    [tile stroke];
    [NSColor.whiteColor setFill];
    [roundRect(NSMakeRect(471,297,82,84),9) fill];
    [roundRect(NSMakeRect(365,261,294,41),20) fill];
    [roundRect(NSMakeRect(202,343,620,420),68) fill];
    NSBezierPath *screen = roundRect(NSMakeRect(241,384,542,340),35);
    NSGradient *glass = [[NSGradient alloc] initWithColors:@[color(0x171956),color(0x12349c),color(0x1357cb)]];
    [glass drawInBezierPath:screen angle:60];
    caption(@"2×",512,561,244,NSFontWeightHeavy,0xfaffff);
}

static void backdrop(void) {
    NSGradient *g = [[NSGradient alloc] initWithColors:@[color(0xdbeafe),color(0xf5f9ff),color(0xe8f5ff)]];
    [g drawInRect:NSMakeRect(0,0,620,350) angle:30];
    caption(@"ScreenHiDPI",310,298,28,NSFontWeightBold,0x152c5a);
    caption(@"将应用拖到右侧的「应用程序」文件夹",310,61,15,NSFontWeightMedium,0x233763);
    caption(@"Drag ScreenHiDPI to Applications",310,36,13,NSFontWeightRegular,0x45618d);
    NSBezierPath *arrow = [NSBezierPath bezierPath];
    [arrow moveToPoint:NSMakePoint(268,183)];
    [arrow lineToPoint:NSMakePoint(350,183)];
    [arrow moveToPoint:NSMakePoint(331,201)];
    [arrow lineToPoint:NSMakePoint(350,183)];
    [arrow lineToPoint:NSMakePoint(331,165)];
    arrow.lineWidth = 6;
    arrow.lineCapStyle = NSLineCapStyleRound;
    arrow.lineJoinStyle = NSLineJoinStyleRound;
    [color(0x3368d1) setStroke];
    [arrow stroke];
}

static void save(NSString *path, int width, int height, CGFloat factor, void (*draw)(void)) {
    NSBitmapImageRep *b = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
        pixelsWide:width pixelsHigh:height bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
        isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:b];
    CGContextScaleCTM(NSGraphicsContext.currentContext.CGContext, factor, factor);
    draw();
    [NSGraphicsContext restoreGraphicsState];
    if (![[b representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
          writeToFile:path atomically:YES]) exit(1);
}

int main(void) {
    @autoreleasepool {
        for (int scale = 1; scale <= 2; scale++) {
            NSString *suffix = scale == 2 ? @"@2x" : @"";
            for (int size = 16; size <= 512; size *= 2) {
                if (size == 64) continue;
                NSString *file = [NSString stringWithFormat:@"build/AppIcon.iconset/icon_%dx%d%@.png",
                                  size, size, suffix];
                save(file, size*scale, size*scale, size*scale/1024.0, icon);
            }
            save([NSString stringWithFormat:@"build/installer%@.png",suffix],620*scale,350*scale,scale,backdrop);
        }
    }
}
