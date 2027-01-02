{ config, inputs, lib, pkgs, ... }:

let
  agentsMd = ../../../../shared/AGENTS.md;
  agentSkills = dir: {
    impeccable = "${inputs.impeccable}/${dir}/skills/impeccable";
    modern-web-guidance = "${inputs.modern-web-guidance}/skills/modern-web-guidance";
  };
  firefoxMcp = pkgs.buildNpmPackage {
    pname = "firefox-mcp";
    version = "${(builtins.fromJSON (builtins.readFile "${inputs.firefox-mcp}/package.json")).version}-${inputs.firefox-mcp.shortRev or "dirty"}";
    src = inputs.firefox-mcp;
    npmDepsHash = "sha256-eEsatjsovS77l00qdDsW/SmL0+MDEBE5dA0PoqsHTvE=";
    nativeBuildInputs = [ pkgs.makeWrapper ];
    # Skip geckodriver's postinstall binary download; provide nixpkgs geckodriver on PATH instead.
    npmFlags = [ "--ignore-scripts" ];
    postInstall = ''
      wrapProgram $out/bin/firefox-mcp \
        --prefix PATH : ${lib.makeBinPath [ pkgs.geckodriver ]}
    '';
    meta.mainProgram = "firefox-mcp";
  };
  system = pkgs.stdenv.hostPlatform.system;
  mcpRemote = inputs.llm-agents.packages.${system}.mcp-remote;
  auvpMcp = pkgs.writeShellScript "mcp-auvp" ''
    token=''${AUVP_API_KEY//[$'\r\n']/}
    exec ${lib.getExe mcpRemote} \
      https://financas-api.auvp.com.br/mcp \
      --transport http-only \
      --header "x-api-key: $token"
  '';
in

{
  programs = {
    antigravity-cli = {
      context = { AGENTS = agentsMd; };
      enable = true;
      enableMcpIntegration = true;
      package = inputs.llm-agents.packages.${system}.antigravity-cli;
      skills = agentSkills ".agent";
    };

    claude-code = {
      agentsDir = "${inputs.impeccable}/.claude/agents";
      context = agentsMd;
      enable = true;
      enableMcpIntegration = true;
      package = inputs.llm-agents.packages.${system}.claude-code;
      skills = agentSkills ".claude";
    };

    opencode = {
      commands = {
        impeccable = builtins.readFile "${inputs.impeccable}/.opencode/commands/impeccable.md";
      };
      context = agentsMd;
      enable = true;
      enableMcpIntegration = true;
      mutableSettings = true; # avoids collisions with files OpenCode rewrites
      package = inputs.llm-agents.packages.${system}.opencode2;
      skills = agentSkills ".opencode";
    };

    t3code = {
      enable = true;
      package = pkgs.t3code.override {
        enableCodex = false;
      };
    };

    ## mcp servers ##

    mcp = {
      enable = true;
      servers = {
        auvp = {
          command = "${auvpMcp}";
          env.AUVP_API_KEY.file = "${config.home.homeDirectory}/.config/auvp-mcp.txt";
        };
        firefox = {
          args = [
            "--auto-profile"
            "--tool-preset"
            "developer"
            "--pref"
            "remote.prefs.recommended=false"
          ];
          command = lib.getExe firefoxMcp;
        };
        github = {
          args = ["stdio"];
          command = lib.getExe pkgs.github-mcp-server;
          env.GITHUB_PERSONAL_ACCESS_TOKEN.file = "${config.home.homeDirectory}/.config/ghmcp.txt";
        };
      };
    };
  };
}
