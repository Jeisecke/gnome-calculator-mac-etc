/*
 * Copyright (C) 2026 GNOME Calculator contributors
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
 */

#include "macos-integration.h"

void macos_init_integration (const char *exec_path, MacOSActionCallback callback)
{
    (void) exec_path;
    (void) callback;
}

void macos_update_touchbar_mode (const char *mode)
{
    (void) mode;
}

void macos_update_touchbar_base (int base)
{
    (void) base;
}

void macos_haptic_click (void)
{
}
