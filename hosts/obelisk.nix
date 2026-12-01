# obelisk, a headless server. What this machine alone gets goes beside
# the type.
{ pkgs, ... }:
{
  imports = [ ../profiles/headless.nix ];

  nixpkgs.config.allowUnfree = true;
  home.packages = with pkgs; [
    claude-code
    gh
  ];

  # The system service and its Venice API key are managed by nullcopy/infra.
  # Keep e2ee-* IDs: upstream's tee-* aliases deliberately send plaintext.
  my.opencode.extraConfig.providers.venice-e2ee = {
    name = "Venice E2EE (local proxy)";
    package = "@opencode/ai/providers/openai-compatible";
    settings = {
      baseURL = "http://127.0.0.1:8080/v1";
      apiKey = "unused";
    };
    compatibility = {
      reasoningField = "reasoning_content";
      requireReasoning = false;
      supportsPromptCacheKey = false;
    };
    models =
      let
        glm = name: input: output: {
          inherit name;
          capabilities = {
            tools = true;
            freeform = [ ];
            input = [ "text" ];
            output = [ "text" ];
            reasoning.supported = true;
          };
          limit = {
            context = 1000000;
            output = 32768;
          };
          cost = { inherit input output; };
        };
      in
      {
        "e2ee-glm-5-3-flash" = glm "GLM 5.3 Flash (E2EE)" 0.16 0.54;
        "e2ee-glm-5-3-p" = glm "GLM 5.3 (E2EE)" 1.75 5.5;
      };
  };
}
