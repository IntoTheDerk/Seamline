#pragma once
#include <CoreGraphics/CoreGraphics.h>

/// Move the cursor without the usual hold on subsequent hardware movement.
CGError SeamlineMoveCursor(CGPoint target);
