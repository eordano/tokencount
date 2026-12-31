{
  lib,
  craneLib,
  fetchurl,
  runCommand,
}:
let
  cargoToml = builtins.readFile ./Cargo.toml;
  cargoVersion = builtins.head (builtins.match ".*\nversion = \"([^\"]+)\".*" cargoToml);

  fetchHf = repo: file: hash: {
    inherit repo file;
    src = fetchurl {
      url = "https://huggingface.co/${repo}/resolve/main/${file}";
      inherit hash;
    };
  };

  models = [
    (fetchHf "Xenova/gemma-2-tokenizer" "tokenizer.json"
      "sha256-faU8op+xb2skiUgvwLxqOUFizasU0SdkoXVevFg/6nk="
    )
    (fetchHf "deepseek-ai/DeepSeek-V3" "tokenizer.json"
      "sha256-YhrC4y0NumWEBEEjGIGKqozozaSS5ZgwEJ2NprUX+0E="
    )
    (fetchHf "Qwen/Qwen3-0.6B" "tokenizer.json" "sha256-rrEzB6cazY/oGGHZStVKtonfdzMYgJ7tPL55S0SS2uQ=")
    (fetchHf "MiniMaxAI/MiniMax-Text-01" "tokenizer.json"
      "sha256-7OBDhCV1Q90cExKZG2BC79xb4JEDcppizITXGLzDsaY="
    )
    (fetchHf "Xenova/llama4-tokenizer" "tokenizer.json"
      "sha256-g/mK/O6QSH76R7ErqRD4dyhc0OC4+T3WyIRAs/qOZ7M="
    )
    (fetchHf "mistralai/Mistral-Nemo-Instruct-2407" "tokenizer.json"
      "sha256-4RxxcmMj0z2nuNb28mnxmIkxwKUrcSK83YwFBCl04Ns="
    )
    (fetchHf "Xenova/grok-1-tokenizer" "tokenizer.json"
      "sha256-+eoGJd68Pn7g8LPADpM+IwrZyIr+Fjafhl6P3j2Db6o="
    )
  ];

  repoToDir = {
    "Xenova/gemma-2-tokenizer" = "gemini";
    "deepseek-ai/DeepSeek-V3" = "deepseek";
    "Qwen/Qwen3-0.6B" = "qwen";
    "MiniMaxAI/MiniMax-Text-01" = "minimax";
    "Xenova/llama4-tokenizer" = "llama";
    "mistralai/Mistral-Nemo-Instruct-2407" = "mistral";
    "Xenova/grok-1-tokenizer" = "grok";
  };

  o200kData = fetchurl {
    url = "https://openaipublic.blob.core.windows.net/encodings/o200k_base.tiktoken";
    hash = "sha256-RGqVOMtsNI41FhINfAiwn1fDZJXirP/+WaW/iwz7Gi0=";
  };
  qwen4Data = fetchurl {
    url = "https://huggingface.co/RadixArk/Qwen4-35B-A3B-NVFP4/resolve/7d83fac3c8f038eebf69d6373e332853fb5001a7/tiktoken.model";
    hash = "sha256-CWKnBeMbvkoifv0oAXJArZc3ilrrFuoPoLgYBI3acxU=";
  };

  rustModelsDir = runCommand "tokencount-rust-models" { } ''
    mkdir -p $out
    cp ${o200kData} $out/o200k_base.tiktoken
    cp ${qwen4Data} $out/qwen4.tiktoken
    ${lib.concatMapStringsSep "\n" (m: ''
      mkdir -p $out/${repoToDir.${m.repo}}
      cp ${m.src} $out/${repoToDir.${m.repo}}/tokenizer.json
    '') models}
  '';

  commonArgs = {
    pname = "tokencount";
    version = cargoVersion;
    doCheck = false;
    strictDeps = true;
    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./Cargo.toml
        ./Cargo.lock
        ./build.rs
        ./src
        ./data
      ];
    };
    cargoLock = ./Cargo.lock;
  };
in
craneLib.buildPackage (
  commonArgs
  // {
    cargoArtifacts = craneLib.buildDepsOnly commonArgs;
    env.TOKEN_COUNT_MODELS = rustModelsDir;
  }
)
