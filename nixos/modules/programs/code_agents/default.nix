{ config, inputs, lib, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  agentsMd = ../../../../shared/AGENTS.md;
  agentSkills = {
    modern-web-guidance = "${inputs.modern-web-guidance}/skills/modern-web-guidance";
    teach = "${inputs.mattpocock-skills}/skills/productivity/teach";
  };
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
      skills = agentSkills;
    };

    claude-code = {
      context = agentsMd;
      enable = true;
      enableMcpIntegration = true;
      package = inputs.llm-agents.packages.${system}.claude-code;
      skills = agentSkills;
    };

    opencode = {
      context = agentsMd;
      enable = true;
      enableMcpIntegration = true;
      mutableSettings = true; # avoids collisions with files OpenCode rewrites
      package = inputs.llm-agents.packages.${system}.opencode2;
      skills = agentSkills;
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
          command = lib.getExe pkgs.firefox-devtools-mcp;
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
