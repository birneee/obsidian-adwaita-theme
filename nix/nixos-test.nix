# NixOS VM test: a full GNOME session (GDM autologin, Wayland) with the Home
# Manager module: Adwaita theme and rounded corners. Takes screenshots of
# Obsidian next to GNOME Text Editor, focused and unfocused. Needs KVM, so it
# is not part of `nix flake check`:
#   nix build .#nixos-test -L   → result/*.png
{
  pkgs,
  self,
  home-manager,
}:
pkgs.testers.runNixOSTest {
  name = "obsidian-adwaita-theme";
  # Obsidian is unfree, the VM's nixpkgs.config allows it
  node.pkgsReadOnly = false;

  nodes.machine =
    { lib, ... }:
    {
      imports = [ home-manager.nixosModules.home-manager ];

      virtualisation.memorySize = 4096;

      users.users.alice = {
        isNormalUser = true;
        uid = 1000;
      };
      services.displayManager.gdm.enable = true;
      services.displayManager.autoLogin = {
        enable = true;
        user = "alice";
      };
      services.desktopManager.gnome.enable = true;
      programs.dconf.profiles.user.databases = [
        {
          settings = {
            # the VM is slow without KVM: no "not responding" dialogs, and
            # windows keep the size the test gives them
            "org/gnome/mutter" = {
              check-alive-timeout = lib.gvariant.mkUint32 0;
              auto-maximize = false;
            };
          };
        }
      ];
      networking.networkmanager.enable = lib.mkForce false; # no "connection failed" notification
      # Eval and Screenshot over D-Bus need unsafe mode (as in nixpkgs' GNOME test)
      systemd.user.services."org.gnome.Shell@".serviceConfig.ExecStart = [
        ""
        "${pkgs.gnome-shell}/bin/gnome-shell --unsafe-mode"
      ];

      nixpkgs.config.allowUnfreePredicate = p: lib.getName p == "obsidian";
      home-manager.useGlobalPkgs = true;
      home-manager.users.alice = {
        imports = [ self.homeModules.default ];
        home.stateVersion = "25.11";
        home.file."Notes/Welcome.md".text = ''
          - [x] Done
          - [ ] Open

          A [[link]] and ==highlighted== text.
        '';
        programs.obsidian = {
          enable = true;
          adwaita.enable = true;
          roundedCorners.enable = true;
          vaults.notes.target = "Notes";
        };
      };
    };

  testScript = ''
    env = "XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus"
    def run(command):
        return f"su - alice -c '{env} {command}'"
    def shell_eval(js):
        return run(f"gdbus call --session -d org.gnome.Shell -o /org/gnome/Shell -m org.gnome.Shell.Eval \"{js}\"")
    def place(wm_class, x, y, w, h):
        machine.wait_until_succeeds(shell_eval(
            "(() => { const w = global.get_window_actors().map(a => a.meta_window)"
            f".find(m => m.get_wm_class() === \\\"{wm_class}\\\"); if (!w) throw 0;"
            f" w.move_resize_frame(false, {x}, {y}, {w}, {h}); w.activate(global.get_current_time()); }})()"
        ) + " | grep -q '(true'")
        # focused, i.e. not hidden behind a dialog
        machine.wait_until_succeeds(shell_eval("global.display.focus_window.get_wm_class()") + f" | grep -q {wm_class}")
        machine.sleep(3)

    machine.wait_for_unit("display-manager.service")
    machine.wait_for_file("/run/user/1000/wayland-0")
    machine.wait_until_succeeds(shell_eval("Main.layoutManager._startingUp") + " | grep -q 'false'")
    machine.send_key("esc")

    with subtest("theme and snippet are installed"):
        machine.succeed("grep -q Adwaita /home/alice/Notes/.obsidian/appearance.json")
        machine.succeed("grep -q adwaita-rounded-corners /home/alice/Notes/.obsidian/appearance.json")

    # systemd-run: the apps get the environment of the GNOME session
    machine.succeed(run("systemd-run --user gnome-text-editor"))
    machine.succeed(run("systemd-run --user obsidian --password-store=basic obsidian://open?path=/home/alice/Notes/Welcome.md"))
    place("org.gnome.TextEditor", 880, 80, 360, 380)
    machine.sleep(60)  # slow without KVM: let Obsidian load the note
    place("md.obsidian.Obsidian", 40, 80, 820, 620)
    machine.screenshot("obsidian-focused")
    place("org.gnome.TextEditor", 880, 80, 360, 380)
    machine.screenshot("text-editor-focused")
  '';
}
