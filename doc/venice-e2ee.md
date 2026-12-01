# Venice E2EE on obelisk

Obelisk's home profile adds **Venice E2EE (local proxy)** to OpenCode.
The unmodified [upstream proxy](https://github.com/jooray/venice-e2ee-proxy)
and its Venice API key are managed by
[`nullcopy/infra`](https://github.com/nullcopy/infra), in
`modules/venice-e2ee-proxy.nix`. Provisioning instructions and the
attestation limitations are in `hosts/obelisk/README.md` there.

After applying the system and home configurations:

```sh
systemctl status e2ee-inference-relay
curl --fail http://127.0.0.1:8080/v1/models
```

In OpenCode, open `/models` and select one of:

- `venice-e2ee/e2ee-deepseek-v4-1-flash-1017`
- `venice-e2ee/e2ee-deepseek-v4-1-flash-1017-abliterated`
- `venice-e2ee/e2ee-glm-5-3-flash`
- `venice-e2ee/e2ee-glm-5-3-p`
- `venice-e2ee/e2ee-kimi-k3-1-pro-p`
- `venice-e2ee/e2ee-qwen3-8-27b`

Or choose a model for a single build run:

```sh
opencode run --agent build --model venice-e2ee/e2ee-glm-5-3-flash "Explain this project's structure."
```

Nix supplies Node.js as a service dependency; no manual Node.js setup,
Venice CLI test, or OpenCode `/connect` step is needed. The
placeholder client key is ignored by the local proxy; only the system
service has the real Venice API key. The proxy's `/v1/models` endpoint
passes through Venice's full catalog. Only `e2ee-*` IDs use encryption;
update the provider's model IDs and limits when Venice changes its
catalog. `tee-*` aliases explicitly send plaintext and are not offered
here.

## Scope and privacy

The provider is enabled only for obelisk. Its endpoint is loopback, not
a shared service for other machines. Other hosts need their own local
encryption proxy before enabling this provider.

The existing default and planning models are unchanged. Selecting an E2EE
model in one session does not reroute separately configured agents,
subagents or background requests. In particular, the shared `plan` agent
still uses its configured non-E2EE model. This provider is not a
machine-wide guarantee that all OpenCode requests are encrypted.

Only requests through `venice-e2ee` use this proxy. Selecting an `e2ee-*`
model under the ordinary `venice` provider does not itself enable
client-side encryption.

The proxy encrypts prompt and tool context before it leaves obelisk and
decrypts responses locally. Tools are emulated and best-effort: upstream
warns that chains of E2EE tool calls can be unreliable. These entries
advertise text input only. Local OpenCode history is still plaintext,
and tools/MCP services may send data elsewhere independently.

Intel DCAP verification, independent NVIDIA NRAS verification and NVIDIA
token-signature checks are enabled by the system service. Missing GPU
evidence fails the session. Prefer GLM 5.3 Flash; GLM 5.3 evidence can vary
by backing instance. A catalog listing does not establish that a model
satisfies these checks. Do not disable verification or switch to a
`tee-*` alias to work around a refusal.

These checks do not fix the protocol's reply-key binding weakness or
prove every gateway-to-inference trust assumption. Do not equate this
setup with self-hosting or a response-integrity guarantee. See upstream's
security discussion and the infra host README.

Before relying on agentic use, complete the live multi-step OpenCode
validation in the infra host README. Automated package and VM tests use
local mocks; they do not establish live Venice compatibility.
