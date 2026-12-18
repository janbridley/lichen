#import <CommonCrypto/CommonDigest.h>
#include <assert.h>
#include "Lichen.h"

static void testSequence(void) {
    // Reference: every third 4000-step bitmap from main (0401a4d), for two minutes.
    CC_SHA256_CTX hash;
    CC_SHA256_Init(&hash);
    Lichen s;
    lichen_init(&s);
    uint8_t pixels[LichenPixels];
    for (int frame = 1; frame <= 2400; ++frame) {
        bool changed = lichen_advance(&s, 50000000);
        if (frame <= 14) assert(!changed);
        if (frame == 15) assert(changed);
        lichen_render(&s, pixels);
        CC_SHA256_Update(&hash, pixels, sizeof pixels);
    }
    uint8_t digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(digest, &hash);
    char hex[sizeof digest * 2 + 1];
    for (size_t i = 0; i < sizeof digest; ++i)
        snprintf(hex + 2*i, 3, "%02x", digest[i]);
    NSString *expected = [NSString stringWithContentsOfFile:@"Tests/frames.sha256"
                                                  encoding:NSASCIIStringEncoding error:nil];
    expected = [expected stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    assert([expected isEqualToString:[NSString stringWithUTF8String:hex]]);
}

static void testClock(void) {
    Lichen regular, jittered;
    lichen_init(&regular);
    lichen_init(&jittered);
    for (int i = 0; i < 100; ++i) {
        lichen_advance(&regular, 50000000);
        lichen_advance(&jittered, 16666667);
        lichen_advance(&jittered, 33333333);
    }
    assert(!lichen_advance(&jittered, 0));
    assert(!lichen_advance(&jittered, 60000000000ULL));
    assert(regular.rng == jittered.rng && regular.fraction == jittered.fraction);
    assert(memcmp(regular.cells, jittered.cells, LichenPixels) == 0);
}

void testExtension(BOOL useWindow);

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        testSequence();
        testClock();
        puts("Passed 2400 reference frames and timing.");
        testExtension(argc == 2 && !strcmp(argv[1], "--window"));
    }
    return 0;
}
