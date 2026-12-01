{ pkgs, homeConfigurations }:

let
  configs = pkgs.writeText "opencode-configs.json" (
    builtins.toJSON (
      pkgs.lib.mapAttrs (
        _: home: toString home.config.xdg.configFile."opencode/opencode.json".source
      ) homeConfigurations
    )
  );
in
pkgs.runCommand "opencode-venice-e2ee-check" { } ''
  ${pkgs.python3}/bin/python - <<'PY'
  import json

  with open("${configs}") as f:
      paths = json.load(f)
  configs = {}
  for host, path in paths.items():
      with open(path) as f:
          configs[host] = json.load(f)

  obelisk = configs["nullcopy@obelisk"]
  provider = obelisk["providers"]["venice-e2ee"]
  assert provider["package"] == "@opencode/ai/providers/openai-compatible"
  assert provider["settings"] == {"baseURL": "http://127.0.0.1:8080/v1", "apiKey": "unused"}
  assert provider["compatibility"]["supportsPromptCacheKey"] is False
  # Context/output limits and input/output USD per million tokens.
  expected_models = {
      "e2ee-deepseek-v4-1-flash-1017": (1000000, 8192, 0.3, 1.2),
      "e2ee-deepseek-v4-1-flash-1017-abliterated": (1000000, 131072, 0.375, 1.5),
      "e2ee-glm-5-3-flash": (1000000, 32768, 0.16, 0.54),
      "e2ee-glm-5-3-p": (1000000, 32768, 1.75, 5.5),
      "e2ee-kimi-k3-1-pro-p": (1000000, 131072, 2.5, 12.5),
      "e2ee-qwen3-8-27b": (262144, 8192, 0.47, 3.53),
  }
  assert set(provider["models"]) == set(expected_models)
  assert all(model.startswith("e2ee-") for model in provider["models"])
  for model_id, (context, output, input_cost, output_cost) in expected_models.items():
      model = provider["models"][model_id]
      assert model["capabilities"]["input"] == ["text"]
      assert model["capabilities"]["output"] == ["text"]
      assert model["capabilities"]["tools"] is True
      assert model["capabilities"]["freeform"] == []
      assert model["capabilities"]["reasoning"]["supported"] is True
      assert model["limit"] == {"context": context, "output": output}
      assert model["cost"] == {"input": input_cost, "output": output_cost}

  for host, config in configs.items():
      assert config["provider"]["ollama"] == obelisk["provider"]["ollama"]
      assert config["mcp"] == obelisk["mcp"]
      assert config["model"] == obelisk["model"]
      assert config["agents"] == obelisk["agents"]
      if host != "nullcopy@obelisk":
          assert "venice-e2ee" not in config.get("providers", {})
  PY
  touch $out
''
