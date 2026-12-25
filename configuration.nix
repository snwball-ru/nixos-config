{ config, pkgs, ... }:

let
	unstable = import <nixos-unstable> { config = config.nixpkgs.config; };
	zen-browser = import (builtins.fetchTarball "https://github.com/0xc000022070/zen-browser-flake/archive/main.tar.gz") {};
	noctaliaGreeterSrc = builtins.fetchTarball {
    url = "https://github.com/noctalia-dev/noctalia-greeter/archive/85ea4863e363973254e091bc82a3c39cb73af3c1.tar.gz";
    sha256 = "0gl4kc9innm095j48ha8lf9y57z2q88n6x27154yy05x3pilri4a";
  };

  noctaliaGreeter = pkgs.callPackage
    "${noctaliaGreeterSrc}/nix/package.nix"
    { };

    tempora = pkgs.stdenv.mkDerivation {
    pname = "tempora";
    version = "1.5.0-beta";

    src = pkgs.fetchzip {
      url = "https://github.com/teamkongehund/Tempora/releases/download/v1.5.0-beta/Tempora-v1.5.0-beta-Linux.zip";
      hash = "sha256-F7YBMrtyHelSw51GlOv4cC76m4A1Q+00AhUCYkMAlLY=";
      stripRoot = false;
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.makeWrapper ];
    buildInputs = with pkgs; [
      stdenv.cc.cc.lib fontconfig zlib openssl krb5 icu
    ];

    dontStrip = true;

    runtimeDependencies = with pkgs; [
      xorg.libX11 xorg.libXcursor xorg.libXi xorg.libXinerama
      xorg.libXrandr xorg.libXext xorg.libXrender
      libGL libxkbcommon alsa-lib libpulseaudio udev vulkan-loader dbus
      openssl icu
    ];

    installPhase = ''
  mkdir -p $out/share/tempora $out/bin

  cp -r ./* $out/share/tempora/
  chmod +x $out/share/tempora/Tempora-Linux
  rm -f $out/share/tempora/data_Tempora_linuxbsd_x86_64/libcoreclrtraceptprovider.so

  makeWrapper $out/share/tempora/Tempora-Linux $out/bin/tempora \
    --set DOTNET_SYSTEM_GLOBALIZATION_INVARIANT 1 \
    --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath [ pkgs.icu pkgs.fontconfig pkgs.dbus ]}
	'';
  };
in

# NixOS
# nix.settings.experimental-features = [ "nix-command" "flakes" ];

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
	"${noctaliaGreeterSrc}/nix/nixos-module.nix"
    ];

  # Boot
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.resumeDevice = "/dev/disk/by-uuid/d9e4400c-e55e-49e2-98bb-ef5528caf429";

  swapDevices = [
    { device = "/dev/disk/by-uuid/d9e4400c-e55e-49e2-98bb-ef5528caf429"; }
  ];

  nix.gc = { automatic = true; dates = "weekly"; };
  nix.settings.auto-optimise-store = true;
  boot.loader.systemd-boot.configurationLimit = 10;

  # Lenovo XiaoXin 14 Pro AHP9 sleep reboot fix

  systemd.sleep.settings.Sleep.HibernateMode = "shutdown";

  services.logind.settings.Login = {
    HandleLidSwitch = "hibernate";
    HandleLidSwitchExternalPower = "hibernate";
    HandleLidSwitchDocked = "hibernate";
  };
 
# Hardware

  hardware.opentabletdriver.enable = true;
  services.upower.enable = true;
  hardware.graphics = {
    enable = true;
    enable32Bit = true; # Steam and most games need this
  };

hardware.amdgpu.opencl.enable = true;
hardware.firmware = [ pkgs.sof-firmware ];
hardware.enableRedistributableFirmware = true;

services.lact.enable = true;

# Network

  networking.hostName = "snwball-laptop";

  # Enable networking
  networking.networkmanager.enable = true;

  hardware.bluetooth = {
	enable = true;
	powerOnBoot = true;
  };
# Localization 
  time.timeZone = "Europe/Moscow";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ru_RU.UTF-8";
    LC_IDENTIFICATION = "ru_RU.UTF-8";
    LC_MEASUREMENT = "ru_RU.UTF-8";
    LC_MONETARY = "ru_RU.UTF-8";
    LC_NAME = "ru_RU.UTF-8";
    LC_NUMERIC = "ru_RU.UTF-8";
    LC_PAPER = "ru_RU.UTF-8";
    LC_TELEPHONE = "ru_RU.UTF-8";
    LC_TIME = "ru_RU.UTF-8";
  };

i18n.inputMethod = {
  enable = true;
  type = "ibus";
};

# External devices
  services.printing.enable = false;
  networking.firewall.trustedInterfaces = [ "waydroid0" ];

# Keyboard

services.udev.extraRules = ''
  KERNEL=="hidraw*", ATTRS{idVendor}=="3151", ATTRS{idProduct}=="5029", GROUP="users", MODE="0660"
  SUBSYSTEM=="hidraw", ATTRS{idVendor}=="8089", GROUP="users", MODE="0660"
  SUBSYSTEM=="usb", ATTR{idVendor}=="8089", GROUP="users", MODE="0660"
'';

  services.udisks2.enable = true;

# Android camera over USB

boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
boot.kernelModules = [ "v4l2loopback" ];
boot.extraModprobeConfig = ''
  options v4l2loopback devices=2 video_nr=1,10 card_label="OBS Virtual Camera,Phone Camera" exclusive_caps=1,1
'';

security.polkit.enable = true;

# Sound
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
    wireplumber.extraConfig."51-usb-dac" = {
    "monitor.alsa.rules" = [
      {
        matches = [ { "node.name" = "~alsa_output.usb-.*"; } ];
        actions.update-props = {
          "session.suspend-timeout-seconds" = 0;
          "api.alsa.soft-mixer" = true;
          "api.alsa.headroom" = 512;
        };
      }
    ];
   };
  };

  # Enable touchpad support
  services.libinput.enable = true;
 
  programs.niri.enable = true;

services.power-profiles-daemon.enable = true;
 services.displayManager.noctalia-greeter = {
  enable = true;
  package = noctaliaGreeter;

  settings = {
    keyboard.layout = "us";

    cursor = {
      theme = "Bibata-Modern-Ice";
      size = 24;
    };
  };

  cursorTheme.package = pkgs.bibata-cursors;
};
  
services.xserver.xkb = {
  layout = "us,ru,gr";
  options = "grp:alt_shift_toggle";
};

environment.sessionVariables.TERMCMD = "kitty";

xdg.portal = {
  enable = true;
  extraPortals = [
    pkgs.xdg-desktop-portal-termfilechooser
    pkgs.xdg-desktop-portal-gtk
    pkgs.xdg-desktop-portal-gnome
  ];
  config.niri = {
    default = [ "gnome" "gtk" ];
    "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
    "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
  };
};

# makes cli file picker work
environment.etc."xdg/xdg-desktop-portal-termfilechooser/config".text = ''
  [filechooser]
  cmd=${pkgs.xdg-desktop-portal-termfilechooser}/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh
  default_dir=$HOME
'';

xdg.mime.defaultApplications = {
  "video/x-matroska" = "mpv.desktop";
  "video/webm" = "mpv.desktop";
  "video/mp4" = "mpv.desktop";
};

fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
    liberation_ttf
    carlito
    caladea
    corefonts
    vista-fonts
    inter
    ipafont
    (google-fonts.override {
    fonts = [ "SpecialElite" "ArchivoBlack" "CourierPrime" ];
  })
  ];

  environment.sessionVariables.NIXOS_OZONE_WL = "1";
  # makes Electron apps run on Wayland

# Programs
   virtualisation.waydroid.enable = true;
   virtualisation.docker.enable = true;

  services.gvfs.enable = true; # for android device mounting

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = false;
  };

  programs.gamemode.enable = true;

  programs.bash.enable = true;

programs.neovim = {
  enable = true;
  defaultEditor = true;
  configure = {
    packages.myPlugins.start = with pkgs.vimPlugins; [
      gruvbox-nvim
      render-markdown-nvim
      no-neck-pain-nvim
    ];
    customRC = ''
      set termguicolors
      set background=dark
      colorscheme gruvbox

      let mapleader = " "
      set conceallevel=2
      set nowrap

      " Soft-wrap prose like Obsidian, only for markdown
      autocmd FileType markdown setlocal wrap linebreak breakindent nolist spell
      autocmd FileType markdown nnoremap <buffer> j gj
      autocmd FileType markdown nnoremap <buffer> k gk

      " Toggles
      nnoremap <leader>mr :RenderMarkdown toggle<CR>
      nnoremap <leader>mw :NoNeckPain<CR>

      lua << EOF
      require("render-markdown").setup({
        -- raw text on the cursor line while editing, like Live Preview
        anti_conceal = { enabled = true },
      })
      require("no-neck-pain").setup({
        width = 90,   -- readable column width in characters
      })
      EOF
    '';
    extraLuaConfig = ''
    vim.opt.spell = true
    vim.opt.spelllang = { "en", "ru" }
  '';
  };
};

  programs.obs-studio = {
  enable = true;
  # plugins = with pkgs.obs-studio-plugins; [
  # ];
};

services.zerotierone.enable = true;

  programs.throne = {
	enable = true;
	tunMode.enable = true;
  };

  # Audio client
  services.mpd = {
	enable = true;
	user = "snwball";
	musicDirectory = "/home/snwball/Music";
  };

# Scroblling from mpd
systemd.user.services.listenbrainz-mpd = {
  description = "ListenBrainz submission client for MPD";
  wantedBy = [ "default.target" ];
  serviceConfig = {
    ExecStart = "${pkgs.listenbrainz-mpd}/bin/listenbrainz-mpd";
    Restart = "always";
    RestartSec = 5;
    Type = "notify";
  };
};

# Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."snwball" = {
    isNormalUser = true;
    extraGroups = [ "networkmanager" "wheel" "video" "audio" "git" ];
  };

  nixpkgs.config.allowUnfree = true;


environment.systemPackages = with pkgs; [
	unstable.noctalia # shell
	freerdp
	kitty # terminal
	obsidian # notes
	figma-linux
	audacity
	yt-dlp
	qbittorrent
	exiftool
	xdg-desktop-portal
	cliphist # clipboard
	grim
	slurp
	p7zip # archiving
	texlive.combined.scheme-full
	bibata-cursors   # cursor theme referenced by the greeter config above
	xwayland-satellite # xorg and wayland compatibility
	zen-browser.default # web browser
	osu-lazer-bin 
	adwaita-icon-theme # noctalia-shell icons
	hmcl # minecraft launcher
	udiskie # auto mounting disks
	jdk8 # older java for minecraft
	flacon # .cue splitting
	git
	chromium # for testing and keyboard mappping
	tempora # osu timing instrument
	scrcpy # android camera
	android-tools # android debugging
	openvpn
	beets # collection manager
	ffmpeg
	mediainfo
	chromaprint
	

	# Internet
	concord-tui # tui discord client
	vesktop # vencord fork
	telegram-desktop
	rustnet # network monitoring tool

	# Files
	yazi # Rust CLI file manager
	dua # CLI file size tree
	soundconverter # audiofiles converter gui

		## Archivers
		p7zip
		gnutar
		gzip
		bzip2
		xz
		zstd
		lz4

    # Multimedia
    kdePackages.kdenlive # video editing
    kdePackages.okular # pdf viewer + annotations
    mpv # media viewer
    imv # image viewer
    libreoffice
    ncmpcpp # audio frontend
    mpd # audio engine
    listenbrainz-mpd # scrobbling from mpd
    (callPackage ./metrolist.nix { }) # youtube music frontend module
    shotcut # fast video editing
    davinci-resolve # video editing
    krita # image editing
    z-library-desktop # library client
    basalt # tui obsidian
    # zotero # citations COMROMISED, WAIT FOR UPDATE

    # script for rebuilding and pushing to git

    (pkgs.writeShellScriptBin "nrs" ''
    set -e
    cd /etc/nixos/
    sudo nixos-rebuild switch
    git add configuration.nix
    git commit -m "rebuild $(date -Iseconds)" || true
    git push
    '')
];

# for minecraft shaders
programs.nix-ld.enable = true;
programs.nix-ld.libraries = with pkgs; [
  stdenv.cc.cc.lib
  icu
  
  libGL
  libglvnd
  mesa
  
  xorg.libX11
  xorg.libXext
  xorg.libXcursor
  xorg.libXrandr
  xorg.libXi
  glfw
  
  openal
  udev
  vulkan-loader
];

  # SUID wrappers
   programs.mtr.enable = true;
   programs.gnupg.agent = {
     enable = true;
     enableSSHSupport = true;
   };

 system.stateVersion = "26.05";
}
