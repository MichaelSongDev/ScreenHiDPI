#import "../Sources/Modes.h"
#include <assert.h>
int main(void) {
    @autoreleasepool {
        Mode portrait = {900,1600,1800,3200,59940};
        Mode wide = {2560,1080,5120,2160,120000};
        assert(isDouble(portrait) && isDouble(wide));
        assert(!isDouble((Mode){1920,1080,1920,1080,60000}));
        assert(!isDouble((Mode){800,600,1600,600,60000}));
        assert(!isDouble((Mode){0}));
        assert(![displayKey(@"A",0) isEqual:displayKey(@"A",90)]);
        assert(![displayKey(@"A",0) isEqual:displayKey(@"B",0)]);
        assert(displayKey(nil,0) == nil);
        Mode other = portrait;
        other.milliHz = 60000;
        assert(![modeKey(portrait) isEqual:modeKey(other)]);
        assert([label(wide) containsString:@"120 Hz"]);
        assert(eligible(NO,YES,YES,NO));
        assert(!eligible(YES,YES,YES,NO));
        assert(!eligible(NO,YES,YES,YES));
        assert(!eligible(NO,NO,YES,NO));
        assert(!eligible(NO,YES,NO,NO));
        (void)describe;
        puts("Mode and display checks passed.");
    }
}
