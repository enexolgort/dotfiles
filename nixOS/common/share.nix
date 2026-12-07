# Read-only file share over HTTP on :8788 (shareEnable), tailnet only: the
# bar's screenshot studio (quickshell/Studio.qml) uploads to shareDir with
# scp and copies a link to the file. No directory listing, so a link only
# reaches the file it names.
{
  lib,
  vars,
  ...
}:
lib.mkIf vars.shareEnable {
  systemd.tmpfiles.rules = ["d ${vars.shareDir} 0755 ${vars.username} users -"];
  services.static-web-server = {
    enable = true;
    listen = "[::]:8788";
    root = vars.shareDir;
    configuration.general.directory-listing = false;
  };
}
