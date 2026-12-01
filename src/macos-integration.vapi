/*
 * Copyright (C) 2026 GNOME Calculator contributors
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
 */

[CCode (cheader_filename = "macos-integration.h")]
namespace MacOS {
    [CCode (cname = "MacOSActionCallback", has_target = false)]
    public delegate void ActionCallback (string action, string? param);

    [CCode (cname = "macos_init_integration")]
    public void init (string exec_path, ActionCallback callback);

    [CCode (cname = "macos_update_touchbar_mode")]
    public void update_touchbar_mode (string mode);

    [CCode (cname = "macos_update_touchbar_base")]
    public void update_touchbar_base (int base);

    [CCode (cname = "macos_haptic_click")]
    public void haptic_click ();
}
