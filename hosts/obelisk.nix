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
        mkModel = name: context: maxOutput: input: output: {
          inherit name;
          capabilities = {
            tools = true;
            freeform = [ ];
            input = [ "text" ];
            output = [ "text" ];
            reasoning.supported = true;
          };
          limit = {
            inherit context;
            output = maxOutput;
          };
          cost = { inherit input output; };
        };
      in
      {
        "e2ee-deepseek-v4-1-flash-1017" = mkModel "DeepSeek V4.1 Flash 1017 (E2EE)" 1000000 8192 0.3 1.2;
        "e2ee-deepseek-v4-1-flash-1017-abliterated" =
          mkModel "DeepSeek V4.1 Flash 1017 Abliterated (E2EE)" 1000000 131072 0.375
            1.5;
        "e2ee-glm-5-3-flash" = mkModel "GLM 5.3 Flash (E2EE)" 1000000 32768 0.16 0.54;
        "e2ee-glm-5-3-p" = mkModel "GLM 5.3 (E2EE)" 1000000 32768 1.75 5.5;
        "e2ee-kimi-k3-1-pro-p" = mkModel "Kimi K3.1 Pro (E2EE)" 1000000 131072 2.5 12.5;
        "e2ee-qwen3-8-27b" = mkModel "Qwen 3.8 27B (E2EE)" 262144 8192 0.47 3.53;
      };
  };
}
