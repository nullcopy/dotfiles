# Credentials are entered in Joplin on each machine. Home Manager merges these
# public settings without replacing local credentials or other app settings.
{
  programs.joplin-desktop = {
    enable = true;
    settings = {
      "sync.target" = 5; # Nextcloud
      "sync.5.path" = "https://cloud.arx9.net/remote.php/dav/files/john/.joplin";
    };
  };
}
