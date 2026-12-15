{ pkgs, ... }:

# opencode (https://opencode.ai): server configuration in
# ~/.config/opencode/opencode.json, terminal settings in cli.json
# beside it. The default model comes from opencode's built-in catalog
# (models.dev); its API key stays out of the repo, added per machine
# with `/connect`. OpenCode also discovers pulled models from local Ollama.

let
  opencodeConfig = {
    "$schema" = "https://opencode.ai/config.json";

    # Remote MCP servers. Remote servers use OAuth by default: run
    # `/mcps` in opencode and sign in once per server.
    mcp.servers.dagny = {
      type = "remote";
      url = "https://dagny.co/mcp";
    };

    mcp.servers.linear = {
      type = "remote";
      url = "https://mcp.linear.app/mcp";
    };

    # Default model
    model = "venice/deepseek-v4-1-flash-1017-uncensored";

    # Planning model
    agents.plan.model = "venice/z-ai-glm-5-3";
  };

  # Terminal settings, kept apart from the server config: model
  # reasoning stays out of the transcript and each run of tool calls
  # collapses to one summary line, so a session reads as prompts,
  # answers and a line per burst of work.
  #
  # Home and End move the prompt cursor to the start and end of the
  # current line, matching their behaviour in the diff viewer, session
  # transcript and dialogs. The defaults, ctrl+a and ctrl+e, stay bound.
  opencodeCliConfig = {
    "$schema" = "https://opencode.ai/v2/cli.json";
    session.thinking = "hide";
    session.verbosity = "low";

    keybinds = {
      "input.line.home" = "ctrl+a,home";
      "input.line.end" = "ctrl+e,end";
    };
  };
in
{
  home.packages = [ pkgs.opencode ];

  xdg.configFile."opencode/opencode.json".source =
    (pkgs.formats.json { }).generate "opencode.json"
      opencodeConfig;

  xdg.configFile."opencode/cli.json".source =
    (pkgs.formats.json { }).generate "cli.json"
      opencodeCliConfig;
}
