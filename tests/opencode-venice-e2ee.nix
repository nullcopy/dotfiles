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
  assert set(provider["models"]) == {"e2ee-glm-5-3-flash", "e2ee-glm-5-3-p"}
  assert all(model.startswith("e2ee-") for model in provider["models"])
  for model in provider["models"].values():
      assert model["capabilities"]["input"] == ["text"]
      assert model["capabilities"]["tools"] is True
      assert model["capabilities"]["freeform"] == []
      assert model["limit"] == {"context": 1000000, "output": 32768}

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
