#include "CursorMotion.h"
#include <os/log.h>

CGError SeamlineMoveCursor(CGPoint target) {
    // A warp has no CGEventSource of its own. Quartz can hold hardware motion for
    // 250 ms even after reassociation. Restore our process default after the warp.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CGError interval = CGSetLocalEventsSuppressionInterval(0);
    CGError moved = CGWarpMouseCursorPosition(target);
    if (interval == kCGErrorSuccess) {
        interval = CGSetLocalEventsSuppressionInterval(0.25);
    }
#pragma clang diagnostic pop
    if (moved != kCGErrorSuccess) {
        return moved;
    }
    CGError follow = CGAssociateMouseAndMouseCursorPosition(true);

    // The pointer already moved. Keep tracking its new position even if a
    // motion optimization failed. This function runs on the main thread.
    static bool warned = false;
    if (!warned && (interval != kCGErrorSuccess || follow != kCGErrorSuccess)) {
        warned = true;
        os_log_error(OS_LOG_DEFAULT, "Seamline motion controls unavailable (interval %d, connection %d)",
                     interval, follow);
    }
    return moved;
}
