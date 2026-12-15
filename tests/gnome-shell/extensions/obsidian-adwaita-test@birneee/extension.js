// Only loaded in the session mode used by scripts/gnome-session.sh: unsafe mode
// allows org.gnome.Shell.Eval and org.gnome.Shell.Screenshot for any caller.
import * as Main from "resource:///org/gnome/shell/ui/main.js";

export default class {
  enable() {
    global.context.unsafe_mode = true;
    Main.layoutManager.connect("startup-complete", () => Main.overview.hide());
  }

  disable() {}
}
