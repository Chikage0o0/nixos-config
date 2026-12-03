{
  inputs,
  self,
  fixtures,
}:
let
  lib = inputs.nixpkgs.lib;
  inherit (fixtures) hosts packageNames;

  mkKsmserverLoginModeCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      homeCfg = config.config.home-manager.users.${host.user.name};
      activationData = homeCfg.home.activation.setKsmserverLoginMode.data or "";
      managesWholeFile = builtins.hasAttr "ksmserverrc" homeCfg.xdg.configFile;
      usesKwriteconfig = lib.hasInfix "kwriteconfig6" activationData;
      targetsKsmserver = lib.hasInfix "--file ksmserverrc" activationData;
      writesLoginMode =
        lib.hasInfix "--group General" activationData
        && lib.hasInfix "--key loginMode" activationData
        && lib.hasInfix "emptySession" activationData;
      passes = !managesWholeFile && usesKwriteconfig && targetsKsmserver && writesLoginMode;
    in
    pkgs.runCommand "${name}-ksmserver-login-mode"
      {
        inherit activationData;
        pass = if passes then "1" else "0";
        staticKsmserverFile = if managesWholeFile then "1" else "0";
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected Plasma session restore policy to be written via kwriteconfig6 activation." >&2
          echo "staticKsmserverFile=$staticKsmserverFile" >&2
          echo "$activationData" >&2
          exit 1
        fi
        touch $out
      '';

  mkSshAgentSessionCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      homeCfg = config.config.home-manager.users.${host.user.name};
      socket = homeCfg.services.ssh-agent.socket;
      addKeysService = homeCfg.systemd.user.services.ssh-add-sops-keys or { };
      after = addKeysService.Unit.After or [ ];
      envLines = addKeysService.Service.Environment or [ ];
      execStart = addKeysService.Service.ExecStart or "MISSING";
      gtk2ConfigPath = "${homeCfg.home.homeDirectory}/.gtkrc-2.0";
      gtk2Force = (homeCfg.home.file.${gtk2ConfigPath}.force or false);
      wantedBy = addKeysService.Install.WantedBy or [ ];
      zshInit = homeCfg.programs.zsh.initContent or "";
      passes =
        homeCfg.services.ssh-agent.enable
        && (homeCfg.systemd.user.sessionVariables.SSH_AUTH_SOCK or null) == "$XDG_RUNTIME_DIR/${socket}"
        && builtins.hasAttr "ssh-add-sops-keys" homeCfg.systemd.user.services
        && lib.elem "ssh-agent.service" after
        && lib.elem "default.target" wantedBy
        && lib.any (line: lib.hasInfix "SSH_AUTH_SOCK=%t/${socket}" line) envLines
        && !(lib.hasInfix "ssh-agent -s" zshInit)
        && !(lib.hasInfix "ssh-add" zshInit)
        && !(lib.hasInfix "/run/secrets/" zshInit)
        && gtk2Force;
    in
    pkgs.runCommand "${name}-ssh-agent-session"
      {
        pass = if passes then "1" else "0";
        sessionSock = homeCfg.systemd.user.sessionVariables.SSH_AUTH_SOCK or "MISSING";
        sshAgentEnabled = if homeCfg.services.ssh-agent.enable then "1" else "0";
        gtk2ForceText = if gtk2Force then "1" else "0";
        inherit socket;
        afterText = lib.concatStringsSep "," after;
        wantedByText = lib.concatStringsSep "," wantedBy;
        envText = lib.concatStringsSep " | " envLines;
        inherit execStart zshInit;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected session-level ssh-agent wiring for ${name}." >&2
          echo "sshAgentEnabled=$sshAgentEnabled" >&2
          echo "socket=$socket" >&2
          echo "sessionSock=$sessionSock" >&2
          echo "gtk2Force=$gtk2ForceText" >&2
          echo "after=$afterText" >&2
          echo "wantedBy=$wantedByText" >&2
          echo "env=$envText" >&2
          echo "execStart=$execStart" >&2
          echo "zshInit=$zshInit" >&2
          exit 1
        fi
        touch $out
      '';

  mkTabbyShellReportingCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      homeCfg = config.config.home-manager.users.${host.user.name};
      marker = "]1337;CurrentDir=";
      bashInit = homeCfg.programs.bash.initExtra or "";
      zshInit = homeCfg.programs.zsh.initContent or "";
      fishInit = homeCfg.programs.fish.interactiveShellInit or "";
      nushellInit = homeCfg.programs.nushell.extraConfig or "";
      fishEnabled = homeCfg.programs.fish.enable or false;
      nushellEnabled = homeCfg.programs.nushell.enable or false;
      passes =
        lib.hasInfix marker bashInit
        && lib.hasInfix "PROMPT_COMMAND" bashInit
        && lib.hasInfix marker zshInit
        && lib.hasInfix "precmd_functions" zshInit
        && lib.hasInfix marker fishInit
        && lib.hasInfix "--on-event fish_prompt" fishInit
        && lib.hasInfix marker nushellInit
        && lib.hasInfix "hooks.pre_prompt" nushellInit
        && !fishEnabled
        && !nushellEnabled;
    in
    pkgs.runCommand "${name}-tabby-shell-reporting"
      {
        pass = if passes then "1" else "0";
        inherit
          bashInit
          zshInit
          fishInit
          nushellInit
          ;
        fishEnabledText = if fishEnabled then "1" else "0";
        nushellEnabledText = if nushellEnabled then "1" else "0";
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected bash, zsh, fish and nushell Tabby snippets without implicitly enabling fish or nushell." >&2
          echo "fishEnabled=$fishEnabledText" >&2
          echo "nushellEnabled=$nushellEnabledText" >&2
          echo "bashInit=$bashInit" >&2
          echo "zshInit=$zshInit" >&2
          echo "fishInit=$fishInit" >&2
          echo "nushellInit=$nushellInit" >&2
          exit 1
        fi
        touch $out
      '';

  mkMpvDesktopExecCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      homeCfg = config.config.home-manager.users.${host.user.name};
      hasDesktopOverride = builtins.hasAttr "applications/mpv.desktop" homeCfg.xdg.dataFile;
      desktopSource =
        if hasDesktopOverride then homeCfg.xdg.dataFile."applications/mpv.desktop".source else "MISSING";
    in
    pkgs.runCommand "${name}-mpv-desktop-exec"
      {
        pass = if hasDesktopOverride then "1" else "0";
        inherit desktopSource;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected Home Manager to override applications/mpv.desktop for ${name}." >&2
          exit 1
        fi

        if ! grep -Fxq 'Exec=mpv --player-operation-mode=pseudo-gui -- %F' "$desktopSource"; then
          echo "Expected overridden mpv.desktop to use %F so Dolphin remote files resolve through kio-fuse." >&2
          echo "desktopSource=$desktopSource" >&2
          echo "Actual Exec lines:" >&2
          grep '^Exec=' "$desktopSource" >&2 || true
          exit 1
        fi

        if grep -Fxq 'Exec=mpv --player-operation-mode=pseudo-gui -- %U' "$desktopSource"; then
          echo "Unexpected %U Exec remains in overridden mpv.desktop." >&2
          echo "desktopSource=$desktopSource" >&2
          grep '^Exec=' "$desktopSource" >&2 || true
          exit 1
        fi

        touch $out
      '';

  mkChineseSupportCheck =
    system: name: host: expected:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      evaluated = self.lib.mkHost (host // { inherit system; });
      cfg = evaluated.config;
      locale = cfg.platform.locale;
      localeSettings = cfg.i18n.extraLocaleSettings or { };
      fontPackages = packageNames (cfg.fonts.packages or [ ]);
      fontconfig = cfg.fonts.fontconfig or { };
      localConf = fontconfig.localConf or "";
      extraLocales = cfg.i18n.extraLocales or [ ];
      monospaceFonts = fontconfig.defaultFonts.monospace or [ ];
      passes =
        cfg.i18n.defaultLocale == locale
        && lib.elem "en_US.UTF-8/UTF-8" extraLocales
        && (localeSettings.LC_ADDRESS or null) == locale
        && (localeSettings.LC_IDENTIFICATION or null) == locale
        && (localeSettings.LC_MEASUREMENT or null) == locale
        && (localeSettings.LC_MONETARY or null) == locale
        && (localeSettings.LC_NAME or null) == locale
        && (localeSettings.LC_NUMERIC or null) == locale
        && (localeSettings.LC_PAPER or null) == locale
        && (localeSettings.LC_TELEPHONE or null) == locale
        && (localeSettings.LC_TIME or null) == locale
        && lib.all (pkg: lib.elem pkg fontPackages) expected.fontPackages
        && (fontconfig.antialias or false)
        && (fontconfig.hinting.enable or false)
        && (fontconfig.hinting.autohint or true) == false
        && (fontconfig.hinting.style or null) == "slight"
        && (fontconfig.subpixel.rgba or null) == "rgb"
        && (fontconfig.subpixel.lcdfilter or null) == "default"
        && monospaceFonts != [ ]
        && builtins.head monospaceFonts == "Sarasa Mono SC"
        && lib.all (pkg: lib.elem pkg fontPackages) (expected.extraFontPackages or [ ])
        && lib.hasInfix "Sarasa Gothic SC" localConf
        && lib.hasInfix "hintslight" localConf
        && lib.hasInfix "Noto Color Emoji" localConf;
    in
    pkgs.runCommand "${name}-chinese-support"
      {
        pass = if passes then "1" else "0";
        defaultLocale = cfg.i18n.defaultLocale or "MISSING";
        expectedLocale = locale;
        extraLocalesText = lib.concatStringsSep "," extraLocales;
        fontPackagesText = lib.concatStringsSep "," fontPackages;
        monospaceText = lib.concatStringsSep "," monospaceFonts;
        antialias = if (fontconfig.antialias or false) then "1" else "0";
        hintingEnable = if (fontconfig.hinting.enable or false) then "1" else "0";
        hintingAutohint = if (fontconfig.hinting.autohint or false) then "1" else "0";
        hintingStyle = fontconfig.hinting.style or "MISSING";
        subpixelRgba = fontconfig.subpixel.rgba or "MISSING";
        subpixelLcdfilter = fontconfig.subpixel.lcdfilter or "MISSING";
        inherit localConf;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected Chinese locale and font support for ${name}." >&2
          echo "defaultLocale=$defaultLocale expectedLocale=$expectedLocale" >&2
          echo "extraLocales=$extraLocalesText" >&2
          echo "fontPackages=$fontPackagesText" >&2
          echo "monospace=$monospaceText" >&2
          echo "antialias=$antialias hintingEnable=$hintingEnable hintingAutohint=$hintingAutohint" >&2
          echo "hintingStyle=$hintingStyle subpixelRgba=$subpixelRgba subpixelLcdfilter=$subpixelLcdfilter" >&2
          echo "$localConf" >&2
          exit 1
        fi
        touch $out
      '';

  mkChineseSupportDisabledCheck =
    system: name: host: expected:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      evaluated = self.lib.mkHost (host // { inherit system; });
      cfg = evaluated.config;
      fontPackages = packageNames (cfg.fonts.packages or [ ]);
      fontconfig = cfg.fonts.fontconfig or { };
      localConf = fontconfig.localConf or "";
      monospaceFonts = fontconfig.defaultFonts.monospace or [ ];
      passes =
        lib.all (pkg: !(lib.elem pkg fontPackages)) expected.fontPackages
        && !lib.hasInfix "Sarasa Gothic SC" localConf
        && !lib.hasInfix "Noto Color Emoji" localConf
        && (monospaceFonts == [ ] || builtins.head monospaceFonts != "Sarasa Mono SC");
    in
    pkgs.runCommand "${name}-chinese-support-disabled"
      {
        pass = if passes then "1" else "0";
        fontPackagesText = lib.concatStringsSep "," fontPackages;
        monospaceText = lib.concatStringsSep "," monospaceFonts;
        inherit localConf;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected Chinese locale/font module to stay disabled for ${name}." >&2
          echo "fontPackages=$fontPackagesText" >&2
          echo "monospace=$monospaceText" >&2
          echo "$localConf" >&2
          exit 1
        fi
        touch $out
      '';

  mkAiToolingDependenciesCheck =
    system: name: host:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      config = self.lib.mkHost (host // { inherit system; });
      homeCfg = config.config.home-manager.users.${host.user.name};
      homePackageNames = packageNames (homeCfg.home.packages or [ ]);
      homeFiles = homeCfg.home.file or { };
      ompProgramEnabled = homeCfg.programs.omp.enable;
      cachedOmpInstalled = lib.elem inputs.llm-agents.packages.${system}.omp homeCfg.home.packages;
      standardOmpPaths = [
        ".omp/agent/AGENTS.md"
        ".omp/agent/skills"
        ".omp/agent/.skill-lock.json"
        ".omp/agent/config.yml"
      ];
      ompFilesInstalled = lib.all (path: builtins.hasAttr path homeFiles) standardOmpPaths;
      missingOmpFiles = lib.filter (path: !(builtins.hasAttr path homeFiles)) standardOmpPaths;
      passes =
        ompProgramEnabled
        && cachedOmpInstalled
        && lib.elem "omp" homePackageNames
        && homeCfg.programs.zsh.enable
        && ompFilesInstalled;
    in
    pkgs.runCommand "${name}-ai-tooling-dependencies"
      {
        pass = if passes then "1" else "0";
        ompProgram = if ompProgramEnabled then "1" else "0";
        cachedOmp = if cachedOmpInstalled then "1" else "0";
        packageText = lib.concatStringsSep "," homePackageNames;
        ompInstalled = if lib.elem "omp" homePackageNames then "1" else "0";
        standardOmpFilesInstalled = if ompFilesInstalled then "1" else "0";
        missingOmpFilesText = lib.concatStringsSep "," missingOmpFiles;
      }
      ''
        if [[ "$pass" != 1 ]]; then
          echo "Expected ai-tooling role to install Numtide's OMP package, standard configuration, and shell for ${name}." >&2
          echo "ompProgram=$ompProgram cachedOmp=$cachedOmp" >&2
          echo "omp=$ompInstalled standardOmpFiles=$standardOmpFilesInstalled" >&2
          echo "missingOmpFiles=$missingOmpFilesText" >&2
          echo "packages=$packageText" >&2
          exit 1
        fi
        touch $out
      '';

  chineseFontPackages = [
    "noto-fonts-cjk-sans"
    "noto-fonts-cjk-serif"
    "noto-fonts-color-emoji"
    "sarasa-gothic"
    "corefonts"
    "vista-fonts"
    "vista-fonts-chs"
  ];
in
system: {
  example-workstation-ksmserver-login-mode =
    mkKsmserverLoginModeCheck system "example-workstation"
      hosts.example-workstation;

  example-workstation-ssh-agent-session =
    mkSshAgentSessionCheck system "example-workstation-ssh-agent"
      hosts.example-workstation-ssh-agent;

  example-workstation-tabby-shell-reporting =
    mkTabbyShellReportingCheck system "example-workstation"
      hosts.example-workstation;

  example-workstation-mpv-desktop-exec =
    mkMpvDesktopExecCheck system "example-workstation"
      hosts.example-workstation;

  example-wsl-chinese-support-disabled =
    mkChineseSupportDisabledCheck system "example-wsl" hosts.example-wsl {
      fontPackages = chineseFontPackages;
    };

  example-wsl-chinese-support =
    mkChineseSupportCheck system "example-wsl-chinese" hosts.example-wsl-chinese {
      fontPackages = chineseFontPackages;
    };

  example-workstation-chinese-support =
    mkChineseSupportCheck system "example-workstation" hosts.example-workstation
      {
        fontPackages = chineseFontPackages;
        extraFontPackages = [ "nerd-fonts-fira-code" ];
      };

  example-wsl-dev-container-ai-tooling-dependencies =
    mkAiToolingDependenciesCheck system "example-wsl-dev-container"
      hosts.example-wsl-dev-container;
}
